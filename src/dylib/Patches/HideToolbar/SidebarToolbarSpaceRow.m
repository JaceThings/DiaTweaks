#import "SidebarToolbarSpace.h"

static const CGFloat DPSpaceChevronSize = 11;

// Dia may hand back a new object for the same colour: the same in light and dark counts as the same.
static BOOL DPSameSpaceColor(NSColor *a, NSColor *b) {
    if (a == b || [a isEqual:b]) return YES;
    if (!a || !b) return NO;
    for (NSAppearanceName name in @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]) {
        __block NSColor *x = nil, *y = nil;
        [[NSAppearance appearanceNamed:name] performAsCurrentDrawingAppearance:^{
            x = [a colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
            y = [b colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
        }];
        if (!x || !y || ![x isEqual:y]) return NO;
    }
    return YES;
}

@implementation DPSpaceNameRow {
    NSMutableArray *_observers;
    NSColor *_themeSource, *_themeColor;  // The page's space colour as Dia holds it, and the title colour made from it.
}

- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.wantsLayer = YES;
    self.layer.cornerRadius = DPSidebarTileRadius;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    _label = [NSTextField labelWithString:@""];
    _label.font = DPSpaceIndicatorFallbackFont();
    _label.textColor = DPSpaceIndicatorFallbackColor();
    _label.lineBreakMode = NSLineBreakByTruncatingTail;
    _label.translatesAutoresizingMaskIntoConstraints = YES;
    NSImageSymbolConfiguration *config = [NSImageSymbolConfiguration configurationWithPointSize:DPSpaceChevronSize weight:NSFontWeightSemibold];
    _chevron = [NSImageView imageViewWithImage:[[NSImage imageWithSystemSymbolName:@"chevron.up.chevron.down" accessibilityDescription:nil]
                                                   imageWithSymbolConfiguration:config] ?: [NSImage new]];
    _chevron.contentTintColor = _label.textColor;
    _chevron.translatesAutoresizingMaskIntoConstraints = YES;
    [_chevron setAccessibilityElement:NO];
    [self addSubview:_label];
    [self addSubview:_chevron];
    self.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
    // The tab list exposes only its own rows to accessibility; ours speaks for itself.
    self.accessibilityElement = YES;
    self.accessibilityRole = NSAccessibilityPopUpButtonRole;
    self.accessibilityLabel = @"Switch between spaces";
    return self;
}

// The text Dia's header indicator ("Primary") shows: its font read from the button itself, its colour made from this page's own
// space colour as Dia makes it (dynamic, so light/dark needs nothing from us); the chevron takes the same colour. A page whose
// colour can't be read takes the indicator's.
- (void)applyTheme {
    NSFont *font = nil;
    NSColor *color = nil;
    DPSpaceIndicatorStyle(self.indicator, &font, &color);
    NSColor *theme = DPSpaceThemeColorOf(self.superview, self.indicator);
    if (!theme) _themeSource = _themeColor = nil;
    else if (!DPSameSpaceColor(theme, _themeSource)) { _themeSource = theme; _themeColor = DPSpaceTitleColorFor(theme); }
    font = font ?: DPSpaceIndicatorFallbackFont();
    color = _themeColor ?: color ?: DPSpaceIndicatorFallbackColor();
    if (![_label.textColor isEqual:color]) _label.textColor = color;
    if (![_chevron.contentTintColor isEqual:color]) _chevron.contentTintColor = color;
    if (![_label.font isEqual:font]) { _label.font = font; self.needsLayout = YES; }
    self.needsDisplay = YES;
}

- (BOOL)themeIsStale {
    NSColor *theme = DPSpaceThemeColorOf(self.superview, self.indicator);
    return theme ? !DPSameSpaceColor(theme, _themeSource) : _themeSource != nil;
}
- (void)forgetTheme { _themeSource = _themeColor = nil; }

- (void)setIndicator:(NSView *)indicator {
    if (_indicator == indicator) return;
    _indicator = indicator;
    [self applyTheme];
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    for (id observer in _observers) [NSNotificationCenter.defaultCenter removeObserver:observer];
    _observers = nil;
    if (!self.window) return [self setHovered:NO];
    DPInstallSidebarTheme();
    __weak DPSpaceNameRow *weakSelf = self;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    void (^restyle)(NSNotification *) = ^(NSNotification *note) { [weakSelf applyTheme]; weakSelf.needsLayout = YES; };
    _observers = [NSMutableArray arrayWithObjects:
        [center addObserverForName:DPSidebarThemeDidChange object:self.window queue:nil usingBlock:restyle],
        [center addObserverForName:DPSpaceIndicatorStyleDidChange object:nil queue:nil usingBlock:restyle],
        // A window that stops being key (another window, a space switch) sends no mouseExited.
        [center addObserverForName:NSWindowDidResignKeyNotification object:self.window queue:nil
                        usingBlock:^(NSNotification *note) { weakSelf.hovered = NO; }], nil];
    [self applyTheme];
}
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    DPSidebarThemeRefresh(self.window);
    [self applyTheme];
}
- (void)dealloc { for (id observer in _observers) [NSNotificationCenter.defaultCenter removeObserver:observer]; }

