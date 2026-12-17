#import "Patches/CommandBar/CommandBarOverlay.h"

// The address bar as Arc's address card: a click on Toolbar in Sidebar's address field opens it over the field instead of in
// the chosen position, wider than the field and out over the page, with a card's shadow and corners and nothing behind it.
// ⌘L itself, its menu item and every other way in open Dia's own bar where it always opens, as without the tweak.

@interface DPCommandBarOverlay (DPCardFrame)
- (NSRect)frameForPanelSize:(NSSize)size;  // CommandBar.m: where the panel goes, the card's rect while it's one.
@end

static char DPCardAskKey, DPCardFieldKey, DPCardRadiusKey, DPCardFitKey, DPCardAddressKey, DPCardIconKey;
// Toolbar in Sidebar's .install sets these: the field's rect, the sidebar's standard radius, and the active tab's address and
// favicon.
NSRect (*DPCardFieldRect)(NSWindow *window);
CGFloat (*DPCardRadius)(NSWindow *window);
NSString *(*DPCardURL)(NSWindow *window);
NSImage *(*DPCardFavicon)(NSWindow *window);
// The default search engine's URL template, from Search Engine Name in Chat Toggle's browser tracking; nil reads as Google.
NSString *(*DPCardSearchTemplate)(NSWindow *window);
const CGFloat DPCardFallbackRadius = 10;

CGFloat DPCardRadiusFor(NSWindow *window) {
    CGFloat radius = DPCardRadius && window ? DPCardRadius(window) : 0;
    return radius > 0 ? radius : DPCardFallbackRadius;
}

static NSRect DPFieldInWindow(NSWindow *window) { return DPCardFieldRect && window ? DPCardFieldRect(window) : NSZeroRect; }

// The field asks just before it sends ⌘L's command; the next bar to open in that window takes the ask, if it opens within
// DPCardAskWindow. One that doesn't (Dia didn't open one) leaves none behind for a later ⌘L.
const NSTimeInterval DPCardAskWindow = 1;
void DPAskForCard(NSWindow *window) { if (window) DPSet(window, &DPCardAskKey, NSDate.date); }
static BOOL DPTakeCardAsk(NSWindow *window) {
    NSDate *asked = DPGet(window, &DPCardAskKey);
    DPSet(window, &DPCardAskKey, nil);
    return asked && -asked.timeIntervalSinceNow <= DPCardAskWindow;
}

// Decided when the bar opens, so the card doesn't jump to the middle if the floating sidebar slides away under it, and a bar
// that opened in the middle stays there.
static NSRect DPCardField(DPCommandBarOverlay *overlay) {
    if (!DPIsKind(overlay.page, DPDiaPopover) || !overlay.host) return NSZeroRect;
    NSValue *field = DPGet(overlay, &DPCardFieldKey);
    if (!field) {
        field = [NSValue valueWithRect:DPTakeCardAsk(overlay.host) ? DPFieldInWindow(overlay.host) : NSZeroRect];
        DPSet(overlay, &DPCardFieldKey, field);
    } else if (!NSIsEmptyRect(field.rectValue)) {
        NSRect live = DPFieldInWindow(overlay.host);
        if (!NSIsEmptyRect(live)) DPSet(overlay, &DPCardFieldKey, field = [NSValue valueWithRect:live]);
    }
    return field.rectValue;
}

BOOL DPAnchoredBar(DPCommandBarOverlay *overlay) { return !NSIsEmptyRect(DPCardField(overlay)); }

// In the overlay's flipped space: the field's top-left, 2 pt to its left, at least 420 wide and 200 wider than the field,
// ending 12 pt inside the window, but always covering the field. Wider still for an address that needs it (fit), as in Arc,
// up to DPCardMaxWidth, 32 pt less than the window and 16 pt inside it; past that the one line is clipped (DPCardSingleLine).
const CGFloat DPCardMaxWidth = 700;
NSRect DPCardRect(NSRect field, NSRect bounds, CGFloat height, CGFloat fit) {
    CGFloat x = NSMinX(field) - 2, width = MAX(NSWidth(field) + 200, 420);
    width = MAX(MIN(width, NSMaxX(bounds) - 12 - x), NSWidth(field) + 4);
    CGFloat most = MIN(MIN(DPCardMaxWidth, NSWidth(bounds) - 32), NSMaxX(bounds) - 16 - x);
    if (fit > width) width = MAX(MIN(fit, most), width);
    return NSMakeRect(round(x), round(NSMinY(field)), round(width), height);
}

