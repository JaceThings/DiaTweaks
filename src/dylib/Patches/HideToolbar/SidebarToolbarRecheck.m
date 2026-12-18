#import "SidebarToolbar.h"

// Showing the sidebar again doesn't always lay its container out once it has landed: the page can slide aside after the
// container's last layout, which still saw the sidebar closed, the floating sidebar slides by its own frame, and docking it
// moves the container within its window. So while a container doesn't hold the row, every signal that can change whether it
// shows asks for the full check here: at most once per DPSidebarRecheckGap, and once more after the gap, so the state an
// animation ends in is never missed. A container holding the row comes here only for the rarer signals (the page moving aside,
// the floating sidebar sliding, full screen, hiding, reparenting); its layouts stay walk-free (SidebarToolbarSync.m).
NSTimeInterval DPSidebarRecheckGap = 0.1;
static char DPRecheckKey;

@interface DPRecheck : NSObject
@property (nonatomic) CFTimeInterval last;   // When the last check ran.
@property (nonatomic) BOOL owed;            // A check is still to run after the gap.
@property (nonatomic) BOOL scheduled;
@property (nonatomic, weak) NSView *watched; // The superview whose frame changes ask for a check.
@property (nonatomic, strong) id token;
@end
@implementation DPRecheck
- (void)dealloc { if (_token) [NSNotificationCenter.defaultCenter removeObserver:_token]; }
@end

static void DPRecheckRun(NSView *container, DPRecheck *state);

static void DPRecheckLater(NSView *container, DPRecheck *state) {
    if (state.scheduled) return;
    state.scheduled = YES;
    double delay = MAX(0, state.last + DPSidebarRecheckGap - CACurrentMediaTime());
    __weak NSView *weak = container;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        state.scheduled = NO;
        NSView *strong = weak;
        if (!strong || !state.owed) return;
        state.owed = NO;
        DPRecheckRun(strong, state);
    });
}

static void DPRecheckRun(NSView *container, DPRecheck *state) {
    state.last = CACurrentMediaTime();
    DPSidebarToolbarCheck(container);
    if (DPSidebarToolbarHolds(container)) state.owed = NO;  // Attached: the trailing check has nothing left to find.
    else if (state.owed) DPRecheckLater(container, state);
}

// The sidebar can slide in with its superview's frame rather than its own.
static void DPWatchSuperview(NSView *container, DPRecheck *state) {
    NSView *superview = container.superview;
    if (state.watched == superview && (state.token || !superview)) return;
    if (state.token) [NSNotificationCenter.defaultCenter removeObserver:state.token];
    state.token = nil;
    state.watched = superview;
    if (!superview) return;
    __weak NSView *weak = container;
    state.token = [NSNotificationCenter.defaultCenter addObserverForName:NSViewFrameDidChangeNotification object:superview queue:nil
                                                              usingBlock:^(NSNotification *note) {
        NSView *strong = weak;
        if (strong && !DPSidebarToolbarHolds(strong)) DPSidebarToolbarRecheck(strong, NO);
    }];
}

void DPSidebarToolbarRecheck(NSView *container, BOOL now) {
    if (!container || (!DPToolbarInSidebar.on && !DPSidebarToolbarHolds(container))) return;
    DPSidebarToolbarNote(container);
    DPRecheck *state = DPGet(container, &DPRecheckKey);
    if (!state) DPSet(container, &DPRecheckKey, state = [DPRecheck new]);
    DPWatchSuperview(container, state);
    state.owed = YES;  // Run now, the trailing check is still owed; run later, that run is the trailing check.
    if (now && !state.scheduled && CACurrentMediaTime() - state.last >= DPSidebarRecheckGap) DPRecheckRun(container, state);
    else DPRecheckLater(container, state);
}

void DPSidebarToolbarRecheckWindow(NSWindow *window, BOOL held) {
    for (NSView *container in DPSidebarToolbarNoted())
        if (container.window == window && (held || !DPSidebarToolbarHolds(container))) DPSidebarToolbarRecheck(container, NO);
}
