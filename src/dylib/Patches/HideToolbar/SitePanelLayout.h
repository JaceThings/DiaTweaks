// The site panel's shared geometry, and the views more than one of its files builds. The card is Arc's site card's width: four
// extension tiles across, every part on that grid. The header, the action row, the sections and the rows all keep DPPanelInset
// from the card's sides; the action row's buttons sit on the tile columns. The rest is Dia's tab hover card: 14 pt down to the
// header, 12 pt from it to the action row.
#import "SitePanel.h"
#import "SitePanelStyle.h"

// The grid, from Arc's card: 4 · 48 + 3 · 8 + 2 · 10 = 236. Every width below comes from these.
#define DPExtColumns 4
#define DPExtTileW 48.0
#define DPExtTileH 32.0
#define DPExtGap 8.0
#define DPPanelInset 10.0                                                         // The side margin, everywhere.
#define DPPanelContentWidth (DPExtColumns * DPExtTileW + (DPExtColumns - 1) * DPExtGap)  // 216: the grid's, and every section's.
#define DPPanelWidth (DPPanelContentWidth + 2 * DPPanelInset)                    // 236

#define DPPanelHeaderTop 14.0        // TabPopoverViewController's top inset.
#define DPPanelHeaderInset DPPanelInset
#define DPPanelTitleGap 5.0          // Title row to host.
#define DPPanelFaviconSize 16.0
#define DPPanelFaviconGap 7.0
#define DPPanelActionTop 12.0        // Header to the action row (setCustomSpacing: 12).
#define DPPanelActionHeight DPExtTileH  // The action buttons are tiles on the grid: Share, Screenshot, Copy Link, then "…".
#define DPPanelActionSpacing DPExtGap
#define DPPanelSpacing 4.0           // Between sections.
#define DPPanelBottomPadding DPPanelInset  // Under the last section.
#define DPPanelHeaderHeight 28.0     // "Extensions", "Settings".
#define DPPanelLabelPadding 2.0      // NSTextField's own inset before its text.
#define DPPanelMaxHeight 520.0
#define DPPanelMinHeight 180.0

// A tile, action button or settings row: DPPanelInset from the card's edge, so concentric with its corners.
static inline CGFloat DPPanelItemRadius(NSWindow *window) { return DPPanelInnerRadius(DPSitePanelRadius(window), DPPanelInset); }

#define DPExtIconSize 16.0           // An extension's glyph in its tile.
#define DPExtMaxRows 3               // More scroll inside the section.
// The pin badge: a disc with a pin glyph, hanging past the tile's bottom-right corner by 3/13 of the disc, as it did at 13 pt. Its
// view is the larger hit area, centred on the disc; the grid leaves room past its last tiles for that, and for the hovered disc.
#define DPExtBadgeSize 18.0
#define DPExtBadgeGlyph 10.0         // The glyph's point size.
#define DPExtBadgeOverhang 4.0       // round(DPExtBadgeSize · 3 / 13)
#define DPExtBadgeHit 22.0
#define DPExtBadgeReach (DPExtBadgeOverhang + (DPExtBadgeHit - DPExtBadgeSize) / 2)  // How far the badge's view passes the tile
// The extensions grid's height for `tiles` tiles (the "+" included): at most DPExtMaxRows rows; `scrolls` says it holds more.
CGFloat DPExtGridHeight(NSInteger tiles, BOOL *scrolls);
@class DPSiteExtTile;
// The Extensions section around the extensions' tiles and the "+" tile (SitePanelExtGrid.m): the grid, scrolling past
// DPExtMaxRows rows with the count in its title, or the "+" tile alone and wide when there are none.
NSView *DPSiteExtSection(NSArray<DPSiteExtTile *> *extensions, DPSiteExtTile *add);

// "Extensions", "Settings": a muted section title, its text level with the header's (DPPanelHeaderInset from the card's edge).
static inline NSView *DPSitePanelHeader(NSString *text) {
    NSView *header = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, DPPanelContentWidth, DPPanelHeaderHeight)];
    NSTextField *label = [NSTextField labelWithString:text];
    label.font = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    label.textColor = DPPanelColor(DPPanelToneSecondary);
    CGFloat x = DPPanelHeaderInset - DPPanelInset - DPPanelLabelPadding;
    label.frame = NSMakeRect(x, 6, DPPanelContentWidth - x, 16);
    label.autoresizingMask = NSViewWidthSizable;
    [header addSubview:label];
    return header;
}

@class DPSitePinBadge;

