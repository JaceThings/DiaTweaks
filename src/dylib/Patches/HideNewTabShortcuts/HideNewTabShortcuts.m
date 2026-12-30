#import "StdPatch/StdPatch.h"

static BOOL DPIsNewTabShortcuts(NSView *view) { return DPIsKind(view, DPDiaNewTabShortcuts); }

DP_PATCH(DPHideNewTabShortcuts) {
    .key = @"hideNewTabShortcuts",
    .order = 93,
    .section = @"New Tab Page",
    .title = @"Hide New Tab Shortcuts",
    .detail = @"Hide the Chat, Note, Schedule and Autopilot buttons below the search field on new tab pages.",
    .symbol = @"square.grid.2x2.fill",
    .tint = @"systemGrayColor",
    .classes = DPClasses(DPDiaNewTabPage, DPDiaNewTabShortcuts),
    .hides = DPIsNewTabShortcuts,
};
