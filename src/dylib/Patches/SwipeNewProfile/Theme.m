#import "Patches/SwipeNewProfile/SwipeNewProfile.h"

static BOOL DPIsDark(NSAppearance *appearance) {
    return [[appearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]] isEqual:NSAppearanceNameDarkAqua];
}

// The profile's theme color, from the tint Dia lays over the window: the most colorful stop of its gradients.
// nil for a neutral or black and white theme.
static NSColor *DPThemeColor(NSWindow *window) {
    __block NSColor *best;
    __block CGFloat bestSaturation = 0.12;  // Below this it reads as gray.
    DPFindView(window.contentView.superview ?: window.contentView, ^BOOL(NSView *view) {
        if (!DPIsKind(view, DPDiaGradientView) || !DPIsKind(view.superview, DPDiaWindowTint) || view.hiddenOrHasHiddenAncestor ||
            view.alphaValue < 0.01)  // Dia hides a Neutral tint this way and leaves old stops behind.
            return NO;
        for (CALayer *layer in view.layer.sublayers) {
            if (![layer isKindOfClass:CAGradientLayer.class]) continue;
            for (id stop in ((CAGradientLayer *)layer).colors) {
                NSColor *color = [[NSColor colorWithCGColor:(__bridge CGColorRef)stop] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
                if (color.alphaComponent < 0.01 || color.saturationComponent <= bestSaturation) continue;
                best = color;
                bestSaturation = color.saturationComponent;
            }
        }
        return NO;
    });
    return [best colorWithAlphaComponent:1];
}

// The glow and ring's color: the theme's, kept bright enough to show on a dark sidebar and deep enough on a light
// one, or the label color without a theme.
NSColor *DPPullInk(NSWindow *window, NSAppearance *appearance, BOOL *themed) {
    NSColor *theme = DPThemeColor(window);
    *themed = theme != nil;
    BOOL dark = DPIsDark(appearance);
    if (!theme) {
        __block NSColor *label;
        [appearance performAsCurrentDrawingAppearance:^{ label = [NSColor.labelColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]; }];
        return [label colorWithAlphaComponent:1];
    }
    CGFloat hue = theme.hueComponent, saturation = theme.saturationComponent, brightness = theme.brightnessComponent;
    NSColor *ink = dark ? [NSColor colorWithHue:hue saturation:MIN(saturation, 0.7) brightness:MAX(brightness, 0.95) alpha:1]
                        : [NSColor colorWithHue:hue saturation:MAX(saturation, 0.5) brightness:MIN(brightness, 0.78) alpha:1];
    return [ink colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
}
