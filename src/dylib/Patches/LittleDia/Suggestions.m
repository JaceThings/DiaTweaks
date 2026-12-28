#import "Suggestions.h"
#import <objc/message.h>

static const NSUInteger DPMaxSuggestions = 7;
static const NSUInteger DPVisibleSuggestions = 4;
static const CGFloat DPSuggestionRowHeight = 42;
static const CGFloat DPSuggestionVerticalPad = 6;

@implementation DPLittleDiaBackground

- (instancetype)initWithFrame:(NSRect)frame radius:(CGFloat)radius {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.wantsLayer = YES;
    self.layer.cornerRadius = radius;
    self.layer.masksToBounds = YES;
    self.layer.borderWidth = 1;
    [self updateSurface];
    return self;
}

- (void)setSurfaceColor:(NSColor *)color {
    if (_surfaceColor == color || [_surfaceColor isEqual:color]) return;
    _surfaceColor = [color colorWithAlphaComponent:1];
    [self updateSurface];
}

- (void)updateSurface {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        self.layer.backgroundColor = (self.surfaceColor ?: NSColor.windowBackgroundColor).CGColor;
        self.layer.borderColor = [NSColor.labelColor colorWithAlphaComponent:0.12].CGColor;
    }];
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self updateSurface];
}

@end

@implementation DPLittleDiaSuggestion
@end

static NSString *DPSafeString(id object, SEL sel) {
    if (!DPSelectorReturns(object, sel, '@')) return nil;
    id value = ((id (*)(id, SEL))objc_msgSend)(object, sel);
    if (![value isKindOfClass:NSString.class]) return nil;
    NSString *text = (NSString *)value;
    if (sel == @selector(description) && [text hasPrefix:@"<"] && [text containsString:@": 0x"]) return nil;
    return text.length ? text : nil;
}

static BOOL DPSafeBool(id object, SEL sel) {
    return DPSelectorReturns(object, sel, 'B') && ((BOOL (*)(id, SEL))objc_msgSend)(object, sel);
}

static NSString *DPDisplayURL(NSURL *url) {
    if (!url) return @"";
    NSString *host = url.host ?: @"";
    if ([host hasPrefix:@"www."]) host = [host substringFromIndex:4];
    NSString *path = url.path ?: @"";
    if ([path isEqualToString:@"/"]) path = @"";
    NSString *query = url.query.length ? [@"?" stringByAppendingString:url.query] : @"";
    NSString *joined = [NSString stringWithFormat:@"%@%@%@", host, path, query];
    return joined.length ? joined : (url.absoluteString ?: @"");
}

static NSString *DPNormalizedURLKey(NSURL *url) {
    NSURLComponents *parts = url ? [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO] : nil;
    if (!parts) return nil;
    parts.scheme = parts.scheme.lowercaseString;
    parts.host = parts.host.lowercaseString;
    if ([parts.host hasPrefix:@"www."]) parts.host = [parts.host substringFromIndex:4];
    parts.fragment = nil;
    if (!parts.path.length) parts.path = @"/";
    return parts.string;
}

NSURL *DPLittleDiaSuggestionURL(NSString *raw) {
    if (![raw isKindOfClass:NSString.class]) return nil;
    NSString *trimmed = [raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) return nil;
    NSURL *url = [NSURL URLWithString:trimmed encodingInvalidCharacters:YES];
    if (!url || !url.scheme.length) return nil;
    NSString *scheme = url.scheme.lowercaseString;
    if ([scheme isEqualToString:@"javascript"] || [scheme isEqualToString:@"vbscript"]) return nil;
    return url;
}

static BOOL DPStartsWithCI(NSString *haystack, NSString *prefix) {
    if (!haystack.length || !prefix.length || prefix.length >= haystack.length) return NO;
    return [haystack rangeOfString:prefix options:NSAnchoredSearch | NSCaseInsensitiveSearch].location == 0;
}

static NSString *DPStripSchemeAndWWW(NSString *text) {
    NSString *s = text ?: @"";
    for (NSString *prefix in @[ @"https://", @"http://" ]) {
        if ([s rangeOfString:prefix options:NSAnchoredSearch | NSCaseInsensitiveSearch].location == 0) {
            s = [s substringFromIndex:prefix.length];
            break;
        }
    }
    if ([s rangeOfString:@"www." options:NSAnchoredSearch | NSCaseInsensitiveSearch].location == 0) {
        s = [s substringFromIndex:4];
    }
    return s;
}

