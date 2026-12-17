#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

// Coming back to the docked sidebar from the floating one, a closed sidebar or full screen can leave the window corner's row (the
// lights and the sidebar button) where Dia's last pass put it, 10 points under the header's row. Turning the option off and on fixes
// that because its apply lays the panes, headers and corner out again, so the first attach after a detach does the same, once, a
// turn later when Dia has settled. The window remembers that it's docked, so the steady state reads one associated object.
static char DPDockedKey, DPRedockPendingKey;
static NSUInteger DPRedocksPending;

BOOL DPSidebarRedockPending(void) { return DPRedocksPending > 0; }

static void DPRedock(NSWindow *window) {
    if (!window) return;
    DPRelayoutPanes();
    NSView *corner = DPFindView(window.contentView.superview ?: window.contentView, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaSidebarCorner); });
    NSView *header = corner ? DPSubview(corner, DPDiaSidebarHeader) : nil;
    if (header) DPRelayoutCorner(header);
    [corner layoutSubtreeIfNeeded];
    DPSidebarToolbarSyncAll();  // The nav group follows the corner's row, wherever that settled.
    DPSet(window, &DPRedockPendingKey, nil);  // Last, so an attach inside the relayout doesn't ask for another.
}

void DPSidebarToolbarDocking(NSView *container, BOOL fresh) {
    NSWindow *window = container.window;
    if (DPInFloatingSidebar(container)) return DPSidebarToolbarUndocking(container);  // The relayout is for coming back to the docked spot.
    if (!window || (!fresh && DPGet(window, &DPDockedKey))) return;
    DPSet(window, &DPDockedKey, @YES);
    if (DPGet(window, &DPRedockPendingKey)) return;
    DPSet(window, &DPRedockPendingKey, @YES);
    DPRedocksPending++;
    __weak NSWindow *weak = window;
    dispatch_async(dispatch_get_main_queue(), ^{
        DPRedocksPending--;
        DPRedock(weak);
    });
}

void DPSidebarToolbarUndocking(NSView *container) {
    if (container.window) DPSet(container.window, &DPDockedKey, nil);
}