// An extension in the grid. Its own click runs the extension; its badge pins or unpins it.
@interface DPSiteExtTile : NSView
@property(copy) void (^onClick)(void);
@property(copy) void (^onContext)(NSEvent *event);
@property(copy) BOOL (^onPin)(BOOL pin);  // Asks Dia to pin or unpin; NO when it couldn't.
@property(nonatomic) BOOL hovered, pinned;
@property(readonly) DPSitePinBadge *badge;  // nil on the "+" tile
@property(readonly) NSTextField *caption;   // The wide "+ Add Extension" tile's title, else nil
@property(readonly) NSImageView *icon;
@property(nonatomic) CGFloat radius;        // DPPanelItemRadius for the card's window
- (instancetype)initWithIcon:(NSImage *)icon label:(NSString *)label;
- (void)addPinBadge:(BOOL)pinned;
- (void)addCaption:(NSString *)caption;  // Icon and title side by side, centred: the wide tile
- (void)togglePin;
- (void)activate;  // What a click does: runs the extension, or opens the store for "+".
@end

// The round pin button at a tile's bottom-right corner (SitePanelPin.m): pin when the extension is unpinned, pin.fill when pinned.
// Shown only while the tile is hovered or highlighted, or the pointer is on the badge itself; it fades and grows in, and out again.
// Under the pointer it lifts (grows and tilts the pin), pressed it shrinks, and a click drops the pin. All at once under Reduce
// Motion. Hidden, it is still a button for VoiceOver, through the tile's accessibilityChildren.
@interface DPSitePinBadge : NSButton
@property(weak) DPSiteExtTile *tile;
@property(nonatomic) BOOL hovered;
@property(readonly) BOOL shown, pressed;
@property(readonly) CALayer *face, *glyph;  // The disc, and the pin in it, which tilts
@property(readonly, copy) NSString *symbol;  // "pin" or "pin.fill"
- (void)refresh;
- (void)drop;  // The pin goes down with a little pop: after a click flips the state
@end

void DPSiteOpen(NSWindow *window, NSString *url);  // Closes the card and opens `url` in a new tab of `window` (SitePanelMore.m).
NSButton *DPSitePanelMoreButton(DPSiteContext *ctx);  // The action row's last "…": All Site Settings, Manage Extensions
CGFloat DPPanelHeaderTextTop(NSTextField *label, CGFloat height);  // A one-line label's text top in its frame (SitePanelHeader.m)
NSButton *DPSitePanelLockButton(DPSiteContext *ctx);  // The host's lock (lock.open when insecure); nil while unknown
NSArray<NSString *> *DPExtPinnedIDs(id browser);                 // Dia's pinned order, or empty
BOOL DPExtSetPinned(id browser, NSString *extensionID, BOOL pin);  // NO when Dia offers neither way

#define DPSettingRowHeight 40.0
#define DPSettingIconSize 26.0
#define DPSettingRowInset 6.0  // The icon's inset in the row, inside the hover fill.
#define DPSettingGlyphShare 0.48  // The glyph's point size against the circle's diameter: 12.5 pt in 26.
NSRect DPSettingGlyphFrame(NSImage *image);  // In the circle, unflipped: the image's alignment rect centred on the circle's centre

// One Settings row: the coloured icon, title and effective state; a click offers the row's choices.
@interface DPSiteSettingRowView : NSControl
@property(nonatomic, strong) DPSiteContext *context;
@property(nonatomic, strong) DPSiteSettingRow *row;
@property(nonatomic, strong) NSTextField *titleLabel, *subtitle;
@property(nonatomic, strong) NSView *circle;
@property(nonatomic, readonly) NSImageView *glyph;  // White, in the circle
@property(nonatomic) BOOL hovered;
- (instancetype)initWithContext:(DPSiteContext *)ctx row:(DPSiteSettingRow *)row;
- (BOOL)isToggle;  // Allow and Block only: a click flips it.
- (void)refresh;
- (void)activate;  // What a click does: flips an on/off setting, or offers the choices.
@end
// Flipping a setting, or the menu of its choices (SitePanelSettingMenu.m).
@interface DPSiteSettingRowView (Choices)
- (void)toggle;
- (NSMenu *)choiceMenu;
@end

// A hover-card action button, rebuilt (TabPopoverActionButton can't be made from Objective-C): a 13 pt symbol on a rounded
// TabPopoverActionBackground fill that turns TabPopoverActionBackgroundHovered on hover and press. Sized, and given its concentric
// radius, by its caller.
@interface DPSiteTile : NSButton
@property(nonatomic) BOOL hovered;
- (instancetype)initWithSymbol:(NSString *)symbol label:(NSString *)label;
- (void)activate;  // performClick: when enabled
@end
