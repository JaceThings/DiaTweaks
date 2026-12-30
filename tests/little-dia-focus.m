#import <AppKit/AppKit.h>
#import "Patches/LittleDia/Window.m"
#import "Patches/LittleDia/MediaFullScreen.m"
#import "Patches/LittleDia/Activity.m"
#import "runloop.h"

BOOL DPTesting = YES;
DPPatch DPLittleDia, DPLittleDiaRemember, DPLittleDiaRememberPosition;
static NSMapTable<NSWindow *, NSNumber *> *gRestoreCounts;
static NSMapTable<NSWindow *, id> *gBrowserByWindow;
static NSMapTable<id, NSWindow *> *gWindowByBrowser;
static NSMapTable<id, id> *gBrowserByPage;
static NSMutableArray<NSValue *> *gSavedSizes;
static NSMutableArray<NSValue *> *gSavedOrigins;
static NSEventModifierFlags gFakeModifiers;
static NSEventModifierFlags DPFakeModifierFlags(Class self, SEL _cmd) { return gFakeModifiers; }

void DPRestoreStack(NSWindow *little, NSDictionary *noted) {
    if (!little) return;
    if (!gRestoreCounts) gRestoreCounts = [NSMapTable weakToStrongObjectsMapTable];
    NSInteger n = [[gRestoreCounts objectForKey:little] integerValue];
    [gRestoreCounts setObject:@(n + 1) forKey:little];
}
NSArray<NSDictionary *> *DPWindowStack(void) { return @[]; }
void DPReturnToSource(pid_t pid, NSWindow *little, NSArray<NSDictionary *> *stack) {}
void DPBringBackPutAway(NSWindow *little) {}
BOOL DPHideAgain(void) { return NO; }
void DPInstallLittleDiaBar(void) {}
void DPInstallLittleDiaStack(void) {}
void DPTouchLittleDiaAutoClose(NSWindow *window) {}
void DPCancelLittleDiaAutoClose(NSWindow *window) {}
void DPRefreshLittleDiaBarForWindow(NSWindow *window) {}
void DPTeardownLittleDiaBarForWindow(NSWindow *window) {}
void DPTeardownLittleDiaAddressForWindow(NSWindow *window) {}
void DPRelayoutLittleDiaBars(void) {}
void DPSyncLittleDiaEscape(void) {}
NSRect DPLittleDiaFitFrameInRect(NSRect frame, NSRect visible) { return frame; }
void DPSaveLittleDiaUserSize(NSSize size) {
    if (!gSavedSizes) gSavedSizes = [NSMutableArray array];
    [gSavedSizes addObject:[NSValue valueWithSize:size]];
}
void DPSaveLittleDiaUserOrigin(NSPoint origin) {
    if (!gSavedOrigins) gSavedOrigins = [NSMutableArray array];
    [gSavedOrigins addObject:[NSValue valueWithPoint:origin]];
}
void DPOnLaunch(void (^block)(void)) { block(); }
void DPNoteLittleDiaDidCreateWebContents(id browser, id page) {}
BOOL DPLittleDiaIsCreatingDirectPopup(void) { return NO; }
BOOL DPLittleDiaShouldSuppressPopupOrderFront(void) { return NO; }
id DPBrowserOfWindow(NSWindow *window) { return window ? [gBrowserByWindow objectForKey:window] : nil; }
NSWindow *DPBrowserWindow(id browser) { return browser ? [gWindowByBrowser objectForKey:browser] : nil; }
id DPBrowserOfContents(id contents) { return contents ? [gBrowserByPage objectForKey:contents] : nil; }

@interface _TtC5Popup19PlatformPopupWindow : NSWindow
@property BOOL fakeKey;
@property BOOL fakeVisible;
@property int fakeCloses;
@end
@implementation _TtC5Popup19PlatformPopupWindow
- (instancetype)initWithContentRect:(NSRect)contentRect styleMask:(NSWindowStyleMask)style backing:(NSBackingStoreType)backingStoreType defer:(BOOL)flag {
    if ((self = [super initWithContentRect:contentRect styleMask:style backing:backingStoreType defer:flag])) {
        self.releasedWhenClosed = NO;
    }
    return self;
}
- (BOOL)isKeyWindow { return self.fakeKey; }
- (BOOL)isVisible { return self.fakeVisible; }
- (BOOL)isOnActiveSpace { return YES; }
- (void)makeKeyAndOrderFront:(id)sender {}
- (void)performClose:(id)sender { self.fakeCloses++; }
- (void)close { self.fakeCloses++; [super close]; }
- (void)setFrame:(NSRect)frameRect display:(BOOL)displayFlag animate:(BOOL)animateFlag {
    if (!animateFlag) {
        frameRect.origin.y -= 40.0;
        frameRect.size.height += 40.0;
    }
    [super setFrame:frameRect display:displayFlag animate:animateFlag];
}
@end

@interface _TtC5Popup22PopupNavigationBarView : NSView
@end
@implementation _TtC5Popup22PopupNavigationBarView
@end

@interface RenderWidgetHostViewCocoa : NSView
@end
@implementation RenderWidgetHostViewCocoa
- (BOOL)acceptsFirstResponder { return YES; }
@end

@interface _TtC3ADK15ChromiumBrowser : NSObject
- (void)browser:(id)browser didCreateNewWebContents:(id)page isActive:(BOOL)active;
@end
@implementation _TtC3ADK15ChromiumBrowser
- (void)browser:(id)browser didCreateNewWebContents:(id)page isActive:(BOOL)active {}
@end

@interface ArcSecureContext : NSObject
@property NSUInteger state;
@end
@implementation ArcSecureContext
@end

@interface _TtC3ADK18WebContentChromium : NSObject
- (void)webContents:(id)page didChangeVisibleSecurityState:(id)context;
- (void)webContents:(id)page didStartProvisionalNavigation:(id)nav;
- (void)webContents:(id)page didCommitNavigation:(id)nav;
- (void)webContents:(id)page didFinishNavigation:(id)nav;
- (void)webContents:(id)page didFinishInPageNavigation:(id)nav;
- (void)webContents:(id)page didChangeMediaSessionState:(NSUInteger)state;
- (void)webContents:(id)page onShareThisTabStateChanged:(BOOL)sharing;
- (void)webContents:(id)page pipControllerCreated:(id)controller;
- (void)webContentsClosePiP:(id)page;
- (void)webContents:(id)page didCloseWithSessionID:(id)sessionID;
- (NSInteger)webContents:(id)page decidePolicyForNavigationAction:(id)action;
@end
@implementation _TtC3ADK18WebContentChromium
- (void)webContents:(id)page didChangeVisibleSecurityState:(id)context {}
- (void)webContentsDidRequestEnterFullscreen:(id)page withDisplayId:(int64_t)display requestingOrigin:(id)origin {}
- (void)webContentsDidRequestExitFullscreen:(id)page {}
- (void)webContents:(id)page didStartProvisionalNavigation:(id)nav {}
- (void)webContents:(id)page didCommitNavigation:(id)nav {}
- (void)webContents:(id)page didFinishNavigation:(id)nav {}
- (void)webContents:(id)page didFinishInPageNavigation:(id)nav {}
- (void)webContents:(id)page didChangeMediaSessionState:(NSUInteger)state {}
- (void)webContents:(id)page onShareThisTabStateChanged:(BOOL)sharing {}
- (void)webContents:(id)page pipControllerCreated:(id)controller {}
- (void)webContentsClosePiP:(id)page {}
- (void)webContents:(id)page didCloseWithSessionID:(id)sessionID {}
- (NSInteger)webContents:(id)page decidePolicyForNavigationAction:(id)action { return 0; }
@end

