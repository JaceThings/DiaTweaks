#import "SitePanelLayout.h"
#import <QuartzCore/QuartzCore.h>

static NSTextField *DPRowLabel(NSString *text, CGFloat size, NSFontWeight weight, NSColor *color) {
    NSTextField *label = [NSTextField labelWithString:text ?: @""];
    label.font = [NSFont systemFontOfSize:size weight:weight];
    label.textColor = color;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    [label setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    return label;
}

// A row's symbol: one point size for every row, DPSettingGlyphShare of the circle, so SF Symbols' own optical sizing keeps them even.
static NSImage *DPRowSymbol(NSString *name) {
    NSImage *symbol = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil]
                          ?: [NSImage imageWithSystemSymbolName:@"gearshape.fill" accessibilityDescription:nil];
    CGFloat points = round(DPSettingIconSize * DPSettingGlyphShare * 2) / 2;
    return [symbol imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:points weight:NSFontWeightSemibold]];
}

// The glyph's frame in the circle (unflipped, as the image's own coordinates are): the centre of its alignment rect (the symbol's
// optical box: its width, and its cap-height band over the baseline) on the circle's, to the half point. Not its bounds: those pad.
NSRect DPSettingGlyphFrame(NSImage *image) {
    NSRect shape = image.alignmentRect;
    CGFloat mid = DPSettingIconSize / 2;
    return NSMakeRect(round((mid - NSMidX(shape)) * 2) / 2, round((mid - NSMidY(shape)) * 2) / 2, image.size.width, image.size.height);
}

@implementation DPSiteSettingRowView

- (instancetype)initWithContext:(DPSiteContext *)ctx row:(DPSiteSettingRow *)row {
    if (!(self = [super initWithFrame:NSMakeRect(0, 0, DPPanelContentWidth, DPSettingRowHeight)])) return nil;
    _context = ctx;
    _row = row;
    self.wantsLayer = YES;
    self.layer.cornerRadius = DPPanelItemRadius(ctx.window);
    self.layer.cornerCurve = kCACornerCurveContinuous;

    NSView *circle = _circle = [NSView new];
    circle.wantsLayer = YES;
    circle.layer.cornerRadius = DPSettingIconSize / 2;
    circle.layer.backgroundColor = DPSitePanelThemeColor(ctx.window).CGColor;
    NSImage *image = DPRowSymbol(row.symbol ?: @"gearshape.fill");
    NSImageView *icon = _glyph = [NSImageView imageViewWithImage:image];
    icon.imageScaling = NSImageScaleNone;
    icon.contentTintColor = NSColor.whiteColor;
    icon.frame = DPSettingGlyphFrame(image);  // By frame, not centred by constraints, which centre the padded bounds
    circle.translatesAutoresizingMaskIntoConstraints = NO;
    [circle addSubview:icon];

    _titleLabel = DPRowLabel(row.title, 13, NSFontWeightRegular, DPPanelColor(DPPanelTonePrimary));
    _subtitle = DPRowLabel(DPSiteSettingRowLabel(row), 11, NSFontWeightRegular, DPPanelColor(DPPanelToneSecondary));
    NSStackView *texts = [NSStackView stackViewWithViews:@[ _titleLabel, _subtitle ]];
    texts.orientation = NSUserInterfaceLayoutOrientationVertical;
    texts.alignment = NSLayoutAttributeLeading;
    texts.spacing = 0;
    texts.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:circle];
    [self addSubview:texts];
    [NSLayoutConstraint activateConstraints:@[
        [circle.widthAnchor constraintEqualToConstant:DPSettingIconSize], [circle.heightAnchor constraintEqualToConstant:DPSettingIconSize],
        [circle.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:DPSettingRowInset],
        [circle.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [texts.leadingAnchor constraintEqualToAnchor:circle.trailingAnchor constant:8], [texts.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [texts.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-DPSettingRowInset],
    ]];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect owner:self userInfo:nil]];
    [self refresh];
    return self;
}

- (void)refresh {
    BOOL on = (self.row.value == DPSiteSettingDefault ? self.row.fallback : self.row.value) == DPSiteSettingAllow;
    NSString *state = self.isToggle ? (on ? @"Enabled" : @"Disabled") : DPSiteSettingRowLabel(self.row);
    self.subtitle.stringValue = state;
    _circle.alphaValue = self.isToggle && !on ? 0.4 : 1;
    self.accessibilityRole = self.isToggle ? NSAccessibilityCheckBoxRole : NSAccessibilityButtonRole;
    if (self.isToggle) self.accessibilityValue = @(on);
    self.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", self.row.title, state];
}

- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)setHovered:(BOOL)hovered {
    BOOL changed = hovered != _hovered;
    _hovered = hovered;
    [self fill:changed];
}
- (void)fill:(BOOL)fade {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        DPPanelSetFill(self.layer, self.hovered ? DPPanelColor(DPPanelToneAction).CGColor : NULL, fade);
    }];
}
- (BOOL)wantsUpdateLayer { return YES; }
- (void)updateLayer {
    [self fill:NO];
}
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; }
// On/off settings (Allow and Block only, like Auto Picture-in-Picture) flip on click; ones that can also Ask get a menu.
- (BOOL)isToggle { return self.row.choices.count == 2; }
- (void)mouseDown:(NSEvent *)event { [self activate]; }
- (void)activate {  // A click, or Return on the highlighted row.
    if (self.isToggle) return [self toggle];
    [[self choiceMenu] popUpMenuPositioningItem:nil atLocation:NSMakePoint(DPSettingRowInset, NSHeight(self.bounds) + 4) inView:self];
}
@end
