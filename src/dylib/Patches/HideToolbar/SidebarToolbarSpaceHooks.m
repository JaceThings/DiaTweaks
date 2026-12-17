#import "SidebarToolbarSpace.h"

static char DPSpaceSkipKey;

void DPSidebarSpaceDetach(NSView *container) {
    DPSpaceState *state = DPSidebarSpaceStateOf(container);
    if (!state) return;
    for (NSView *list in state.pages) {
        DPSpacePage *page = DPSidebarSpacePageOf(list);
        BOOL ours = page.scroll.superview == list && NSEqualRects(page.scroll.frame, page.ours) && !NSEqualRects(page.dia, page.ours);
        if (ours && DPMayAdjust(page.scroll)) DPSidebarSetFrameNow(page.scroll, page.dia);
        [page.row removeFromSuperview];
        DPSidebarSpaceDropPage(list);
    }
    DPSidebarSpaceIndicator(container, state, NO);
    DPSidebarSpaceForget(container);
}

// A page that loads later, or that Dia lays out again, joins or keeps the row. One that found no holding container looks again
// only after the next attach.
static void DPSpaceList_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPSpaceList_layout, self);
    DPSpacePage *page = DPSidebarSpacePageOf(self);
    NSView *container = page.container;
    if (!page && DPToolbarInSidebar.on && [DPGet(self, &DPSpaceSkipKey) unsignedIntegerValue] != DPSidebarAttachGeneration) {
        for (NSView *up = self.superview; up && !container; up = up.superview) if (DPIsKind(up, DPDiaSidebarContainerRoot)) container = up;
        if (!container || !DPSidebarToolbarHolds(container)) return DPSet(self, &DPSpaceSkipKey, @(DPSidebarAttachGeneration));
        DPSidebarSpaceAttach(container);
    } else if (container && DPSidebarToolbarHolds(container) && DPSidebarSpaceStateOf(container)) {
        DPSidebarSpaceSyncPage(container, DPSidebarSpaceStateOf(container), self);
    }
}

static void DPSwitcher_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPSwitcher_layout, self);
    DPSidebarSwitcherGeneration++;
    DPSidebarSpaceMayHaveChanged();  // A space added, removed or renamed lays the switcher out again.
}

// Where Dia's own UI hears of a rename or recolour (Dia's space model is Swift only; there's no notification to observe):
// - a rename: Dia gives the space's switcher item its new title, which is its accessibility label (where the rows read names);
// - a recolour: Dia repaints its window tint, the gradient in the space's colour, in the tint view's updateLayer (as Profile
//   Color Picker relies on). Another space's page is coloured afresh when it becomes the active one (DPNamePage).
// Each only asks for the once-per-turn check, which does nothing unless a title or colour really changed.
static void DPSwitcherItem_setLabel(NSView *self, SEL _cmd, NSString *label) {
    NSString *before = DPToolbarInSidebar.on ? self.accessibilityLabel : nil;
    DPCallOriginal(DPSwitcherItem_setLabel, self, label);
    if (DPToolbarInSidebar.on && !(before == label || [before isEqualToString:label])) DPSidebarSpaceMayHaveChanged();
}
static void DPSpaceTint_updateLayer(NSView *self, SEL _cmd) {
    DPCallOriginal(DPSpaceTint_updateLayer, self);
    DPSidebarSpaceMayHaveChanged();
}

void DPInstallSidebarSpace(void) {
    DPHook(DPDiaTabList, @selector(layout), (IMP)DPSpaceList_layout);
    DPHook(DPDiaSpaceSwitcher, @selector(layout), (IMP)DPSwitcher_layout);
    DPHookClass(objc_getClass(DPDiaSpaceSwitcherItem), @selector(setAccessibilityLabel:), (IMP)DPSwitcherItem_setLabel);  // Inherited.
    DPHook(DPDiaWindowTint, @selector(updateLayer), (IMP)DPSpaceTint_updateLayer);
    DPInstallSpaceIndicatorStyle();
}
