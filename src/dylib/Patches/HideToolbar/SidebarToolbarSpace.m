#import "SidebarToolbarSpace.h"

extern DPPatch DPProfileEmoji;
static char DPSpaceStateKey, DPSpacePageKey;
NSUInteger DPSidebarSwitcherGeneration, DPSidebarAttachGeneration;

@implementation DPSpaceState
@end
@implementation DPSpacePage
@end

DPSpaceState *DPSidebarSpaceStateOf(NSView *container) { return DPGet(container, &DPSpaceStateKey); }
void DPSidebarSpaceForget(NSView *container) { DPSet(container, &DPSpaceStateKey, nil); }
DPSpacePage *DPSidebarSpacePageOf(NSView *list) { return DPGet(list, &DPSpacePageKey); }
void DPSidebarSpaceDropPage(NSView *list) { DPSet(list, &DPSpacePageKey, nil); }

static NSView *DPActivePage(NSView *container, DPSpaceState *state) {
    NSView *best = nil;
    CGFloat most = -1;
    for (NSView *page in state.pages) {
        if (page.window != container.window || ![page isDescendantOf:container]) continue;  // A page Dia took out (still alive).
        NSRect seen = NSIntersectionRect([page convertRect:page.bounds toView:container], container.bounds);
        if (NSWidth(seen) * NSHeight(seen) > most) { most = NSWidth(seen) * NSHeight(seen); best = page; }
    }
    return best;
}

// The page's space, from its tab list's controller (found once per page): Dia shows another space in the same page on a jump.
NSString *DPSidebarSpaceIDOf(NSView *list, DPSpacePage *page) {
    if (!page.controller) page.controller = DPSwiftValue(DPSwiftValue(list, @"viewModel"), @"delegate");
    id identifier = DPSwiftValue(page.controller, @"spaceID");
    return identifier ? [identifier description] : nil;
}

// The name comes through Mirror reflection, so it's read again only when what it depends on changed: the page's space, which
// page is active and where this one is from it, the switcher's layout (its items or their selection), and Profile Emoji.
static void DPNamePage(DPSpacePage *page, DPSpaceState *state, NSView *list, NSView *active) {
    CGFloat from = NSMinX([active convertRect:active.bounds toView:nil]), here = NSMinX([list convertRect:list.bounds toView:nil]);
    NSInteger offset = NSWidth(list.bounds) > 0 ? lround((here - from) / NSWidth(list.bounds)) : 0;
    NSDictionary *emojis = DPProfileEmoji.on ? [DPSettingsDefaults() dictionaryForKey:@"profileEmojis"] : nil;
    NSString *spaceID = DPSidebarSpaceIDOf(list, page);
    NSArray *key = @[spaceID ?: @NO, [NSValue valueWithNonretainedObject:active], @(offset), @(DPSidebarSwitcherGeneration), emojis ?: @NO];
    if ([page.nameKey isEqualToArray:key]) return;
    page.nameKey = key;
    NSString *name = nil, *icon = nil;
    DPSpaceNameFor(state.switcher, list, active, spaceID, &name, &icon);
    [page.row setName:name icon:icon];
    [page.row applyTheme];  // The page's space or its colour may have changed with it.
}

void DPSidebarSpaceSyncPage(NSView *container, DPSpaceState *state, NSView *list) {
    DPSpacePage *page = DPGet(list, &DPSpacePageKey);
    if (!page) DPSet(list, &DPSpacePageKey, page = [DPSpacePage new]);
    NSView *scroll = page.scroll.superview == list ? page.scroll : DPSubview(list, DPDiaSpacePagingScroll);
    if (!scroll) return;
    page.scroll = scroll;
    page.container = container;
    NSRect now = scroll.frame;
    if (NSIsEmptyRect(page.ours) || !NSEqualRects(now, page.ours)) {  // Dia's frame, or the same one it hands back to us.
        page.dia = now;
        page.ours = NSMakeRect(NSMinX(now), NSMinY(now) + DPSidebarRowHeight, NSWidth(now), MAX(0, NSHeight(now) - DPSidebarRowHeight));
    }
    if (!NSEqualRects(now, page.ours) && DPMayAdjust(scroll)) DPSidebarSetFrameNow(scroll, page.ours);
    if (!page.row) {
        __weak NSView *weakContainer = container;
        DPSpaceNameRow *made = page.row = [[DPSpaceNameRow alloc] initWithFrame:NSZeroRect];
        __weak DPSpaceNameRow *weakRow = made;
        made.onClick = ^{ if (weakContainer) DPSidebarSpaceClick(weakContainer, weakRow); };
        [list addSubview:made positioned:NSWindowAbove relativeTo:scroll];
    }
    page.row.indicator = DPSidebarSpaceIndicatorButton(container);
    // The address field's extent: a tile gap in from each side of the sidebar and a row tall. With nothing of Dia's above the
    // scroll view, a tile gap under the rows above, as the field is under the header (the list's own inset goes under it).
    CGFloat top = NSMinY(page.dia);
    BOOL clear = list.isFlipped && container.isFlipped;
    for (NSView *sub in list.subviews)
        if (sub != scroll && sub != page.row && !sub.hidden && NSHeight(sub.frame) > 0 && NSMinY(sub.frame) < top) clear = NO;
    if (clear) {
        CGFloat under = [list convertPoint:NSMakePoint(0, DPSidebarRowsBottom(container) + DPSidebarTileGap) fromView:container].y;
        top = MAX(0, MIN(top, round(under)));
    }
    NSRect row = NSMakeRect(DPSidebarTileGap, top, MAX(0, NSWidth(list.bounds) - 2 * DPSidebarTileGap), DPSidebarRowHeight);
    if (!NSEqualRects(page.row.frame, row) && DPMayAdjust(page.row)) page.row.frame = row;
    DPNamePage(page, state, list, DPActivePage(container, state));
}

