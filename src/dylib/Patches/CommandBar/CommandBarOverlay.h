#import "StdPatch/StdPatch.h"

extern DPPatch DPCommandBar, DPCommandBarKeepText;

@interface DPCommandBarOverlay : NSView
@property(weak) NSView *page, *panel;
@property(weak) NSWindow *host;
@property(strong) NSView *shade, *windowBlur;
@property(strong) id openedTab, returnTab, keyMonitor;
@property(strong) NSArray *textWatch;
@property(strong) NSArray<NSView *> *shownShadows;
@property(strong) NSTimer *watch;
@property(copy) NSString *startURL;
@property(copy) NSData *startSessionID;
@property(copy) NSData *startPending;
@property CGFloat collapsedHeight, collapsedWidth, extraHeight;
@property CFTimeInterval sizedAt, listlessSince;
@property BOOL picked, overBlank, passingThrough;
- (NSView *)viewUnder:(NSPoint)point;
@end

extern char DPOverlayKey;

static inline BOOL DPOverPinnedHeader(NSView *tabList, id gesture) {
    static Class headerCls;
    if (!headerCls) headerCls = NSClassFromString(@"DPPinnedHeader");
    if (!headerCls || ![gesture respondsToSelector:@selector(locationInView:)]) return NO;
    NSView *header = DPFindView(tabList, ^BOOL(NSView *view) { return [view isKindOfClass:headerCls]; });
    if (!header || header.isHiddenOrHasHiddenAncestor || !header.superview) return NO;
    return NSPointInRect([gesture locationInView:header.superview], header.frame);
}

static inline void DPStopWatchingText(DPCommandBarOverlay *overlay) {
    for (id observer in overlay.textWatch) [NSNotificationCenter.defaultCenter removeObserver:observer];
    overlay.textWatch = nil;
}

static inline void DPStopWatching(DPCommandBarOverlay *overlay) {
    [overlay.watch invalidate];
    overlay.watch = nil;
    if (overlay.keyMonitor) [NSEvent removeMonitor:overlay.keyMonitor];
    overlay.keyMonitor = nil;
    DPStopWatchingText(overlay);
}

static inline void DPRemoveShade(DPCommandBarOverlay *overlay) {
    [overlay.shade removeFromSuperview];
    [overlay.windowBlur removeFromSuperview];
    overlay.shade = overlay.windowBlur = nil;
}

static inline NSView *DPVisiblePeek(NSWindow *window) {
    static Class card;
    if (!card) card = NSClassFromString(@"DPPeekCard");
    return card ? DPFindView(window.contentView, ^BOOL(NSView *view) { return [view isKindOfClass:card] && !view.isHiddenOrHasHiddenAncestor; }) : nil;
}

