#import "EdgeToEdge.h"

static NSString *DPVerifySidebarHiddenOnly(DPPatch *patch) {
    if (!patch->on || !DPEdgeToEdge.on || DPAnimating()) return nil;
    return DPEdgeToEdge.verify(&DPEdgeToEdge);
}

DP_PATCH(DPSidebarHiddenOnly) {
    .key = @"sidebarHiddenOnly",
    .defaultOn = YES,
    .order = 16,
    .title = @"Remove Frame When Sidebar Is Hidden",
    .detail = @"Remove the page frame while the sidebar is hidden or floating.",
    .symbol = @"sidebar.left",
    .tint = @"systemBlueColor",
    .requires = @"edgeToEdge",
    .relayout = DPRelayoutContainers,
    .verify = DPVerifySidebarHiddenOnly,
};
