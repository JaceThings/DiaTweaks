// The site panel's card, window and keyboard, shared by its shell (SitePanel.m) and its tests.
#import "SitePanelLayout.h"
#import <QuartzCore/QuartzCore.h>

// The card's content, DPPanelWidth wide and flipped: the header and the action row fixed at the top, the sections in a scroll view
// below that scrolls once the card would pass `maxHeight`. At least DPPanelMinHeight tall, with the spare space at the bottom.
@interface DPSitePanelCard : NSView
@property(readonly) NSView *header, *actions;
@property(readonly) NSScrollView *body;
- (instancetype)initWithHeader:(NSView *)header actions:(NSView *)actions sections:(NSArray<NSView *> *)sections maxHeight:(CGFloat)maxHeight;
@end
CGFloat DPSitePanelCardHeight(CGFloat fixed, CGFloat body, CGFloat maxHeight);  // fixed + body, kept to DPPanelMinHeight…maxHeight
CGFloat DPSitePanelMaxHeight(NSRect visible);  // min(520, the visible height − 16); 520 when there is no screen

// The fallback's chrome when Dia's card window can't be made: the hover card's values on our own views. The sidebar's corners
// (DPSitePanelRadius, continuous), the black 10% shadow (radius 8, 4 pt down), the two hairlines, DPSitePanelMaterial behind the card.
@interface DPSitePanelChrome : NSView
@property(readonly) NSView *surface;  // The clipped face that holds the material and the card.
@property(readonly) CALayer *shadowLayer, *innerBorder;
@property(nonatomic) CGFloat radius;  // Settable while open: the face, hairline and shadow follow
- (instancetype)initWithCard:(NSView *)card radius:(CGFloat)radius;
@end
// TabPopoverMaterialBackgroundView rebuilt: the titlebar material behind the window in light, a solid DPPanelToneCardFill in dark.
@interface DPSitePanelMaterial : NSView
@property(readonly) NSVisualEffectView *material;
@property(readonly) NSView *solid;
@end

// Where the card goes, in screen coordinates: DPPanelSidebarGap past the sidebar's right edge, its top level with the field's,
// kept DPPanelScreenInset inside `visible` (shifted up when it would run off the bottom). An empty `visible` keeps it as is.
#define DPPanelSidebarGap 4.0
#define DPPanelScreenInset 8.0
NSRect DPSitePanelFrame(NSRect sidebar, NSRect field, NSRect visible, NSSize size);
// The ⚙︎ button's field in window coordinates: Toolbar in Sidebar's address field when it holds the button, else the button itself.
// The field comes from DPSitePanelFieldRect, which DPInstallSitePanel sets to Toolbar in Sidebar's DPSidebarFieldWindowRect.
extern NSRect (*DPSitePanelFieldRect)(NSWindow *window);
NSRect DPSitePanelFieldFor(NSView *anchor);
// The sidebar holding `anchor`, in window coordinates: its nearest sidebar container, else the field. Tests replace it.
extern NSRect (*DPSitePanelSidebarRect)(NSView *anchor);
extern NSRect (*DPSitePanelVisibleFrame)(NSWindow *window);  // The window's screen's visibleFrame, or empty

// The card's window over the browser window, as its child, so the tab rows under the card see the pointer leave: Dia's own
// TabHoverMenuPopoverWindow with our card on its chrome, else our borderless non-activating panel with DPSitePanelChrome
// (SitePanelWindow.m). Either keeps DPSitePanelMargin clear around the card for the shadow, never becomes key, and follows the
// browser window's moves (as its child) and resizes.
#define DPSitePanelMargin 22.0
NSWindow *DPSitePanelAttach(NSView *card, NSView *anchor);  // nil when the anchor has no window
void DPSitePanelPlace(NSView *card);                        // Puts the card's window back beside the sidebar.
void DPSitePanelDetach(NSView *card, BOOL animated);        // Takes the card out and its window off screen and off the parent.
NSWindow *DPSitePanelWindowFor(NSView *card);               // The card's window, or nil
NSView *DPSitePanelChromeFor(NSView *card);                 // What animates: Dia's PopoverBackgroundView, or our chrome
BOOL DPSitePanelIsDiaCard(NSWindow *window);                // Dia's TabHoverMenuPopoverWindow, not the fallback
NSWindow *DPSitePanelDiaWindow(NSView *card, NSView **chrome);  // Dia's window around `card`, or nil to fall back (SitePanelDiaCard.m)
NSWindow *DPSitePanelOwnWindow(NSView *card, CGFloat radius, NSView **chrome);  // The fallback panel around `card`
// Dia's chrome and our material on it take `radius` (the sidebar's) instead of Dia's 12 pt; Unround gives Dia's back (SitePanelRadius.m).
void DPSitePanelRoundDia(NSView *chrome, NSView *material, CGFloat radius);
void DPSitePanelUnroundDia(NSView *chrome);

// The hover card's show and hide (SitePanelAnimate.m): opacity over 0.1 s and a spring scale from 0.92, from the card's top-left
// corner; the hide a little stiffer, then `done`. None under Reduce Motion: `done` runs at once.
void DPSitePanelAnimateIn(NSView *chrome);
void DPSitePanelAnimateOut(NSView *chrome, void (^done)(void));

// Keyboard, as the hover card's list: up/down and left/right move one highlight through every enabled button, tile and row in
// reading order; Return activates it. The highlight is the item's own hover, so the pointer and the keys share it.
NSArray<NSView *> *DPSitePanelItems(NSView *root);
NSView *DPSitePanelHighlighted(NSView *root);
NSView *DPSitePanelMove(NSView *root, NSInteger step);
BOOL DPSitePanelKey(NSView *root, NSEvent *event);  // YES when the key was the panel's

// The open panel's handling of one event from its local monitor: a key, or a click that may be outside. nil swallows it.
NSEvent *DPSitePanelEvent(NSEvent *event);

// The shell (SitePanel.m) behind SitePanelOpen.m: hands an attached card to a new panel, which watches its close triggers.
void DPSitePanelOpen(NSView *card, NSView *anchor);
NSWindow *DPSitePanelLive(NSView **card, NSView **anchor);  // The live panel's browser window, card and anchor; nil when none
BOOL DPSitePanelJustClosed(void);  // A panel closed under 0.3 s ago: the ⚙︎ click that follows was meant to shut it

// A view on `anchor` that calls `gone` once when the anchor leaves its window or hides (SitePanelGuard.m): the field was
// taken out (Toolbar in Sidebar off, paused, tabs at the top, the floating sidebar sliding out). Unguard takes it off.
NSView *DPSitePanelGuard(NSView *anchor, void (^gone)(void));
void DPSitePanelUnguard(NSView *guard);
