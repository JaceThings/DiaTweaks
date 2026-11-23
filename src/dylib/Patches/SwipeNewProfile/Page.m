#import "Patches/SwipeNewProfile/SwipeNewProfile.h"

// The last profile's page slides with the pull, as Arc's last space does, through the sublayer transform of the
// view the pages sit in. Dia never started its own swipe, so nothing else moves it meanwhile.
static __weak CALayer *DPPages;
static CGFloat DPSlid;

// 1:1 at first, then stiffer, never past a third of the sidebar.
static CGFloat DPRubber(CGFloat pulled, CGFloat width) {
    CGFloat limit = MAX(40, width / 3);
    return (1 - 1 / (pulled / limit + 1)) * limit;
}

void DPSlidePage(NSView *sidebar, CGFloat pulled) {
    CALayer *pages = DPPages;
    if (!pages) {
        pages = DPFindView(sidebar, ^BOOL(NSView *view) {
            return strstr(object_getClassName(view), "PagingViewportView") && !view.hiddenOrHasHiddenAncestor;
        }).layer;
        if (!pages || !CATransform3DIsIdentity(pages.sublayerTransform)) return;  // Dia's using it; leave it.
        [pages removeAnimationForKey:@"DPSettle"];
        DPPages = pages;
    }
    if (pages.sublayerTransform.m41 != -DPSlid) return DPSettlePage();  // Dia set its own since; it's Dia's now.
    DPSlid = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion ? 0 : DPRubber(pulled, NSWidth(sidebar.bounds));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    pages.sublayerTransform = CATransform3DMakeTranslation(-DPSlid, 0, 0);
    [CATransaction commit];
}

// Eases the page back, if the transform still holds what was set here.
void DPSettlePage(void) {
    CALayer *pages = DPPages;
    DPPages = nil;
    CGFloat slid = DPSlid;
    DPSlid = 0;
    if (!pages || pages.sublayerTransform.m41 != -slid || slid == 0) return;
    CABasicAnimation *settle = [CABasicAnimation animationWithKeyPath:@"sublayerTransform"];
    settle.fromValue = [NSValue valueWithCATransform3D:pages.sublayerTransform];
    settle.toValue = [NSValue valueWithCATransform3D:CATransform3DIdentity];
    settle.duration = 0.34;
    settle.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.25 :0.9 :0.35 :1];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    pages.sublayerTransform = CATransform3DIdentity;
    [CATransaction commit];
    [pages addAnimation:settle forKey:@"DPSettle"];
}
