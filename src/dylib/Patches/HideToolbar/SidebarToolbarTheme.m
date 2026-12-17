#import "SidebarToolbar.h"
#import "SitePanel.h"
#import <CoreText/CoreText.h>

NSString *const DPSidebarThemeDidChange = @"DPSidebarThemeDidChange";
static char DPThemeKey;

@interface DPSidebarTheme ()
@property (nonatomic) BOOL posting, refreshing;
@property (nonatomic, strong) NSMutableDictionary<NSAppearanceName, NSColor *> *fills;  // The resting fill Dia drew, light and dark.
@property (nonatomic, strong) NSMutableDictionary<NSAppearanceName, NSColor *> *hoverFills;  // And its hovered fill.
@end
@implementation DPSidebarTheme
- (instancetype)init { if ((self = [super init])) _tileRadius = DPSidebarTileRadius; return self; }
@end

static NSAppearanceName DPLightOrDark(NSAppearance *appearance) {
    return [appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] ?: NSAppearanceNameAqua;
}

// Dia draws its tile with a colour resolved for one appearance, so what we read is kept per appearance and tileFill picks the one
// for whatever it resolves under: a light/dark switch shows the right fill straight away, even before (or without) a tile to read
// again. An appearance never read takes Dia's own named resting colour.
// A hovered tile likewise, for tileHoverFill; an appearance never read takes Dia's named hovered colour (TabBackgroundHovered).
static NSColor *DPFillsColor(DPSidebarTheme *theme, BOOL hover) {
    __weak DPSidebarTheme *weak = theme;
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *resolving) {
        NSColor *seen = (hover ? weak.hoverFills : weak.fills)[DPLightOrDark(resolving)];
        if (seen) return seen;
        __block NSColor *named = nil;
        [resolving performAsCurrentDrawingAppearance:^{
            NSColor *dia = DPSidebarTileColor(nil, hover, NO);
            named = [dia colorUsingColorSpace:NSColorSpace.sRGBColorSpace] ?: dia;
        }];
        return named;
    }];
}
static void DPRecordFill(DPSidebarTheme *theme, NSColor *fill, NSAppearance *appearance) {
    if (!theme.fills) theme.fills = [NSMutableDictionary new], theme.tileFill = DPFillsColor(theme, NO);
    theme.fills[DPLightOrDark(appearance)] = fill;
}
static void DPRecordHoverFill(DPSidebarTheme *theme, NSColor *fill, NSAppearance *appearance) {
    if (!theme.hoverFills) theme.hoverFills = [NSMutableDictionary new], theme.tileHoverFill = DPFillsColor(theme, YES);
    theme.hoverFills[DPLightOrDark(appearance)] = fill;
}

// Our fills ease between rest and hover as the field's 🔗 and ⚙︎ fade (DPHoverFade); at once under Reduce Motion, for a view
// not in a window yet, and for its first fill.
static BOOL DPSystemReduceMotion(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }
BOOL (*DPSidebarReduceMotion)(void) = DPSystemReduceMotion;
void DPSidebarSetFill(NSView *view, NSColor *color) {
    CALayer *layer = view.layer;
    if (!layer) return;
    __block CGColorRef to = NULL;
    [view.effectiveAppearance performAsCurrentDrawingAppearance:^{ to = CGColorRetain(color.CGColor); }];
    CGColorRef from = ((CALayer *)layer.presentationLayer ?: layer).backgroundColor;
    BOOL same = (!from && !to) || (from && to && CGColorEqualToColor(from, to));
    if (!same && from && view.window && !DPSidebarReduceMotion()) {
        CABasicAnimation *ease = [CABasicAnimation animationWithKeyPath:@"backgroundColor"];
        ease.fromValue = (__bridge id)from;
        ease.toValue = (__bridge id)(to ?: NSColor.clearColor.CGColor);
        ease.duration = DPHoverFade;
        ease.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [layer addAnimation:ease forKey:@"hover_fade"];
    }
    layer.backgroundColor = to;
    if (to) CGColorRelease(to);
}

