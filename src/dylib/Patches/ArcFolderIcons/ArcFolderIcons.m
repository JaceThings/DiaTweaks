#import "ArcFolderIcons.h"

// Arc's folder icon, rebuilt from Arc 1.174's FolderIconView: two panels that swing open in 3D as a folder expands.

static void DPRow_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPRow_layout, self);
    DPArcFolderStyle(self);
}

static void DPRow_updateLayer(NSView *self, SEL _cmd) {
    DPCallOriginal(DPRow_updateLayer, self);
    DPArcFolderStyle(self);
}

// Switching spaces recolours the window without laying out the sidebar's rows, so they're repainted from here.
static void DPGradient_setColors(CAGradientLayer *self, SEL _cmd, NSArray *colors) {
    DPCallOriginal(DPGradient_setColors, self, colors);
    NSView *gradient = (NSView *)self.superlayer.delegate;
    if (!DPArcFolderIcons.on || ![gradient isKindOfClass:NSView.class] || !DPIsKind(gradient.superview, DPDiaWindowTint)) return;
    __weak NSWindow *window = gradient.window;
    dispatch_async(dispatch_get_main_queue(), ^{
        for (NSView *row in DPArcFolderRows())
            if (row.window == window) DPArcFolderStyle(row);
    });
}

static void DPInstall(void) {
    DPHook(DPDiaTabGroupCell, @selector(layout), (IMP)DPRow_layout);
    DPHook(DPDiaTabGroupCell, @selector(updateLayer), (IMP)DPRow_updateLayer);
    DPHook(DPDiaTabGroupView, @selector(layout), (IMP)DPRow_layout);
    DPHook(DPDiaTabGroupView, @selector(updateLayer), (IMP)DPRow_updateLayer);
    DPHook("CAGradientLayer", @selector(setColors:), (IMP)DPGradient_setColors);
}

static void DPApply(DPPatch *patch) {
    for (NSView *row in DPArcFolderRows()) DPArcFolderStyle(row);
}

static NSString *DPVerify(DPPatch *patch) {
    for (NSView *row in DPArcFolderRows()) {
        NSString *problem = DPArcFolderCheck(row, patch->on);
        if (problem) return problem;
    }
    return nil;
}

DP_PATCH(DPArcFolderIcons) {
    .key = @"arcFolderIcons",
    .order = 79,
    .title = @"Arc Folder Icons",
    .detail = @"Draw folders with Arc's two-panel icon, which swings open as the folder expands, and drop the chevron beside the title. Icons you picked for a folder stay.",
    .symbol = @"folder",
    .tint = @"systemTealColor",
    .section = @"Sidebar & Tab Bar",
    .classes = DPClasses(DPDiaTabGroupCell),
    .install = DPInstall,
    .apply = DPApply,
    .verify = DPVerify,
};