BOOL DPCardFrame(DPCommandBarOverlay *overlay, NSSize size, NSRect *frame) {
    NSRect field = DPCardField(overlay);
    if (NSIsEmptyRect(field)) return NO;
    *frame = DPCardRect([overlay convertRect:field fromView:nil], overlay.bounds, size.height, [DPGet(overlay, &DPCardFitKey) doubleValue]);
    return YES;
}

// The panel width that shows string on one line: the text, the text view's padding, and what sits beside the text view in
// the panel (Dia's icon on the left, its margin on the right). 0 when the bar isn't laid out as expected.
CGFloat DPCardWidthFor(NSView *panel, NSTextView *text, NSString *string) {
    NSView *box = text.enclosingScrollView ?: text;
    NSFont *font = text.font;
    if (!panel || !font || !string.length || ![box isDescendantOf:panel] || NSWidth(box.bounds) <= 0) return 0;
    CGFloat beside = NSWidth(panel.bounds) - NSWidth([panel convertRect:box.bounds fromView:box]);
    CGFloat padding = 2 * (text.textContainer.lineFragmentPadding + text.textContainerInset.width);
    return beside < 0 ? 0 : ceil([string sizeWithAttributes:@{NSFontAttributeName: font}].width + padding + beside + 2);
}

// The address the card shows: the page's whole URL, scheme and all. Nil for a new or blank tab, which keeps Dia's text.
NSString *DPCardAddress(NSString *url) {
    NSURLComponents *parts = [url isKindOfClass:NSString.class] && url.length ? [NSURLComponents componentsWithString:url] : nil;
    NSString *scheme = parts.scheme.lowercaseString, *host = parts.host.lowercaseString;
    if (!scheme.length || [scheme isEqualToString:@"about"] || [scheme isEqualToString:@"data"]) return nil;
    if ([host isEqualToString:@"newtab"] && ![scheme hasPrefix:@"http"]) return nil;
    return url;
}

static NSString *DPBareHost(NSString *host) {
    host = host.lowercaseString;
    return [host hasPrefix:@"www."] ? [host substringFromIndex:4] : host;
}

static NSString *DPTrimmedPath(NSString *path) {
    while ([path hasSuffix:@"/"]) path = [path substringToIndex:path.length - 1];
    return path ?: @"";
}

// Whether url is a results page of the search engine whose URL template (Chromium's, with {searchTerms}) is given, or
// Google's when there is none: same host (any Google domain for Google), same path, and the search terms filled in.
BOOL DPCardIsSearch(NSString *url, NSString *engine) {
    NSURLComponents *page = DPCardAddress(url) ? [NSURLComponents componentsWithString:url] : nil;
    if (!page.host.length) return NO;
    if (![engine isKindOfClass:NSString.class] || ![engine containsString:@"{searchTerms}"]) engine = @"{google:baseURL}search?q={searchTerms}";
    BOOL google = [engine hasPrefix:@"{google:baseURL}"];
    engine = [engine stringByReplacingOccurrencesOfString:@"{google:baseURL}" withString:@"https://www.google.com/"];
    engine = [engine stringByReplacingOccurrencesOfString:@"{searchTerms}" withString:@"DPSEARCHTERMS"];
    static NSRegularExpression *rest;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ rest = [NSRegularExpression regularExpressionWithPattern:@"\\{[^}]*\\}" options:0 error:nil]; });
    engine = [rest stringByReplacingMatchesInString:engine options:0 range:NSMakeRange(0, engine.length) withTemplate:@""];
    NSURLComponents *search = [NSURLComponents componentsWithString:engine];
    NSString *pageHost = DPBareHost(page.host), *searchHost = DPBareHost(search.host);
    if (!searchHost.length) return NO;
    BOOL sameHost = google ? [pageHost hasPrefix:@"google."] : [pageHost isEqualToString:searchHost];
    if (!sameHost) return NO;
    NSString *key = nil;
    for (NSURLQueryItem *item in search.queryItems)
        if ([item.value containsString:@"DPSEARCHTERMS"]) key = item.name;
    if (!key) {  // Terms in the path, as in /search/{searchTerms}.
        NSRange terms = [search.path rangeOfString:@"DPSEARCHTERMS"];
        NSString *prefix = terms.location == NSNotFound ? nil : [search.path substringToIndex:terms.location];
        return prefix.length && [page.path hasPrefix:prefix] && page.path.length > prefix.length;
    }
    if (![DPTrimmedPath(page.path) isEqualToString:DPTrimmedPath(search.path)]) return NO;
    for (NSURLQueryItem *item in page.queryItems)
        if ([item.name isEqualToString:key] && item.value.length) return YES;
    return NO;
}

