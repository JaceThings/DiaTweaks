#import "SitePanelCard.h"

static CABasicAnimation *DPFade(CGFloat from, CGFloat to) {
    CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue = @(from);
    fade.toValue = @(to);
    fade.duration = 0.1;
    fade.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.25 :0.46 :0.45 :0.94];
    return fade;
}

// Scaled about the card's top-left corner. The layer's anchor is its origin (AppKit's, and Dia's chrome's): in a flipped parent
// that is the top-left already; otherwise it is the bottom-left, and the top is held in place by moving up what the scale lost.
static CATransform3D DPShrunk(NSView *chrome, CGFloat scale) {
    CATransform3D transform = CATransform3DMakeScale(scale, scale, 1);
    if (chrome.superview.isFlipped) return transform;
    return CATransform3DConcat(transform, CATransform3DMakeTranslation(0, NSHeight(chrome.bounds) * (1 - scale), 0));
}

void DPSitePanelAnimateIn(NSView *chrome) {
    CALayer *layer = chrome.layer;
    if (!layer || DPSitePanelReduceMotion()) return;
    CASpringAnimation *spring = DPPanelSpring(@"transform", 0.75, 0.25);
    spring.fromValue = [NSValue valueWithCATransform3D:DPShrunk(chrome, 0.92)];
    spring.toValue = [NSValue valueWithCATransform3D:CATransform3DIdentity];
    [layer addAnimation:DPFade(0, 1) forKey:@"alpha_animation"];
    [layer addAnimation:spring forKey:@"transform_animation"];
}

// From wherever the show left it, as Dia's presenter does, and held at the end until the window goes. `done` runs once: when the
// animations end, or a little after they should have (a window off screen may never draw them).
void DPSitePanelAnimateOut(NSView *chrome, void (^done)(void)) {
    CALayer *layer = chrome.layer;
    if (!layer || DPSitePanelReduceMotion()) return done();
    __block BOOL ran = NO;
    void (^once)(void) = ^{
        if (ran) return;
        ran = YES;
        done();
    };
    CALayer *now = layer.presentationLayer ?: layer;
    CABasicAnimation *fade = DPFade(now.opacity, 0);
    CASpringAnimation *spring = DPPanelSpring(@"transform", 0.6, 0.2);
    spring.fromValue = [NSValue valueWithCATransform3D:now.transform];
    spring.toValue = [NSValue valueWithCATransform3D:DPShrunk(chrome, 0.92)];
    for (CAAnimation *animation in @[ fade, spring ]) {
        animation.removedOnCompletion = NO;
        animation.fillMode = kCAFillModeForwards;
    }
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ dispatch_async(dispatch_get_main_queue(), once); }];
    [layer addAnimation:fade forKey:@"alpha_animation"];
    [layer addAnimation:spring forKey:@"transform_animation"];
    [CATransaction commit];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((MAX(spring.duration, fade.duration) + 0.15) * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), once);
}
