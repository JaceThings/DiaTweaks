#import "SitePanelStyle.h"
#import "SitePanel.h"
#import "SidebarToolbar.h"

typedef struct { const char *asset; CGFloat light[4], dark[4]; } DPPanelToneSpec;

static NSColor *DPPanelRGBA(const CGFloat c[4]) { return [NSColor colorWithSRGBRed:c[0] green:c[1] blue:c[2] alpha:c[3]]; }

BOOL DPPanelIsDark(NSAppearance *appearance) {
    return [appearance bestMatchFromAppearancesWithNames:@[ NSAppearanceNameAqua, NSAppearanceNameDarkAqua ]] == NSAppearanceNameDarkAqua;
}

NSColor *DPPanelColor(DPPanelTone tone) {
    // The hover card's values (BoostBrowser_TabUI, and the chrome's NSColor(light:dark:)). No asset: the values are the colour.
    static const DPPanelToneSpec specs[DPPanelToneCount] = {
        { NULL, { 0.956, 0.956, 0.956, 1 }, { 0.15, 0.15, 0.15, 1 } },
        { NULL, { 0, 0, 0, 0.10 }, { 0, 0, 0, 0.50 } },
        { NULL, { 1, 1, 1, 1 }, { 1, 1, 1, 0.10 } },
        { "TabTitleUnselected", { 0, 0, 0, 0.68 }, { 1, 1, 1, 0.78 } },
        { "TabPopoverActionBackground", { 0, 0, 0, 0.05 }, { 1, 1, 1, 0.08 } },
        { "TabPopoverActionBackgroundHovered", { 0, 0, 0, 0.11 }, { 1, 1, 1, 0.12 } },
    };
    static NSColor *cache[DPPanelToneCount];
    if (tone == DPPanelTonePrimary) return NSColor.labelColor;
    if (tone == DPPanelToneSecondary) return NSColor.secondaryLabelColor;
    if (tone < 0 || tone >= DPPanelToneCount) return NSColor.labelColor;
    if (cache[tone]) return cache[tone];
    const DPPanelToneSpec *spec = &specs[tone];
    NSColor *fallback = [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
        return DPPanelRGBA(DPPanelIsDark(appearance) ? spec->dark : spec->light);
    }];
    return cache[tone] = spec->asset ? DPDiaColor(@"BoostBrowser_TabUI", @(spec->asset), fallback) : fallback;
}

static BOOL DPSystemReduceMotion(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }
BOOL (*DPSitePanelReduceMotion)(void) = DPSystemReduceMotion;

void DPPanelSetFill(CALayer *layer, CGColorRef color, BOOL fade) {
    if (!layer) return;
    CGColorRef clear = NSColor.clearColor.CGColor, from = ((CALayer *)layer.presentationLayer ?: layer).backgroundColor ?: clear;
    if (fade && !DPSitePanelReduceMotion() && !CGColorEqualToColor(from, color ?: clear)) {
        CABasicAnimation *ease = [CABasicAnimation animationWithKeyPath:@"backgroundColor"];
        ease.fromValue = (__bridge id)from;
        ease.toValue = (__bridge id)(color ?: clear);
        ease.duration = DPHoverFade;
        ease.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionDefault];
        [layer addAnimation:ease forKey:@"hover_fade"];
    }
    layer.backgroundColor = color;
}

CASpringAnimation *DPPanelSpring(NSString *keyPath, CGFloat ratio, CGFloat response) {
    CASpringAnimation *spring = [CASpringAnimation animationWithKeyPath:keyPath];
    spring.mass = 1;
    spring.stiffness = pow(2 * M_PI / response, 2);
    spring.damping = 4 * M_PI * ratio / response;
    spring.duration = spring.settlingDuration;
    return spring;
}

CGFloat (*DPSitePanelThemeRadius)(NSWindow *window);
NSNotificationName DPSitePanelThemeNotification;

CGFloat DPSitePanelRadius(NSWindow *window) {
    CGFloat radius = window && DPSitePanelThemeRadius ? DPSitePanelThemeRadius(window) : 0;
    return radius > 0 ? radius : DPPanelStandardRadius;
}
CGFloat DPPanelInnerRadius(CGFloat outer, CGFloat inset) { return MAX(DPPanelMinInnerRadius, outer - inset); }

CGColorRef DPPanelCGColor(NSView *view, DPPanelTone tone) {
    __block CGColorRef color = NULL;
    NSAppearance *appearance = view.effectiveAppearance ?: NSAppearance.currentDrawingAppearance;
    [appearance performAsCurrentDrawingAppearance:^{ color = DPPanelColor(tone).CGColor; }];
    return color;
}

NSRect DPSitePanelHoverRect(NSView *view) { return NSIntersectionRect(view.bounds, view.visibleRect); }

void DPSitePanelTrack(NSView *view, NSTrackingAreaOptions options) {
    for (NSTrackingArea *area in view.trackingAreas) if (area.owner == view) [view removeTrackingArea:area];
    [view addTrackingArea:[[NSTrackingArea alloc] initWithRect:DPSitePanelHoverRect(view) options:options owner:view userInfo:nil]];
}
