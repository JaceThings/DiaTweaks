#import "SidebarToolbar.h"
#import "SidebarToolbarPinnedNative.h"

NSString *const DPSidebarFieldPlaceholder = @"Search or Enter URL";
const CGFloat DPSidebarFieldTextInset = 12, DPSidebarFieldButtonSize = 24, DPSidebarFieldTrailing = 8;

@implementation DPSidebarFieldView (Look)
static void DPPlace(NSView *view, NSRect frame) { if (!NSEqualRects(view.frame, frame)) view.frame = frame; }

// The buttons keep their size; a narrow field truncates the host instead. Right to left: 🔗 ⚙︎ while shown, then the pinned icons.
// Lined up with Dia's tab rows: the text starts where a tab's favicon does, and the trailing button (⚙︎, or the last pinned icon
// while 🔗 ⚙︎ are hidden) is centred on a tab's close button.
- (void)layout {
    [super layout];
    CGFloat width = NSWidth(self.bounds), top = (NSHeight(self.bounds) - DPSidebarFieldButtonSize) / 2;
    CGFloat own = width - DPSidebarFieldTrailing - DPSidebarFieldButtonSize / 2, centre = DPSidebarTrailingCentre(self, own);
    CGFloat siteX = round(centre - DPSidebarFieldButtonSize / 2), linkX = siteX - DPSidebarFieldButtonSize;
    DPPlace(self.siteButton, NSMakeRect(siteX, top, DPSidebarFieldButtonSize, DPSidebarFieldButtonSize));
    DPPlace(self.linkButton, NSMakeRect(linkX, top, DPSidebarFieldButtonSize, DPSidebarFieldButtonSize));
    // Pinned icons alone end where Dia's last cell is centred on the close button's centre (a host of several cells says how
    // wide its last one is); without a tab row read, at the field's own trailing inset.
    NSView *last = self.pinnedTiles.lastObject;
    CGFloat lastWidth = [last isKindOfClass:DPPinnedNativeHost.class] ? [(DPPinnedNativeHost *)last trailingItemWidth] : NSWidth(last.frame);
    CGFloat edge = self.buttonsShown ? linkX : centre != own && last ? round(centre + lastWidth / 2) : width - DPSidebarFieldTrailing;
    for (NSView *tile in self.pinnedTiles.reverseObjectEnumerator) {
        edge -= NSWidth(tile.frame);
        DPPlace(tile, NSMakeRect(edge, (NSHeight(self.bounds) - NSHeight(tile.frame)) / 2, NSWidth(tile.frame), NSHeight(tile.frame)));
    }
    CGFloat labelHeight = ceil(self.label.intrinsicContentSize.height);
    CGFloat textX = DPSidebarTextLeading(self, self.label, DPSidebarFieldTextInset);
    DPPlace(self.label, NSMakeRect(textX, (NSHeight(self.bounds) - labelHeight) / 2, MAX(0, edge - 4 - textX), labelHeight));
}

// Dressed as a pinned tile, with Dia's sidebar hover and press.
- (void)updateLayer {
    DPSidebarTheme *theme = DPSidebarThemeFor(self.window);
    NSColor *color = DPSidebarTileColor(theme, self.hovered, self.pressed);
    DPSidebarSetFill(self, color);
    CGFloat radius = DPSidebarStandardRadius(self.window);
    if (self.layer.cornerRadius != radius) self.layer.cornerRadius = radius;
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    DPSidebarThemeRefresh(self.window);
    [self refresh];
}

// The active tab's URL, read when Dia reports a tab switch or a navigation. Nothing to show gives the placeholder.
- (void)refresh {
    NSString *host = DPSidebarFieldHostForText(DPSidebarToolbarURL(self.window));
    NSString *shown = host ?: DPSidebarFieldPlaceholder;
    if (![self.label.stringValue isEqualToString:shown]) { self.label.stringValue = shown; self.needsLayout = YES; }
    if (DPSidebarTitleStyle(self.label, DPSidebarThemeFor(self.window), host != nil)) self.needsLayout = YES;
    if (self.linkButton.enabled != (host != nil)) self.linkButton.enabled = host != nil;
    DPSidebarNavRefresh(self.window);
}
@end