NSString *DPLittleDiaInlineSuffix(NSString *typed, NSString *nativeInline, NSURL *destinationURL, NSString *fillIntoEdit) {
    if (!typed.length) return nil;
    if (nativeInline.length) return nativeInline;
    if (destinationURL.host.length) {
        NSString *display = DPDisplayURL(destinationURL);
        if (DPStartsWithCI(display, typed)) return [display substringFromIndex:typed.length];
        NSString *full = DPStripSchemeAndWWW(destinationURL.absoluteString);
        if (DPStartsWithCI(full, typed)) {
            NSString *suffix = [full substringFromIndex:typed.length];
            return [suffix isEqualToString:@"/"] ? nil : suffix;
        }
    }
    NSString *strippedFill = DPStripSchemeAndWWW(fillIntoEdit);
    if (DPStartsWithCI(strippedFill, typed)) return [strippedFill substringFromIndex:typed.length];
    return nil;
}

static BOOL DPIsSearchMatch(id match, NSURL *url) {
    NSString *type = DPSafeString(match, @selector(matchType));
    if (type) {
        NSString *lower = type.lowercaseString;
        if ([lower containsString:@"search"] || [lower containsString:@"query"]) return YES;
        if ([lower containsString:@"history"] || [lower containsString:@"url"] || [lower containsString:@"navsuggest"] || [lower containsString:@"bookmark"]) return NO;
    }
    NSString *host = url.host.lowercaseString ?: @"";
    NSString *query = url.query.lowercaseString ?: @"";
    if (([host containsString:@"google."] || [host containsString:@"duckduckgo."] || [host containsString:@"bing."] || [host containsString:@"kagi."])
        && [query containsString:@"q="] && [url.path containsString:@"search"]) return YES;
    return NO;
}

NSArray<DPLittleDiaSuggestion *> *DPLittleDiaConvertMatches(NSArray *rawMatches, NSString *typed, BOOL suppressInline, NSUInteger limit) {
    if (![rawMatches isKindOfClass:NSArray.class] || !rawMatches.count || !limit) return @[];
    NSMutableArray<DPLittleDiaSuggestion *> *out = [NSMutableArray arrayWithCapacity:MIN(rawMatches.count, limit)];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (id raw in rawMatches) {
        if (out.count >= limit) break;
        id urlObj = [raw respondsToSelector:@selector(destinationUrl)] ? ((id (*)(id, SEL))objc_msgSend)(raw, @selector(destinationUrl)) : nil;
        NSURL *url = [urlObj isKindOfClass:NSURL.class] ? urlObj : DPLittleDiaSuggestionURL(DPSafeString(raw, @selector(destinationUrlSpec)));
        if (!url) continue;
        NSString *key = DPNormalizedURLKey(url) ?: url.absoluteString;
        if ([seen containsObject:key]) continue;
        [seen addObject:key];

        NSString *contents = DPSafeString(raw, @selector(contents)) ?: @"";
        NSString *desc = DPSafeString(raw, @selector(description)) ?: @"";
        NSString *fill = DPSafeString(raw, @selector(fillIntoEdit)) ?: contents;
        NSString *nativeInline = DPSafeString(raw, @selector(inlineAutocompleteText));
        BOOL isSearch = DPIsSearchMatch(raw, url);
        BOOL allowedDefault = DPSafeBool(raw, @selector(allowedToBeDefaultMatch));
        BOOL deletable = DPSafeBool(raw, @selector(deletable));

        // Chromium supplies the page title in description, even for matches it displays title-first.
        NSString *display = DPDisplayURL(url);
        NSString *primary = isSearch ? contents : desc;
        if (!primary.length) primary = display;
        NSString *secondary = isSearch ? (desc.length ? desc : @"Search") : display;

        DPLittleDiaSuggestion *item = [DPLittleDiaSuggestion new];
        item.destinationURL = url;
        item.title = primary;
        item.subtitle = [primary isEqualToString:secondary] ? @"" : secondary;
        item.fillIntoEdit = fill.length ? fill : display;
        item.isSearch = isSearch;
        item.allowedToBeDefault = allowedDefault;
        item.deletable = deletable;
        item.nativeMatch = raw;
        if (!suppressInline && allowedDefault && !isSearch) {
            item.inlineSuffix = DPLittleDiaInlineSuffix(typed, nativeInline, url, fill);
        }
        [out addObject:item];
    }
    return out;
}

