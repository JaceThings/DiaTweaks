#import "SitePanelLayout.h"
#import <objc/message.h>

static id DPExtService(id browser) { return DPExtCall(DPExtCall(browser, @selector(context)), @selector(extensions)); }

NSArray<NSString *> *DPExtPinnedIDs(id browser) {
    id order = DPExtCall(DPExtService(browser), @selector(getPinnedExtensionOrder));
    return [order isKindOfClass:NSArray.class] ? order : @[];
}

// ArcBrowser's own pinExtension:/unpinExtension: first; else rewrite the context's pinned order with the id added at the end or taken out.
BOOL DPExtSetPinned(id browser, NSString *extensionID, BOOL pin) {
    if (!extensionID.length) return NO;
    SEL direct = pin ? @selector(pinExtension:) : @selector(unpinExtension:);
    if ([browser respondsToSelector:direct]) {
        ((void (*)(id, SEL, NSString *))objc_msgSend)(browser, direct, extensionID);
        return YES;
    }
    id service = DPExtService(browser);
    if (![service respondsToSelector:@selector(getPinnedExtensionOrder)] || ![service respondsToSelector:@selector(setPinnedExtensionOrder:)]) return NO;
    NSMutableArray *order = [DPExtPinnedIDs(browser) mutableCopy];
    [order removeObject:extensionID];
    if (pin) [order addObject:extensionID];
    ((void (*)(id, SEL, NSArray *))objc_msgSend)(service, @selector(setPinnedExtensionOrder:), order);
    return YES;
}

// The badge's states, as the face's scale: hidden, at rest, under the pointer ("picking up the pin"), and pressed.
#define DPPinHiddenScale 0.8
#define DPPinHoverScale 1.15
#define DPPinPressScale 0.92
#define DPPinTilt (20 * M_PI / 180)  // Lifted, the pin leans back (anticlockwise on screen)
#define DPPinPop 1.08                // The drop's pop

static CATransform3D DPPinScale(CGFloat scale) { return CATransform3DMakeScale(scale, scale, 1); }
static NSValue *DPPinValue(CATransform3D transform) { return [NSValue valueWithCATransform3D:transform]; }

