#import "SidebarToolbarPinnedNative.h"

const NSInteger DPPinnedGridFrom = 6, DPPinnedColumns = 6;
NSUInteger DPSidebarPinnedGeneration;
static char DPHeldKey, DPMissKey;

static DPPinnedNativeState *DPHeldBy(NSView *container) { return DPGet(container, &DPHeldKey); }
NSView *DPSidebarPinnedNativeHeld(NSView *container) { return DPHeldBy(container).host.dia; }
NSView *DPSidebarPinnedNativeGrid(NSView *container) {
    DPPinnedNativeHost *host = DPHeldBy(container).host;
    return host.grid && host.superview == container ? host : nil;
}

CGFloat DPPinnedGridHeight(NSInteger count) {
    NSInteger rows = (count + DPPinnedColumns - 1) / DPPinnedColumns;
    return rows ? rows * DPSidebarRowHeight + (rows - 1) * DPSidebarTileGap : 0;
}

// Dia's view in the focused main pane's hidden toolbar, with the ivars this needs. A walk of that toolbar only, and only on
// attach or after Dia's pinned view came or went.
static NSView *DPFindDia(NSWindow *window) {
    Class cls = objc_getClass(DPPinnedNativeClass);
    NSView *bar = cls ? DPSidebarToolbarController(window, nil).view : nil;
    NSView *dia = bar ? DPFindView(bar, ^BOOL(NSView *view) { return [view isKindOfClass:cls]; }) : nil;
    return DPPinnedNativeHasIvars(dia) && [dia respondsToSelector:@selector(collectionView:numberOfItemsInSection:)] ? dia : nil;
}

// Inline: the host is the field's one "tile", as wide as the cells. Grid: under the field, field-wide, as tall as its rows.
static void DPPlaceNative(NSView *container, DPSidebarFieldView *field, DPPinnedNativeState *state, NSInteger count) {
    DPPinnedNativeHost *host = state.host;
    BOOL grid = count >= DPPinnedGridFrom;
    host.count = count;
    host.grid = grid;
    if (state.layout.grid != grid) { state.layout.grid = grid; [state.layout invalidateLayout]; }
    if (!grid) {
        NSSize size = NSMakeSize(MAX(1, [DPPinnedNativeLayout inlineWidthForCount:count]), 30);  // Never 0, so it keeps laying out.
        if (!NSEqualSizes(host.frame.size, size)) { [host setFrameSize:size]; field.needsLayout = YES; }
        field.pinnedTiles = state.inlineItems;
    } else {
        field.pinnedTiles = nil;
        if (host.superview != container) [container addSubview:host positioned:NSWindowAbove relativeTo:field];
        NSRect frame = NSMakeRect(NSMinX(field.frame), DPSidebarFieldTop(container) + DPSidebarRowHeight + DPSidebarTileGap,
                                  MAX(0, NSWidth(container.bounds) - 2 * NSMinX(field.frame)), DPPinnedGridHeight(count));
        if (!NSEqualRects(host.frame, frame)) host.frame = frame;
    }
    [host placeDia];
}

// Dia's view when it can be moved; nothing when it can't (no view, renamed ivars, or Dia keeps taking it back).
void DPSidebarPinnedSync(NSView *container, DPSidebarFieldView *field) {
    DPPinnedNativeState *state = DPHeldBy(container);
    if (DPWindowSplit(container.window)) {  // Split panes show their toolbars, whole.
        if (state) DPSidebarPinnedDetach(container);
        return (void)(field.pinnedTiles = nil);
    }
    if (!state) {
        NSNumber *missed = DPGet(container, &DPMissKey);
        if (!container.window || (missed && missed.unsignedIntegerValue == DPSidebarPinnedGeneration)) return (void)(field.pinnedTiles = nil);
        NSView *dia = DPFindDia(container.window);
        state = dia ? DPPinnedNativeTake(container, dia) : nil;
        DPSet(container, &DPMissKey, state ? nil : @(DPSidebarPinnedGeneration));
        if (!state) return (void)(field.pinnedTiles = nil);
        DPSet(container, &DPHeldKey, state);
    }
    NSView *dia = state.host.dia;
    if (dia.superview != state.host) {  // Dia put it back in its toolbar. Take it again, unless Dia keeps doing so.
        CFTimeInterval now = CACurrentMediaTime();
        state.retakes = now - state.retakenAt > 2 ? 1 : state.retakes + 1;
        state.retakenAt = now;
        if (state.retakes > 3) {
            DPSidebarPinnedDetach(container);
            DPSet(container, &DPMissKey, @(DPSidebarPinnedGeneration));
            return (void)(field.pinnedTiles = nil);
        }
        DPPinnedNativePlacing(YES);
        DPSidebarOwnMoves(YES);
        [state.host addSubview:dia];
        DPSidebarOwnMoves(NO);
        DPPinnedNativePlacing(NO);
    }
    DPPinnedNativeEnforce(dia, state);
    DPPlaceNative(container, field, state, DPPinnedNativeCount(dia, state.collection));
}

void DPSidebarPinnedDetach(NSView *container) {
    DPPinnedNativeState *state = DPHeldBy(container);
    DPSet(container, &DPHeldKey, nil);
    DPSet(container, &DPMissKey, nil);  // The next attach looks again.
    NSView *dia = state.host.dia;
    if (dia && DPPinnedNativeOf(dia) == state) DPPinnedNativeGiveBack(dia, state);
    [state.host removeFromSuperview];
}

// The site card pinned or unpinned one: Dia reloads its view, which our layout follows; a container that found none looks again.
void DPSidebarPinnedRefresh(NSWindow *window) {
    DPSidebarPinnedGeneration++;
    for (NSView *container in DPSidebarToolbarNoted())
        if ((!window || container.window == window) && DPSidebarToolbarHolds(container)) DPSidebarToolbarAttachContainer(container);
}