static BOOL DPPointerOver(NSView *view) {  // A hovered tile or header shows its hover look, not the theme's.
    NSPoint point = [view convertPoint:view.window.mouseLocationOutsideOfEventStream fromView:nil];
    return NSPointInRect(point, view.bounds);
}

static void DPThemeChanged(NSWindow *window, DPSidebarTheme *theme) {
    if (theme.posting) return;
    theme.posting = YES;
    dispatch_async(dispatch_get_main_queue(), ^{  // Not from inside Dia's updateLayer; once per turn.
        theme.posting = NO;
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
    });
}

static NSView *DPSidebarColumnOf(NSView *view) {
    for (NSView *up = view.superview; up; up = up.superview) if (DPIsKind(up, DPDiaSidebarContainerRoot)) return up;
    return nil;
}

// Where a label's text starts inside its frame: its cell's title rect, and the padding its cell draws the text with inside that
// (half what the cell adds to the text's own width).
CGFloat DPSidebarTextInset(NSTextField *label) {
    NSCell *cell = label.cell;
    NSRect title = [cell titleRectForBounds:label.bounds];
    CGFloat padding = ([cell cellSizeForBounds:NSMakeRect(0, 0, CGFLOAT_MAX, NSHeight(label.bounds) ?: CGFLOAT_MAX)].width
                       - ceil(label.attributedStringValue.size.width)) / 2;
    return NSMinX(title) + (padding > 0 && padding < NSWidth(label.bounds) / 2 ? padding : 0);
}

// A tab row (TabContentView): its favicon's leading edge and its close button's centre, when they're laid out. Its favicon is
// the leftmost image holder before its title (Dia's feathered label); its close button the one button laid out in its trailing
// half.
static BOOL DPHoldsImage(NSView *view) {
    return [view isKindOfClass:NSImageView.class] || DPFindView(view, ^BOOL(NSView *inner) { return [inner isKindOfClass:NSImageView.class]; });
}
static BOOL DPSampleRow(DPSidebarTheme *theme, NSView *row) {
    NSView *column = DPSidebarColumnOf(row);
    if (!column) return NO;
    NSView *title = nil, *icon = nil, *close = nil;
    for (NSView *view in row.subviews) {  // Not one Dia hasn't laid out yet (at -8, -8).
        if (view.hidden || NSIsEmptyRect(view.frame) || NSMinX(view.frame) < 0) continue;
        if (!title && DPIsKind(view, DPDiaFeatheredLabel) && [view isKindOfClass:NSTextField.class]) title = view;
        else if ([view isKindOfClass:NSButton.class]) { if (NSMidX(view.frame) > NSMidX(row.bounds)) close = view; }
        else if (NSMidX(view.frame) < NSMidX(row.bounds) && DPHoldsImage(view) && (!icon || NSMinX(view.frame) < NSMinX(icon.frame))) icon = view;
    }
    BOOL changed = NO;
    if (title && icon && NSMinX(icon.frame) < NSMinX(title.frame)) {
        CGFloat leading = [column convertPoint:icon.frame.origin fromView:row].x;
        BOOL replace = !(theme.iconLeading > 0) || theme.iconRow == row || !theme.iconRow.window || leading < theme.iconLeading;
        if (replace && leading > 0) {
            theme.iconRow = row;
            if (leading != theme.iconLeading) theme.iconLeading = leading, changed = YES;
        }
    }
    if (close) {
        CGFloat trailing = NSWidth(column.bounds) - [column convertPoint:NSMakePoint(NSMidX(close.frame), 0) fromView:row].x;
        if (trailing > 0 && trailing != theme.closeTrailing) theme.closeTrailing = trailing, changed = YES;
    }
    return changed;
}

// How far right of the text's origin its first glyph's ink starts, in the font that glyph is drawn in (a substituted one too):
// its left side bearing, which differs by letter and weight ("P" in semibold, "a" in regular), so lining up origins leaves the
// ink a fraction of a point apart. 0 for no text, or a first character with no ink (a space).
CGFloat DPSidebarTextInkLeft(NSTextField *label) {
    NSAttributedString *text = label.attributedStringValue;
    if (!text.length) return 0;
    NSRange first = [text.string rangeOfComposedCharacterSequenceAtIndex:0];
    NSMutableAttributedString *glyph = [[text attributedSubstringFromRange:first] mutableCopy];
    if (![glyph attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] && label.font)
        [glyph addAttribute:NSFontAttributeName value:label.font range:NSMakeRange(0, glyph.length)];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)glyph);
    CGRect ink = CTLineGetBoundsWithOptions(line, kCTLineBoundsUseGlyphPathBounds);
    CFRelease(line);
    return CGRectIsNull(ink) || CGRectIsEmpty(ink) ? 0 : CGRectGetMinX(ink);
}