#pragma mark - UI Row

@interface DPSuggestionRowView : NSView
@property (nonatomic, strong) NSImageView *icon;
@property (nonatomic, copy) NSURL *iconURL;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@property (nonatomic, strong) NSButton *deleteButton;
@property (nonatomic) NSImageView *returnHint;
@property (nonatomic) NSLayoutConstraint *deleteTrailing;
@property (nonatomic) BOOL selectedRow;
@property (nonatomic) BOOL hoveredRow;
@property (nonatomic) BOOL canDelete;
@property (nonatomic) NSInteger rowIndex;
@property (nonatomic, copy) void (^onPick)(NSInteger index);
@property (nonatomic, copy) void (^onDelete)(NSInteger index);
- (void)configureWith:(DPLittleDiaSuggestion *)item selected:(BOOL)selected index:(NSInteger)index;
@end

@implementation DPSuggestionRowView

- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.wantsLayer = YES;
    DPTrackLittleDiaHover(self);
    self.layer.cornerRadius = 10;
    self.layer.cornerCurve = kCACornerCurveContinuous;

    _icon = [NSImageView new];
    _icon.translatesAutoresizingMaskIntoConstraints = NO;
    _icon.imageScaling = NSImageScaleProportionallyUpOrDown;
    _icon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:13 weight:NSFontWeightMedium];

    _titleLabel = [NSTextField labelWithString:@""];
    _titleLabel.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    _subtitleLabel = [NSTextField labelWithString:@""];
    _subtitleLabel.font = [NSFont systemFontOfSize:11];
    _subtitleLabel.textColor = NSColor.secondaryLabelColor;
    _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    _deleteButton = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"xmark" accessibilityDescription:@"Remove suggestion"]
                                       target:self
                                       action:@selector(deleteClicked:)];
    _deleteButton.bordered = NO;
    _deleteButton.imagePosition = NSImageOnly;
    _deleteButton.contentTintColor = NSColor.tertiaryLabelColor;
    _deleteButton.toolTip = @"Remove from history (⇧⌫)";
    _deleteButton.translatesAutoresizingMaskIntoConstraints = NO;
    _deleteButton.hidden = YES;

    NSImageView *hint = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:@"return" accessibilityDescription:@"Return"]];
    hint.translatesAutoresizingMaskIntoConstraints = NO;
    hint.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:11 weight:NSFontWeightMedium];
    hint.contentTintColor = NSColor.secondaryLabelColor;
    hint.wantsLayer = YES;
    hint.layer.cornerRadius = 6;
    hint.layer.cornerCurve = kCACornerCurveContinuous;

    _returnHint = hint;
    hint.hidden = YES;
    _deleteTrailing = [_deleteButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10];

    NSStackView *labels = [NSStackView stackViewWithViews:@[_titleLabel, _subtitleLabel]];
    labels.orientation = NSUserInterfaceLayoutOrientationVertical;
    labels.alignment = NSLayoutAttributeLeading;
    labels.spacing = 1;
    labels.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSView *sub in @[ _icon, labels, _deleteButton, hint ]) [self addSubview:sub];
    [NSLayoutConstraint activateConstraints:@[
        [_icon.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
        [_icon.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_icon.widthAnchor constraintEqualToConstant:20],
        [_icon.heightAnchor constraintEqualToConstant:20],
        [_titleLabel.widthAnchor constraintEqualToAnchor:labels.widthAnchor],
        [_subtitleLabel.widthAnchor constraintEqualToAnchor:labels.widthAnchor],
        [labels.leadingAnchor constraintEqualToAnchor:_icon.trailingAnchor constant:12],
        [labels.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [labels.trailingAnchor constraintEqualToAnchor:_deleteButton.leadingAnchor constant:-6],
        _deleteTrailing,
        [_deleteButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [hint.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-10],
        [hint.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [hint.widthAnchor constraintEqualToConstant:24],
        [hint.heightAnchor constraintEqualToConstant:20],
        [_deleteButton.widthAnchor constraintEqualToConstant:18],
        [_deleteButton.heightAnchor constraintEqualToConstant:18],
    ]];
    return self;
}

- (void)deleteClicked:(id)sender {
    if (self.onDelete) self.onDelete(self.rowIndex);
}

// Chromium may cache a white or black glyph for the opposite appearance.
// Only template transparent silhouettes. Preserve colored and opaque artwork.
static NSImage *DPAdaptiveFavicon(NSImage *image) {
    if (image.isTemplate) return image;
    CGImageRef source = [image CGImageForProposedRect:NULL context:nil hints:nil];
    if (!source) return image;
    uint8_t pixels[16 * 16][4] = {0};
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixels, 16, 16, 8, 64, rgb, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(rgb);
    if (!ctx) return image;
    CGContextDrawImage(ctx, CGRectMake(0, 0, 16, 16), source);
    CGContextRelease(ctx);
    BOOL clear = NO, dark = YES, light = YES;
    for (NSUInteger i = 0; i < 16 * 16; i++) {
        uint8_t *p = pixels[i];
        if (p[3] < 16) { clear = YES; continue; }
        int low = MIN(MIN(p[0], p[1]), p[2]), high = MAX(MAX(p[0], p[1]), p[2]);
        if (high - low > 8) return image;
        dark &= high <= p[3] / 4;
        light &= low >= p[3] * 3 / 4;
        if (!dark && !light) return image;
    }
    if (!clear || (dark && light)) return image;
    NSImage *glyph = [image copy];
    glyph.template = YES;
    return glyph;
}

static NSImage *DPSuggestionIcon(BOOL isSearch) {
    static NSImage *globe, *search;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        globe = [NSImage imageWithSystemSymbolName:@"globe" accessibilityDescription:nil];
        search = [NSImage imageWithSystemSymbolName:@"magnifyingglass" accessibilityDescription:nil];
    });
    return isSearch ? search : globe;
}

- (void)configureWith:(DPLittleDiaSuggestion *)item selected:(BOOL)selected index:(NSInteger)index {
    self.rowIndex = index;
    self.selectedRow = selected;
    self.canDelete = item.deletable;
    if (item.isSearch || ![self.iconURL isEqual:item.destinationURL]) {
        self.iconURL = nil;
        self.icon.image = DPSuggestionIcon(item.isSearch);
        self.icon.contentTintColor = NSColor.secondaryLabelColor;
    }
    self.titleLabel.stringValue = item.title ?: @"";
    self.subtitleLabel.stringValue = item.subtitle ?: @"";
    self.subtitleLabel.hidden = !item.subtitle.length;
    [self refreshAppearance];
}

- (void)resetContent {
    self.iconURL = nil;
    self.selectedRow = NO;
    self.hoveredRow = NO;
    self.canDelete = NO;
    self.icon.image = nil;
    self.titleLabel.stringValue = @"";
    self.subtitleLabel.stringValue = @"";
    self.subtitleLabel.hidden = YES;
    self.deleteButton.hidden = YES;
    if (self.layer.backgroundColor) {
        DPWithoutAnimation(^{ self.layer.backgroundColor = nil; });
    }
}

- (void)refreshAppearance {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        DPWithoutAnimation(^{
            self.returnHint.layer.backgroundColor = [NSColor.secondaryLabelColor colorWithAlphaComponent:0.10].CGColor;
            CGFloat alpha = self.selectedRow ? 0.13 : (self.hoveredRow ? 0.06 : 0.0);
            self.layer.backgroundColor = alpha > 0 ? [NSColor.labelColor colorWithAlphaComponent:alpha].CGColor : nil;
        });
    }];
    self.returnHint.hidden = !self.selectedRow;
    self.deleteTrailing.constant = self.selectedRow ? -40 : -10;
    self.deleteButton.hidden = !(self.canDelete && self.hoveredRow);
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self refreshAppearance];
}