// The icon beside the address: the tab's favicon, a globe without one, and Dia's own magnifying glass for a search or a new tab.
DPCardIconKind DPCardIconFor(NSString *url, BOOL hasFavicon, NSString *engine) {
    if (!DPCardAddress(url) || DPCardIsSearch(url, engine)) return DPCardIconDia;
    return hasFavicon ? DPCardIconFavicon : DPCardIconGlobe;
}

static NSImageView *DPCardIconView(NSView *panel) {
    NSView *box = DPFindView(panel, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaCommandBarIcon); });
    return (NSImageView *)DPFindView(box, ^BOOL(NSView *view) { return [view isKindOfClass:NSImageView.class]; });
}

// Dia's image view sizes its magnifying glass to itself; a favicon is drawn at that size too, whatever its own.
static NSImage *DPCardIconImage(DPCardIconKind kind, NSImage *favicon, NSSize size) {
    if (kind == DPCardIconGlobe) return [NSImage imageWithSystemSymbolName:@"globe" accessibilityDescription:@"Website"];
    if (kind != DPCardIconFavicon || !favicon) return nil;
    CGFloat side = MAX(MIN(MIN(size.width, size.height), 16), 1);
    NSImage *image = [NSImage imageWithSize:NSMakeSize(side, side) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        [favicon drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
        return YES;
    }];
    image.accessibilityDescription = @"Website";
    return image;
}

// Gives the image view back what Dia had in it, unless Dia has put something new there since.
static void DPRestoreCardIcon(DPCommandBarOverlay *overlay) {
    NSArray *was = DPGet(overlay, &DPCardIconKey);
    DPSet(overlay, &DPCardIconKey, nil);
    NSImageView *view = [was.firstObject nonretainedObjectValue];
    if (was.count == 3 && view.image == was[1]) view.image = was[2] == NSNull.null ? nil : was[2];
}

static void DPShowCardIcon(DPCommandBarOverlay *overlay, NSString *url) {
    NSImageView *view = DPCardIconView(overlay.panel);
    NSImage *favicon = DPCardFavicon ? DPCardFavicon(overlay.host) : nil;
    NSString *engine = DPCardSearchTemplate ? DPCardSearchTemplate(overlay.host) : nil;
    NSImage *image = view ? DPCardIconImage(DPCardIconFor(url, favicon != nil, engine), favicon, view.bounds.size) : nil;
    if (!image) return;
    DPRestoreCardIcon(overlay);
    DPSet(overlay, &DPCardIconKey, @[ [NSValue valueWithNonretainedObject:view], image, view.image ?: NSNull.null ]);
    view.image = image;
}

// The card's text is one line, as Arc's and the sidebar field's are: the text container stops tracking the text view's width and
// the text view grows sideways in its scroll view, so a long address runs on past the card's edge (clipped there, scrolled to
// its start) and typing or moving the caret scrolls it sideways, as in any single-line address field. What Dia had comes back
// when the card closes. A text view outside a scroll view, or without a container, is left as Dia has it.
static char DPCardLineKey;
@interface DPCardLine : NSObject
@property (nonatomic, weak) NSTextView *text;
@property (nonatomic) BOOL tracks, resizable;
@property (nonatomic) NSSize container, minSize, maxSize;
@property (nonatomic) NSLineBreakMode lineBreak;
@end
@implementation DPCardLine
@end

// At least as wide as the card shows it, so a click past the text's end still lands in it.
static void DPCardFillLine(NSTextView *text) {
    NSClipView *clip = text.enclosingScrollView.contentView;
    if (!clip || !text.horizontallyResizable) return;
    text.minSize = NSMakeSize(NSWidth(clip.bounds), text.minSize.height);
    [text sizeToFit];
    // TextKit 2 sizes the text view at its next layout pass; the card wants the line's width now.
    NSTextLayoutManager *modern = text.textLayoutManager;
    CGFloat used = 0;
    if (modern) {
        [modern ensureLayoutForRange:modern.documentRange];
        used = NSMaxX(modern.usageBoundsForTextContainer);
    } else if (text.layoutManager) {
        used = NSMaxX([text.layoutManager usedRectForTextContainer:text.textContainer]);
    }
    CGFloat width = MIN(MAX(ceil(used + 2 * text.textContainerInset.width), text.minSize.width), text.maxSize.width);
    if (NSWidth(text.frame) != width) [text setFrameSize:NSMakeSize(width, NSHeight(text.frame))];
}

