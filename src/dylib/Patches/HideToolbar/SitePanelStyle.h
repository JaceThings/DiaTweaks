// The site panel wears Dia's tab hover card: its colour assets, read from Dia's own bundles, with their light and dark values as
// the fallback when a bundle or asset is missing (tests, a renamed asset).
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>

typedef NS_ENUM(NSInteger, DPPanelTone) {
    DPPanelToneCardFill,     // TabPopoverMaterialBackgroundView's solid fill: white 0.956 / 0.15 (the fallback card's face)
    DPPanelToneBorderOuter,  // PopoverBackgroundView's outer hairline: black 10% / black 50%
    DPPanelToneBorderInner,  // and its inner one: white 100% / white 10%
    DPPanelToneTitle,        // BoostBrowser_TabUI "TabTitleUnselected": the card's page title
    DPPanelToneAction,       // "TabPopoverActionBackground": a resting action button or tile
    DPPanelToneActionHover,  // "TabPopoverActionBackgroundHovered": hovered (and pressed, as Dia's)
    DPPanelTonePrimary,      // labelColor
    DPPanelToneSecondary,    // secondaryLabelColor: the host, section titles, a row's state
    DPPanelToneCount,
};

// The tone from Dia's asset catalog (DPDiaColor), else its light or dark value; one cache for the whole panel (SitePanelStyle.m).
NSColor *DPPanelColor(DPPanelTone tone);
CGColorRef DPPanelCGColor(NSView *view, DPPanelTone tone);  // Resolved for `view`'s appearance, for a layer.
BOOL DPPanelIsDark(NSAppearance *appearance);

// Hover eases as the sidebar field's 🔗 and ⚙︎ do (DPHoverFade, SitePanel.h, with NSAnimationContext's default curve). Every
// hover fill in the card goes through DPPanelSetFill; none fades under Reduce Motion.
extern BOOL (*DPSitePanelReduceMotion)(void);  // System Settings' Reduce Motion; tests replace it
void DPPanelSetFill(CALayer *layer, CGColorRef color, BOOL fade);  // fade NO: at once (an appearance change, the first fill)
// Dia's spring for `keyPath`: stiffness (2π/response)², damping 4π·ratio/response, unit mass, run until it settles.
CASpringAnimation *DPPanelSpring(NSString *keyPath, CGFloat ratio, CGFloat response);

// The card's corners match the sidebar's tiles and tabs, not Dia's hover card: the window's pinned tile itemCornerRadius, read
// live by Toolbar in Sidebar (DPSidebarThemeFor(window).tileRadius), which DPInstallSitePanel hands over. Until then, and in tests,
// DPPanelStandardRadius: DPSidebarTileRadius's 10. Everything inside is concentric: the standard less its inset from the card's edge.
#define DPPanelStandardRadius 10.0
#define DPPanelMinInnerRadius 4.0
extern CGFloat (*DPSitePanelThemeRadius)(NSWindow *window);  // nil until installed
extern NSNotificationName DPSitePanelThemeNotification;     // Posted (object: the window) when that radius may change; nil likewise
CGFloat DPSitePanelRadius(NSWindow *window);                 // The card's outer radius in `window`'s sidebar
// What of `view` shows, in its own coordinates. Not -visibleRect alone: a view that doesn't clip reports one reaching past its bounds
// (out to its ancestors' clip). DPSitePanelTrack makes `view`'s enter/exit area over it (call from -updateTrackingAreas, after super).
NSRect DPSitePanelHoverRect(NSView *view);
void DPSitePanelTrack(NSView *view, NSTrackingAreaOptions options);
CGFloat DPPanelInnerRadius(CGFloat outer, CGFloat inset);    // outer − inset, at least DPPanelMinInnerRadius
#define DPPanelShadowOpacity 0.10  // The card's shadow: black, radius 8, 4 pt down.
#define DPPanelShadowRadius 8.0
#define DPPanelShadowOffset 4.0
