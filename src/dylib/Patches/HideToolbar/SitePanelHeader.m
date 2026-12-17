#import "SitePanelLayout.h"

// TabPopoverContentView's header, rebuilt: the favicon 7 pt before the title, which takes up to two lines, then 5 pt down the
// host on one line, truncated at its head, level with the title's text. Ours adds the lock before the host.
@interface DPSiteHeaderView : NSView
@end
@implementation DPSiteHeaderView
- (BOOL)isFlipped { return YES; }
@end

static NSTextField *DPHeaderLabel(NSString *text, NSFont *font, NSColor *color, NSString *identifier) {
    NSTextField *label = [NSTextField labelWithString:text ?: @""];
    label.font = font;
    label.textColor = color;
    label.identifier = identifier;
    return label;
}

static CGFloat DPLabelHeight(NSTextField *label, CGFloat width) {
    return ceil([label.cell cellSizeForBounds:NSMakeRect(0, 0, width, CGFLOAT_MAX)].height);
}

// How far down a one-line label of `height` its first line's top sits: the cell's drawing rect, as it draws.
CGFloat DPPanelHeaderTextTop(NSTextField *label, CGFloat height) {
    return NSMinY([label.cell drawingRectForBounds:NSMakeRect(0, 0, 1000, height)]);
}

// A page with a title shows it; one without, its host; no page at all (a new tab) says so and has no host row.
static NSString *DPHeaderTitle(DPSiteContext *ctx) {
    if (!ctx.url) return @"New Tab";
    NSString *title = [ctx.title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return title.length ? title : (ctx.url.host.length ? ctx.url.host : ctx.url.absoluteString);
}

NSView *DPSitePanelHeaderView(DPSiteContext *ctx) {
    DPSiteHeaderView *header = [[DPSiteHeaderView alloc] initWithFrame:NSMakeRect(0, 0, DPPanelWidth, 0)];
    CGFloat top = DPPanelHeaderTop, x = DPPanelHeaderInset, right = DPPanelWidth - DPPanelHeaderInset;
    NSFont *font = [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightRegular];
    CGFloat line = ceil(font.ascender - font.descender + font.leading);

    NSImage *favicon = ctx.url ? ctx.favicon : nil;
    if (favicon) {
        NSImageView *icon = [NSImageView imageViewWithImage:favicon];
        icon.imageScaling = NSImageScaleProportionallyUpOrDown;
        icon.identifier = @"DPSiteFavicon";
        icon.frame = NSMakeRect(x, top + round((line - DPPanelFaviconSize) / 2), DPPanelFaviconSize, DPPanelFaviconSize);
        [header addSubview:icon];
        x += DPPanelFaviconSize + DPPanelFaviconGap;
    }
    NSTextField *title = DPHeaderLabel(DPHeaderTitle(ctx), font, DPPanelColor(DPPanelToneTitle), @"DPSiteTitle");
    title.lineBreakMode = NSLineBreakByWordWrapping;
    title.maximumNumberOfLines = 2;
    title.cell.truncatesLastVisibleLine = YES;
    title.cell.wraps = YES;
    CGFloat width = right - x + 2 * DPPanelLabelPadding;
    CGFloat oneLine = DPLabelHeight(DPHeaderLabel(@"X", font, nil, nil), CGFLOAT_MAX);
    CGFloat height = MIN(DPLabelHeight(title, width), 2 * oneLine);
    title.frame = NSMakeRect(x - DPPanelLabelPadding, top, width, height);
    [header addSubview:title];
    CGFloat bottom = top + height;

    if (ctx.url) {
        // Under the title's text, not the favicon: the lock (if any) then the host, from the title's x.
        CGFloat hostTop = bottom + DPPanelTitleGap, hostX = x;
        NSFont *hostFont = [NSFont systemFontOfSize:13 weight:NSFontWeightRegular];
        NSTextField *host = DPHeaderLabel(ctx.url.host.length ? ctx.url.host : ctx.url.absoluteString, hostFont, DPPanelColor(DPPanelToneSecondary), @"DPSiteHost");
        host.lineBreakMode = NSLineBreakByTruncatingHead;
        host.maximumNumberOfLines = 1;
        CGFloat hostHeight = DPLabelHeight(host, CGFLOAT_MAX);
        NSButton *lock = DPSitePanelLockButton(ctx);
        if (lock) {
            // The lock's optical box (its image's alignment rect) centred on the host's capitals, its frame just the image.
            NSImage *image = lock.image;
            CGFloat text = DPPanelHeaderTextTop(host, hostHeight), capMid = hostTop + text + hostFont.ascender - hostFont.capHeight / 2;
            CGFloat imageMid = image.size.height - NSMidY(image.alignmentRect);  // From the image's top
            lock.frame = NSMakeRect(hostX - NSMinX(image.alignmentRect), round((capMid - imageMid) * 2) / 2, image.size.width, image.size.height);
            [header addSubview:lock];
            hostX += NSWidth(image.alignmentRect) + 3;
        }
        host.frame = NSMakeRect(hostX - DPPanelLabelPadding, hostTop, DPPanelWidth - DPPanelHeaderInset - hostX + 2 * DPPanelLabelPadding, hostHeight);
        [header addSubview:host];
        bottom = MAX(hostTop + hostHeight, lock ? NSMaxY(lock.frame) : 0);
    }

    header.frame = NSMakeRect(0, 0, DPPanelWidth, ceil(bottom));
    return header;
}
