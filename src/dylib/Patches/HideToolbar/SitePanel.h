// The Arc-style site panel the sidebar address field's ⚙︎ button opens: actions, extensions and the page's site settings.
#import "StdPatch/StdPatch.h"

// What the panel is about: the window's active tab. Built fresh each time the panel opens.
@interface DPSiteContext : NSObject
@property(readonly, weak) NSWindow *window;
@property(readonly, strong) id browser;      // ArcBrowser for the window, or nil
@property(readonly, strong) id webContents;  // ArcWebContents of the active tab, or nil
@property(readonly, copy) NSURL *url;        // active tab URL, or nil (new tab, about:blank)
@property(readonly, copy) NSURL *origin;     // scheme://host[:port] of url, or nil
@property(readonly) BOOL hasVideo;           // media session reports AudioVideo or VideoOnly
@property(readonly) NSInteger security;      // Dia's last report for the page: 0 unknown, 1 secure, 2 insecure
@property(readonly, copy) NSString *title;   // The page's title, or nil
@property(readonly, strong) NSImage *favicon;  // The page's favicon when the web contents offers one, else nil
+ (instancetype)contextForWindow:(NSWindow *)window;
@end

// Chromium's ArcSiteSetting values.
typedef NS_ENUM(NSInteger, DPSiteSetting) {
    DPSiteSettingDefault = 0, DPSiteSettingAllow = 1, DPSiteSettingBlock = 2, DPSiteSettingAsk = 3, DPSiteSettingSessionOnly = 4,
};

// ArcContentSettingsType values by name ("Geolocation", "MediastreamCamera", "AutoPictureInPicture", …), read from the
// ArcContentSettingsType.h this Dia ships, never hard-coded: a reorder in an update can't make a row change another
// permission. -1 when unknown, and the row is left out. DPContentSettingTypesIn parses a header; nil when it can't.
NSInteger DPContentSettingType(NSString *name);
NSDictionary<NSString *, NSNumber *> *DPContentSettingTypesIn(NSString *header);
extern NSString *(*DPContentSettingsHeader)(void);  // The header's text, or nil; tests replace it
DPSiteSetting DPGetSiteSetting(DPSiteContext *ctx, NSInteger type);
BOOL DPSetSiteSetting(DPSiteContext *ctx, NSInteger type, DPSiteSetting value);
NSIndexSet *DPChangedSiteSettings(DPSiteContext *ctx);  // types whose setting isn't Default

// One settings row the panel shows. `choices` are the DPSiteSetting values the row's menu offers, in order.
@interface DPSiteSettingRow : NSObject
@property NSInteger type;
@property(copy) NSString *title, *symbol;  // e.g. @"Camera", @"video"
@property DPSiteSetting value;
@property DPSiteSetting fallback;  // What Default means for this type: Chromium's built-in default
@property(copy) NSArray<NSNumber *> *choices;
@end
// Which rows to show, in order: settings the site has changed, plus Automatic Picture-in-Picture always, as Arc does.
// Pure given the inputs, so it's testable offline. `hasVideo` doesn't change the rows.
NSArray<DPSiteSettingRow *> *DPSiteSettingRowsFor(NSIndexSet *changed, BOOL hasVideo, DPSiteSetting (^value)(NSInteger type));
NSString *DPSiteSettingLabel(DPSiteSetting value);  // "Allowed", "Blocked", "Ask", "Default", "This Session"
NSString *DPSiteSettingRowLabel(DPSiteSettingRow *row);  // The effective state: a Default value shows its fallback's label
NSColor *DPSitePanelThemeColor(NSWindow *window);       // Dia's window tint as a solid colour, else a darker accent colour

// The card's parts, in Dia's tab hover card form. The header is DPPanelWidth (SitePanelLayout.h) wide; the rest are
// DPPanelContentWidth wide and frame-sized.
NSView *DPSitePanelHeaderView(DPSiteContext *ctx);  // Favicon and title, the host with its lock
NSView *DPSitePanelActions(DPSiteContext *ctx);     // Share, Screenshot, Copy Link and "…", on the tile grid
NSView *DPSitePanelExtensions(DPSiteContext *ctx);  // "Extensions" header + 4-column grid + "+" tile; scrolls past three rows
NSView *DPSitePanelSettings(DPSiteContext *ctx);    // "Settings" header + rows; nil when there are no rows

// Opens the panel as a card beside the sidebar, level with `anchor`'s field (the ⚙︎ button's), closing any open one. Closes on
// outside click, Escape, resign-key or a tab switch.
void DPShowSitePanel(NSView *anchor);
void DPCloseSitePanel(void);
void DPToggleSitePanel(NSView *anchor);  // ⚙︎: opens the panel, or closes it when it is open
BOOL DPSitePanelShownIn(NSWindow *window);
extern NSNotificationName const DPSitePanelDidChangeNotification;  // object: the browser window; on open and on close

// Toolbar in Sidebar's .install installs the panel's trackers (SitePanelTrack.m) through DPInstallSidebarToolbarURL, so safe
// mode, pause and other processes never hook Dia for it. `fieldRect` is where the ⚙︎ button's field is in its window.
void DPInstallSitePanel(NSRect (*fieldRect)(NSWindow *window));
// The page the sidebar field shows, from Toolbar in Sidebar's one tracker (SidebarToolbarURL.m), so the panel acts on it.
id DPSidebarActivePage(NSWindow *window);
NSInteger DPSiteSecurityOf(id webContents);  // Dia's last -didChangeVisibleSecurityState: for the page: 0 unknown, 1, 2

// The extensions grid's accessors, and the open card.
id DPExtCall(id object, SEL selector);
NSArray *DPExtList(id browser);                                 // ArcExtensionInfo objects
NSImage *DPExtIcon(id info, NSString *name, NSWindow *window);  // 22pt copy, never nil
id DPSiteBrowserForWindow(NSWindow *window);                    // ArcBrowser Dia attached to the window, or nil
NSView *DPSitePanelCardView(void);                              // The open card, or nil
// How long a hover takes to fade, for the sidebar field's 🔗 and ⚙︎ and every hover in the card alike.
#define DPHoverFade 0.12
// From Toolbar in Sidebar: the field's 🔗, and the sidebar's pinned extensions, read again when the card pins one.
void DPSidebarFieldCopyLink(NSWindow *window);
void DPSidebarPinnedRefresh(NSWindow *window);  // nil: all windows
