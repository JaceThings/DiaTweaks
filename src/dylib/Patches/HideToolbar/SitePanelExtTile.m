#import "SitePanelLayout.h"
#import <QuartzCore/QuartzCore.h>

// The badge's view: the hit area, centred on the disc that hangs DPExtBadgeOverhang past the bottom-right corner (the tile is flipped).
static NSRect DPExtBadgeFrame(NSRect bounds) {
    NSRect disc = NSMakeRect(NSWidth(bounds) - DPExtBadgeSize + DPExtBadgeOverhang, NSHeight(bounds) - DPExtBadgeSize + DPExtBadgeOverhang,
                             DPExtBadgeSize, DPExtBadgeSize);
    return NSInsetRect(disc, -(DPExtBadgeHit - DPExtBadgeSize) / 2, -(DPExtBadgeHit - DPExtBadgeSize) / 2);
}

@implementation DPSiteExtTile
- (instancetype)initWithIcon:(NSImage *)icon label:(NSString *)label {
    if (!(self = [super initWithFrame:NSMakeRect(0, 0, DPExtTileW, DPExtTileH)])) return nil;
    self.wantsLayer = YES;
    self.clipsToBounds = NO;
    self.toolTip = label;
    self.accessibilityLabel = label;
    NSImageView *view = _icon = [NSImageView imageViewWithImage:icon];
    view.imageScaling = NSImageScaleProportionallyUpOrDown;
    view.contentTintColor = DPPanelColor(DPPanelTonePrimary);
    [self addSubview:view];
    return self;
}
- (void)addCaption:(NSString *)caption {
    NSTextField *label = _caption = [NSTextField labelWithString:caption];
    label.font = [NSFont systemFontOfSize:13 weight:NSFontWeightRegular];
    label.textColor = DPPanelColor(DPPanelTonePrimary);
    [self addSubview:label];
    self.needsLayout = YES;
}
// The icon centred; with a caption, the icon and the caption side by side, centred together.
- (void)layout {
    [super layout];
    NSSize icon = self.caption ? NSMakeSize(13, 13) : NSMakeSize(DPExtIconSize, DPExtIconSize), text = self.caption.intrinsicContentSize;
    CGFloat gap = self.caption ? 6 : 0, x = round((NSWidth(self.bounds) - icon.width - gap - (self.caption ? text.width : 0)) / 2);
    self.icon.frame = NSMakeRect(x, round((NSHeight(self.bounds) - icon.height) / 2), icon.width, icon.height);
    self.caption.frame = NSMakeRect(x + icon.width + gap, round((NSHeight(self.bounds) - text.height) / 2), text.width, text.height);
    self.badge.frame = DPExtBadgeFrame(self.bounds);
}
- (void)setFrameSize:(NSSize)size { [super setFrameSize:size]; [self layout]; }
- (void)addPinBadge:(BOOL)pinned {
    DPSitePinBadge *badge = [[DPSitePinBadge alloc] initWithFrame:DPExtBadgeFrame(self.bounds)];
    badge.tile = self;
    badge.target = self;
    badge.action = @selector(togglePin);
    _badge = badge;
    [self addSubview:badge];
    self.pinned = pinned;
}
- (void)togglePin {
    if (!self.onPin || !self.onPin(!self.pinned)) return;
    self.pinned = !self.pinned;
    [self.badge drop];
}
- (void)setPinned:(BOOL)pinned { _pinned = pinned; [self.badge refresh]; }
- (void)setHovered:(BOOL)hovered {
    BOOL changed = hovered != _hovered;
    _hovered = hovered;
    [self fill:changed];
    [self.badge refresh];
}
- (void)fill:(BOOL)fade {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        DPPanelSetFill(self.layer, DPPanelColor(self.hovered ? DPPanelToneActionHover : DPPanelToneAction).CGColor, fade);
    }];
}
- (BOOL)wantsUpdateLayer { return YES; }
- (BOOL)isFlipped { return YES; }
- (void)updateLayer {
    [self fill:NO];
    self.layer.cornerRadius = self.radius ?: DPPanelItemRadius(nil);
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.masksToBounds = NO;  // AppKit masks a layer-backed view whatever clipsToBounds says; the badge hangs past the corner.
}
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
    NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; }
- (void)mouseUp:(NSEvent *)event { if (NSPointInRect([self convertPoint:event.locationInWindow fromView:nil], self.bounds)) [self activate]; }
- (void)activate { if (self.onClick) self.onClick(); }
- (void)rightMouseDown:(NSEvent *)event { if (self.onContext) self.onContext(event); }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
// The badge first, even where it hangs past the tile; anywhere else on the tile is the tile.
- (NSView *)hitTest:(NSPoint)point {
    DPSitePinBadge *badge = self.badge;
    if (badge.shown && NSPointInRect([self convertPoint:point fromView:self.superview], badge.frame)) return badge;
    return NSPointInRect(point, self.frame) ? self : nil;
}
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityButtonRole; }
- (NSArray *)accessibilityChildren { return self.badge ? @[ self.badge ] : @[]; }
@end
