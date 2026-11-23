#import "Patches/SwipeNewProfile/SwipeNewProfile.h"

// How far past the last profile to pull before letting go opens New Profile.
static const CGFloat DPPullDistance = 280;

// One swipe at a time: one that starts toward the next profile while the last is showing. Its first event never
// reaches Dia, so Dia doesn't page or stretch, and the rest of it is ours. DPPulled is how far past the edge it is.
static __weak NSWindow *DPPullWindow;
static __weak NSView *DPPullSidebar;
static DPPullIndicator *DPIndicator;
static NSTimer *DPPullTimer;
static CGFloat DPPulled, DPAcross, DPAlong;
static CFTimeInterval DPPullStart;
static BOOL DPSwallowMomentum;

BOOL DPIsPullIndicator(NSView *view) { return [view isKindOfClass:DPPullIndicator.class] && view != DPIndicator; }

void DPEndPull(BOOL open) {
    if (!DPPullTimer) return;
    NSWindow *window = DPPullWindow;
    DPSwallowMomentum = YES;  // The swipe's momentum would scroll the tabs.
    [DPPullTimer invalidate];
    DPPullTimer = nil;
    [DPIndicator finish:open];
    DPIndicator = nil;
    DPSettlePage();
    DPPullWindow = nil;
    if (open) DPOpenNewProfile(window);
}

static void DPPullBy(CGFloat deltaX) {
    // Toward the next profile the content moves left, whichever way the user's scrolling runs.
    DPPulled = MAX(0, DPPulled - deltaX);
    NSView *sidebar = DPPullSidebar;
    if (DPIndicator || DPPulled <= 0 || !sidebar.window) return;
    DPIndicator = [[DPPullIndicator alloc] initWithFrame:sidebar.bounds];
    [sidebar addSubview:DPIndicator];
}

// Each frame: the page and the + follow the pull. Also ends it if the sidebar hides, the tabs move to the top or a
// dialog opens over the window.
static void DPTrackPull(void) {
    NSWindow *window = DPPullWindow;
    NSView *sidebar = DPPullSidebar;
    if (!DPSwipeNewProfile.on || !window.isVisible || window.attachedSheet || sidebar.window != window ||
        sidebar.hiddenOrHasHiddenAncestor || CACurrentMediaTime() - DPPullStart > 15)
        return DPEndPull(NO);
    [DPIndicator pullTo:DPPulled / DPPullDistance];
    DPSlidePage(sidebar, DPPulled);
}

// A swipe's first event already says which way it goes: toward the next profile, and more sideways than not.
BOOL DPStartsPull(NSEvent *event) {
    return event.scrollingDeltaX < 0 && fabs(event.scrollingDeltaX) > fabs(event.scrollingDeltaY);
}

void DPStartPull(NSEvent *event, NSView *sidebar) {
    DPEndPull(NO);
    DPPullWindow = event.window;
    DPPullSidebar = sidebar;
    DPPulled = DPAcross = DPAlong = 0;
    DPSwallowMomentum = NO;
    DPPullStart = CACurrentMediaTime();
    DPPullTimer = [NSTimer timerWithTimeInterval:1.0 / 120 repeats:YES block:^(NSTimer *timer) { DPTrackPull(); }];
    [NSRunLoop.mainRunLoop addTimer:DPPullTimer forMode:NSRunLoopCommonModes];
    DPPullBy(event.scrollingDeltaX);
}

// Every scroll event the monitor sees. Returns nil for those it keeps from Dia.
NSEvent *DPPullEvent(NSEvent *event, BOOL *handled) {
    *handled = YES;
    BOOL starts = event.phase == NSEventPhaseBegan || event.phase == NSEventPhaseMayBegin;
    if (starts) DPSwallowMomentum = NO;
    if (event.momentumPhase != NSEventPhaseNone && DPSwallowMomentum) return nil;
    // Only the swiped window's trackpad swipe is ours; a new one means the last has ended.
    if (!DPPullTimer || (event.window && event.window != DPPullWindow) || !event.hasPreciseScrollingDeltas || starts) {
        if (DPPullTimer && starts) DPEndPull(NO);
        *handled = NO;
        return event;
    }
    if (event.phase == NSEventPhaseEnded || event.phase == NSEventPhaseCancelled) {
        DPEndPull(DPIndicator.full);
        return nil;
    }
    if (event.phase != NSEventPhaseChanged) return nil;
    // The first few points of travel settle the axis, as in Arc: if it turns out to be a scroll, let it scroll.
    if (DPAcross < 6 && DPAlong < 6) {
        DPAcross += fabs(event.scrollingDeltaX);
        DPAlong += fabs(event.scrollingDeltaY);
        if (DPAlong >= 6 && DPAlong > DPAcross) {
            DPEndPull(NO);
            DPSwallowMomentum = NO;
            return event;
        }
    }
    DPPullBy(event.scrollingDeltaX);
    return nil;
}