// The ink lines up, not the origins: the label's first glyph starts on the favicon's edge, rounded to the backing pixel (in the
// window, so the text stays crisp wherever the view sits).
CGFloat DPSidebarTextLeading(NSView *view, NSTextField *label, CGFloat fallback) {
    DPSidebarTheme *theme = view.window ? DPSidebarThemeFor(view.window) : nil;
    NSView *column = DPSidebarColumnOf(view);
    if (!column || !(theme.iconLeading > 0)) return fallback;
    CGFloat x = [view convertPoint:NSMakePoint(theme.iconLeading, 0) fromView:column].x - DPSidebarTextInset(label) - DPSidebarTextInkLeft(label);
    CGFloat scale = view.window.backingScaleFactor > 0 ? view.window.backingScaleFactor : 2;
    CGFloat inWindow = [view convertPoint:NSMakePoint(x, 0) toView:nil].x;
    x = [view convertPoint:NSMakePoint(round(inWindow * scale) / scale, 0) fromView:nil].x;
    return x >= 0 && x < NSWidth(view.bounds) / 2 ? x : fallback;
}

CGFloat DPSidebarTrailingCentre(NSView *view, CGFloat fallback) {
    DPSidebarTheme *theme = view.window ? DPSidebarThemeFor(view.window) : nil;
    NSView *column = DPSidebarColumnOf(view);
    if (!column || !(theme.closeTrailing > 0)) return fallback;
    CGFloat x = [view convertPoint:NSMakePoint(NSWidth(column.bounds) - theme.closeTrailing, 0) fromView:column].x;
    return x > NSWidth(view.bounds) / 2 && x < NSWidth(view.bounds) ? x : fallback;
}

// A pinned tile's resting fill and radius, or a section header's title look. The selected or hovered tile is skipped.
static BOOL DPSampleInto(DPSidebarTheme *theme, NSView *view) {
    if (DPIsKind(view, DPDiaTabContentView)) return DPSampleRow(theme, view);
    if (DPIsKind(view, DPDiaPinnedTab)) {
        NSView *outline = DPDiaObject(view, "$__lazy_storage_$_selectionOutlineView");
        CALayer *layer = DPDiaObject(view, "$__lazy_storage_$_backgroundLayer");
        if (![layer isKindOfClass:CALayer.class] || !layer.backgroundColor || (outline && !outline.hidden)) return NO;
        NSColor *fill = [NSColor colorWithCGColor:layer.backgroundColor];
        if (DPPointerOver(view)) {  // Hovered: Dia's hover fill, which ours takes too.
            NSAppearance *appearance = view.effectiveAppearance;
            if ([fill isEqual:theme.hoverFills[DPLightOrDark(appearance)]]) return NO;
            DPRecordHoverFill(theme, fill, appearance);
            return YES;
        }
        double *radius = DPDiaIvar(view, "itemCornerRadius", sizeof(double));
        CGFloat corner = radius && *radius > 0 && *radius < 30 ? *radius : theme.tileRadius;
        theme.tile = view;
        NSAppearance *appearance = view.effectiveAppearance;
        if ([fill isEqual:theme.fills[DPLightOrDark(appearance)]] && corner == theme.tileRadius) return NO;
        DPRecordFill(theme, fill, appearance);
        theme.tileRadius = corner;
        return YES;
    }
    if (DPIsKind(view, DPDiaTabListHeader)) {
        NSTextField *title = DPDiaObject(view, "titleLabel");
        if (![title isKindOfClass:NSTextField.class] || !title.font || !title.textColor || DPPointerOver(view)) return NO;
        theme.header = view;
        if ([title.font isEqual:theme.headerFont] && [title.textColor isEqual:theme.headerColor]) return NO;
        theme.headerFont = title.font;
        theme.headerColor = title.textColor;
        return YES;
    }
    if (DPIsKind(view, DPDiaFeatheredLabel) && DPIsKind(view.superview, DPDiaTabContentView) && [view isKindOfClass:NSTextField.class]) {
        NSFont *font = ((NSTextField *)view).font;
        if (!font || [font isEqual:theme.titleFont]) return NO;
        theme.titleFont = font;
        return YES;
    }
    return NO;
}

