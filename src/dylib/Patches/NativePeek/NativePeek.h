#import "StdPatch/StdPatch.h"

// Helpers the tweaks for Dia's own Peek share: page tracking, Shift-hover warming, chat context, the 👀 tab badge, Genie and settings rows.

// Extra layer around a card so its shadow isn't cut off while the card is warped.
static const CGFloat DPPeekShadowRoom = 48;

@protocol DPPeekPage <NSObject>
- (NSView *)createPaneHostView;
- (void)attachToPaneHostView:(NSView *)host;
- (void)detachFromPaneHostView:(NSView *)host;
@end

// What AI Side Chat needs from a Peek to route the chat's context to its page.
@protocol DPPeekChatSession <NSObject>
@property (nonatomic, strong, readonly) id page;
@property (nonatomic, weak, readonly) id source;
@property (nonatomic, readonly) NSWindow *window;
@property (nonatomic, readonly) BOOL closing;
@property (nonatomic, readonly) BOOL isHiddenOrHasHiddenAncestor;
@property (nonatomic, strong) id chatBridge;
@end

// What the 👀 badge on the origin tab needs from a Peek.
@protocol DPPeekBadgeOwner <NSObject>
@property (nonatomic, strong) NSView *tabBadge;
@property (nonatomic, readonly) NSWindow *window;
@property (nonatomic, weak, readonly) NSWindow *originWindow;
@property (nonatomic, weak, readonly) id source;
@property (nonatomic, readonly) BOOL closing;
@property (nonatomic, readonly, getter=isHidden) BOOL hidden;
@optional
// A parked owner's tab is out of view, so its 👀 is found again by what the tab held, never by which tab is selected.
@property (nonatomic, readonly) BOOL parked;
@end

// Hooks the pages and hover tracking these helpers rely on; every native Peek tweak calls it, and it runs once.
void DPNativePeekInstall(void);

BOOL DPPeekIsShortcut(NSEvent *event, NSMenuItem *item);
NSView *DPPeekPane(NSWindow *window, NSRect area);
NSView *DPPeekHolder(NSWindow *window, NSView *pane);
NSView *DPPeekWarmHost(NSWindow *window, id<DPPeekPage> page);
CASpringAnimation *DPPeekSpring(NSString *keyPath, CFTimeInterval response, CGFloat dampingRatio);
CASpringAnimation *DPPeekDim(BOOL dimming, CFTimeInterval response);
extern const CAFrameRateRange DPPeekFrameRate;

// One card warped between its resting rect and a link, all in the same coordinate space; area is what the pull is measured against.
typedef struct {
    NSRect card, outer, link, area;
    CFTimeInterval response;
    CGFloat radius, linkRadius, shadow;
    BOOL genie, opening, flipped, fadesShadow;
    BOOL skipMesh, hasAwayFrom;
    CGFloat awayFrom[3];  // Per row, 0 resting and 1 inside the link, for a warp that picks up another one halfway.
} DPPeekGenieSpec;
// Keyframes by the key path they animate: meshTransform (unless skipMesh), cornerRadius, shadowOpacity and, when closing, opacity.
NSDictionary<NSString *, CAKeyframeAnimation *> *DPPeekGenieAnimations(DPPeekGenieSpec spec);
CFTimeInterval DPPeekGenieRows(DPPeekGenieSpec spec, CFTimeInterval rows[3]);
CGFloat DPPeekRemaining(CFTimeInterval t, CFTimeInterval response);

// The content ID in a tab's state, which names the tab across the rebuilds of its row.
NSString *DPPeekTabContentKey(NSView *tab);
// A nil tab means the selected one in the owner's window.
void DPPeekShowTabBadgeOnTab(id<DPPeekBadgeOwner> owner, NSView *tab);
void DPPeekHideTabBadge(id<DPPeekBadgeOwner> owner);
void DPPeekRefreshTabBadge(id<DPPeekBadgeOwner> owner);

double DPPeekSetting(NSString *key, double fallback);
NSView *DPPeekSwitchRow(NSString *title, NSString *detail, NSString *key, double fallback, void (*changed)(void));
NSView *DPPeekSliderRow(NSString *title, NSString *key, double fallback, double min, double max, double scale, NSString *unit, void (*changed)(void));

void DPPeekInstallChatContext(void);
void DPPeekEnableChatContext(void);
NSString *DPPeekChatContextProblem(void);
BOOL DPPeekChatEnabled(void);
void DPPeekChatAttach(id<DPPeekChatSession> session);
void DPPeekChatDetach(id<DPPeekChatSession> session);
void DPPeekChatDetachQuiet(id<DPPeekChatSession> session);
// One native provider at a time, the last registered, and a NULL isEnabled unregisters it; a session only counts while it isn't closing or hidden.
typedef id<DPPeekChatSession> (*DPPeekChatWindowLookup)(NSWindow *window);
typedef id<DPPeekChatSession> (*DPPeekChatSourceLookup)(id webContents);
void DPPeekRegisterChatProvider(BOOL (*isEnabled)(void), DPPeekChatWindowLookup inWindow, DPPeekChatSourceLookup forSource);
void DPPeekChatSyncWindow(NSWindow *window);
void DPPeekChatSyncAll(void);
NSView *DPPeekChatHolder(NSWindow *window, NSView *pane);
BOOL DPPeekResponderInChat(id responder);

void DPPeekInstallPages(void);
// Every web contents Dia has shown us, weakly held; native Peek tweaks use it to map views back to pages.
void DPPeekTrackPage(id page);
NSArray *DPPeekKnownWebContents(void);
id DPPeekWebContentsUnder(NSView *container);
id DPPeekSourceWebContentsIn(NSWindow *window, NSView *excludingSubtree);
// Shift-hover preloading: isEnabled gates it and hasOpenNativePeek stops a warm page while one is up.
void DPPeekRegisterNativePreload(BOOL (*isEnabled)(void), BOOL (*hasOpenNativePeek)(NSWindow *window));
BOOL DPPeekNativePreloadOn(void);
void DPPeekSyncHoverMonitor(void);
// The warmed page for window if it was loading url, detached from its warm host and counted as a tab page again; any other warm page is discarded.
// A page warmed for another source (another tab, possibly another profile) never matches, so a nil source is the only wildcard.
id DPPeekTakeWarmForSource(NSWindow *window, id source, NSURL *url);
id DPPeekTakeWarmForURL(NSWindow *window, NSURL *url);
void DPPeekDiscardPage(id page, NSView *host);
BOOL DPPeekCanOpen(id source);
void DPPeekLoad(id page, NSURL *url);
void DPPeekWarm(NSWindow *window, id source, NSURL *url);
void DPPeekCool(void);
void DPPeekCoolIn(NSWindow *window);
BOOL DPPeekHasWarm(void);
extern NSTimeInterval DPPeekWarmIdle;
NSTimeInterval DPPeekLookAheadDelay(void);
NSTimeInterval DPPeekBlankPollDelay(void);