@interface _TtC3ADK36BrowserContextDownloadDelegateBridge : NSObject
- (void)browserContext:(id)ctx onDownloadCreated:(id)item;
- (void)browserContext:(id)ctx onDownloadUpdated:(id)item;
@end
@implementation _TtC3ADK36BrowserContextDownloadDelegateBridge
- (void)browserContext:(id)ctx onDownloadCreated:(id)item {}
- (void)browserContext:(id)ctx onDownloadUpdated:(id)item {}
@end

@interface FakeRoutePage : NSObject
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, copy) NSString *title;
@property BOOL canGoBack, canGoForward;
@property (nonatomic, strong) NSView *nativeView;
@property int closeCalls;
@end
@implementation FakeRoutePage
- (void)close { self.closeCalls++; }
@end

@interface FakePopupBrowser : NSObject
@property (nonatomic) long browserType;
@end
@implementation FakePopupBrowser
- (instancetype)init {
    if ((self = [super init])) _browserType = 2;
    return self;
}
- (long)type { return self.browserType; }
@end

@interface FakeBeforeUnloadBrowser : FakePopupBrowser
@property (nonatomic) BOOL allowClose;
@property (nonatomic) int tryCloseCalls;
@property (nonatomic) int skipCloseCalls;
@end
@implementation FakeBeforeUnloadBrowser
- (void)tryToCloseSkipBeforeUnloadHandlers:(BOOL)skip callback:(void (^)(BOOL))cb {
    if (skip) self.skipCloseCalls++;
    else self.tryCloseCalls++;
    if (cb) cb(skip ? YES : self.allowClose);
}
@end

@interface FakeObjDownloadItem : NSObject
@property (nonatomic, strong) id dlID;
@property (nonatomic, strong) id webContents;
@property (nonatomic) BOOL isDone;
- (id)id;
@end
@implementation FakeObjDownloadItem
- (id)id { return self.dlID; }
@end

@interface FakeIntDownloadItem : NSObject
@property (nonatomic) NSInteger intID;
@property (nonatomic, strong) id webContents;
@property (nonatomic) BOOL isDone;
- (NSInteger)id;
@end
@implementation FakeIntDownloadItem
- (NSInteger)id { return self.intID; }
@end

@interface FakeNoClosePage : NSObject
@property (nonatomic, strong) NSURL *url;
@end
@implementation FakeNoClosePage
@end

static void DPApp_activate(NSApplication *self, SEL _cmd, BOOL flag) {}

static _TtC3ADK15ChromiumBrowser *gDelegate;
static _TtC3ADK18WebContentChromium *gWebContent;

static void DPLink(NSWindow *window, FakePopupBrowser *browser, FakeRoutePage *page) {
    if (window && browser) [gBrowserByWindow setObject:browser forKey:window];
    if (browser && window) [gWindowByBrowser setObject:window forKey:browser];
    if (page && browser) [gBrowserByPage setObject:browser forKey:page];
}

static FakeRoutePage *DPMakePage(NSURL *url) {
    FakeRoutePage *page = [FakeRoutePage new];
    page.url = url;
    return page;
}

static _TtC5Popup19PlatformPopupWindow *DPNewPopup(void) {
    _TtC5Popup19PlatformPopupWindow *window = [[_TtC5Popup19PlatformPopupWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 400, 300)
                                                                                                 styleMask:NSWindowStyleMaskBorderless
                                                                                                   backing:NSBackingStoreBuffered defer:NO];
    window.alphaValue = 0;
    window.ignoresMouseEvents = YES;
    return window;
}

static void DPResetSavedLogs(void) {
    gSavedSizes = [NSMutableArray array];
    gSavedOrigins = [NSMutableArray array];
}

static _TtC5Popup19PlatformPopupWindow *DPNewClaimed(NSRect frame, BOOL key, BOOL withBeforeUnload, BOOL allowClose, NSDictionary *noted, FakePopupBrowser **outBr, FakeRoutePage **outPage) {
    _TtC5Popup19PlatformPopupWindow *win = [[_TtC5Popup19PlatformPopupWindow alloc] initWithContentRect:frame
                                                                                              styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
                                                                                                backing:NSBackingStoreBuffered defer:NO];
    win.alphaValue = 0;
    win.ignoresMouseEvents = YES;
    win.fakeKey = key;
    FakePopupBrowser *br = withBeforeUnload ? ({ FakeBeforeUnloadBrowser *b = [FakeBeforeUnloadBrowser new]; b.allowClose = allowClose; b; }) : [FakePopupBrowser new];
    br.browserType = 1;
    FakeRoutePage *page = DPMakePage([NSURL URLWithString:@"https://claimed.example/"]);
    DPLink(win, br, page);
    DPClaimDirectLittleDiaWindow(win, br, page, frame, noted ?: @{}, nil);
    if (outBr) *outBr = br;
    if (outPage) *outPage = page;
    return win;
}

