#import "SidebarToolbar.h"
#import "SidebarToolbarSpace.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

static char DPFieldKey, DPRowSeenKey;
static NSHashTable<NSView *> *DPContainers;
NSUInteger DPSidebarToolbarAttaches;

BOOL DPSidebarToolbarHolds(NSView *container) { return DPGet(container, &DPFieldKey) != nil || DPSidebarNavHeld(container); }

void DPSidebarToolbarNote(NSView *container) {
    if (!DPContainers) DPContainers = [NSHashTable weakObjectsHashTable];
    [DPContainers addObject:container];
}

NSView *DPSidebarField(NSWindow *window) {
    for (NSView *container in DPContainers)
        if (container.window == window && DPGet(container, &DPFieldKey)) return DPGet(container, &DPFieldKey);
    return nil;
}

NSArray<NSView *> *DPSidebarToolbarNoted(void) { return DPContainers.allObjects ?: @[]; }

// The header row as the rows were last placed for it: where it is, and what's in it (Dia re-adding Downloads changes that).
static NSArray *DPRowSeen(NSView *container) {
    NSStackView *row = DPHeaderRow(DPSubview(container, DPDiaSidebarHeader));
    NSRect frame = row ? [row convertRect:row.bounds toView:container] : NSZeroRect;
    NSUInteger items = row.arrangedSubviews.count;
    for (NSView *item in row.arrangedSubviews) items = items * 31 + (NSUInteger)(__bridge void *)item;
    return @[[NSValue valueWithRect:frame], @(items), @(NSWidth(container.bounds))];
}

// Everything the rows need, once: the container's layout calls it, and the header's layout and the row's moves only when the row
// really moved since (DPSidebarToolbarFollowRow), so one layout pass attaches once.
static void DPAttach(NSView *container);
void DPSidebarToolbarAttachContainer(NSView *container) {
    DPAttach(container);
    DPSidebarToolbarNoteShowing(container.window);
}

static void DPAttach(NSView *container) {
    DPSidebarToolbarAttaches++;
    DPSidebarFieldView *field = DPGet(container, &DPFieldKey);
    NSView *tab = DPSidebarTabArea(container);
    BOOL fresh = !DPSidebarToolbarHolds(container);
    DPSidebarNavAttach(container);  // Row 1 doesn't depend on the tab area.
    DPSidebarToolbarDocking(container, fresh);
    DPSet(container, &DPRowSeenKey, DPRowSeen(container));
    if (!tab) return;
    if (!field) {
        field = [[DPSidebarFieldView alloc] initWithFrame:NSZeroRect];
        field.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
        DPSet(container, &DPFieldKey, field);
        [container addSubview:field positioned:NSWindowAbove relativeTo:tab];
        DPSidebarToolbarNote(container);
    }
    DPSidebarPinnedSync(container, field);  // Before the tab area moves: its top is under the grid, when there is one.
    DPSidebarTabAreaShift(tab);
    CGFloat inset = DPSidebarTileGap;
    NSRect row = NSMakeRect(inset, DPSidebarFieldTop(container), MAX(0, NSWidth(container.bounds) - 2 * inset), DPSidebarRowHeight);
    if (!NSEqualRects(field.frame, row)) field.frame = row;
    DPSidebarSpaceAttach(container);
}

void DPSidebarToolbarFollowRow(NSView *container) {
    if (container == DPSidebarLayingOut || !DPSidebarToolbarHolds(container) || [DPGet(container, &DPRowSeenKey) isEqual:DPRowSeen(container)]) return;
    DPSidebarToolbarAttachContainer(container);
}

void DPSidebarToolbarDetachContainer(NSView *container) {
    NSWindow *window = container.window;
    DPSidebarToolbarGiveBackContainer(container);
    DPSidebarToolbarUndocking(container);
    [(NSView *)DPGet(container, &DPFieldKey) removeFromSuperview];
    DPSet(container, &DPFieldKey, nil);
    DPSet(container, &DPRowSeenKey, nil);
    DPSidebarNavDetach(container);
    DPSidebarPinnedDetach(container);
    DPSidebarSpaceDetach(container);
    DPSidebarTabAreaRestore(container);
    DPSidebarToolbarNoteShowing(window);
}