static NSHashTable<NSView *> *DPSpaceContainers;  // Every container that has had a state, weakly.

// The switcher's item titles in order: plain accessibility labels, so cheap enough to compare on every check.
static NSString *DPSwitcherLabels(NSView *switcher) {
    NSMutableString *labels = [NSMutableString string];
    for (NSView *item in switcher.subviews) [labels appendFormat:@"%@\n", item.accessibilityLabel ?: @""];
    return labels;
}

// A rename shows as a changed switcher title, a recolour as a page whose space colour isn't the one its row last applied. Either
// way every page's name is read again (its cached key dropped) and its colour made afresh, and the sidebar theme is sampled
// again, which posts DPSidebarThemeDidChange so the field, pinned grid, footer and rows restyle.
NSUInteger DPSidebarSpaceChecks, DPSidebarSpaceRefreshes;
static BOOL DPSpaceCheckPending;

static void DPSpaceCheck(void) {
    DPSpaceCheckPending = NO;
    DPSidebarSpaceChecks++;
    for (NSView *container in DPSpaceContainers.allObjects) {
        DPSpaceState *state = DPSidebarSpaceStateOf(container);
        if (!state || !DPToolbarInSidebar.on || !DPSidebarToolbarHolds(container)) continue;
        NSString *labels = DPSwitcherLabels(state.switcher);
        BOOL changed = ![labels isEqualToString:state.labels ?: @""];
        for (NSView *list in state.pages) changed = changed || ([list isDescendantOf:container] && [DPSidebarSpacePageOf(list).row themeIsStale]);
        if (!changed) continue;
        DPSidebarSpaceRefreshes++;
        state.labels = labels;
        for (NSView *list in state.pages) {
            DPSpacePage *page = DPSidebarSpacePageOf(list);
            page.nameKey = nil;
            [page.row forgetTheme];
            if ([list isDescendantOf:container]) DPSidebarSpaceSyncPage(container, state, list);  // Else on its next layout.
        }
        DPSidebarThemeRefresh(container.window);
    }
}

void DPSidebarSpaceMayHaveChanged(void) {
    if (DPSpaceCheckPending || !DPToolbarInSidebar.on || !DPSpaceContainers.count) return;
    DPSpaceCheckPending = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ DPSpaceCheck(); });  // Once per turn, after Dia has finished updating.
}

// The pages are the viewport's children's children; look again only when the set of hosts changes.
void DPSidebarSpaceAttach(NSView *container) {
    DPSidebarAttachGeneration++;
    DPSpaceState *state = DPSidebarSpaceStateOf(container);
    if (!state) DPSet(container, &DPSpaceStateKey, state = [DPSpaceState new]);
    if (!DPSpaceContainers) DPSpaceContainers = [NSHashTable weakObjectsHashTable];
    [DPSpaceContainers addObject:container];
    if (!state.pages) state.pages = [NSHashTable weakObjectsHashTable];
    if (!state.viewport.superview) state.viewport = DPSubview(DPSidebarTabArea(container), DPDiaPagingViewport);
    if (!state.switcher.superview) state.switcher = DPSubview(DPSubview(container, DPDiaSidebarFooter), DPDiaSpaceSwitcher);
    if (!state.labels) state.labels = DPSwitcherLabels(state.switcher);
    NSArray<NSView *> *hosts = state.viewport.subviews.firstObject.subviews ?: @[];
    NSUInteger signature = hosts.count;
    for (NSView *host in hosts) signature = signature * 31 + (NSUInteger)(__bridge void *)host;
    if (signature != state.signature) {
        state.signature = signature;
        for (NSView *host in hosts) {
            NSView *list = DPSubview(host.subviews.firstObject, DPDiaTabList);
            if (list) [state.pages addObject:list];
        }
    }
    // With no spaces (incognito: no paging around the tab list) our name row has no page to sit in, so Dia's profile indicator stays.
    DPSidebarSpaceIndicator(container, state, !DPIsKind(DPSidebarTabArea(container), DPDiaSidebarRoot));
    for (NSView *list in state.pages) DPSidebarSpaceSyncPage(container, state, list);
}