void DPSidebarThemeSample(NSView *view) {
    DPSidebarTheme *theme = view.window ? DPGet(view.window, &DPThemeKey) : nil;
    if (theme && DPSampleInto(theme, view)) DPThemeChanged(view.window, theme);
}

// One walk when a window first asks: a tile, a header, a tab title and a tab row's edges. After that Dia's redraws and row layouts
// keep it current.
DPSidebarTheme *DPSidebarThemeFor(NSWindow *window) {
    if (!window) return nil;
    DPSidebarTheme *theme = DPGet(window, &DPThemeKey);
    if (theme) return theme;
    DPSet(window, &DPThemeKey, theme = [DPSidebarTheme new]);
    DPFindView(window.contentView, ^BOOL(NSView *view) {
        DPSampleInto(theme, view);
        return theme.tile && theme.header && theme.titleFont && theme.iconLeading > 0 && theme.closeTrailing > 0;
    });
    return theme;
}

// Here, with the theme, not in SidebarToolbarAssets.m: the site card's tests link that file without the theme.
CGFloat DPSidebarStandardRadius(NSWindow *window) {
    CGFloat radius = window ? DPSidebarThemeFor(window).tileRadius : 0;
    return radius > 0 ? radius : DPSidebarTileRadius;
}
CGFloat DPSidebarInnerRadius(NSWindow *window, CGFloat inset) { return MAX(4, DPSidebarStandardRadius(window) - MAX(0, inset)); }

static BOOL DPResample(NSWindow *window, DPSidebarTheme *theme) {
    BOOL changed = theme.tile.window == window && DPSampleInto(theme, theme.tile);
    return (theme.header.window == window && DPSampleInto(theme, theme.header)) || changed;
}

// Our own appearance changed: read the tile and header we last saw again, without a walk. Our views can hear of the change before
// Dia has restyled its own, so they're read once more on the next turn, and our views are told either way: a layer colour resolved
// under the old appearance is redrawn under the new one.
void DPSidebarThemeRefresh(NSWindow *window) {
    DPSidebarTheme *theme = window ? DPGet(window, &DPThemeKey) : nil;
    if (!theme) return;
    BOOL posted = DPResample(window, theme);
    if (posted) DPThemeChanged(window, theme);
    if (theme.refreshing) return;
    theme.refreshing = YES;
    __weak NSWindow *weakWindow = window;
    dispatch_async(dispatch_get_main_queue(), ^{
        theme.refreshing = NO;
        NSWindow *held = weakWindow;
        if (held && (DPResample(held, theme) || !posted)) DPThemeChanged(held, theme);
    });
}

static void DPTile_updateLayer(NSView *self, SEL _cmd) {
    DPCallOriginal(DPTile_updateLayer, self);
    if (DPToolbarInSidebar.on) DPSidebarThemeSample(self);
}
static void DPHeader_updateLayer(NSView *self, SEL _cmd) {
    DPCallOriginal(DPHeader_updateLayer, self);
    if (DPToolbarInSidebar.on) DPSidebarThemeSample(self);
}

static void DPTabRow_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPTabRow_layout, self);
    if (DPToolbarInSidebar.on) DPSidebarThemeSample(self);
}

void DPInstallSidebarTheme(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPHook(DPDiaTabContentView, @selector(layout), (IMP)DPTabRow_layout);
        DPHook(DPDiaPinnedTab, @selector(updateLayer), (IMP)DPTile_updateLayer);
        DPHook(DPDiaTabListHeader, @selector(updateLayer), (IMP)DPHeader_updateLayer);
    });
}
