#import "HideToolbar.h"

static NSString *DPVerifyRevealToolbar(DPPatch *patch) {
    for (NSView *pane in DPFindViews(DPDiaContentPane)) {
        DPToolbarHover *hover = [DPToolbarHover forPane:pane];
        NSView *bar = DPSubview(pane, DPDiaToolbar);
        BOOL watching = patch->on && DPHideToolbar.on && !hover.inPlace && bar && !bar.hiddenOrHasHiddenAncestor;
        if ((hover.tracking != nil) != watching) return watching ? @"nothing watches the top of the page" : @"still watching the top of the page";
        if (watching && !hover.revealed && bar.alphaValue > 0.01) return @"toolbar shows while the pointer is away";
    }
    return nil;
}

DP_PATCH(DPRevealToolbarOnHover) {
    .key = @"revealToolbarOnHover",
    .order = 40,
    .title = @"Show Toolbar on Hover",
    .detail = @"Show the toolbar when you move the pointer to the top of the page.",
    .symbol = @"cursorarrow.rays",
    .tint = @"systemIndigoColor",
    .requires = @"hideToolbar",
    .section = @"Showing the Toolbar",
    .apply = DPApplyRelayoutPanes,
    .verify = DPVerifyRevealToolbar,
};

DP_PATCH(DPDelayToolbarHover) {
    .key = @"delayToolbarHover",
    .order = 41,
    .title = @"Reduce Accidental Hover",
    .detail = @"Wait briefly before showing the toolbar, and require hovering closer to the top edge unless Edge-to-Edge Web Pages is on.",
    .symbol = @"timer",
    .tint = @"systemIndigoColor",
    .requires = @"revealToolbarOnHover",
    .section = @"Showing the Toolbar",
    .apply = DPApplyRelayoutPanes,
};