- (void)mouseEntered:(NSEvent *)event { self.hoveredRow = YES; [self refreshAppearance]; }
- (void)mouseExited:(NSEvent *)event { self.hoveredRow = NO; [self refreshAppearance]; }

- (void)mouseDown:(NSEvent *)event {
    if (self.onPick) self.onPick(self.rowIndex);
}

@end

#pragma mark - Suggestions List View

@interface DPSuggestionList : NSView
@end

@implementation DPSuggestionList
- (BOOL)isFlipped { return YES; }
@end

@interface DPLittleDiaSuggestionsView ()
@property (nonatomic, strong) NSBox *divider;
@property (nonatomic, strong) NSScrollView *scroll;
@property (nonatomic, strong) NSMutableArray<DPSuggestionRowView *> *rows;
@end

@implementation DPLittleDiaSuggestionsView

- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.wantsLayer = YES;
    _divider = [NSBox new];
    _divider.boxType = NSBoxSeparator;
    [self addSubview:_divider];
    _scroll = [NSScrollView new];
    _scroll.drawsBackground = NO;
    _scroll.hasVerticalScroller = YES;
    _scroll.autohidesScrollers = YES;
    _scroll.scrollerStyle = NSScrollerStyleOverlay;
    _scroll.verticalLineScroll = DPSuggestionRowHeight;
    _scroll.documentView = [DPSuggestionList new];
    [self addSubview:_scroll];
    _rows = [NSMutableArray array];
    _selectedIndex = -1;
    return self;
}