static void DPCardSingleLine(DPCommandBarOverlay *overlay, NSTextView *text) {
    NSTextContainer *container = text.textContainer;
    NSClipView *clip = text.enclosingScrollView.contentView;
    if (!container || !clip || text.superview != clip || DPGet(overlay, &DPCardLineKey)) return;
    DPCardLine *was = [DPCardLine new];
    was.text = text;
    was.tracks = container.widthTracksTextView;
    was.resizable = text.horizontallyResizable;
    was.container = container.size;
    was.minSize = text.minSize;
    was.maxSize = text.maxSize;
    was.lineBreak = container.lineBreakMode;
    DPSet(overlay, &DPCardLineKey, was);
    const CGFloat wide = 1e7;
    container.widthTracksTextView = NO;
    container.lineBreakMode = NSLineBreakByClipping;
    container.size = NSMakeSize(wide, container.size.height);
    text.maxSize = NSMakeSize(wide, MAX(text.maxSize.height, text.minSize.height));
    text.horizontallyResizable = YES;
    DPCardFillLine(text);
    for (NSView *view = text; view && view != overlay.panel; view = view.superview) {
        view.needsLayout = YES;
        [view invalidateIntrinsicContentSize];
    }
}

static void DPCardRestoreLine(DPCommandBarOverlay *overlay) {
    DPCardLine *was = DPGet(overlay, &DPCardLineKey);
    DPSet(overlay, &DPCardLineKey, nil);
    NSTextView *text = was.text;
    NSTextContainer *container = text.textContainer;
    if (!container) return;
    NSClipView *clip = text.enclosingScrollView.contentView;
    text.horizontallyResizable = was.resizable;
    text.minSize = was.minSize;
    text.maxSize = was.maxSize;
    if (clip && text.superview == clip) {
        [clip scrollToPoint:NSMakePoint(0, NSMinY(clip.bounds))];
        [text.enclosingScrollView reflectScrolledClipView:clip];
        if (!was.resizable) [text setFrameSize:NSMakeSize(NSWidth(clip.bounds), NSHeight(text.frame))];
    }
    container.lineBreakMode = was.lineBreak;
    container.size = was.container;
    container.widthTracksTextView = was.tracks;
    if (was.tracks) container.size = NSMakeSize(NSWidth(text.bounds) - 2 * text.textContainerInset.width, container.size.height);
    text.needsLayout = YES;
}

// As in Arc, the field's card opens on the page's whole address, selected, wide enough to read, with the page's icon. Dia's prefilled
// text is swapped in place without telling Dia (as its own programmatic changes are), so its suggestions and its Enter stay
// as they were for that text; the first edit hands the bar back to Dia. Only a bar still showing Dia's prefilled, selected text.
void DPCardShowAddress(DPCommandBarOverlay *overlay) {
    NSTextView *text = DPAnchoredBar(overlay) ? DPBarText(overlay) : nil;
    if (text) DPCardSingleLine(overlay, text);
    NSString *address = DPCardAddress(DPCardURL && overlay.host ? DPCardURL(overlay.host) : nil), *shown = text.string;
    if (!address || DPGet(overlay, &DPCardAddressKey) || !shown.length || text.hasMarkedText) return;
    if (!NSEqualRanges(text.selectedRange, NSMakeRange(0, shown.length))) return;  // Already edited, or not Dia's prefill.
    CGFloat fit = DPCardWidthFor(overlay.panel, text, address);
    if (fit > 0) {
        DPSet(overlay, &DPCardFitKey, @(fit));
        NSRect target = [overlay frameForPanelSize:overlay.panel.frame.size];
        if (!NSEqualRects(overlay.panel.frame, target)) overlay.panel.frame = target;
        [overlay.panel layoutSubtreeIfNeeded];
        if (DPGet(overlay, &DPCardLineKey)) DPCardFillLine(text);
    }
    DPSet(overlay, &DPCardAddressKey, address);
    if (![shown isEqualToString:address]) {
        NSView *box = text.superview;
        while (box && !DPIsKind(box, DPDiaCommandBarText)) box = box.superview;
        BOOL *programmatic = box ? DPDiaIvar(box, "isProgrammaticTextChange", sizeof(BOOL)) : NULL;
        BOOL was = programmatic ? *programmatic : NO;
        if (programmatic) *programmatic = YES;
        text.string = address;
        if (programmatic) *programmatic = was;
        box.needsLayout = YES;
    }
    if (DPGet(overlay, &DPCardLineKey)) DPCardFillLine(text);
    [text setSelectedRange:NSMakeRange(0, text.string.length)];
    [text scrollRangeToVisible:NSMakeRange(0, 0)];
    DPShowCardIcon(overlay, address);
}

