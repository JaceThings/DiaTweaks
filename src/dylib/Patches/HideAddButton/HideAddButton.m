#import "StdPatch/Hide.h"

static BOOL DPIsAddButton(NSView *view) { return DPIsKind(view, DPDiaAddButton); }

// The same controls sit in the toolbar and in the header above a split, which isn't inside a toolbar.
static void DPInstallHideAddButton(void) { DPHostHides(DPDiaPaneControls); }

DP_PATCH(DPHideAddButton) {
    .key = @"hideAddButton",
    .order = 51,
    .title = @"Hide Add Button",
    .detail = @"Hide the Add button at the top right, which opens a web page, chat or note beside the current tab. View → Open Split Pane still opens a split.",
    .symbol = @"plus.circle.fill",
    .tint = @"systemIndigoColor",
    .section = @"Toolbar",
    .classes = DPClasses(DPDiaPaneControls, DPDiaAddButton),
    .hides = DPIsAddButton,
    .install = DPInstallHideAddButton,
};
