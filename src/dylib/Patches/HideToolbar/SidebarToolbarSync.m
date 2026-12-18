#import "SidebarToolbar.h"

static char DPSeenFrameKey, DPMovedKey;
__unsafe_unretained NSView *DPSidebarLayingOut;

// The container that wants the row gets it; any other in the window (a docked one hidden behind the floating sidebar) gives it up.
void DPSidebarToolbarAttach(NSWindow *window) {
    NSView *container = DPSidebarContainer(window);
    for (NSView *other in DPSidebarToolbarNoted())
        if (other != container && DPSidebarToolbarHolds(other) && (other.window == window || !other.window)) DPSidebarToolbarDetachContainer(other);
    if (container) DPSidebarToolbarAttachContainer(container);
}

void DPSidebarToolbarDetach(NSWindow *window) {
    DPSidebarToolbarGiveBack(window);
    for (NSView *container in DPSidebarToolbarNoted())
        if (DPSidebarToolbarHolds(container) && (container.window == window || !container.window)) DPSidebarToolbarDetachContainer(container);
}

// The full check, with the tree walks; for toggles and the odd window. The hooks use the per-container one below.
void DPSidebarToolbarSync(NSWindow *window) {
    if (DPSidebarContainer(window)) DPSidebarToolbarAttach(window);
    else DPSidebarToolbarDetach(window);
}

// Holding the row and still wanting it is the steady state: no walk, and no frame written unless Dia moved something.
static void DPSyncContainer(NSView *container, BOOL checkClosed) {
    BOOL wants = DPSidebarToolbarWants(container, checkClosed || !DPSidebarToolbarHolds(container));
    if (wants) DPSidebarToolbarAttachContainer(container);
    else if (DPSidebarToolbarHolds(container)) DPSidebarToolbarDetachContainer(container);
}

void DPSidebarToolbarSyncAll(void) {
    for (NSView *container in DPSidebarToolbarNoted()) DPSyncContainer(container, NO);
}

static void DPSeenContainer(NSView *container, BOOL checkClosed) {
    if (!DPToolbarInSidebar.on && !DPSidebarToolbarHolds(container)) return;
    DPSidebarToolbarNote(container);
    DPSyncContainer(container, checkClosed);
}

// A closed sidebar that isn't hidden still moves or shrinks, so a holding container's layout runs the full closed check only when
// its place in the window changed. The page moving aside or over it asks too (SidebarToolbarSignals.m), so a check that ran
// mid-animation, with the frame it ends at, isn't the last.
static BOOL DPFrameChanged(NSView *container) {
    NSValue *now = [NSValue valueWithRect:[container convertRect:container.bounds toView:nil]];
    NSValue *last = DPGet(container, &DPSeenFrameKey);
    BOOL changed = !last || ![last isEqual:now];
    if (changed) DPSet(container, &DPSeenFrameKey, now);
    DPSet(container, &DPMovedKey, @(changed));
    return changed;
}

BOOL DPSidebarToolbarLaidOut(NSView *container) { return ![DPGet(container, &DPMovedKey) boolValue]; }

// Holding the row, a layout runs the full check only when the container moved; otherwise every layout asks for one, throttled.
// The row moving inside Dia's layout doesn't attach on its own: the attach after it covers that.
static void DPContainer_layout(NSView *self, SEL _cmd) {
    NSView *outer = DPSidebarLayingOut;
    DPSidebarLayingOut = self;
    DPCallOriginal(DPContainer_layout, self);
    DPSidebarLayingOut = outer;
    BOOL moved = DPFrameChanged(self);
    if (DPSidebarToolbarHolds(self)) DPSeenContainer(self, moved);
    else DPSidebarToolbarRecheck(self, YES);
}

void DPSidebarToolbarCheck(NSView *container) { DPSeenContainer(container, YES); }

void DPInstallSidebarToolbarLayout(void) {
    DPHook(DPDiaSidebarContainerRoot, @selector(layout), (IMP)DPContainer_layout);
    DPInstallSidebarToolbarRecheck();
}