// The bar's text changed: once it's no longer the address the card put there, the icon is Dia's again.
void DPCardTextChanged(DPCommandBarOverlay *overlay) {
    NSString *address = DPGet(overlay, &DPCardAddressKey);
    if (DPGet(overlay, &DPCardLineKey)) DPCardFillLine(DPBarText(overlay));
    if (!address || [DPBarText(overlay).string isEqualToString:address]) return;
    DPRestoreCardIcon(overlay);
}

void DPCardForget(DPCommandBarOverlay *overlay) {
    DPCardRestoreLine(overlay);
    DPRestoreCardIcon(overlay);
    DPSet(overlay, &DPCardAddressKey, nil);
    DPSet(overlay, &DPCardFitKey, nil);
}

// The panel and the views as wide as it take the sidebar's standard corners, as its tiles and field have; what they had comes
// back when the bar closes.
static void DPRound(NSView *view, BOOL card, BOOL clip, CGFloat radius) {
    NSArray *was = DPGet(view, &DPCardRadiusKey);
    if (card == (was != nil)) return;
    view.wantsLayer = YES;
    CALayer *layer = view.layer;
    if (card) {
        DPSet(view, &DPCardRadiusKey, @[ @(layer.cornerRadius), @(layer.masksToBounds), layer.cornerCurve ?: kCACornerCurveCircular ]);
        layer.cornerRadius = radius;
        layer.cornerCurve = kCACornerCurveContinuous;
        if (clip) layer.masksToBounds = YES;
        return;
    }
    DPSet(view, &DPCardRadiusKey, nil);
    layer.cornerRadius = [was[0] doubleValue];
    layer.masksToBounds = [was[1] boolValue];
    layer.cornerCurve = was[2];
}

// The card's text in the sidebar field's size. Dia lays its bar out from the text container's font and the vertical paddings at
// the start of its root view's layoutConfiguration (CommandBarLayoutConfiguration.Input: top, top under the attachments tray, then
// the bottom for compact, empty-suggestions and suggestions states). The text takes the field's size in Dia's own family and
// weight and those paddings shrink by the same ratio, so the card stays in proportion and Dia still centres the text and its
// icon on the line; the horizontal metrics after them stay Dia's, so its suggestions keep lining up under the text.
NSFont *(*DPCardTextFont)(NSWindow *window);
static char DPCardTextKey;
enum { DPBarPaddings = 5, DPBarConfigDoubles = 13 };  // The paddings we scale, and the Input fields we check them against.

static double *DPBarPadding(NSView *bar) {
    Ivar ivar = bar ? class_getInstanceVariable(object_getClass(bar), "layoutConfiguration") : NULL;
    if (!ivar || ivar_getOffset(ivar) + DPBarConfigDoubles * sizeof(double) > class_getInstanceSize(object_getClass(bar))) return NULL;
    double *config = DPIvar(bar, "layoutConfiguration");
    for (int i = 0; i < DPBarPaddings; i++) if (!(config[i] >= 0 && config[i] <= 80)) return NULL;
    // Its icon container (iconContainerSize, after four leading/trailing paddings and the icon's leading one) is a square.
    if (!(config[9] == config[10] && config[9] >= 8 && config[9] <= 64)) return NULL;
    return config;
}

static NSView *DPBarPart(NSView *panel, const char *kind) {
    return DPFindView(panel, ^BOOL(NSView *view) { return DPIsKind(view, kind); });
}

