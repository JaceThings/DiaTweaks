#import "SitePanel.h"
#import <QuartzCore/QuartzCore.h>

// The first visible colour of the window's tint: its gradient's, else the tint view's own fill.
static NSColor *DPWindowTintColor(NSWindow *window) {
    NSView *tint = DPFindView(window.contentView.superview ?: window.contentView, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaWindowTint); });
    NSView *gradient = DPFindView(tint, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaGradientView); });
    NSMutableArray *colors = [NSMutableArray array];
    for (CALayer *layer in [@[ gradient.layer ?: NSNull.null ] arrayByAddingObjectsFromArray:gradient.layer.sublayers ?: @[]])
        if ([layer isKindOfClass:CAGradientLayer.class]) [colors addObjectsFromArray:((CAGradientLayer *)layer).colors ?: @[]];
    if (tint.layer.backgroundColor) [colors addObject:(__bridge id)tint.layer.backgroundColor];
    for (id color in colors) {
        NSColor *found = [NSColor colorWithCGColor:(__bridge CGColorRef)color];
        if (found.alphaComponent > 0.01) return found;
    }
    return nil;
}

// Solid and mid-dark enough for a white symbol; a grey tint (no theme) gives way to the accent colour.
NSColor *DPSitePanelThemeColor(NSWindow *window) {
    NSColor *tint = [DPWindowTintColor(window) colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    if (tint.saturationComponent >= 0.12)
        return [NSColor colorWithHue:tint.hueComponent saturation:MAX(tint.saturationComponent, 0.35)
                          brightness:MIN(MAX(tint.brightnessComponent, 0.45), 0.7) alpha:1];
    NSColor *accent = [NSColor.controlAccentColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    return [NSColor colorWithHue:accent.hueComponent saturation:accent.saturationComponent brightness:accent.brightnessComponent * 0.85 alpha:1];
}
