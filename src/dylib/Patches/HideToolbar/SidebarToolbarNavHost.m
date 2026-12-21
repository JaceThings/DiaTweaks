#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

static char DPNavKey;
static const CGFloat DPNavInset = 10, DPNavGap = 8;

// Visible leaf controls (a control, or a view with an accessibility label) under a header item, in header coordinates: those left
// of the row's middle lead (lights, sidebar toggle, profile), the rest trail.
static void DPNavLeaves(NSView *header, NSView *view, CGFloat middle, CGFloat *lead, CGFloat *trail) {
    if (view.hidden || NSWidth(view.frame) <= 0) return;
    if ([view isKindOfClass:NSControl.class] || view.accessibilityLabel.length) {
        NSRect rect = [header convertRect:view.bounds fromView:view];
        if (NSMidX(rect) < middle) *lead = MAX(*lead, NSMaxX(rect));
        else *trail = MIN(*trail, NSMinX(rect));
        return;
    }
    for (NSView *sub in view.subviews) DPNavLeaves(header, sub, middle, lead, trail);
}

// The room for the nav group: from the leading items (or the corner, when it overlaps the header) to the header's trailing inset, or
// to a visible trailing item left in the stack; its middle is that of the row the lights show in.
void DPNavSpan(NSView *header, NSView *corner, CGFloat *low, CGFloat *high, CGFloat *midY) {
    NSStackView *row = DPHeaderRow(header);
    CGFloat lead = 0, trail = NSWidth(header.bounds) - DPNavInset + DPNavGap;
    for (NSView *item in row.arrangedSubviews) DPNavLeaves(header, item, NSMidX(row.frame), &lead, &trail);
    NSRect cornerRect = corner ? [header convertRect:corner.bounds fromView:corner] : NSZeroRect;
    BOOL over = NSIntersectsRect(cornerRect, header.bounds);
    if (over) lead = MAX(lead, NSMaxX(cornerRect));
    *low = lead + DPNavGap;
    *high = trail - DPNavGap;
    // The group lines up with the row the lights show in: the corner's when it's over the header, even where Dia left it off the
    // header's row, otherwise the header's own.
    NSStackView *lights = over ? DPHeaderRow(DPSubview(corner, DPDiaSidebarHeader)) : nil;
    if (lights && !lights.hiddenOrHasHiddenAncestor && NSHeight(lights.frame) > 0)
        *midY = NSMidY([header convertRect:lights.bounds fromView:lights]);
    else
        *midY = NSMidY(row ? row.frame : header.bounds);
}

static DPSidebarNavView *DPNavIn(NSView *container) { return DPGet(container, &DPNavKey); }

void DPSidebarNavAttach(NSView *container) {
    NSView *header = DPSubview(container, DPDiaSidebarHeader);
    if (!header) return;
    DPSidebarDownloadsAttach(container);  // Before the nav is placed, so the header's trailing items are already gone.
    DPSidebarToggleLead(container, DPInFloatingSidebar(container));  // So the nav group's room starts after it.
    DPSidebarRowWatch(container, DPHeaderRow(header));
    DPSidebarNavView *nav = DPNavIn(container);
    if (!nav) DPSet(container, &DPNavKey, nav = [[DPSidebarNavView alloc] initWithFrame:NSZeroRect]);
    [nav placeIn:header];
}

void DPSidebarNavDetach(NSView *container) {
    DPSidebarRowWatch(container, nil);
    DPSidebarToggleLead(container, NO);
    [DPNavIn(container) giveBack];
    [DPNavIn(container) removeFromSuperview];
    DPSet(container, &DPNavKey, nil);
    DPSidebarDownloadsDetach(container);  // Once nothing is held, so the button's return to the header doesn't ask to be moved out again.
}

static DPSidebarNavView *DPNavFor(NSWindow *window) {
    for (NSView *container in DPSidebarToolbarNoted())
        if (container.window == window && DPNavIn(container)) return DPNavIn(container);
    return nil;
}

// Now, and once more a turn later, when Dia has settled its own controls after the change that signalled this.
void DPSidebarNavRefresh(NSWindow *window) {
    [DPNavFor(window) refresh];
    __weak NSWindow *weak = window;
    dispatch_async(dispatch_get_main_queue(), ^{ [DPNavFor(weak) refresh]; });
}

BOOL DPSidebarNavHeld(NSView *container) { return DPNavIn(container) != nil; }
void DPSidebarNavLend(NSView *container) { [DPNavIn(container) lend]; }

NSArray<NSView *> *DPSidebarNavButtons(NSWindow *window) {
    DPSidebarNavView *nav = DPNavFor(window);
    NSArray<NSView *> *shown = nav.nativeControls ?: @[];
    return nav.hidden ? @[] : [shown filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSView *b, id _) { return !b.hidden; }]];
}
