#import "ArcFolderIcons.h"

static CALayer *DPSublayer(CALayer *layer, NSString *name) {
    for (CALayer *sub in layer.sublayers)
        if ([sub.name isEqualToString:name]) return sub;
    return nil;
}

// Turned yDegrees about the hinge's vertical edge and xDegrees about its bottom edge, shifted right, seen from 350 pt away.
static CATransform3D DPPanel(CGFloat shift, CGFloat yDegrees, CGFloat xDegrees) {
    CATransform3D perspective = CATransform3DIdentity;
    perspective.m34 = -1.0 / 350;
    CATransform3D turn = CATransform3DConcat(CATransform3DMakeRotation(xDegrees * M_PI / 180, 1, 0, 0),
                                             CATransform3DMakeRotation(yDegrees * M_PI / 180, 0, 1, 0));
    return CATransform3DConcat(CATransform3DConcat(turn, CATransform3DMakeTranslation(shift, 0, 0)), perspective);
}

// Animates from wherever the layer is now, so clicking again mid-animation turns it round smoothly.
static void DPAnimate(CALayer *layer, NSString *key, id value, BOOL animated) {
    if (!layer) return;
    id from = animated ? ([layer.presentationLayer valueForKey:key] ?: [layer valueForKey:key]) : nil;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [layer setValue:value forKey:key];
    [CATransaction commit];
    if (!animated || [from isEqual:value]) {
        [layer removeAnimationForKey:key];
        return;
    }
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:key];
    animation.fromValue = from;
    animation.toValue = value;
    animation.duration = 0.25;
    animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionDefault];
    [layer addAnimation:animation forKey:key];
}

void DPArcFolderShow(CALayer *icon, DPArcFolderState state, BOOL animated) {
    BOOL open = state == DPArcExpanded, peeked = state == DPArcPeeked;
    CALayer *back = DPSublayer(icon, @"back"), *front = DPSublayer(icon, @"front");
    DPAnimate(back, @"transform", [NSValue valueWithCATransform3D:open ? DPPanel(3, 32, 28) : DPPanel(0, 0, 0)], animated);
    DPAnimate(front, @"transform", [NSValue valueWithCATransform3D:open ? DPPanel(3, 32, -30) : DPPanel(0, 0, 0)], animated);
    DPAnimate(DPSublayer(back, @"shading"), @"opacity", @(open ? 1.f : 0.f), animated);
    DPAnimate(DPSublayer(DPSublayer(front, @"shape"), @"shading"), @"opacity", @(open ? 1.f : 0.f), animated);
    DPAnimate(back, @"opacity", @(peeked ? 0.f : 1.f), animated);
    DPAnimate(front, @"opacity", @(peeked ? 0.f : 1.f), animated);
    DPAnimate(DPSublayer(icon, @"peek"), @"opacity", @(peeked ? 1.f : 0.f), animated);
}
