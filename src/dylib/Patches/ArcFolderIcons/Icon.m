#import "ArcFolderIcons.h"

// A back panel with the tab and a shorter front panel, each hinged at its bottom-left corner. Opening tips the back panel away
// and the front one forward, in perspective, while a shadow fades in on each.

static CGPathRef DPBackPath(void) {
    static CGPathRef path;
    if (path) return path;
    CGMutablePathRef p = CGPathCreateMutable();
    CGPathMoveToPoint(p, NULL, 2, 0);
    CGPathAddLineToPoint(p, NULL, 7, 0);
    CGPathAddLineToPoint(p, NULL, 9, 2);
    CGPathAddLineToPoint(p, NULL, 14, 2);
    CGPathAddCurveToPoint(p, NULL, 15.105, 2, 16, 2.895, 16, 4);
    CGPathAddLineToPoint(p, NULL, 16, 14);
    CGPathAddCurveToPoint(p, NULL, 16, 15.105, 15.105, 16, 14, 16);
    CGPathAddLineToPoint(p, NULL, 2, 16);
    CGPathAddCurveToPoint(p, NULL, 0.895, 16, 0, 15.105, 0, 14);
    CGPathAddLineToPoint(p, NULL, 0, 2);
    CGPathAddCurveToPoint(p, NULL, 0, 0.895, 0.895, 0, 2, 0);
    CGPathCloseSubpath(p);
    return path = p;
}

static CAShapeLayer *DPShape(NSString *name, CGRect frame, CGPathRef path) {
    CAShapeLayer *shape = [CAShapeLayer layer];
    shape.name = name;
    shape.frame = frame;
    shape.path = path;
    shape.lineWidth = 1;
    return shape;
}

static CAGradientLayer *DPShading(CGRect frame, CGFloat alpha, CGPoint start, CGPoint end) {
    CAGradientLayer *shading = [CAGradientLayer layer];
    shading.name = @"shading";
    shading.frame = frame;
    shading.colors = @[ (id)[NSColor.blackColor colorWithAlphaComponent:0].CGColor, (id)[NSColor.blackColor colorWithAlphaComponent:alpha].CGColor ];
    shading.startPoint = start;
    shading.endPoint = end;
    shading.opacity = 0;
    return shading;
}

static void DPHinge(CALayer *panel, CGRect bounds) {
    panel.bounds = bounds;
    panel.anchorPoint = CGPointMake(0, 1);
    panel.position = CGPointMake(0, 16);
}

// The container it goes in is flipped, so y runs down here.
CALayer *DPArcFolderMakeIcon(CGFloat scale) {
    CALayer *icon = [CALayer layer];
    icon.name = @"ArcFolderIcon";
    icon.frame = CGRectMake(0, 0, 16, 16);
    icon.zPosition = 10;

    CAShapeLayer *back = DPShape(@"back", CGRectZero, DPBackPath());
    DPHinge(back, CGRectMake(0, 0, 16, 16));
    CAGradientLayer *backShading = DPShading(back.bounds, 0.36, CGPointMake(0, 0), CGPointMake(0.6, 1));
    CAShapeLayer *mask = DPShape(@"mask", back.bounds, DPBackPath());
    backShading.mask = mask;
    [back addSublayer:backShading];

    CALayer *front = [CALayer layer];
    front.name = @"front";
    DPHinge(front, CGRectMake(0, 0, 16, 12));
    CGPathRef rounded = CGPathCreateWithRoundedRect(front.bounds, 2, 2, NULL);
    CAShapeLayer *frontShape = DPShape(@"shape", front.bounds, rounded);
    CGPathRelease(rounded);
    CAGradientLayer *frontShading = DPShading(front.bounds, 0.15, CGPointMake(0.1, 0), CGPointMake(0.9, 1));
    frontShading.cornerRadius = 2;
    [frontShape addSublayer:frontShading];
    [front addSublayer:frontShape];

    // Collapsed around its open tab: a hollow folder with three dots in place of the panels.
    CAShapeLayer *peek = DPShape(@"peek", CGRectMake(0, 0, 16, 16), DPBackPath());
    peek.fillColor = NULL;
    peek.lineWidth = 1.25;
    peek.opacity = 0;
    for (int i = 0; i < 3; i++) {
        CGPathRef dot = CGPathCreateWithEllipseInRect(CGRectMake(3.98 + 3.17 * i, 8.25, 1.7, 1.7), NULL);
        [peek addSublayer:DPShape(@"dot", peek.bounds, dot)];
        CGPathRelease(dot);
    }

    for (CALayer *layer in @[ back, front, peek ]) [icon addSublayer:layer];
    for (CALayer *layer in @[ icon, back, backShading, mask, front, frontShape, frontShading, peek ]) layer.contentsScale = scale;
    for (CALayer *dot in peek.sublayers) dot.contentsScale = scale;
    return icon;
}
