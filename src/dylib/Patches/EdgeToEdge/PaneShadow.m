#import "EdgeToEdge.h"

static char DPShadowSquareKey;

static CGPathRef DPCopyPaneShape(CGRect rect, CGFloat radius, DPSquareness square, BOOL flipped) {
    CGFloat low[] = { square.bottomLeft, square.bottomRight }, high[] = { square.topLeft, square.topRight };
    CGFloat *min = flipped ? high : low, *max = flipped ? low : high;
    CGFloat x0 = CGRectGetMinX(rect), x1 = CGRectGetMaxX(rect), y0 = CGRectGetMinY(rect), y1 = CGRectGetMaxY(rect);
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, x1, CGRectGetMidY(rect));
    CGPathAddArcToPoint(path, NULL, x1, y1, x0, y1, radius * (1 - max[1]));
    CGPathAddArcToPoint(path, NULL, x0, y1, x0, y0, radius * (1 - max[0]));
    CGPathAddArcToPoint(path, NULL, x0, y0, x1, y0, radius * (1 - min[0]));
    CGPathAddArcToPoint(path, NULL, x1, y0, x1, y1, radius * (1 - min[1]));
    CGPathCloseSubpath(path);
    return path;
}

static CALayer *DPShadowPart(NSView *shadow, const char *name) {
    void **slot = DPIvar(shadow, name);
    CALayer *layer = slot ? (__bridge CALayer *)*slot : nil;
    return [layer isKindOfClass:CALayer.class] ? layer : nil;
}

// Dia cuts the pane's round shape out of the shadow behind it, which shows through a translucent page such as New Tab.
static void DPReshapePaneShadow(NSView *shadow) {
    NSArray *saved = DPGet(shadow, &DPShadowSquareKey);
    CALayer *layer = DPShadowPart(shadow, "shadowLayer"), *cutout = DPShadowPart(shadow, "cutoutLayer");
    if (!saved || !layer.shadowPath) return;
    DPSquareness square;
    [saved[0] getValue:&square size:sizeof square];
    CGPathRef shape = DPCopyPaneShape(CGPathGetBoundingBox(layer.shadowPath), [saved[1] doubleValue], square, shadow.layer.contentsAreFlipped);
    DPWithoutAnimation(^{
        layer.shadowPath = shape;
        if (![cutout isKindOfClass:CAShapeLayer.class] || !((CAShapeLayer *)cutout).path) return;
        CGMutablePathRef hole = CGPathCreateMutable();
        CGPathAddRect(hole, NULL, CGPathGetBoundingBox(((CAShapeLayer *)cutout).path));
        CGPathAddPath(hole, NULL, shape);
        ((CAShapeLayer *)cutout).fillRule = kCAFillRuleEvenOdd;
        ((CAShapeLayer *)cutout).path = hole;
        CGPathRelease(hole);
    });
    CGPathRelease(shape);
}

void DPSquarePaneShadow(NSView *pane, DPSquareness square, CGFloat radius) {
    NSView *shadow = DPSubview(pane, DPDiaPaneShadow);
    if (!shadow) return;
    if (DPAllRound(square)) {
        if (!DPGet(shadow, &DPShadowSquareKey)) return;
        DPSet(shadow, &DPShadowSquareKey, nil);
        shadow.needsLayout = YES;
        return;
    }
    DPSet(shadow, &DPShadowSquareKey, @[ [NSValue valueWithBytes:&square objCType:@encode(DPSquareness)], @(radius) ]);
    DPReshapePaneShadow(shadow);
}

static void DPPaneShadow_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPPaneShadow_layout, self);
    DPReshapePaneShadow(self);
}

void DPInstallPaneShadow(void) {
    if (objc_getClass(DPDiaPaneShadow)) DPHook(DPDiaPaneShadow, @selector(layout), (IMP)DPPaneShadow_layout);
}