- (BOOL)isFlipped { return YES; }

- (CGFloat)preferredHeight {
    if (!self.items.count) return 0;
    return 1 + DPSuggestionVerticalPad * 2 + MIN(self.items.count, DPVisibleSuggestions) * DPSuggestionRowHeight;
}

- (void)setItems:(NSArray<DPLittleDiaSuggestion *> *)items {
    _items = [items copy] ?: @[];
    self.hidden = _items.count == 0;
    while (self.rows.count < _items.count) {
        DPSuggestionRowView *row = [DPSuggestionRowView new];
        __weak typeof(self) weak = self;
        row.onPick = ^(NSInteger idx) { if (weak.onPick) weak.onPick(idx); };
        row.onDelete = ^(NSInteger idx) { if (weak.onDelete) weak.onDelete(idx); };
        [self.scroll.documentView addSubview:row];
        [self.rows addObject:row];
    }
    for (NSUInteger i = 0; i < self.rows.count; i++) {
        BOOL used = i < _items.count;
        self.rows[i].hidden = !used;
        if (!used && self.rows[i].icon.image) [self.rows[i] resetContent];
        if (used) [self.rows[i] configureWith:_items[i] selected:((NSInteger)i == _selectedIndex) index:(NSInteger)i];
    }
    self.needsLayout = YES;
    if (_selectedIndex < 0) [self.scroll.documentView scrollPoint:NSZeroPoint];
}

- (void)setSelectedIndex:(NSInteger)selectedIndex {
    if (_selectedIndex == selectedIndex) return;
    _selectedIndex = selectedIndex;
    for (NSUInteger i = 0; i < self.items.count; i++) {
        DPSuggestionRowView *row = self.rows[i];
        row.selectedRow = (NSInteger)i == selectedIndex;
        [row refreshAppearance];
        if (row.selectedRow) [row scrollRectToVisible:row.bounds];
    }
    if (selectedIndex < 0) [self.scroll.documentView scrollPoint:NSZeroPoint];
}

- (void)layout {
    [super layout];
    CGFloat w = NSWidth(self.bounds);
    self.divider.frame = NSMakeRect(12, 0, MAX(0, w - 24), 1);
    self.scroll.frame = NSMakeRect(0, 1 + DPSuggestionVerticalPad, w, MAX(0, NSHeight(self.bounds) - 1 - 2 * DPSuggestionVerticalPad));
    self.scroll.documentView.frame = NSMakeRect(0, 0, w, self.items.count * DPSuggestionRowHeight);
    for (NSUInteger i = 0; i < self.items.count; i++)
        self.rows[i].frame = NSMakeRect(6, i * DPSuggestionRowHeight, MAX(0, w - 12), DPSuggestionRowHeight);
}

