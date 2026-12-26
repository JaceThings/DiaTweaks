#import "CompactAddressBar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

@implementation DPCABWindow @end
@implementation DPCABToolbar @end

char DPCABWindowKey;
NSHashTable<NSView *> *DPCABBars;

DPCABWindow *DPCABWindowFor(NSWindow *window) {
    if (!window) return nil;
    DPCABWindow *state = DPGet(window, &DPCABWindowKey);
    if (!state) DPSet(window, &DPCABWindowKey, state = [DPCABWindow new]);
    if (!state.known) {
        state.sidebar = DPFindView(window.contentView, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaSidebarContainerRoot); });
        state.footer = DPFindView(window.contentView, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaSidebarFooter); });
        state.known = YES;
    }
    return state;
}

BOOL DPCompactEnabled(NSWindow *window) {
    if (!window || !DPCompactAddressBar.on || DPCompactAddressBar.unavailable || DPHideToolbar.on || DPHideToolbar.progress > 0) return NO;
    DPCABWindow *state = DPCABWindowFor(window);
    return state.sidebar.window == window && (!state.footer || state.footer.window == window);
}

DPCABToolbar *DPCABToolbarFor(NSView *bar) {
    DPCABToolbar *state = DPGet(bar, &DPCABToolbarKey);
    if (state && (!state.field || !state.content)) {
        DPCABDetach(state);
        if (state.content) DPSet(state.content, &DPCABToolbarKey, nil);
        DPSet(bar, &DPCABToolbarKey, nil);
        state = nil;
    }
    if (state) {
        if (state.pane != bar.superview) { DPCABDetach(state); state.pane = bar.superview; }
        return state.pane && state.field && state.content ? state : nil;
    }
    NSView *field = DPFindView(bar, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaAddressField); });
    NSView *content = field.superview;
    if (!field || content.superview != bar) return nil;
    state = [DPCABToolbar new];
    state.bar = bar; state.pane = bar.superview; state.content = content; state.field = field;
    DPSet(bar, &DPCABToolbarKey, state);
    DPSet(content, &DPCABToolbarKey, state);
    [DPCABBars addObject:bar];
    return state;
}

void DPCABDetach(DPCABToolbar *state) {
    if (!state.active) return;
    BOOL applying = state.applying;
    state.applying = YES;
    state.active = NO;
    DPCompactRestorePane(state.pane);
    DPCompactFieldLayout(state.field, NO);
    DPCompactRestoreLabels(state.content);
    state.applying = applying;
}

void DPCABRoute(NSView *bar) {
    if (!DPCompactAddressBar.on && !DPGet(bar, &DPCABToolbarKey)) return;
    DPCABToolbar *state = DPCABToolbarFor(bar);
    if (!state || state.applying) return;
    BOOL on = DPCompactEnabled(bar.window);
    if (!on && !state.active) return;
    state.applying = YES;
    if (!on) {
        DPCABDetach(state);
        [state.bar invalidateIntrinsicContentSize];
        state.bar.needsLayout = state.content.needsLayout = state.field.needsLayout = state.pane.needsLayout = YES;
        state.applying = NO;
        return;
    }
    // At launch Dia can lay out the corner before the first toolbar arrives.
    if (!state.active)
        for (NSView *header in DPFindAllViews(DPDiaSidebarHeader))
            if (header.window == bar.window) header.needsLayout = YES;
    NSView *corner = DPCABWindowFor(bar.window).corner;
    if (corner && corner.window == bar.window) {
        BOOL overlaps = NSIntersectsRect(corner.bounds, [corner convertRect:bar.bounds fromView:bar]);
        if (overlaps != state.overlapsCorner) corner.needsLayout = YES;
        state.overlapsCorner = overlaps;
    }
    state.active = YES;
    DPCompactCaptureControls(state.pane, state.content);
    DPCompactPane(state.pane, bar, 32);
    DPCompactSetFrame(state.pane, state.content, NSMakeRect(0, 0, NSWidth(bar.bounds), 32));
    DPCompactNativeLayout(state.pane, state.content, state.field);
    state.applying = NO;
}

// Dia 1.61 puts the window controls outside the toolbar. Leave their horizontal
// position to Dia and the window-control tweaks.
static char DPCABHeaderYKey;

static void DPCABHeader_layout(NSView *self, SEL _cmd) {
    NSView *savedRow = DPGet(self, &DPCABHeaderYKey) ? DPSubview(self, "NSStackView") : nil;
    if (savedRow && !DPSidebarClosed(self)) {
        NSNumber *original = DPDiaValue(self, &DPCABHeaderYKey, @(NSMinY(savedRow.frame)));
        [savedRow setFrameOrigin:NSMakePoint(NSMinX(savedRow.frame), original.doubleValue)];
        DPSet(self, &DPCABHeaderYKey, nil);
    }
    DPCallOriginal(DPCABHeader_layout, self);
    if (!DPGet(self, &DPCABHeaderYKey) && (!DPCompactAddressBar.on || !DPIsKind(self.superview, DPDiaSidebarCorner))) return;
    if (self.window) DPCABWindowFor(self.window).corner = self;
    NSView *row = DPSubview(self, "NSStackView");
    if (!row) return;
    NSRect frame = row.frame;
    NSNumber *dia = DPDiaValue(self, &DPCABHeaderYKey, @(frame.origin.y));
    CGFloat y = dia.doubleValue;
    if (DPCompactAddressBar.on && !self.hiddenOrHasHiddenAncestor) {
        for (NSView *bar in DPCABBars) {
            DPCABToolbar *state = DPGet(bar, &DPCABToolbarKey);
            if (!state.active || bar.window != self.window || bar.hiddenOrHasHiddenAncestor) continue;
            // The corner overlaps the toolbar only while the sidebar is closed.
            NSRect toolbar = [self convertRect:bar.bounds fromView:bar];
            if (!NSIntersectsRect(self.bounds, toolbar)) continue;
            CGFloat center = NSMidY(toolbar);
            if (center < 0 || center > NSHeight(self.bounds)) continue;
            y = center - NSHeight(frame) / 2;
            break;
        }
    }
    if (y == dia.doubleValue) DPSet(self, &DPCABHeaderYKey, nil);
    else if (y != frame.origin.y) DPOverride(self, &DPCABHeaderYKey, dia, @(y));
    if (frame.origin.y != y) [row setFrameOrigin:NSMakePoint(frame.origin.x, y)];
}

void DPInstallCompactHeader(void) {
    DPHook(DPDiaSidebarHeader, @selector(layout), (IMP)DPCABHeader_layout);
}
