#import "ArcFolderIcons.h"

static BOOL DPIsDark(NSAppearance *appearance) {
    return [appearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]] == NSAppearanceNameDarkAqua;
}

// The space's colour: the last stop of the gradient Dia lays over the window for the profile's theme (as PR #236 found).
static NSColor *DPSidebarTint(NSWindow *window, BOOL *dark) {
    NSView *tint = nil;
    for (NSView *sub in window.contentView.superview.subviews)
        for (NSView *inner in sub.subviews)
            if (!tint && DPIsKind(inner, DPDiaWindowTint)) tint = inner;
    *dark = DPIsDark(tint.effectiveAppearance ?: window.effectiveAppearance);
    for (NSView *fill in tint.subviews)
        for (CALayer *layer in fill.layer.sublayers) {
            id last = [layer isKindOfClass:CAGradientLayer.class] ? [(CAGradientLayer *)layer colors].lastObject : nil;
            if (last && CGColorGetAlpha((__bridge CGColorRef)last) > 0.01)
                return [[NSColor colorWithCGColor:(__bridge CGColorRef)last] colorWithAlphaComponent:1];
        }
    return nil;
}

static CGColorRef DPHSB(CGFloat hue, CGFloat saturation, CGFloat brightness) {
    return [NSColor colorWithHue:hue saturation:MIN(MAX(saturation, 0), 1) brightness:MIN(MAX(brightness, 0), 1) alpha:1].CGColor;
}

// Arc colours a folder from its space: a pale outline around a lighter back panel and a deeper front one. Measured from Arc
// on a dark green space: outline #E6F4EC, back #5DAE8B, front #24573F. Dia shows its theme colour faintly, so only the hue
// is taken from it and the panels keep Arc's own lightness.
static void DPColors(NSWindow *window, CGColorRef *stroke, CGColorRef *back, CGColorRef *front) {
    BOOL dark = DPIsDark(window.effectiveAppearance);
    NSColor *tint = [DPSidebarTint(window, &dark) colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    CGFloat hue = tint ? tint.hueComponent : 0, colour = tint && tint.saturationComponent >= 0.08;  // A grey theme stays grey.
    *stroke = dark ? DPHSB(hue, 0.06 * colour, 0.96) : DPHSB(hue, 0.55 * colour, 0.36);
    *back = dark ? DPHSB(hue, 0.47 * colour, 0.68) : DPHSB(hue, 0.22 * colour, 0.96);
    *front = dark ? DPHSB(hue, 0.59 * colour, 0.34) : DPHSB(hue, 0.38 * colour, 0.82);
}

static CAShapeLayer *DPNamed(CALayer *layer, NSString *name) {
    for (CALayer *sub in layer.sublayers)
        if ([sub.name isEqualToString:name]) return (CAShapeLayer *)sub;
    return nil;
}

void DPArcFolderPaint(CALayer *icon, NSWindow *window) {
    CGColorRef stroke, back, front;
    DPColors(window, &stroke, &back, &front);
    CAShapeLayer *backShape = DPNamed(icon, @"back"), *frontShape = DPNamed(DPNamed(icon, @"front"), @"shape");
    // Rows lay out often, so only repaint when the space or appearance changed.
    if (backShape.strokeColor && CGColorEqualToColor(backShape.strokeColor, stroke) && CGColorEqualToColor(backShape.fillColor, back)
        && CGColorEqualToColor(frontShape.fillColor, front)) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    backShape.fillColor = back;
    backShape.strokeColor = stroke;
    frontShape.fillColor = front;
    frontShape.strokeColor = stroke;
    CAShapeLayer *peek = DPNamed(icon, @"peek");
    peek.strokeColor = stroke;
    for (CAShapeLayer *dot in peek.sublayers) dot.fillColor = stroke;
    [CATransaction commit];
}