- (void)loadIconsFromBrowser:(id)browser {
    SEL lookup = @selector(favicon:iconTypes:sizeInPixels:fallbackToHost:completion:);
    id context = [browser respondsToSelector:@selector(context)] ? ((id (*)(id, SEL))objc_msgSend)(browser, @selector(context)) : nil;
    if (![context respondsToSelector:lookup]) return;
    [self.items enumerateObjectsUsingBlock:^(DPLittleDiaSuggestion *item, NSUInteger index, BOOL *stop) {
        if (item.isSearch) return;
        __weak DPSuggestionRowView *row = self.rows[index];
        NSURL *url = item.destinationURL;
        if (!url || row.iconURL) return;
        row.iconURL = url;
        void (^loaded)(NSImage *) = ^(NSImage *image) {
            if (![row.iconURL isEqual:url]) return;
            if (!image) { row.iconURL = nil; return; }
            NSImage *icon = DPAdaptiveFavicon(image);
            row.icon.contentTintColor = icon.isTemplate ? NSColor.labelColor : nil;
            row.icon.image = icon;
        };
        // ArcFaviconTypeFavicon, fetched from this profile's existing Chromium favicon store.
        ((void (*)(id, SEL, NSURL *, NSInteger, NSInteger, BOOL, id))objc_msgSend)(context, lookup, url, 1, 40, YES, loaded);
    }];
}

@end

#pragma mark - Controller

@interface DPLittleDiaSuggestionsController ()
@property (nonatomic, strong, readwrite) DPLittleDiaSuggestionsView *view;
@property (nonatomic, copy, readwrite) NSString *userInput;
@property (nonatomic, copy, readwrite) NSString *inlineSuffix;
@property (nonatomic) NSUInteger requestID;
@property (nonatomic) BOOL sessionActive;
@property (nonatomic) BOOL startFresh;
@property (nonatomic) BOOL suppressInline;
@property (nonatomic) BOOL updatingField;
@property (nonatomic) BOOL preserveSuppressOnce;
@end

@implementation DPLittleDiaSuggestionsController

- (instancetype)init {
    if (!(self = [super init])) return nil;
    _view = [DPLittleDiaSuggestionsView new];
    _view.hidden = YES;
    __weak typeof(self) weak = self;
    _view.onPick = ^(NSInteger index) { [weak pickItemAtIndex:index]; };
    _view.onDelete = ^(NSInteger index) { [weak deleteItemAtIndex:index]; };
    return self;
}

- (NSArray<DPLittleDiaSuggestion *> *)items { return self.view.items; }
// Inline completion highlights the default row without committing a keyboard selection.
- (NSInteger)selectedIndex { return self.inlineSuffix.length ? -1 : self.view.selectedIndex; }

- (void)setInlineSuffix:(NSString *)suffix {
    if (_inlineSuffix.length || suffix.length) self.view.selectedIndex = suffix.length ? 0 : -1;
    _inlineSuffix = [suffix copy];
}

- (BOOL)hasInlineCompletion {
    return self.inlineSuffix.length > 0 && self.items.count > 0;
}

- (void)resetSession:(BOOL)active {
    self.requestID++;
    self.sessionActive = active;
    self.startFresh = YES;
    self.suppressInline = NO;
    self.preserveSuppressOnce = NO;
    self.view.selectedIndex = -1;
    self.userInput = @"";
    self.inlineSuffix = nil;
    self.view.items = @[];
    if (self.onLayoutChange) self.onLayoutChange();
}

- (void)beginSession { [self resetSession:YES]; }

- (void)endSession { [self resetSession:NO]; }

- (NSTextView *)activeEditor {
    NSTextField *field = self.field;
    NSText *editor = field.currentEditor;
    return [editor isKindOfClass:NSTextView.class] ? (NSTextView *)editor : nil;
}