// At rest only the text and chevron show; hovered or open, the address field's fill and radius.
- (BOOL)wantsUpdateLayer { return YES; }
- (void)updateLayer {
    NSColor *color = _hovered || _menuOpen ? DPSidebarTileColor(DPSidebarThemeFor(self.window), NO, NO) : NSColor.clearColor;
    DPSidebarSetFill(self, color);
    CGFloat radius = DPSidebarStandardRadius(self.window);
    if (self.layer.cornerRadius != radius) self.layer.cornerRadius = radius;
}
- (void)setHovered:(BOOL)hovered { if (_hovered != hovered) { _hovered = hovered; self.needsDisplay = YES; } }
// The menu's tracking swallows the pointer leaving, so closing it looks again at where the pointer is.
- (void)setMenuOpen:(BOOL)open {
    if (_menuOpen == open) return;
    _menuOpen = open;
    self.needsDisplay = YES;
    if (!open) [self updateHover];
}
- (void)updateHover {
    NSWindow *window = self.window;
    NSPoint point = window ? [self convertPoint:[window convertPointFromScreen:NSEvent.mouseLocation] fromView:nil] : NSZeroPoint;
    self.hovered = window && NSApp.isActive && !self.hiddenOrHasHiddenAncestor && NSPointInRect(point, self.visibleRect);
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
    NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveInActiveApp | NSTrackingInVisibleRect;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; }

- (BOOL)isFlipped { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
// The menu opens on the press, as a pop-up button's does; a press while it's open lands outside it and only closes it.
- (void)mouseDown:(NSEvent *)event { if (self.onClick) self.onClick(); }
- (BOOL)accessibilityPerformPress { if (self.onClick) self.onClick(); return self.onClick != nil; }
- (BOOL)accessibilityPerformShowMenu { return [self accessibilityPerformPress]; }
- (NSString *)accessibilityValue { return _label.stringValue; }

- (void)setName:(NSString *)name icon:(NSString *)icon {
    NSString *text = icon.length && name.length ? [NSString stringWithFormat:@"%@  %@", icon, name] : (name ?: @"");
    if (![_label.stringValue isEqualToString:text]) {
        _label.stringValue = text;
        self.needsLayout = YES;
    }
    BOOL hide = !name.length;
    if (self.hidden != hide) self.hidden = hide;
}

// Where the label's top goes so its capitals' middle sits on the row's middle (the line box carries the descender, which would
// sit the text high); the baseline is the cell's title rect top plus the ascender.
CGFloat DPSpaceLabelTop(NSTextField *label, CGFloat labelHeight, CGFloat rowHeight) {
    NSFont *font = label.font;
    NSRect title = [label.cell titleRectForBounds:NSMakeRect(0, 0, 1000, labelHeight)];
    CGFloat baseline = NSMinY(title) + font.ascender;  // From the label's top, as the cell draws in a flipped row.
    return round(rowHeight / 2 + font.capHeight / 2 - baseline);
}

// As the address field: text where a tab's favicon starts, the chevron centred on a tab's close button (else the field's own
// insets: its text's, and its trailing button's centre).
- (void)layout {
    [super layout];
    CGFloat width = NSWidth(self.bounds), height = NSHeight(self.bounds);
    CGFloat centre = DPSidebarTrailingCentre(self, width - DPSidebarFieldTrailing - DPSidebarFieldButtonSize / 2);
    NSRect slot = NSMakeRect(round(centre - DPSidebarFieldButtonSize / 2), (height - DPSidebarFieldButtonSize) / 2,
                             DPSidebarFieldButtonSize, DPSidebarFieldButtonSize);
    NSSize image = _chevron.image.size;
    NSRect chevron = NSMakeRect(round(NSMidX(slot) - image.width / 2), round((height - image.height) / 2), image.width, image.height);
    if (!NSEqualRects(_chevron.frame, chevron)) _chevron.frame = chevron;
    CGFloat textX = DPSidebarTextLeading(self, _label, DPSidebarFieldTextInset), textWidth = MAX(0, NSMinX(slot) - 4 - textX);
    NSSize fit = [_label sizeThatFits:NSMakeSize(textWidth, CGFLOAT_MAX)];
    NSRect target = NSMakeRect(textX, DPSpaceLabelTop(_label, fit.height, height), textWidth, fit.height);
    if (!NSEqualRects(_label.frame, target)) _label.frame = target;
}

@end