NSTextView *DPBarText(DPCommandBarOverlay *overlay);
// The address bar as a card over Toolbar in Sidebar's address field (AnchoredBar.m), for a click on that field only: the field
// calls DPAskForCard just before sending ⌘L's command, and the next bar to open in that window within DPCardAskWindow seconds
// becomes the card. ⌘L and every other way in open Dia's own bar, untouched. The field's window rect comes from
// DPCardFieldRect, which Toolbar in Sidebar's .install sets to DPSidebarFieldWindowRect (tests set their own); nil: no card.
void DPAskForCard(NSWindow *window);
extern const NSTimeInterval DPCardAskWindow;
extern NSRect (*DPCardFieldRect)(NSWindow *window);
// The sidebar's standard corner radius (Dia's pinned tiles), which the card's corners take; Toolbar in Sidebar's .install sets it.
// nil or no window: DPCardFallbackRadius.
extern CGFloat (*DPCardRadius)(NSWindow *window);
extern const CGFloat DPCardFallbackRadius;
CGFloat DPCardRadiusFor(NSWindow *window);
// The active tab's whole URL and favicon, and the default search engine's URL template, likewise; nil: Dia's text and icon.
extern NSString *(*DPCardURL)(NSWindow *window);
extern NSImage *(*DPCardFavicon)(NSWindow *window);
extern NSString *(*DPCardSearchTemplate)(NSWindow *window);
typedef NS_ENUM(NSInteger, DPCardIconKind) { DPCardIconDia, DPCardIconFavicon, DPCardIconGlobe };
BOOL DPAnchoredBar(DPCommandBarOverlay *overlay);
// The card's widest, for a long address: past min(this, the window less 32 pt) its one line of text is clipped, as Arc's is.
extern const CGFloat DPCardMaxWidth;
NSRect DPCardRect(NSRect field, NSRect bounds, CGFloat height, CGFloat fit);
BOOL DPCardFrame(DPCommandBarOverlay *overlay, NSSize size, NSRect *frame);
CGFloat DPCardWidthFor(NSView *panel, NSTextView *text, NSString *string);
NSString *DPCardAddress(NSString *url);
BOOL DPCardIsSearch(NSString *url, NSString *engine);
DPCardIconKind DPCardIconFor(NSString *url, BOOL hasFavicon, NSString *engine);
void DPCardShowAddress(DPCommandBarOverlay *overlay);
void DPCardTextChanged(DPCommandBarOverlay *overlay);
void DPCardForget(DPCommandBarOverlay *overlay);
void DPStyleCard(NSView *panel, BOOL card);
// The sidebar field's text font, which the card's text takes the size of (Toolbar in Sidebar's .install sets it; nil: Dia's size).
extern NSFont *(*DPCardTextFont)(NSWindow *window);
// The card's text at that size and Dia's vertical paddings scaled to it (card), or Dia's back (!card). Returns how much taller the
// panel Dia just sized is with it, as DPStyleAsNewTab does.
CGFloat DPCardStyleText(NSView *panel, BOOL card);
void DPFocusBar(DPCommandBarOverlay *overlay);
void DPShowShade(DPCommandBarOverlay *overlay);
id DPDismiss(DPCommandBarOverlay *overlay, BOOL closing);
void DPCancelCommandBar(DPCommandBarOverlay *overlay);
void DPCloseBarTab(NSWindow *window, id tab);
void DPNoteFrontTab(NSWindow *window);
void DPNoteBarStart(DPCommandBarOverlay *overlay);
id DPWatchKeys(DPCommandBarOverlay *overlay);
void DPWatch(DPCommandBarOverlay *overlay);
NSMutableSet<NSString *> *DPSplits(NSWindow *window);
NSMutableSet<NSString *> *DPBlanks(NSWindow *window);
NSView *DPBlankPage(NSWindow *window);
void DPMakeBlank(NSView *page, NSString *tab, NSString *closing);
NSMenuItem *DPMenuItemTitled(NSMenu *menu, NSString *title);
void DPShowHiddenBars(void);
BOOL DPHasStrip(NSWindow *window);

BOOL DPInTabLayout(NSView *view);
NSEvent *DPTabLayoutMouseDown(DPCommandBarOverlay *overlay, NSEvent *event);
void DPTabLayoutMouseUp(DPCommandBarOverlay *overlay);

void DPHandOver(DPCommandBarOverlay *overlay);
void DPFinishHandOver(NSWindow *window);
DPCommandBarOverlay *DPTakeHandOver(NSWindow *window);
void DPClearCatchUp(NSWindow *window);
NSEvent *DPHandToDia(NSWindow *window, NSEvent *event, BOOL newTab);
BOOL DPWaitForDia(NSWindow *window, NSEvent *event, BOOL newTab);
void DPDiaCaughtUp(NSWindow *window);

BOOL DPSparesOn(void);
BOOL DPParkSpare(DPCommandBarOverlay *overlay);
void DPParkIfSpare(DPCommandBarOverlay *overlay);
BOOL DPShowSpare(NSWindow *window);
void DPDropSpare(NSWindow *window);
void DPForgetSpare(NSWindow *window);
void DPDropUnwantedSpares(void);
void DPUpdateSpareTimer(void);
DPCommandBarOverlay *DPSpareIn(NSWindow *window);
void DPCloseLeftSpares(NSArray<NSString *> *tabIDs, BOOL last);
void DPCloseLeftOpenTabs(NSArray<NSString *> *tabIDs, BOOL last);
void DPCloseLeftBarTabs(void);
void DPNoteSpare(NSString *tabID, BOOL parked);
void DPNoteOpenTab(NSString *tabID, BOOL open);
BOOL DPAdoptSpare(NSWindow *window, NSView *page);
void DPWantSpare(void);
void DPNotMakingSpare(void);