- (void)applyInlineSuffix:(NSString *)suffix forTyped:(NSString *)typed {
    NSTextField *field = self.field;
    if (!field || !suffix.length || self.selectedIndex >= 0 || self.suppressInline) {
        self.inlineSuffix = nil;
        return;
    }
    NSTextView *editor = [self activeEditor];
    if (editor && NSMaxRange(editor.selectedRange) < editor.string.length) {
        self.inlineSuffix = nil;
        return;
    }
    NSString *combined = [typed stringByAppendingString:suffix];
    if ([self.inlineSuffix isEqualToString:suffix] && [field.stringValue isEqualToString:combined]) return;
    self.inlineSuffix = suffix;
    self.updatingField = YES;
    field.stringValue = combined;
    if (editor) {
        [editor setSelectedRange:NSMakeRange(typed.length, suffix.length)];
    }
    self.updatingField = NO;
}

- (void)textDidChange {
    if (self.updatingField || !self.sessionActive) return;
    NSString *current = self.field.stringValue ?: @"";
    NSString *trimmed = [current stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    self.view.selectedIndex = -1;
    self.userInput = current;
    self.inlineSuffix = nil;
    self.suppressInline = self.preserveSuppressOnce;
    self.preserveSuppressOnce = NO;

    [self queryProviderForText:trimmed];
}

- (void)queryProviderForText:(NSString *)query {
    NSUInteger reqID = ++self.requestID;
    id browser = query.length && self.browserProvider ? self.browserProvider() : nil;
    SEL sel = @selector(autocomplete:cursorPosition:preventInlineAutocomplete:startFresh:keyword:error:completion:);
    if (![browser respondsToSelector:sel]) {
        self.view.items = @[];
        if (self.onLayoutChange) self.onLayoutChange();
        return;
    }
    BOOL preventInline = self.suppressInline;
    BOOL fresh = self.startFresh;
    self.startFresh = NO;
    NSError *error = nil;
    __weak typeof(self) weak = self;
    __weak id weakBrowser = browser;
    void (^completion)(id, BOOL) = ^(id result, BOOL isDone) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DPLittleDiaSuggestionsController *selfRef = weak;
            if (!selfRef || !selfRef.sessionActive || selfRef.requestID != reqID) return;
            NSArray *raw = [result respondsToSelector:@selector(combinedMatches)] ? ((id (*)(id, SEL))objc_msgSend)(result, @selector(combinedMatches)) : nil;
            NSArray<DPLittleDiaSuggestion *> *converted = DPLittleDiaConvertMatches(raw, query, selfRef.suppressInline, DPMaxSuggestions);
            selfRef.view.items = converted;
            [selfRef.view loadIconsFromBrowser:weakBrowser];
            DPLittleDiaSuggestion *first = converted.firstObject;
            if (first && first.allowedToBeDefault && first.inlineSuffix.length && !selfRef.suppressInline && selfRef.selectedIndex < 0) {
                [selfRef applyInlineSuffix:first.inlineSuffix forTyped:selfRef.userInput];
            } else if (selfRef.inlineSuffix.length) {
                selfRef.inlineSuffix = nil;
                [selfRef showTextInField:selfRef.userInput];
            }
            if (selfRef.onLayoutChange) selfRef.onLayoutChange();
        });
    };
    int cursor = (int)MIN(query.length, (NSUInteger)INT_MAX);
    BOOL ok = ((BOOL (*)(id, SEL, NSString *, int, BOOL, BOOL, NSString *, NSError **, void (^)(id, BOOL)))objc_msgSend)(
        browser, sel, query, cursor, preventInline, fresh, @"", &error, completion);
    if (!ok) {
        self.view.items = @[];
        if (self.onLayoutChange) self.onLayoutChange();
    }
}

- (void)showTextInField:(NSString *)text {
    NSTextField *field = self.field;
    if (!field) return;
    self.updatingField = YES;
    field.stringValue = text ?: @"";
    NSTextView *editor = [self activeEditor];
    [editor setSelectedRange:NSMakeRange(field.stringValue.length, 0)];
    self.updatingField = NO;
}

- (void)moveSelection:(NSInteger)delta {
    NSInteger count = (NSInteger)self.items.count;
    if (!count) return;
    NSInteger next = self.view.selectedIndex + delta;
    if (next < -1) next = count - 1;
    else if (next >= count) next = -1;
    self.requestID++; // Later results must not replace a keyboard selection.
    [self selectRow:next];
}