@implementation DPSitePinBadge {
    CALayer *_mask;  // The symbol's shape over the glyph's tint
    BOOL _visible;   // What the face shows now
    BOOL _dropped;   // Clicked: the pin stays down until the pointer leaves
    BOOL _settling;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.bordered = NO;
    self.title = @"";
    self.imagePosition = NSNoImage;
    self.wantsLayer = YES;
    self.layer.masksToBounds = NO;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CALayer *face = _face = [CALayer layer];
    face.bounds = CGRectMake(0, 0, DPExtBadgeSize, DPExtBadgeSize);
    face.cornerRadius = DPExtBadgeSize / 2;
    face.borderWidth = 0.5;
    face.shadowColor = NSColor.blackColor.CGColor;
    face.shadowOpacity = 0.12;
    face.shadowRadius = 1.5;
    face.shadowOffset = CGSizeZero;
    CGPathRef circle = CGPathCreateWithEllipseInRect(face.bounds, NULL);
    face.shadowPath = circle;
    CGPathRelease(circle);
    face.opacity = 0;
    face.transform = DPPinScale(DPPinHiddenScale);
    CALayer *glyph = _glyph = [CALayer layer];
    glyph.frame = face.bounds;
    _mask = [CALayer layer];
    _mask.frame = glyph.bounds;
    _mask.contentsGravity = kCAGravityCenter;
    glyph.mask = _mask;
    [face addSublayer:glyph];
    [self.layer addSublayer:face];
    [CATransaction commit];
    [self center];
    return self;
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    DPSitePanelTrack(self, NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways);  // Its own bounds, so the overhang past the tile counts.
}
- (void)center {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.face.position = CGPointMake(NSMidX(self.bounds), NSMidY(self.bounds));
    [CATransaction commit];
}
- (void)setFrameSize:(NSSize)size { [super setFrameSize:size]; [self center]; }
// Always on a pinned tile, so what is pinned shows at a glance; on any other only past its highlight: the badge keeps itself up
// while the pointer is on it, but never brings itself up.
- (BOOL)shown { return self.tile.pinned || self.tile.hovered || (self.hovered && _visible); }
- (BOOL)wantsUpdateLayer { return YES; }
- (void)updateLayer { [self refresh]; }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; [self refresh]; }
- (void)viewDidChangeBackingProperties { [super viewDidChangeBackingProperties]; _symbol = nil; [self refresh]; }
- (void)setSymbol:(NSString *)symbol {
    if ([symbol isEqual:_symbol]) return;
    _symbol = [symbol copy];
    NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:DPExtBadgeGlyph weight:NSFontWeightSemibold];
    NSImage *image = [[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil] imageWithSymbolConfiguration:size];
    CGFloat scale = self.window.backingScaleFactor ?: 2;
    _mask.contentsScale = scale;
    _mask.contents = [image layerContentsForContentsScale:scale];
}
// The face's card colours: the card's own face with its outer hairline, tinted with the accent when pinned; brighter under the pointer.
- (void)paint:(BOOL)pinned {
    BOOL lifted = self.hovered && !self.pressed;
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        BOOL dark = DPPanelIsDark(self.effectiveAppearance);
        NSColor *card = [DPPanelColor(DPPanelToneCardFill) colorUsingColorSpace:NSColorSpace.sRGBColorSpace] ?: NSColor.windowBackgroundColor;
        NSColor *accent = NSColor.controlAccentColor, *fill = pinned ? [card blendedColorWithFraction:lifted ? 0.32 : 0.2 ofColor:accent] : card;
        if (lifted && !pinned) fill = [card blendedColorWithFraction:dark ? 0.14 : 1 ofColor:NSColor.whiteColor];
        DPPanelSetFill(self.face, fill.CGColor, self->_visible);
        self.face.borderColor = DPPanelColor(DPPanelToneBorderOuter).CGColor;
        self.glyph.backgroundColor = (pinned ? accent : DPPanelColor(DPPanelTonePrimary)).CGColor;
    }];
}
// From wherever the face is: fading in or out eases (DPHoverFade, ease-out) from or to the hidden scale; anything else springs.
- (void)move:(BOOL)shown scale:(CGFloat)scale reduce:(BOOL)reduce {
    CALayer *face = self.face, *now = face.presentationLayer ?: face;
    CATransform3D to = DPPinScale(scale);
    float opacity = shown ? 1 : 0;
    if (reduce) [face removeAllAnimations];
    else if (face.opacity != opacity) {
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"], *grow = [CABasicAnimation animationWithKeyPath:@"transform"];
        fade.fromValue = @(now.opacity);
        fade.toValue = @(opacity);
        grow.fromValue = DPPinValue(now.transform);
        grow.toValue = DPPinValue(to);
        for (CABasicAnimation *animation in @[ fade, grow ]) {
            animation.duration = DPHoverFade;
            animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        }
        [face addAnimation:fade forKey:@"pin_fade"];
        [face addAnimation:grow forKey:@"pin_scale"];
    } else if (!CATransform3DEqualToTransform(face.transform, to)) {
        CASpringAnimation *spring = DPPanelSpring(@"transform", 0.6, 0.28);
        spring.fromValue = DPPinValue(now.transform);
        spring.toValue = DPPinValue(to);
        [face addAnimation:spring forKey:@"pin_scale"];
    }
    face.opacity = opacity;
    face.transform = to;
}
- (void)tilt:(CGFloat)angle reduce:(BOOL)reduce {
    CALayer *glyph = self.glyph, *now = glyph.presentationLayer ?: glyph;
    // The badge's layers are flipped (NSButton is), so a negative angle turns anticlockwise on screen; unflipped, the opposite.
    CATransform3D to = CATransform3DMakeRotation(glyph.contentsAreFlipped ? -angle : angle, 0, 0, 1);
    if (reduce) [glyph removeAllAnimations];
    else if (!CATransform3DEqualToTransform(glyph.transform, to)) {
        CASpringAnimation *spring = DPPanelSpring(@"transform", 0.5, 0.3);
        spring.fromValue = DPPinValue(now.transform);
        spring.toValue = DPPinValue(to);
        [glyph addAnimation:spring forKey:@"pin_tilt"];
    }
    glyph.transform = to;
}
- (void)refresh {
    DPSiteExtTile *tile = self.tile;
    BOOL pinned = tile.pinned, reduce = DPSitePanelReduceMotion(), shown = self.shown;
    // Off the tile onto the part of the badge past it comes as the tile's exit, then the badge's enter, maybe in that order: hide on
    // the next turn, so the badge doesn't blink between them.
    if (!shown && _visible && self.window && !_settling) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(settle) object:nil];
        [self performSelector:@selector(settle) withObject:nil afterDelay:0];
        shown = YES;
    }
    BOOL lifted = shown && self.hovered && !self.pressed;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.symbol = pinned ? @"pin.fill" : @"pin";
    [self move:shown scale:!shown ? DPPinHiddenScale : self.pressed ? DPPinPressScale : lifted ? DPPinHoverScale : 1 reduce:reduce];
    [self tilt:lifted && !_dropped ? DPPinTilt : 0 reduce:reduce];
    _visible = shown;
    [self paint:pinned];
    [CATransaction commit];
    self.accessibilityLabel = pinned ? @"Unpin from Sidebar" : @"Pin to Sidebar";
    self.toolTip = self.accessibilityLabel;
}
- (void)settle {
    _settling = YES;
    [self refresh];
    _settling = NO;
}
- (void)drop {
    _dropped = YES;
    [self refresh];  // The tilt springs back to upright
    if (DPSitePanelReduceMotion()) return;
    CAKeyframeAnimation *pop = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
    pop.values = @[ DPPinValue(CATransform3DIdentity), DPPinValue(DPPinScale(DPPinPop)), DPPinValue(CATransform3DIdentity) ];
    pop.keyTimes = @[ @0, @0.4, @1 ];
    pop.timingFunctions = @[ [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],
                             [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut] ];
    pop.duration = 0.24;
    [_mask addAnimation:pop forKey:@"pin_drop"];
}
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; [self refresh]; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; _dropped = NO; [self refresh]; }
- (void)mouseDown:(NSEvent *)event {
    _pressed = YES;
    [self refresh];
    [super mouseDown:event];  // Tracks to the mouse-up, and sends the action on a release inside.
    _pressed = NO;
    // No enter or exit comes while the button tracks: where the pointer is now says whether it is still on the badge.
    if (self.window) self.hovered = NSPointInRect([self convertPoint:self.window.mouseLocationOutsideOfEventStream fromView:nil], self.bounds);
    [self refresh];
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
// A button without a title or image is no element to VoiceOver by default: say it is one, hidden or not.
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityButtonRole; }
- (BOOL)accessibilityPerformPress { [self performClick:nil]; return YES; }
@end