// What the card changed, so closing it gives Dia exactly what it had (unless Dia has set something else since).
@interface DPCardText : NSObject {
@public
    double dia[DPBarPaddings], ours[DPBarPaddings];
}
@property (nonatomic, strong) NSFont *diaFont, *ourFont;
@end
@implementation DPCardText
@end

static void DPSetBarFont(NSView *box, NSTextView *text, NSFont *font) {
    __strong NSFont **held = (__strong NSFont **)DPIvar(box, "font");
    if (held) *held = font;
    if (![text.font isEqual:font]) text.font = font;
    NSMutableDictionary *typing = [text.typingAttributes mutableCopy] ?: [NSMutableDictionary new];
    if (![typing[NSFontAttributeName] isEqual:font]) {
        typing[NSFontAttributeName] = font;
        text.typingAttributes = typing;
    }
}

CGFloat DPCardStyleText(NSView *panel, BOOL card) {
    NSView *bar = DPBarPart(panel, DPDiaCommandBar), *box = DPBarPart(panel, DPDiaCommandBarText);
    NSTextView *text = (NSTextView *)DPFindView(box, ^BOOL(NSView *view) { return [view isKindOfClass:NSTextView.class]; });
    __strong NSFont **held = box ? (__strong NSFont **)DPIvar(box, "font") : NULL;
    double *padding = DPBarPadding(bar);
    DPCardText *was = DPGet(panel, &DPCardTextKey);
    if (!card) {
        if (!was) return 0;
        DPSet(panel, &DPCardTextKey, nil);
        for (int i = 0; padding && i < DPBarPaddings; i++) if (padding[i] == was->ours[i]) padding[i] = was->dia[i];
        if (held && [*held isEqual:was.ourFont]) DPSetBarFont(box, text, was.diaFont);
        bar.needsLayout = YES;
        return 0;
    }
    NSFont *field = DPCardTextFont && panel.window ? DPCardTextFont(panel.window) : nil;
    if (!field || !text || !held || ![*held isKindOfClass:NSFont.class] || !padding) return 0;
    if (was && [*held isEqual:was.ourFont] && [text.font isEqual:was.ourFont] && !memcmp(padding, was->ours, sizeof was->ours)) return 0;
    // First time, or Dia has reset some of it: what Dia has set since is Dia's, and ours is made from that.
    DPCardText *now = [DPCardText new];
    now.diaFont = was && [*held isEqual:was.ourFont] ? was.diaFont : *held;
    for (int i = 0; i < DPBarPaddings; i++) now->dia[i] = was && padding[i] == was->ours[i] ? was->dia[i] : padding[i];
    CGFloat ratio = field.pointSize / now.diaFont.pointSize;
    if (!(ratio > 0 && ratio < 1)) return 0;  // Only ever smaller than Dia's.
    now.ourFont = [NSFont fontWithDescriptor:now.diaFont.fontDescriptor size:field.pointSize] ?: now.diaFont;
    for (int i = 0; i < DPBarPaddings; i++) now->ours[i] = round(now->dia[i] * ratio);
    CGFloat before = NSHeight(box.frame), grown = (now->ours[0] - padding[0]) + (now->ours[2] - padding[2]);
    memcpy(padding, now->ours, sizeof now->ours);
    DPSetBarFont(box, text, now.ourFont);
    DPSet(panel, &DPCardTextKey, now);
    bar.needsLayout = YES;
    [bar layoutSubtreeIfNeeded];
    [text scrollRangeToVisible:NSMakeRange(text.selectedRange.location, 0)];  // A whole address selected shows its start.
    return grown + NSHeight(box.frame) - before;
}

void DPStyleCard(NSView *panel, BOOL card) {
    if (!panel) return;
    if (!card) DPCardStyleText(panel, NO);
    CGFloat radius = DPCardRadiusFor(panel.window);
    DPRound(panel, card, NO, radius);  // Clipping the panel would clip its shadow.
    for (NSView *view in panel.subviews) {
        BOOL fills = NSMinX(view.frame) == 0 && NSWidth(view.frame) == NSWidth(panel.bounds);
        if (!DPIsKind(view, DPDiaShadowView) && (fills || !card)) DPRound(view, card, YES, radius);
    }
    if (!card) return;
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [NSColor colorWithWhite:0 alpha:0.18];
    shadow.shadowBlurRadius = 24;
    shadow.shadowOffset = NSMakeSize(0, -6);
    panel.shadow = shadow;
}
