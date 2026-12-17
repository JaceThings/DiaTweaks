#import "SidebarToolbar.h"

// Everything the sidebar takes from Dia's toolbar comes from one toolbar: the focused main pane's.
// The panes are Hide Toolbar's (each content pane joins at its layout), so this is a loop over a few panes, not a tree walk; a
// window none of whose panes has laid out since Hide Toolbar came on is walked once, and its panes join.

static BOOL DPInPeek(NSView *pane) {
    for (NSView *up = pane.superview; up; up = up.superview) if (DPIsKind(up, DPPeekHostViewName())) return YES;
    return NO;
}

static NSViewController *DPControllerOf(NSView *pane) {
    NSView *bar = DPSubview(pane, DPDiaToolbar);
    return DPIsKind(bar.nextResponder, DPDiaToolbarController) ? (NSViewController *)bar.nextResponder : nil;
}

// The window's main panes with a toolbar: shown, and not in Peek. Little Dia is a window of its own, so never among them.
static NSArray<NSView *> *DPMainPanes(NSWindow *window) {
    NSMutableArray *panes = [NSMutableArray array];
    for (int pass = 0; pass < 2 && !panes.count && window; pass++) {
        if (pass) {
            if (!DPPanes) DPPanes = [NSHashTable weakObjectsHashTable];
            DPFindView(window.contentView, ^BOOL(NSView *view) {
                if (DPIsKind(view, DPDiaContentPane)) [DPPanes addObject:view];
                return NO;
            });
        }
        for (NSView *pane in DPPanes)
            if (pane.window == window && !pane.hiddenOrHasHiddenAncestor && !DPInPeek(pane) && DPControllerOf(pane)) [panes addObject:pane];
    }
    [panes sortUsingComparator:^NSComparisonResult(NSView *a, NSView *b) {
        return [@(NSMinX([a convertRect:a.bounds toView:nil])) compare:@(NSMinX([b convertRect:b.bounds toView:nil]))];
    }];
    return panes;
}

NSViewController *DPSidebarToolbarController(NSWindow *window, id current) {
    NSArray<NSView *> *panes = DPMainPanes(window);
    NSView *focus = [window.firstResponder isKindOfClass:NSView.class] ? (NSView *)window.firstResponder : nil;
    for (NSView *pane in panes) if (focus && [focus isDescendantOf:pane]) return DPControllerOf(pane);
    for (NSView *pane in panes) if (DPControllerOf(pane) == current) return current;
    return DPControllerOf(panes.firstObject);
}

NSView *DPSidebarAddressBar(NSWindow *window) {
    NSView *bar = DPSidebarToolbarController(window, nil).view;
    return bar ? DPFindView(bar, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaAddressField); }) : nil;
}

// Its back, forward and reload/stop, from the controller's lazy ivars; nil until Dia has made them, or with a renamed or retyped ivar.
NSControl *DPNavControlOf(id controller, NSInteger index) {
    const char *names[] = {DPDiaToolbarBackIvar, DPDiaToolbarForwardIvar, DPDiaToolbarReloadIvar};
    id control = controller && index >= 0 && index < 3 ? DPDiaObject(controller, names[index]) : nil;
    return [control isKindOfClass:NSControl.class] ? control : nil;
}

NSArray<NSControl *> *DPNavControlsOf(id controller) {
    NSControl *back = DPNavControlOf(controller, 0), *forward = DPNavControlOf(controller, 1), *reload = DPNavControlOf(controller, 2);
    return back && forward && reload ? @[back, forward, reload] : nil;
}
