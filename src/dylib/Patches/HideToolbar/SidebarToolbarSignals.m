#import "SidebarToolbar.h"
#import "SitePanel.h"

// What tells a container it may have started or stopped showing, besides its own layout (SidebarToolbarSync.m). Each asks for the
// throttled check (SidebarToolbarRecheck.m).

// Dia moves the page aside to open the sidebar, and over it to close it; WindowControlsInSidebar reads the same signal.
static void DPPage_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    CGFloat was = NSMinX(self.frame);
    DPCallOriginal(DPPage_setFrame, self, frame);
    if (self.window && fabs(was - NSMinX(self.frame)) >= 0.5) DPSidebarToolbarRecheckWindow(self.window, YES);
}

// The floating sidebar slides in and out by its own frame, which the container's layout doesn't see. It keeps its rows while
// out of sight, but the ⚙︎ card it opened would be left over the page, so that closes as it goes.
static void DPFloatingMoved(NSView *floating, NSPoint was) {
    if (!floating.window || NSEqualPoints(was, floating.frame.origin)) return;
    BOOL out = NSMaxX([floating convertRect:floating.bounds toView:nil]) <= 1;
    if (out && !DPSidebarToolbarShowing(floating.window) && DPSitePanelShownIn(floating.window)) DPCloseSitePanel();
    DPSidebarToolbarNoteShowing(floating.window);  // In sight or not, without waiting for the check.
    DPSidebarToolbarRecheckWindow(floating.window, YES);
}
static void DPFloating_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    NSPoint was = self.frame.origin;
    DPCallOriginal(DPFloating_setFrame, self, frame);
    DPFloatingMoved(self, was);
}
static void DPFloating_setFrameOrigin(NSView *self, SEL _cmd, NSPoint origin) {
    NSPoint was = self.frame.origin;
    DPCallOriginal(DPFloating_setFrameOrigin, self, origin);
    DPFloatingMoved(self, was);
}

static void DPContainer_viewDidHide(NSView *self, SEL _cmd) { DPCallOriginal(DPContainer_viewDidHide, self); DPSidebarToolbarRecheck(self, YES); }
static void DPContainer_viewDidUnhide(NSView *self, SEL _cmd) { DPCallOriginal(DPContainer_viewDidUnhide, self); DPSidebarToolbarRecheck(self, YES); }
// Moves wait a turn, for the container to land where it's going.
static void DPContainer_viewDidMoveToWindow(NSView *self, SEL _cmd) {
    DPCallOriginal(DPContainer_viewDidMoveToWindow, self);
    DPSidebarToolbarRecheck(self, NO);
}
static void DPContainer_viewDidMoveToSuperview(NSView *self, SEL _cmd) {
    DPCallOriginal(DPContainer_viewDidMoveToSuperview, self);
    DPSidebarToolbarRecheck(self, NO);
}
static void DPContainer_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    BOOL was = self.hidden;
    DPCallOriginal(DPContainer_setHidden, self, hidden);
    if (was != hidden) DPSidebarToolbarRecheck(self, NO);
}

// These window observers stay registered after the option goes off: each is an early-out then (no noted container holds the row).
void DPInstallSidebarToolbarRecheck(void) {
    DPHook(DPDiaContentContainer, @selector(setFrame:), (IMP)DPPage_setFrame);
    DPHook(DPDiaFloatingSidebar, @selector(setFrame:), (IMP)DPFloating_setFrame);
    DPHook(DPDiaFloatingSidebar, @selector(setFrameOrigin:), (IMP)DPFloating_setFrameOrigin);
    DPHook(DPDiaSidebarContainerRoot, @selector(viewDidHide), (IMP)DPContainer_viewDidHide);
    DPHook(DPDiaSidebarContainerRoot, @selector(viewDidUnhide), (IMP)DPContainer_viewDidUnhide);
    DPHook(DPDiaSidebarContainerRoot, @selector(viewDidMoveToWindow), (IMP)DPContainer_viewDidMoveToWindow);
    DPHook(DPDiaSidebarContainerRoot, @selector(viewDidMoveToSuperview), (IMP)DPContainer_viewDidMoveToSuperview);
    DPHook(DPDiaSidebarContainerRoot, @selector(setHidden:), (IMP)DPContainer_setHidden);
    // A live resize lays a holding container out with a new frame, which checks it already; only the others need asking.
    [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidResizeNotification object:nil queue:nil
                                                usingBlock:^(NSNotification *note) { DPSidebarToolbarRecheckWindow(note.object, NO); }];
    for (NSNotificationName name in @[NSWindowDidEnterFullScreenNotification, NSWindowDidExitFullScreenNotification])
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:nil
                                                    usingBlock:^(NSNotification *note) { DPSidebarToolbarRecheckWindow(note.object, YES); }];
}