static _TtC5Popup19PlatformPopupWindow *DPClaimedPopup(BOOL key) {
    _TtC5Popup19PlatformPopupWindow *window = DPNewPopup();
    window.fakeKey = key;
    FakePopupBrowser *browser = [FakePopupBrowser new];
    browser.browserType = 1;
    FakeRoutePage *page = DPMakePage([NSURL URLWithString:@"https://claimed.example/"]);
    DPLink(window, browser, page);
    DPClaimDirectLittleDiaWindow(window, browser, page, window.frame, @{}, nil);
    [window.contentView addSubview:[[_TtC5Popup22PopupNavigationBarView alloc] initWithFrame:NSMakeRect(0, 260, 400, 40)]];
    return window;
}

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        Method modMethod = class_getClassMethod(NSEvent.class, @selector(modifierFlags));
        if (modMethod) method_setImplementation(modMethod, (IMP)DPFakeModifierFlags);
        DPHookClass(NSApp.class, @selector(activateIgnoringOtherApps:), (IMP)DPApp_activate);
        gBrowserByWindow = [NSMapTable weakToStrongObjectsMapTable];
        gWindowByBrowser = [NSMapTable weakToWeakObjectsMapTable];
        gBrowserByPage = [NSMapTable weakToWeakObjectsMapTable];
        gDelegate = [_TtC3ADK15ChromiumBrowser new];
        gWebContent = [_TtC3ADK18WebContentChromium new];
        DPLittleDia.on = YES;
        DPInstallLittleDiaWindows();

        CHECK(!DPLittleDiaIsPopupBrowser(nil), "DPLittleDiaIsPopupBrowser(nil) returns NO");
        CHECK(!DPLittleDiaIsPopupBrowser([NSObject new]), "DPLittleDiaIsPopupBrowser(object without type) returns NO");
        FakePopupBrowser *regBrowser = [FakePopupBrowser new]; regBrowser.browserType = 0;
        CHECK(!DPLittleDiaIsPopupBrowser(regBrowser), "DPLittleDiaIsPopupBrowser(normal browser type 0) returns NO");
        FakePopupBrowser *directPopBrowser = [FakePopupBrowser new]; directPopBrowser.browserType = 1;
        CHECK(DPLittleDiaIsPopupBrowser(directPopBrowser), "DPLittleDiaIsPopupBrowser(direct popup browser type 1) returns YES");
        FakePopupBrowser *popBrowser = [FakePopupBrowser new];
        CHECK(DPLittleDiaIsPopupBrowser(popBrowser), "DPLittleDiaIsPopupBrowser(popup browser type 2) returns YES");
        CHECK(DPLittleDiaSafetyHooksReady(), "media, share, PiP, and download safety hooks installed");

        _TtC5Popup19PlatformPopupWindow *w1 = DPClaimedPopup(YES);
        CHECK(DPIsLittleDiaWindow(w1) && w1.firstResponder == w1, "claimed popup starts with window as first responder");
        id securePage = DPLittleDiaPage(w1);
        ArcSecureContext *security = [ArcSecureContext new];
        security.state = 1;
        [gWebContent webContents:securePage didChangeVisibleSecurityState:security];
        CHECK([DPLittleDiaConnectionLabel(securePage) isEqual:@"Connection is secure"], "security comes from the popup page");
        [gWebContent webContents:securePage didStartProvisionalNavigation:nil];
        CHECK(!DPLittleDiaConnectionLabel(securePage), "navigation clears the previous connection label");
        RenderWidgetHostViewCocoa *page1 = [[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)];
        [w1.contentView addSubview:page1];
        DPDrainMainQueue(0.05);
        CHECK(w1.firstResponder == page1, "arriving RenderWidgetHostViewCocoa becomes first responder");

        _TtC5Popup19PlatformPopupWindow *w2 = DPClaimedPopup(YES);
        w1.fakeVisible = YES;
        CHECK(DPOtherLittleDiaVisible(w2), "closing one popup keeps its visible sibling in front");
        CHECK(!DPOtherLittleDiaVisible(w1), "the last visible popup can return to its source");
        w1.fakeVisible = NO;
        RenderWidgetHostViewCocoa *page2 = [[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)];
        page2.hidden = YES;
        [w2.contentView addSubview:page2];
        DPDrainMainQueue(0.05);
        CHECK(w2.firstResponder == w2, "hidden page view is not focused");
        page2.hidden = NO;
        DPDrainMainQueue(0.35);
        CHECK(w2.firstResponder == page2, "visible page view is focused on the 300 ms settle pass");

        _TtC5Popup19PlatformPopupWindow *w3 = DPClaimedPopup(YES);
        NSTextView *address = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 260, 300, 30)];
        [w3.contentView addSubview:address];
        CHECK([w3 makeFirstResponder:address] && w3.firstResponder == address, "address text view takes focus");
        [w3.contentView addSubview:[[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)]];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:w3];
        DPDrainMainQueue(0.35);
        CHECK(w3.firstResponder == address, "existing text responder keeps focus");

        _TtC5Popup19PlatformPopupWindow *w4 = DPClaimedPopup(NO);
        RenderWidgetHostViewCocoa *page4 = [[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)];
        [w4.contentView addSubview:page4];
        DPDrainMainQueue(0.05);
        CHECK(w4.firstResponder == w4, "non-key Little Dia window is left alone");
        w4.fakeKey = YES;
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:w4];
        CHECK(w4.firstResponder == page4, "becoming key focuses the waiting page view");

        _TtC5Popup19PlatformPopupWindow *nativePopup = DPNewPopup();
        nativePopup.fakeKey = YES;
        [nativePopup.contentView addSubview:[[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)]];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:nativePopup];
        DPDrainMainQueue(0.05);
        CHECK(nativePopup.firstResponder == nativePopup, "unclaimed native popup is untouched");

        _TtC5Popup19PlatformPopupWindow *w5 = DPClaimedPopup(YES);
        DPPromoteLittleDiaWindow(w5);
        [w5.contentView addSubview:[[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)]];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:w5];
        DPDrainMainQueue(0.05);
        CHECK(w5.firstResponder == w5, "promoted Little Dia window is untouched");

        _TtC5Popup19PlatformPopupWindow *w6 = DPClaimedPopup(YES);
        DPLittleDia.on = NO;
        [w6.contentView addSubview:[[RenderWidgetHostViewCocoa alloc] initWithFrame:NSMakeRect(0, 0, 400, 260)]];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:w6];
        DPDrainMainQueue(0.05);
        CHECK(w6.firstResponder == w6, "Little Dia off leaves focus untouched");

        DPLittleDia.on = YES;
        _TtC5Popup19PlatformPopupWindow *wClosed = DPClaimedPopup(YES);
        _TtC5Popup19PlatformPopupWindow *wPromoted = DPClaimedPopup(YES);
        CHECK([[gRestoreCounts objectForKey:wClosed] integerValue] == 1 && [[gRestoreCounts objectForKey:wPromoted] integerValue] == 1,
              "initial claim invokes DPRestoreStack once per claimed popup");
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowWillCloseNotification object:wClosed];
        DPPromoteLittleDiaWindow(wPromoted);
        DPDrainMainQueue(0.35);
        CHECK([[gRestoreCounts objectForKey:wClosed] integerValue] == 1 && [[gRestoreCounts objectForKey:wPromoted] integerValue] == 1,
              "300 ms claim timer does not run DPRestoreStack after close or promote");

        _TtC5Popup19PlatformPopupWindow *wPaused = DPClaimedPopup(YES);
        CHECK([[gRestoreCounts objectForKey:wPaused] integerValue] == 1, "initial claim invokes DPRestoreStack");
        DPLittleDia.on = NO;
        DPDrainMainQueue(0.35);
        CHECK([[gRestoreCounts objectForKey:wPaused] integerValue] == 1,
              "300 ms claim timer does not run DPRestoreStack when Little Dia is off/paused");

        DPStayingLink *proxy = [DPStayingLink alloc];
        proxy.action = @"hello";
        CHECK([proxy respondsToSelector:@selector(navigationDisposition)], "DPStayingLink responds to navigationDisposition");
        CHECK([proxy respondsToSelector:@selector(length)], "DPStayingLink forwards respondsToSelector: to target");
        CHECK(![proxy respondsToSelector:@selector(nonexistentSelectorForProxyTest)], "DPStayingLink returns NO for unknown selectors");
        CHECK([proxy isKindOfClass:NSString.class], "DPStayingLink forwards isKindOfClass: to target");
        CHECK([proxy conformsToProtocol:@protocol(NSCopying)], "DPStayingLink forwards conformsToProtocol: to target");
        CHECK(proxy.navigationDisposition == DPCurrentTab, "DPStayingLink overrides navigationDisposition to DPCurrentTab");
        DPLittleDia.on = YES;
        NSRect vis = NSScreen.mainScreen ? NSScreen.mainScreen.visibleFrame : NSMakeRect(0, 0, 1440, 900);
        NSRect frameA = NSMakeRect(NSMinX(vis) + 120, NSMinY(vis) + 120, 700, 500);
        NSWindow *regularWin = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 600, 400)
                                                           styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                                                             backing:NSBackingStoreBuffered defer:NO];
        regularWin.alphaValue = 0;
        regularWin.ignoresMouseEvents = YES;
        regularWin.titleVisibility = NSWindowTitleVisible;
        FakeRoutePage *regularPage = DPMakePage([NSURL URLWithString:@"https://a.example/"]);
        CHECK(!DPClaimDirectLittleDiaWindow(regularWin, directPopBrowser, regularPage, frameA, @{}, nil),
              "regular NSWindow is never claimed even with popup browser");
        CHECK(regularWin.titleVisibility == NSWindowTitleVisible && !DPIsLittleDiaWindow(regularWin),
              "regular window chrome stays untouched");

        _TtC5Popup19PlatformPopupWindow *unrelatedPopup = DPNewPopup();
        FakePopupBrowser *otherBr = [FakePopupBrowser new]; otherBr.browserType = 1;
        FakeRoutePage *oauthPage = DPMakePage([NSURL URLWithString:@"https://login.example/oauth"]);
        DPLink(unrelatedPopup, otherBr, oauthPage);
        CHECK(!DPClaimDirectLittleDiaWindow(unrelatedPopup, directPopBrowser, oauthPage, frameA, @{}, nil),
              "popup bound to another browser is never cross-claimed");

        _TtC5Popup19PlatformPopupWindow *realA = DPNewPopup();
        FakePopupBrowser *browserA = [FakePopupBrowser new]; browserA.browserType = 1;
        FakeRoutePage *pageA = DPMakePage([NSURL URLWithString:@"https://a.example/"]);
        DPLink(realA, browserA, pageA);
        CHECK(DPClaimDirectLittleDiaWindow(realA, browserA, pageA, frameA, @{}, nil),
              "direct claim succeeds for exact matching popup browser");
        CHECK(DPIsLittleDiaWindow(realA) && DPLittleDiaPage(realA) == pageA && NSEqualRects(realA.frame, frameA),
              "direct claim records exact page and frame");
        CHECK(!DPClaimDirectLittleDiaWindow(DPNewPopup(), browserA, pageA, frameA, @{}, nil)
              && DPLittleDiaWindowForPage(pageA) == realA, "a second popup cannot steal the same page");
        CHECK(DPStaysInLittleDia(pageA, DPForegroundTab) && !DPStaysInLittleDia(oauthPage, DPForegroundTab),
              "DPStaysInLittleDia matches only the positively owned Little Dia page");
        gFakeModifiers = NSEventModifierFlagCommand;
        CHECK(!DPStaysInLittleDia(pageA, DPForegroundTab),
              "DPStaysInLittleDia lets Cmd-click escape Little Dia");
        gFakeModifiers = 0;

        _TtC5Popup19PlatformPopupWindow *pWin = DPClaimedPopup(YES);
        DPBeginPromoteLittleDiaWindow(pWin);
        CHECK(DPLittleDiaWindowIsPromotionPending(pWin) && !DPLittleDiaWindowIsPromoted(pWin), "promotion starts pending, not promoted");
        DPCancelPromoteLittleDiaWindow(pWin);
        CHECK(!DPLittleDiaWindowIsPromotionPending(pWin) && !DPLittleDiaWindowIsPromoted(pWin) && DPIsLittleDiaWindow(pWin),
              "canceled/failed promotion keeps Little Dia ownership intact");

        FakeObjDownloadItem *objItem = [FakeObjDownloadItem new];
        objItem.dlID = @"dl-1"; objItem.webContents = pageA; objItem.isDone = NO;
        CHECK([DPSafeDownloadKey(objItem) isEqual:@"dl-1"], "object-returning download id is used safely");
        DPTrackDownload(objItem);
        CHECK(DPLittleDiaPageHasActiveDownload(pageA), "active object-id download tracked");
        objItem.isDone = YES;
        DPTrackDownload(objItem);
        CHECK(!DPLittleDiaPageHasActiveDownload(pageA), "finished object-id download cleared");

        FakeIntDownloadItem *intItem = [FakeIntDownloadItem new];
        intItem.intID = 42; intItem.webContents = pageA; intItem.isDone = NO;
        id intKey = DPSafeDownloadKey(intItem);
        CHECK([intKey isKindOfClass:NSValue.class], "non-object NSInteger download id safely falls back to pointer NSValue without crashing");
        DPTrackDownload(intItem);
        CHECK(DPLittleDiaPageHasActiveDownload(pageA), "active int-id download tracked safely");
        intItem.isDone = YES;
        DPTrackDownload(intItem);
        CHECK(!DPLittleDiaPageHasActiveDownload(pageA), "finished int-id download cleared safely");

        NSRect baseFrame = NSMakeRect(NSMinX(vis) + 120, NSMinY(vis) + 120, 700, 500);
        _TtC5Popup19PlatformPopupWindow *directWin = DPNewPopup();
        FakePopupBrowser *directBr = [FakePopupBrowser new]; directBr.browserType = 1;
        FakeRoutePage *directPg = DPMakePage([NSURL URLWithString:@"https://direct.example/"]);
        CHECK(!DPClaimDirectLittleDiaWindow(directWin, regBrowser, directPg, baseFrame, @{}, nil),
              "DPClaimDirectLittleDiaWindow rejects normal browser type 0");
        CHECK(DPClaimDirectLittleDiaWindow(directWin, directBr, directPg, baseFrame, @{}, nil),
              "DPClaimDirectLittleDiaWindow claims direct popup browser type 1");
        CHECK(DPIsLittleDiaWindow(directWin) && DPLittleDiaPage(directWin) == directPg && NSEqualRects(directWin.frame, baseFrame),
              "directly claimed popup records exact page and frame");

        DPResetSavedLogs();
        DPLittleDiaRemember.on = YES;
        DPLittleDiaRememberPosition.on = YES;
        directWin.alphaValue = 0;
        [directWin orderFront:nil];

        DPPerformInternalFrameChange(directWin, NSMakeRect(NSMinX(vis) + 140, NSMinY(vis) + 140, 680, 480), NO);
        DPDrainMainQueue(0.22);
        CHECK(gSavedSizes.count == 0 && gSavedOrigins.count == 0,
              "programmatic internal setFrame never saves size or position");

        NSRect step1PosOnly = NSMakeRect(NSMinX(vis) + 20, NSMinY(vis) + 40, 680, 480);
        NSRect raycastFrame = NSMakeRect(NSMinX(vis) + 20, NSMinY(vis) + 40 + (480 - 540), 760, 540);
        [directWin setFrame:step1PosOnly display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidMoveNotification object:directWin];
        [directWin setFrame:raycastFrame display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResizeNotification object:directWin];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidMoveNotification object:directWin];
        DPDrainMainQueue(0.25);
        CHECK(gSavedSizes.count == 1 && NSEqualSizes(gSavedSizes[0].sizeValue, raycastFrame.size),
              "external two-step AX resize+move saves final size without live-resize events");
        CHECK(gSavedOrigins.count == 1 && NSEqualPoints(gSavedOrigins[0].pointValue, raycastFrame.origin),
              "external two-step AX move+resize saves final origin (not intermediate setPosition Y)");

        DPResetSavedLogs();
        NSRect topLeftResize = NSMakeRect(NSMinX(raycastFrame), NSMaxY(raycastFrame) - 620, 840, 620);
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowWillStartLiveResizeNotification object:directWin];
        [directWin setFrame:topLeftResize display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidEndLiveResizeNotification object:directWin];
        CHECK(gSavedSizes.count == 1 && NSEqualSizes(gSavedSizes[0].sizeValue, NSMakeSize(840, 620)),
              "live resize end saves new size");
        CHECK(gSavedOrigins.count == 0,
              "pure top-left-anchored bottom-right resize does NOT overwrite saved origin");

        DPResetSavedLogs();
        [directWin setFrame:raycastFrame display:NO];
        [directWin setFrame:topLeftResize display:NO];
        DPDrainMainQueue(0.2);
        CHECK(!gSavedSizes.count && !gSavedOrigins.count, "returning to the baseline cancels intermediate geometry");

        DPResetSavedLogs();
        NSRect beforeReset = NSMakeRect(NSMinX(vis) + 80, NSMinY(vis) + 80, 720, 500);
        [directWin setFrame:beforeReset display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidMoveNotification object:directWin];
        DPClearLittleDiaPendingGeometry();
        DPDrainMainQueue(0.25);
        CHECK(gSavedSizes.count == 0 && gSavedOrigins.count == 0,
              "resetting saved geometry while window is open cancels stale pending save");

        DPResetSavedLogs();
        NSRect immediateFrame = NSMakeRect(NSMinX(vis) + 180, NSMinY(vis) + 160, 800, 560);
        [directWin setFrame:immediateFrame display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowWillCloseNotification object:directWin];
        CHECK(gSavedSizes.count == 1 && NSEqualSizes(gSavedSizes[0].sizeValue, immediateFrame.size)
              && gSavedOrigins.count == 1 && NSEqualPoints(gSavedOrigins[0].pointValue, immediateFrame.origin),
              "immediate close after external resize/move flushes geometry synchronously");
        [directWin orderOut:nil];

        _TtC5Popup19PlatformPopupWindow *scWin = DPClaimedPopup(YES);
        DPPerformInternalFrameChange(scWin, baseFrame, NO);
        DPResetSavedLogs();
        [NSNotificationCenter.defaultCenter postNotificationName:NSApplicationDidChangeScreenParametersNotification object:NSApp];
        [scWin setFrame:NSMakeRect(NSMinX(vis) + 10, NSMinY(vis) + 10, 620, 440) display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResizeNotification object:scWin];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidMoveNotification object:scWin];
        DPDrainMainQueue(0.22);
        CHECK(gSavedSizes.count == 0 && gSavedOrigins.count == 0,
              "screen-parameter change grace window suppresses automatic relocation/clamping");
        gScreenChangeSuppressUntil = 0;
        [scWin orderOut:nil];

        _TtC5Popup19PlatformPopupWindow *indWin = DPClaimedPopup(YES);
        DPPerformInternalFrameChange(indWin, baseFrame, NO);
        DPLittleDiaRemember.on = NO;
        DPLittleDiaRememberPosition.on = YES;
        DPResetSavedLogs();
        [indWin setFrame:NSMakeRect(NSMinX(vis) + 210, NSMinY(vis) + 190, 900, 600) display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowWillCloseNotification object:indWin];
        CHECK(gSavedSizes.count == 0 && gSavedOrigins.count == 1,
              "Remember Size OFF + Remember Position ON persists only origin");
        [indWin orderOut:nil];

        DPLittleDiaRemember.on = YES;
        DPLittleDiaRememberPosition.on = YES;
        DPResetSavedLogs();
        _TtC5Popup19PlatformPopupWindow *fsBacking = DPNewPopup();
        FakePopupBrowser *fsBr = [FakePopupBrowser new]; fsBr.browserType = 1;
        FakeRoutePage *fsPg = DPMakePage([NSURL URLWithString:@"https://fs.example/"]);
        NSView *origContent = fsBacking.contentView;
        CHECK(DPClaimDirectLittleDiaWindow(fsBacking, fsBr, fsPg, baseFrame, @{ @"overFullScreen" : @YES }, nil),
              "overFullScreen direct claim succeeds");
        DPLittleDiaFullScreenPanel *host = DPGet(fsBacking, &DPHostPanelKey);
        CHECK([host isKindOfClass:DPLittleDiaFullScreenPanel.class], "overFullScreen hosts popup content in nonactivating NSPanel");
        CHECK(host && (host.styleMask & NSWindowStyleMaskNonactivatingPanel) && !host.canBecomeMainWindow && host.canBecomeKeyWindow,
              "fullscreen host panel is nonactivating, key-capable, and never becomes main");
        CHECK(host.contentView == origContent && DPIsLittleDiaWindow(host) && DPLittleDiaPage(host) == fsPg && DPLittleDiaBackingPopup(host) == fsBacking,
              "fullscreen host panel exposes Little Dia identity and page cleanly");
        CHECK(NSEqualSizes(host.minSize, NSMakeSize(DPLittleDiaMinWidth, DPLittleDiaMinHeight)) && NSEqualSizes(fsBacking.minSize, host.minSize),
              "both compact window types enforce the configured minimum");
        [host setFrame:NSMakeRect(NSMinX(vis) + 50, NSMinY(vis) + 50, 777, 555) display:NO];
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResizeNotification object:host];
        DPDrainMainQueue(0.22);
        CHECK(gSavedSizes.count == 1 && NSEqualSizes(gSavedSizes.lastObject.sizeValue, host.frame.size)
              && gSavedOrigins.count == 1 && NSEqualPoints(gSavedOrigins.lastObject.pointValue, host.frame.origin),
              "fullscreen host saves user geometry");
        [host setFrameOrigin:NSMakePoint(NSMinX(vis) + 90, NSMinY(vis) + 90)];
        [host performClose:nil];
        CHECK(gSavedOrigins.count == 2 && gSavedSizes.count == 1, "closing flushes a last drag without saving the hidden backing frame");
        CHECK(fsBacking.contentView == origContent && fsBacking.fakeCloses == 1 && DPLittleDiaWindowIsClosed(fsBacking),
              "closing fullscreen host panel restores contentView to backing popup before closing it");

        for (int fsMode = 0; fsMode <= 1; fsMode++) {
            NSWindow *mWin = DPNewClaimed(baseFrame, YES, NO, YES, @{ @"overFullScreen": @(fsMode) }, NULL, NULL);
            NSWindow *mSurface = DPActiveLittleDiaWindow(mWin);
            DPPerformInternalFrameChange(mSurface, baseFrame, NO);
            NSWindowStyleMask savedMask = mSurface.styleMask;
            NSWindowCollectionBehavior savedBehavior = mSurface.collectionBehavior;
            id mPage = DPLittleDiaPage(mWin);
            NSView *mBar = DPFindView(mSurface.contentView, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaPopupBar); });
            if (!mBar) {
                mBar = [[_TtC5Popup22PopupNavigationBarView alloc] initWithFrame:NSMakeRect(0, NSMaxY(mSurface.contentView.bounds) - 40, NSWidth(mSurface.contentView.bounds), 40)];
                [mSurface.contentView addSubview:mBar];
            } else {
                mBar.frame = NSMakeRect(0, NSMaxY(mSurface.contentView.bounds) - 40, NSWidth(mSurface.contentView.bounds), 40);
            }
            NSView *mOrigContent = mSurface.contentView;
            CHECK(mBar && !mBar.hidden, "media fullscreen fixture starts with visible popup bar");
            DPResetSavedLogs();
            DPLittleDiaRemember.on = YES;
            DPLittleDiaRememberPosition.on = YES;
            [[_TtC3ADK18WebContentChromium new] webContentsDidRequestEnterFullscreen:mPage withDisplayId:0 requestingOrigin:nil];
            DPMediaFullScreenState *mState = DPGet(mWin, &DPMediaFullScreenKey);
            DPMediaFullScreenWindow *mFSWin = mState.fsWindow;
            CHECK(DPLittleDiaWindowIsMediaFullScreen(mWin) && DPLittleDiaAnyMediaFullScreen() && mFSWin != nil,
                  "DPEnterLittleDiaMediaFullScreen creates dedicated temporary native fullscreen host window");
            CHECK(mFSWin != mSurface && mFSWin.level == NSNormalWindowLevel,
                  "media fullscreen host is a separate normal-level window (not always-on-top overlay)");
            BOOL expectOverlayPanel = fsMode != 0;
            CHECK((mSurface != mWin) == expectOverlayPanel, "fullscreen source uses a separate overlay");
            CHECK((mFSWin.collectionBehavior & NSWindowCollectionBehaviorFullScreenPrimary) == 0
                  && (mFSWin.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces) == 0
                  && !!(mFSWin.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) == expectOverlayPanel
                  && !!(mFSWin.styleMask & NSWindowStyleMaskNonactivatingPanel) == expectOverlayPanel,
                  "media fullscreen host defers FullScreenPrimary until mapped so overlay Dia-FS cannot auto-enter before panel hides");
            CHECK(mSurface.styleMask == savedMask && mSurface.collectionBehavior == savedBehavior && NSEqualRects(mSurface.frame, baseFrame),
                  "compact surface keeps its original style, Space behavior, and frame while video is fullscreen");
            CHECK(DPIsLittleDiaWindow(mFSWin) && DPLittleDiaWindowIsMediaFullScreen(mFSWin) && DPLittleDiaBackingPopup(mFSWin) == mWin,
                  "fullscreen host exposes Little Dia identity for Escape priority");
            CHECK(mOrigContent.window == mFSWin && mBar.hidden,
                  "same live contentView is moved into fullscreen host and popup bar is hidden");
            DPExitLittleDiaMediaFullScreen(mPage, YES);
            CHECK(mState.exitPending && DPLittleDiaAnyMediaFullScreen(),
                  "exit requested during entering transition defers cleanly until animation completes");
            DPDrainMainQueue(0.35);
            CHECK(gSavedSizes.count == 0 && gSavedOrigins.count == 0,
                  "media fullscreen never pollutes remembered size or position");
            [mFSWin windowDidFailToEnterFullScreen:mFSWin];
            CHECK(!DPLittleDiaWindowIsMediaFullScreen(mWin) && !DPLittleDiaAnyMediaFullScreen(),
                  "exiting/failing media fullscreen clears state");
            // Past 300ms claim settle timer: must NOT clobber baseFrame back to initial (-30000, -30000)!
            CHECK(mSurface.contentView == mOrigContent && !mBar.hidden && NSEqualRects(mSurface.frame, baseFrame),
                  "exiting media fullscreen restores original live contentView, popup bar, and exact frame");
            CHECK(mFSWin.delegate == nil && DPGet(mFSWin, &DPHostedPopupKey) == nil,
                  "fullscreen host window detaches cleanly with no dangling references");

            DPEnterLittleDiaMediaFullScreen(mPage);
            DPMediaFullScreenState *mState2 = DPGet(mWin, &DPMediaFullScreenKey);
            DPMediaFullScreenWindow *mFSWin2 = mState2.fsWindow;
            DPDrainMainQueue(0.05);
            CHECK((mFSWin2.collectionBehavior & NSWindowCollectionBehaviorFullScreenPrimary) != 0
                  && !!(mFSWin2.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) == expectOverlayPanel,
                  "media fullscreen host enables FullScreenPrimary once mapped and surface hides");
            NSNotification *dummyNote = [NSNotification notificationWithName:@"" object:mFSWin2];
            [mFSWin2 windowDidEnterFullScreen:dummyNote];
            CHECK(mState2.phase == DPMediaFSPhaseActive, "windowDidEnterFullScreen transitions state to Active");
            [mFSWin2 windowWillExitFullScreen:dummyNote];
            CHECK(mState2.phase == DPMediaFSPhaseExiting && mState2.tellWebContentsOnExit,
                  "native exit marks Exiting and tells webContents to exit DOM fullscreen");
            [mFSWin2 windowDidExitFullScreen:dummyNote];
            CHECK(!DPLittleDiaAnyMediaFullScreen() && mSurface.contentView == mOrigContent && !mBar.hidden,
                  "native fullscreen exit restores live content and chrome cleanly");

            DPEnterLittleDiaMediaFullScreen(mPage);
            CHECK(DPLittleDiaAnyMediaFullScreen(), "third media fullscreen entry succeeds");
            DPMediaFullScreenState *mState3 = DPGet(mWin, &DPMediaFullScreenKey);
            DPMediaFullScreenWindow *mFSWin3 = mState3.fsWindow;
            NSWindow *mPanel = DPGet(mWin, &DPHostPanelKey);
            [NSNotificationCenter.defaultCenter postNotificationName:NSWindowWillCloseNotification object:mWin];
            CHECK(!DPLittleDiaAnyMediaFullScreen() && !mBar.hidden && mFSWin3.delegate == nil,
                  "closing during media fullscreen cleans up state, host window, and restores chrome");
            CHECK(!mPanel || !DPGet(mPanel, &DPHostedPopupKey),
                  "closing hosted backing popup tears down its fullscreen overlay panel");
        }

        _TtC5Popup19PlatformPopupWindow *tWin = DPClaimedPopup(NO);
        FakeRoutePage *tPage = DPLittleDiaPage(tWin);
        id tBrowser = [gBrowserByWindow objectForKey:tWin];
        CHECK(DPCloseOwnedLittleDiaPopup(tWin, tPage) && tPage.closeCalls == 1,
              "DPCloseOwnedLittleDiaPopup closes owned unpromoted popup page");
        CHECK(!DPCloseOwnedLittleDiaPopup(tWin, tPage) && tPage.closeCalls == 1,
              "DPCloseOwnedLittleDiaPopup closes page exactly once");

        _TtC5Popup19PlatformPopupWindow *promoWin = DPClaimedPopup(NO);
        FakeRoutePage *pPage = DPLittleDiaPage(promoWin);
        DPPromoteLittleDiaWindow(promoWin);
        CHECK(!DPCloseOwnedLittleDiaPopup(promoWin, pPage) && pPage.closeCalls == 0,
              "DPCloseOwnedLittleDiaPopup never closes a promoted page");

        _TtC5Popup19PlatformPopupWindow *xWin = DPClaimedPopup(NO);
        FakeRoutePage *xPage = DPLittleDiaPage(xWin);
        FakePopupBrowser *otherNormal = [FakePopupBrowser new];
        otherNormal.browserType = 0;
        [gBrowserByPage setObject:otherNormal forKey:xPage];
        CHECK(!DPCloseOwnedLittleDiaPopup(xWin, xPage) && xPage.closeCalls == 0,
              "DPCloseOwnedLittleDiaPopup never closes a page transferred to a normal browser");
        (void)tBrowser;

        _TtC5Popup19PlatformPopupWindow *dcWin = DPClaimedPopup(NO);
        FakeRoutePage *dcPage = DPLittleDiaPage(dcWin);
        id fakeWC = [_TtC3ADK18WebContentChromium new];
        [fakeWC webContents:dcPage didCloseWithSessionID:@"s1"];
        CHECK(!DPCloseOwnedLittleDiaPopup(dcWin, dcPage) && dcPage.closeCalls == 0,
              "DPCloseOwnedLittleDiaPopup skips close when webContents:didCloseWithSessionID already ran");

        // Overlay panel beforeunload: canceled close keeps panel intact; allowed close tears down page once.
        FakePopupBrowser *buBrRaw = nil; FakeRoutePage *buPage = nil;
        _TtC5Popup19PlatformPopupWindow *buWin = DPNewClaimed(baseFrame, NO, YES, NO, @{ @"overFullScreen" : @YES, @"source" : @4242 }, &buBrRaw, &buPage);
        FakeBeforeUnloadBrowser *buBrowser = (FakeBeforeUnloadBrowser *)buBrRaw;
        DPLittleDiaFullScreenPanel *buPanel = (DPLittleDiaFullScreenPanel *)DPActiveLittleDiaWindow(buWin);
        NSView *buOrig = buPanel.contentView;
        CHECK([buPanel isKindOfClass:DPLittleDiaFullScreenPanel.class], "beforeunload fixture uses DPLittleDiaFullScreenPanel");
        [buPanel performClose:nil];
        DPDrainMainQueue(0.05);
        CHECK(buBrowser.tryCloseCalls == 1 && !buPanel.closing && buPanel.contentView == buOrig && buPage.closeCalls == 0,
              "canceled beforeunload keeps overlay panel open, contentView intact, and page unclosed");
        buBrowser.allowClose = YES;
        [buPanel performClose:nil];
        DPDrainMainQueue(0.05);
        CHECK(buBrowser.tryCloseCalls == 2 && buBrowser.skipCloseCalls == 1 && buPanel.closing && buPage.closeCalls == 1,
              "allowed beforeunload tears down overlay panel, closes owned page once, and closes popup browser once with skip=YES");

        NSRect wantedFrame = NSMakeRect(300, 200, 900, 560);
        FakePopupBrowser *plainBrowser = [FakePopupBrowser new];
        plainBrowser.browserType = 2;
        _TtC5Popup19PlatformPopupWindow *plainPop = [[_TtC5Popup19PlatformPopupWindow alloc] initWithContentRect:wantedFrame
                                                                                                      styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskResizable
                                                                                                        backing:NSBackingStoreBuffered defer:NO];
        [gBrowserByWindow setObject:plainBrowser forKey:plainPop];
        [plainPop setFrame:wantedFrame display:NO animate:NO];
        CHECK(fabs(NSHeight(plainPop.frame) - 600.0) < 1.0 && fabs(NSMinY(plainPop.frame) - 160.0) < 1.0,
              "normal non-Little-Dia popup preserves original setFrame:display:animate:NO behavior");

        _TtC5Popup19PlatformPopupWindow *ldFramePop = DPNewClaimed(wantedFrame, NO, NO, YES, @{}, NULL, NULL);
        [ldFramePop setFrame:wantedFrame display:NO animate:NO];
        CHECK(fabs(NSWidth(ldFramePop.frame) - 900.0) < 1.0 && fabs(NSHeight(ldFramePop.frame) - 560.0) < 1.0
              && fabs(NSMinX(ldFramePop.frame) - 300.0) < 1.0 && fabs(NSMinY(ldFramePop.frame) - 200.0) < 1.0,
              "unpromoted Little Dia popup bypasses Dia's +40/-40 quirk on setFrame:display:animate:NO");
        DPPromoteLittleDiaWindow(ldFramePop);
        [ldFramePop setFrame:wantedFrame display:NO animate:NO];
        CHECK(fabs(NSHeight(ldFramePop.frame) - 600.0) < 1.0 && fabs(NSMinY(ldFramePop.frame) - 160.0) < 1.0,
              "promoted Little Dia popup restores original setFrame:display:animate:NO behavior");

        FakePopupBrowser *dcBrRaw = nil; FakeRoutePage *dcOwnedPage = nil;
        _TtC5Popup19PlatformPopupWindow *dcBacking = DPNewClaimed(wantedFrame, NO, YES, YES, @{ @"overFullScreen" : @YES }, &dcBrRaw, &dcOwnedPage);
        FakeBeforeUnloadBrowser *dcBrowser = (FakeBeforeUnloadBrowser *)dcBrRaw;
        CHECK((dcBacking.collectionBehavior & NSWindowCollectionBehaviorFullScreenNone) != 0
              && (dcBacking.collectionBehavior & NSWindowCollectionBehaviorFullScreenPrimary) == 0,
              "compact Little Dia popup gets NSWindowCollectionBehaviorFullScreenNone so it cannot itself enter fullscreen");
        DPLittleDiaFullScreenPanel *dcPanel = DPGet(dcBacking, &DPHostPanelKey);
        CHECK(dcPanel && (dcPanel.collectionBehavior & NSWindowCollectionBehaviorManaged)
              && !(dcPanel.collectionBehavior & (NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorMoveToActiveSpace))
              && (dcPanel.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) != 0,
              "fullscreen popup participates in Spaces without following Dia");
        [dcPanel close];
        DPDrainMainQueue(0.05);
        CHECK(dcPanel.closing && DPLittleDiaWindowIsClosed(dcBacking) && dcOwnedPage.closeCalls == 1 && dcBrowser.skipCloseCalls == 1,
              "direct [panel close] tears down backing popup, closes owned page once, and never leaves hidden audio orphaned");

        _TtC5Popup19PlatformPopupWindow *mfWin = DPClaimedPopup(YES);
        DPEnterLittleDiaMediaFullScreen(DPLittleDiaPage(mfWin));
        DPMediaFullScreenState *mfSt = DPGet(mfWin, &DPMediaFullScreenKey);
        [mfSt.fsWindow windowDidEnterFullScreen:[NSNotification notificationWithName:@"" object:mfSt.fsWindow]];
        DPPromoteLittleDiaWindow(mfWin);
        CHECK(DPLittleDiaWindowIsPromoted(mfWin) && !DPLittleDiaWindowIsMediaFullScreen(mfWin),
              "DPPromoteLittleDiaWindow exits media FS before marking promoted");

        _TtC5Popup19PlatformPopupWindow *mfWin2 = DPClaimedPopup(YES);
        DPEnterLittleDiaMediaFullScreen(DPLittleDiaPage(mfWin2));
        DPMediaFullScreenState *mfSt2 = DPGet(mfWin2, &DPMediaFullScreenKey);
        DPMediaFullScreenWindow *mfFS2 = mfSt2.fsWindow;
        DPPromoteLittleDiaWindow(mfWin2);
        CHECK(mfSt2.promotedAfterExit && mfSt2.exitPending && !DPLittleDiaWindowIsPromoted(mfWin2),
              "DPPromoteLittleDiaWindow defers during async media FS transition");
        [mfFS2 windowDidExitFullScreen:[NSNotification notificationWithName:@"" object:mfFS2]];
        CHECK(DPLittleDiaWindowIsPromoted(mfWin2) && !DPLittleDiaWindowIsMediaFullScreen(mfWin2),
              "deferred promotion finishes cleanly on windowDidExitFullScreen");

        FakePopupBrowser *cbBrRaw = nil; FakeRoutePage *cbPage = nil;
        _TtC5Popup19PlatformPopupWindow *cbWin = DPNewClaimed(wantedFrame, NO, YES, NO, @{ @"overFullScreen" : @YES }, &cbBrRaw, &cbPage);
        FakeBeforeUnloadBrowser *cbBr = (FakeBeforeUnloadBrowser *)cbBrRaw;
        DPLittleDiaFullScreenPanel *cbPanel = (DPLittleDiaFullScreenPanel *)DPActiveLittleDiaWindow(cbWin);
        DPEnterLittleDiaMediaFullScreen(cbPage);
        DPMediaFullScreenState *cbSt = DPGet(cbWin, &DPMediaFullScreenKey);
        DPMediaFullScreenWindow *cbFS = cbSt.fsWindow;
        [cbPanel orderOut:nil];
        [cbPanel makeKeyAndOrderFront:nil];
        [cbPanel orderFront:nil];
        [cbPanel orderFrontRegardless];
        CHECK(!cbPanel.visible, "overlay panel suppresses orderFront while backing is in media FS");
        [cbFS windowDidEnterFullScreen:[NSNotification notificationWithName:@"" object:cbFS]];
        [cbFS performClose:nil];
        CHECK(cbSt.closeAfterExit && cbSt.phase == DPMediaFSPhaseExiting,
              "media FS performClose requests closeAfterExit and begins exit");
        [cbFS windowDidExitFullScreen:[NSNotification notificationWithName:@"" object:cbFS]];
        DPDrainMainQueue(0.05);
        CHECK(!cbPanel.closing && !DPLittleDiaWindowIsClosed(cbWin) && cbBr.tryCloseCalls == 1
              && cbPanel.contentView != nil && NSEqualRects(cbPanel.frame, wantedFrame) && fabs(cbPanel.alphaValue - 1.0) < 0.01,
              "canceled beforeunload after media FS close keeps overlay open and restored at saved frame");
        cbBr.allowClose = YES;
        [cbPanel performClose:nil];
        DPDrainMainQueue(0.05);
        CHECK(cbPanel.closing && DPLittleDiaWindowIsClosed(cbWin) && cbPage.closeCalls == 1,
              "subsequent allowed close after media FS tears down overlay and owned page once");

        _TtC5Popup19PlatformPopupWindow *kwWin = DPNewClaimed(wantedFrame, NO, YES, YES, @{ @"overFullScreen" : @YES }, NULL, NULL);
        DPLittleDiaFullScreenPanel *kwPanel = (DPLittleDiaFullScreenPanel *)DPActiveLittleDiaWindow(kwWin);
        NSEvent *cmdW = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagCommand
                                        timestamp:0 windowNumber:kwPanel.windowNumber context:nil characters:@"w"
                      charactersIgnoringModifiers:@"w" isARepeat:NO keyCode:13];
        DPLittleDia.on = NO;
        CHECK(![kwPanel performKeyEquivalent:cmdW] && !kwPanel.closing,
              "overlay panel passes Cmd-W through when Little Dia is disabled");
        DPLittleDia.on = YES;
        [kwPanel close];
        DPDrainMainQueue(0.05);

        if (failures) return 1;
        puts("PASS: Little Dia positive ownership, direct claim, fullscreen panel host, media fullscreen, input-independent geometry persistence, and download id safety");
    }
    return 0;
}