- (void)selectRow:(NSInteger)index {
    self.inlineSuffix = nil;
    self.view.selectedIndex = index;
    if (index < 0) {
        self.suppressInline = YES;
        [self showTextInField:self.userInput];
    } else {
        DPLittleDiaSuggestion *item = self.items[(NSUInteger)index];
        [self showTextInField:item.fillIntoEdit.length ? item.fillIntoEdit : item.title];
    }
}

- (BOOL)acceptCompletion {
    if (self.selectedIndex < 0 && !self.inlineSuffix.length) return NO;
    self.requestID++;
    self.userInput = self.field.stringValue;
    [self selectRow:-1];
    return YES;
}

- (BOOL)deleteItemAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.items.count) return NO;
    DPLittleDiaSuggestion *item = self.items[(NSUInteger)index];
    if (!item.deletable || !item.nativeMatch) return NO;
    id browser = self.browserProvider ? self.browserProvider() : nil;
    SEL delSel = @selector(deleteAutocompleteMatch:);
    if (![browser respondsToSelector:delSel]) return NO;
    self.requestID++; // Ignore pending results that still contain this match.
    NSInteger selected = self.view.selectedIndex;
    ((void (*)(id, SEL, id))objc_msgSend)(browser, delSel, item.nativeMatch);
    NSMutableArray *remaining = [self.items mutableCopy];
    [remaining removeObjectAtIndex:(NSUInteger)index];
    self.view.items = remaining;
    if (selected == index) {
        [self selectRow:self.inlineSuffix.length ? -1 : MIN(index, (NSInteger)remaining.count - 1)];
    } else if (selected > index) {
        self.view.selectedIndex = selected - 1;
    }
    [self.view loadIconsFromBrowser:browser];
    if (self.onLayoutChange) self.onLayoutChange();
    return YES;
}

- (BOOL)deleteSelectedMatch {
    return [self deleteItemAtIndex:self.selectedIndex];
}

- (BOOL)handleCommand:(SEL)command {
    if (command == @selector(moveDown:) || command == @selector(moveDownAndModifySelection:)) {
        if (!self.items.count) return NO;
        [self moveSelection:1];
        return YES;
    }
    if (command == @selector(moveUp:) || command == @selector(moveUpAndModifySelection:)) {
        if (!self.items.count) return NO;
        [self moveSelection:-1];
        return YES;
    }
    if (command == @selector(insertTab:) || (command == @selector(moveRight:) && self.inlineSuffix.length))
        return [self acceptCompletion];
    BOOL deleting = command == @selector(deleteBackward:) || command == @selector(deleteForward:)
        || command == @selector(deleteWordBackward:) || command == @selector(deleteToBeginningOfLine:);
    if (deleting && (NSEvent.modifierFlags & NSEventModifierFlagShift) && [self deleteSelectedMatch]) return YES;
    if (deleting || command == @selector(moveLeft:) || command == @selector(moveToBeginningOfLine:)) {
        self.suppressInline = YES;
        self.preserveSuppressOnce = YES;
        self.inlineSuffix = nil;
        return NO;
    }
    return NO;
}

- (NSURL *)resolveSubmission {
    if (self.selectedIndex >= 0 && self.selectedIndex < (NSInteger)self.items.count) {
        DPLittleDiaSuggestion *picked = self.items[(NSUInteger)self.selectedIndex];
        return picked.destinationURL;
    }
    if (self.hasInlineCompletion && self.items.firstObject.allowedToBeDefault && self.items.firstObject.destinationURL) {
        DPLittleDiaSuggestion *top = self.items.firstObject;
        return top.destinationURL;
    }
    NSString *typed = [self.field.stringValue ?: @"" stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!typed.length) return nil;
    NSURL *typedURL = DPAddressURL(typed);
    if (typedURL) return typedURL;
    id browser = self.browserProvider ? self.browserProvider() : nil;
    return DPLittleDiaSearchURLForBrowser(typed, browser);
}

- (void)pickItemAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.items.count) return;
    self.view.selectedIndex = index;
    DPLittleDiaSuggestion *picked = self.items[(NSUInteger)index];
    if (self.onSubmitURL) self.onSubmitURL(picked.destinationURL);
}

@end
