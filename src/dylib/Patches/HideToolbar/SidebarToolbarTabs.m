#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

static char DPTabAreaKey, DPTabFrameKey;
static BOOL DPWriting;  // Our own frame write is passing through the hook.

// As wide as the container, under the header (Compact Sidebar Header's trim allows 12), above the footer, and not a view that spans the container.
static BOOL DPFitsTabArea(NSView *container, NSView *sub) {
    NSRect frame = sub.frame;
    CGFloat height = NSHeight(container.bounds);
    if (fabs(NSWidth(frame) - NSWidth(container.bounds)) > 0.5) return NO;  // Not the narrow resize strip.
    if (NSMinY(frame) <= 0.5 && NSMaxY(frame) >= height - 0.5) return NO;
    NSView *header = DPSubview(container, DPDiaSidebarHeader), *footer = DPSubview(container, DPDiaSidebarFooter);
    if (header && NSMinY(frame) < NSMaxY(header.frame) - 12) return NO;
    return NSMaxY(frame) <= (footer ? NSMinY(footer.frame) : height) + 0.5;
}

// The tall FlippedView child that fits, found by what it is rather than where it is, since Compact Sidebar Header moves it. A window
// without spaces (incognito) has no paging pages around the tab list: its tab area is the SidebarRootView itself.
NSView *DPSidebarTabArea(NSView *container) {
    NSView *best = nil;
    for (NSView *sub in container.subviews) {
        if (!(DPIsKind(sub, DPDiaFlippedView) || DPIsKind(sub, DPDiaSidebarRoot)) || !DPFitsTabArea(container, sub)) continue;
        if (DPGet(sub, &DPTabAreaKey)) return sub;
        if (NSHeight(sub.frame) > NSHeight(best.frame)) best = sub;
    }
    return best;
}

NSRect DPSidebarTabAreaDiaFrame(NSView *tab) {
    NSArray *pair = DPGet(tab, &DPTabFrameKey);
    return pair ? [pair[0] rectValue] : NSZeroRect;
}

// Where the address field starts: DPSidebarFieldTopGap under the header's stack row, so it follows Compact Sidebar Header's shorter header.
CGFloat DPSidebarFieldTop(NSView *container) {
    NSView *header = DPSubview(container, DPDiaSidebarHeader);
    NSStackView *row = DPHeaderRow(header);
    CGFloat bottom = row ? NSMaxY([row convertRect:row.bounds toView:container]) : header ? NSMaxY(header.frame) : 0;
    return bottom + DPSidebarFieldTopGap;
}

// Where the rows end: the field's bottom, or the pinned grid's when there is one. The tab area starts one gap below.
CGFloat DPSidebarRowsBottom(NSView *container) {
    CGFloat bottom = DPSidebarFieldTop(container) + DPSidebarRowHeight;
    NSView *grid = DPSidebarPinnedNativeGrid(container);
    return grid ? bottom + DPSidebarTileGap + NSHeight(grid.frame) : bottom;
}

// Whatever frame the rest of the chain (Dia, Compact Sidebar Header, in either hook order) left is Dia's; ours starts below the field.
static void DPKeepShifted(NSView *tab) {
    NSRect now = tab.frame, dia = now;
    NSArray *pair = DPGet(tab, &DPTabFrameKey);
    // Dia can hand back the frame it read from us, which must not shift again.
    if (pair && NSEqualRects(dia, [pair[1] rectValue])) dia = [pair[0] rectValue];
    CGFloat top = DPSidebarRowsBottom(tab.superview) + DPSidebarTileGap;
    NSRect ours = NSMakeRect(NSMinX(dia), top, NSWidth(dia), MAX(0, NSMaxY(dia) - top));
    if (pair && NSEqualRects(now, ours) && NSEqualRects(ours, [pair[1] rectValue])) return;
    DPOverride(tab, &DPTabFrameKey, [NSValue valueWithRect:dia], [NSValue valueWithRect:ours]);
    if (!DPMayAdjust(tab)) return;
    DPWriting = YES;
    DPSidebarSetFrameNow(tab, ours);
    DPWriting = NO;
}

void DPSidebarTabAreaFramed(NSView *tab) {
    if (!DPWriting && DPGet(tab, &DPTabAreaKey)) DPKeepShifted(tab);
}

void DPSidebarTabAreaShift(NSView *tab) {
    if (!DPGet(tab, &DPTabAreaKey)) {
        DPSet(tab, &DPTabAreaKey, @YES);
        DPSidebarTabAreaWatch(tab, YES);
    }
    // The hook shifts every frame Dia sets; this catches one set another way (setFrameSize: and the like) at the next layout.
    DPKeepShifted(tab);
}

void DPSidebarTabAreaRestore(NSView *container) {
    for (NSView *tab in container.subviews) {
        if (!DPGet(tab, &DPTabAreaKey)) continue;
        NSRect dia = DPSidebarTabAreaDiaFrame(tab);
        DPSet(tab, &DPTabAreaKey, nil);
        DPSidebarTabAreaWatch(tab, NO);
        DPSet(tab, &DPTabFrameKey, nil);
        if (!NSIsEmptyRect(dia) && !NSEqualRects(tab.frame, dia) && DPMayAdjust(tab)) DPSidebarSetFrameNow(tab, dia);
    }
}
