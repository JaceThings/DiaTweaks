#import "SitePanelCard.h"

@implementation DPSitePanelMaterial
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    NSVisualEffectView *material = _material = [[NSVisualEffectView alloc] initWithFrame:self.bounds];
    material.material = NSVisualEffectMaterialTitlebar;
    material.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    material.state = NSVisualEffectStateActive;
    NSView *solid = _solid = [[NSView alloc] initWithFrame:self.bounds];
    solid.wantsLayer = YES;
    for (NSView *view in @[ material, solid ]) {
        view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [self addSubview:view];
    }
    [self restyle];
    return self;
}
// As Dia's: the vibrancy in light, the solid fill in dark, re-picked when the appearance changes.
- (void)restyle {
    BOOL dark = DPPanelIsDark(self.effectiveAppearance);
    self.material.hidden = dark;
    self.solid.hidden = !dark;
    self.solid.layer.backgroundColor = DPPanelCGColor(self, DPPanelToneCardFill);
}
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; [self restyle]; }
@end

@implementation DPSitePanelChrome
- (instancetype)initWithCard:(NSView *)card radius:(CGFloat)radius {
    if (!(self = [super initWithFrame:(NSRect){NSZeroPoint, card.frame.size}])) return nil;
    _radius = radius;
    self.wantsLayer = YES;
    // AppKit resets a view's own layer shadow to its NSShadow, so the shadow is cast by a layer the view hosts.
    NSView *host = [[NSView alloc] initWithFrame:self.bounds];
    host.layer = [CALayer layer];
    host.wantsLayer = YES;
    host.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    CALayer *shadow = _shadowLayer = [CALayer layer];
    shadow.shadowOpacity = DPPanelShadowOpacity;
    shadow.shadowRadius = DPPanelShadowRadius;
    shadow.shadowOffset = CGSizeMake(0, -DPPanelShadowOffset);
    shadow.shadowColor = NSColor.blackColor.CGColor;
    [host.layer addSublayer:shadow];
    [self addSubview:host];

    NSView *surface = _surface = [[NSView alloc] initWithFrame:self.bounds];
    surface.wantsLayer = YES;
    surface.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    surface.layer.cornerRadius = radius;
    surface.layer.cornerCurve = kCACornerCurveContinuous;
    surface.layer.masksToBounds = YES;
    DPSitePanelMaterial *material = [[DPSitePanelMaterial alloc] initWithFrame:surface.bounds];
    material.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [surface addSubview:material];
    card.frame = surface.bounds;
    card.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [surface addSubview:card];
    [self addSubview:surface];
    _innerBorder = [CALayer layer];
    [self restyle];
    return self;
}
// The outer hairline on the face's edge and the inner one a pixel in, each a pixel wide, over the card.
- (void)restyle {
    CGFloat pixel = 1 / (self.window.backingScaleFactor ?: 2);
    CALayer *face = self.surface.layer, *inner = self.innerBorder;
    face.borderWidth = pixel;
    face.borderColor = DPPanelCGColor(self, DPPanelToneBorderOuter);
    inner.borderWidth = pixel;
    inner.borderColor = DPPanelCGColor(self, DPPanelToneBorderInner);
    inner.cornerRadius = self.radius - pixel;
    inner.cornerCurve = kCACornerCurveContinuous;
    inner.frame = CGRectInset(face.bounds, pixel, pixel);
    inner.zPosition = 1;
    if (inner.superlayer != face) [face addSublayer:inner];
    self.shadowLayer.frame = self.bounds;
    CGPathRef path = CGPathCreateWithRoundedRect(self.bounds, self.radius, self.radius, NULL);
    self.shadowLayer.shadowPath = path;
    CGPathRelease(path);
}
- (void)setRadius:(CGFloat)radius {
    _radius = radius;
    self.surface.layer.cornerRadius = radius;
    [self restyle];
}
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; [self restyle]; }
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; [self restyle]; }
- (void)layout { [super layout]; [self restyle]; }
@end
