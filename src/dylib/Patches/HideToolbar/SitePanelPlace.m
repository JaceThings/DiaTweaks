#import "SitePanelCard.h"

// As Dia places its card beside a sidebar row (left sidebar, top alignment): its left edge 4 pt past the anchor's right edge, its
// top level with the anchor's top, then kept 8 pt inside the screen's visible frame. Ours is beside the whole sidebar, level with
// the field, and shifts up rather than run off the bottom.
NSRect DPSitePanelFrame(NSRect sidebar, NSRect field, NSRect visible, NSSize size) {
    CGFloat x = NSMaxX(sidebar) + DPPanelSidebarGap, top = NSMaxY(field);
    if (!NSIsEmptyRect(visible)) {
        NSRect inside = NSInsetRect(visible, DPPanelScreenInset, DPPanelScreenInset);
        x = MAX(MIN(x, NSMaxX(inside) - size.width), NSMinX(inside));
        top = MAX(top, NSMinY(inside) + size.height);  // Up, off the bottom…
        top = MIN(top, NSMaxY(inside));                // …but never past the top.
    }
    return NSMakeRect(round(x), round(top) - size.height, size.width, size.height);
}

NSRect (*DPSitePanelFieldRect)(NSWindow *window);

NSRect DPSitePanelFieldFor(NSView *anchor) {
    NSRect button = [anchor convertRect:anchor.bounds toView:nil];
    NSRect field = DPSitePanelFieldRect && anchor.window ? DPSitePanelFieldRect(anchor.window) : NSZeroRect;
    BOOL holds = !NSIsEmptyRect(field) && NSPointInRect(NSMakePoint(NSMidX(button), NSMidY(button)), field);
    return holds ? field : button;
}

// The field sits in the sidebar's container (or, floating, in its floating container): the nearest one is the sidebar.
static NSRect DPSidebarRectOf(NSView *anchor) {
    for (NSView *view = anchor.superview; view; view = view.superview)
        if (DPIsKind(view, DPDiaSidebarContainerRoot) || DPIsKind(view, DPDiaSidebarRoot) || DPIsKind(view, DPDiaFloatingSidebar))
            return [view convertRect:view.bounds toView:nil];
    return DPSitePanelFieldFor(anchor);
}
NSRect (*DPSitePanelSidebarRect)(NSView *anchor) = DPSidebarRectOf;

static NSRect DPVisibleFrameOf(NSWindow *window) { return window.screen ? window.screen.visibleFrame : NSZeroRect; }
NSRect (*DPSitePanelVisibleFrame)(NSWindow *window) = DPVisibleFrameOf;
