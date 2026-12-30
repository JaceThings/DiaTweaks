#import "Patches/LittleDia/Route.m"
#import "Patches/LittleDia/Stack.m"
#import "Patches/LittleDia/Bridge.m"
#import "Patches/LittleDia/Rules.m"

DPPatch DPLittleDia, DPLittleDiaFollowRules, DPLittleDiaRemember, DPLittleDiaRememberPosition;

static NSMutableArray<NSDictionary *> *gClaimed;
static NSMutableArray<NSAppleEventDescriptor *> *gOriginalEvents;
static NSMutableArray<NSArray<NSURL *> *> *gOriginalOpenURLs;
static id gCommandBrowser;
static NSMapTable<NSWindow *, id> *gBrowserByWindow;
static NSMapTable<id, id> *gBrowserByPage;
static NSHashTable<NSWindow *> *gLittleWindows;
static NSMutableArray<NSWindow *> *gPopupPool;
static NSArray<NSValue *> *gLastOpenFrames;
static BOOL gAllowDirectOpen = YES, gAttach = YES, gClaim = YES, gPending, gPromoted;
static NSString *gSupport;
static NSString *gDropped;
static int gCreatedTabs;

BOOL DPTabsAtTop(NSWindow *window) { return NO; }
void DPPutLittleDiaOver(NSWindow *little, NSWindow *window) {}
void DPEditLittleDiaAddress(NSWindow *window) {}
BOOL DPIsLittleDiaWindow(NSWindow *window) { return [gLittleWindows containsObject:window]; }
BOOL DPLittleDiaWindowIsPromoted(NSWindow *window) { return gPromoted; }
BOOL DPLittleDiaWindowIsPromotionPending(NSWindow *window) { return gPending; }
BOOL DPLittleDiaWindowIsClosed(NSWindow *window) { return NO; }
BOOL DPLittleDiaWindowIsMediaFullScreen(NSWindow *window) { return NO; }
BOOL DPLittleDiaActiveFullScreenOnScreen(NSScreen *screen) { return NO; }
NSWindow *DPLittleDiaBackingPopup(NSWindow *window) { return window; }
NSWindow *DPActiveLittleDiaWindow(NSWindow *window) { return window; }
NSRect DPLittleDiaComputeFrame(NSArray<NSValue *> *screenFrames, NSArray<NSValue *> *visibleFrames, NSPoint mouse, NSArray<NSValue *> *openLittleFrames) {
    gLastOpenFrames = [openLittleFrames copy];
    return visibleFrames.count ? visibleFrames[0].rectValue : NSMakeRect(0, 0, 960, 680);
}
id DPLittleDiaPage(NSWindow *window) {
    for (NSDictionary *claim in gClaimed) if (claim[@"window"] == window) return claim[@"page"];
    return nil;
}
NSString *DPLittleDiaURL(NSWindow *window) { return @""; }
NSURL *DPAddressURL(NSString *typed) { return [NSURL URLWithString:typed]; }
void DPBeginPromoteLittleDiaWindow(NSWindow *window) { gPending = YES; }
void DPCancelPromoteLittleDiaWindow(NSWindow *window) { gPending = NO; }
void DPPromoteLittleDiaWindow(NSWindow *window) { gPending = NO; gPromoted = YES; }
void DPDropExtension(NSString *folder) { gDropped = folder; }
NSString *DPAppSupport(NSString *path) { return gSupport; }
id DPCommandBrowser(void) { return gCommandBrowser; }
id DPBrowserOfWindow(NSWindow *window) { return window ? [gBrowserByWindow objectForKey:window] : nil; }
NSWindow *DPBrowserWindow(id browser) { return nil; }
id DPBrowserOfContents(id contents) { return contents ? [gBrowserByPage objectForKey:contents] : nil; }

BOOL DPLittleDiaIsPopupBrowser(id browser) {
    if (!browser || ![browser respondsToSelector:@selector(type)]) return NO;
    long t = ((long (*)(id, SEL))objc_msgSend)(browser, @selector(type));
    return t == 1 || t == 2;
}

NSWindow *DPLittleDiaNativeWindowOfPage(id page) {
    if (!page || ![page respondsToSelector:@selector(nativeView)]) return nil;
    NSView *v = DPMsg(page, @selector(nativeView));
    return [v isKindOfClass:NSView.class] ? v.window : nil;
}

BOOL DPClaimDirectLittleDiaWindow(NSWindow *window, id browser, id page, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *window)) {
    if (!gClaim) return NO;
    [gLittleWindows addObject:window];
    [gClaimed addObject:@{
        @"window" : window,
        @"browser" : browser,
        @"page" : page,
        @"frame" : [NSValue valueWithRect:frame],
    }];
    if (claimed) claimed(window);
    return YES;
}

static NSEventModifierFlags DPEvent_modifierFlags(id self, SEL _cmd) { return 0; }
static NSPoint DPEvent_mouseLocation(id self, SEL _cmd) { return NSMakePoint(-100000, -100000); }

NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";

@interface _TtC5Popup19PlatformPopupWindow : NSWindow
@property int closes;
@end
@implementation _TtC5Popup19PlatformPopupWindow
- (void)performClose:(id)sender { self.closes++; }
@end

@interface ArcWebContentsConfiguration : NSObject
@end
@implementation ArcWebContentsConfiguration
@end

@interface FakeContext : NSObject
@property (nonatomic, copy) NSString *userVisibleName;
@end
@implementation FakeContext
@end

@interface FakeNav : NSObject
@property (nonatomic, strong) NSMutableArray<NSURL *> *loadedURLs;
@end
@implementation FakeNav
- (instancetype)init {
    if ((self = [super init])) _loadedURLs = [NSMutableArray array];
    return self;
}
- (id)load:(NSURL *)url initiatorOrigin:(id)origin {
    if (url) [self.loadedURLs addObject:url];
    return nil;
}
@end

@interface FakePage : NSObject
@property (nonatomic, strong) NSURL *url;
@property BOOL closed;
@property (nonatomic, strong) FakeNav *navigationController;
@property (nonatomic, strong) NSView *nativeView;
@end
@implementation FakePage
- (void)closeWithForegroundCommitTiming:(NSInteger)timing { self.closed = YES; }
- (void)close { self.nativeView = nil; self.navigationController = nil; }
@end

@interface FakeBrowser : NSObject
@property BOOL transfer, notify;
@property long type;
@property (nonatomic, strong) FakeContext *context;
@property (nonatomic, strong) id delegate;
@property (nonatomic, strong) NSMutableArray<FakePage *> *createdPages;
@end
id DPGroupingDelegate(id browser) { return [(FakeBrowser *)browser delegate]; }
@implementation FakeBrowser
- (void)takeOwnershipOfWebContents:(FakePage *)page {
    if (!self.transfer) return;
    [gBrowserByPage setObject:self forKey:page];
    if (self.notify) DPNoteLittleDiaDidCreateWebContents(self, page);
}
- (instancetype)initWithLabel:(NSString *)label type:(long)type {
    if (!(self = [super init])) return nil;
    _type = type;
    _createdPages = [NSMutableArray array];
    FakeContext *ctx = [FakeContext new];
    ctx.userVisibleName = label;
    _context = ctx;
    return self;
}
- (id)createWebContents:(id)cfg {
    FakePage *p = [FakePage new];
    p.navigationController = [FakeNav new];
    [self.createdPages addObject:p];
    [gBrowserByPage setObject:self forKey:p];
    return p;
}
@end

@interface FakeBrowserDelegate : NSObject
@end
@implementation FakeBrowserDelegate
- (void)browser:(FakeBrowser *)browser didCreateNewWebContents:(FakePage *)page isActive:(BOOL)active {
    if (!browser.type) { gCreatedTabs++; return; }
    if (!gAttach) return;
    _TtC5Popup19PlatformPopupWindow *w = [[_TtC5Popup19PlatformPopupWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 400, 300)
                                                                                              styleMask:NSWindowStyleMaskBorderless
                                                                                                backing:NSBackingStoreBuffered defer:NO];
    NSView *v = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 100, 100)];
    [w.contentView addSubview:v];
    page.nativeView = v;
    [gPopupPool addObject:w];
}
@end

@interface FakeAppDelegate : NSObject
@end
@implementation FakeAppDelegate
- (void)didCreateNewBrowser:(FakeBrowser *)browser {
    browser.delegate = [FakeBrowserDelegate new];
}
@end

@interface FakeArcApp : NSObject
@property (nonatomic, strong) NSMutableArray<FakeBrowser *> *openedPopups;
@end
@implementation FakeArcApp
- (instancetype)init {
    if ((self = [super init])) _openedPopups = [NSMutableArray array];
    return self;
}
- (id)createPopupBrowser:(FakeContext *)ctx withDelegate:(id)del {
    if (!gAllowDirectOpen) return nil;
    FakeBrowser *b = [[FakeBrowser alloc] initWithLabel:ctx.userVisibleName type:1];
    b.context = ctx;
    [self.openedPopups addObject:b];
    return b;
}
@end

@interface _TtC13OpenURLClient19OpenURLEventManager : NSObject
- (void)handleEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)reply;
@end
@implementation _TtC13OpenURLClient19OpenURLEventManager
- (void)handleEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)reply {
    [gOriginalEvents addObject:event];
}
@end

@interface _TtC15BoostBrowserMac11AppDelegate : NSObject
- (void)application:(NSApplication *)app openURLs:(NSArray<NSURL *> *)urls;
@end
@implementation _TtC15BoostBrowserMac11AppDelegate
- (void)application:(NSApplication *)app openURLs:(NSArray<NSURL *> *)urls {
    [gOriginalOpenURLs addObject:urls];
}
@end

static int failures;
static void expect(BOOL ok, NSString *what) {
    if (ok) return;
    failures++;
    printf("FAIL: %s\n", what.UTF8String);
}

@interface FakeEvent : NSObject <NSCopying>
@property (nonatomic, strong) NSAppleEventDescriptor *inner;
@property (nonatomic, strong) NSNumber *senderPID;
@end
@implementation FakeEvent
- (AEEventClass)eventClass { return self.inner.eventClass; }
- (AEEventID)eventID { return self.inner.eventID; }
- (NSAppleEventDescriptor *)paramDescriptorForKeyword:(AEKeyword)keyword { return [self.inner paramDescriptorForKeyword:keyword]; }
- (NSAppleEventDescriptor *)attributeDescriptorForKeyword:(AEKeyword)keyword {
    if (keyword == keySenderPIDAttr && self.senderPID) return [NSAppleEventDescriptor descriptorWithInt32:self.senderPID.intValue];
    return [self.inner attributeDescriptorForKeyword:keyword];
}
- (id)copyWithZone:(NSZone *)zone {
    FakeEvent *copy = [FakeEvent new];
    copy.inner = [self.inner copy];
    copy.senderPID = self.senderPID;
    return copy;
}
@end

static NSAppleEventDescriptor *makeEvent(AEEventClass cls, AEEventID eid, NSAppleEventDescriptor *direct, pid_t senderPID, BOOL setSenderPID, NSAppleEventDescriptor *address) {
    NSAppleEventDescriptor *event = [NSAppleEventDescriptor appleEventWithEventClass:cls eventID:eid
                                                                    targetDescriptor:address ?: NSAppleEventDescriptor.nullDescriptor
                                                                            returnID:kAutoGenerateReturnID transactionID:kAnyTransactionID];
    if (direct) [event setParamDescriptor:direct forKeyword:keyDirectObject];
    FakeEvent *wrapped = [FakeEvent new];
    wrapped.inner = event;
    if (setSenderPID) wrapped.senderPID = @(senderPID);
    return (NSAppleEventDescriptor *)wrapped;
}

static NSAppleEventDescriptor *makeGetURL(NSString *url, pid_t senderPID, BOOL setSenderPID) {
    return makeEvent(kInternetEventClass, kAEGetURL, url ? [NSAppleEventDescriptor descriptorWithString:url] : nil, senderPID, setSenderPID, nil);
}

static NSWindow *invisibleWindow(void) {
    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 100, 100)
                                              styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    w.alphaValue = 0;
    w.ignoresMouseEvents = YES;
    return w;
}

static void reset(FakeBrowser *browser, FakeArcApp *arcApp) {
    [gClaimed removeAllObjects];
    [gOriginalEvents removeAllObjects];
    [gOriginalOpenURLs removeAllObjects];
    [arcApp.openedPopups removeAllObjects];
    [gPopupPool removeAllObjects];
    [gBrowserByWindow removeAllObjects];
    [gBrowserByPage removeAllObjects];
    [DPPutAway removeAllObjects];
    [DPVeiled removeAllObjects];
    gLastNormalBrowser = nil;
    gCommandBrowser = browser;
    gAllowDirectOpen = gAttach = gClaim = YES;
    gPromoted = gPending = NO;
    DPLittleDia.on = YES;
    DPLittleDiaFollowRules.on = NO;
    DPLittleDiaRemember.on = NO;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPHookClass(object_getClass(NSEvent.class), @selector(modifierFlags), (IMP)DPEvent_modifierFlags);
        DPHookClass(object_getClass(NSEvent.class), @selector(mouseLocation), (IMP)DPEvent_mouseLocation);
        gClaimed = [NSMutableArray array];
        gOriginalEvents = [NSMutableArray array];
        gOriginalOpenURLs = [NSMutableArray array];
        gPopupPool = [NSMutableArray array];
        gBrowserByWindow = [NSMapTable weakToStrongObjectsMapTable];
        gBrowserByPage = [NSMapTable weakToStrongObjectsMapTable];
        gLittleWindows = [NSHashTable weakObjectsHashTable];
        DPPutAway = [NSMutableArray array];
        DPVeiled = [NSMapTable weakToStrongObjectsMapTable];
        gLaunchedAt = NSProcessInfo.processInfo.systemUptime - 60;

        FakeArcApp *arcApp = [FakeArcApp new];
        FakeAppDelegate *arcAppDel = [FakeAppDelegate new];
        gArcApp = arcApp;
        gArcAppDelegate = arcAppDel;

        DPInstallLittleDiaRoute();
        _TtC13OpenURLClient19OpenURLEventManager *manager = [_TtC13OpenURLClient19OpenURLEventManager new];
        _TtC15BoostBrowserMac11AppDelegate *delegate = [_TtC15BoostBrowserMac11AppDelegate new];
        FakeBrowser *browser = [[FakeBrowser alloc] initWithLabel:@"main" type:0];
        browser.delegate = [FakeBrowserDelegate new];
        gSupport = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSFileManager *files = NSFileManager.defaultManager;
        for (NSString *name in @[ @"little-dia-97db8552", @"little-dia-backup" ])
            [files createDirectoryAtPath:[gSupport stringByAppendingPathComponent:name] withIntermediateDirectories:YES attributes:nil error:nil];
        DPDropLegacyLittleDiaExtensions();
        expect([gDropped.lastPathComponent isEqual:@"little-dia-97db8552"] && ![files fileExistsAtPath:gDropped]
               && [files fileExistsAtPath:[gSupport stringByAppendingPathComponent:@"little-dia-backup"]], @"remove only generated extension directories");
        [files removeItemAtPath:gSupport error:nil];

        reset(browser, arcApp);
        NSURL *same = [NSURL URLWithString:@"https://example.com/same"];
        DPOpenLinkInLittleDia(same);
        DPOpenLinkInLittleDia(same);
        expect(gClaimed.count == 2 && gClaimed[0][@"page"] != gClaimed[1][@"page"]
               && gClaimed[0][@"window"] != gClaimed[1][@"window"], @"identical links have independent pages and windows");
        if (gClaimed.count == 2) {
            _TtC5Popup19PlatformPopupWindow *w = gClaimed[0][@"window"];
            expect(!DPPromoteDirectLittleDiaWindow(w) && !gPending && !w.closes && !gCreatedTabs, @"failed transfer leaves the popup intact");
            browser.transfer = browser.notify = YES;
            expect(DPPromoteDirectLittleDiaWindow(w) && gPromoted && w.closes == 1 && !gCreatedTabs
                   && DPBrowserOfContents(gClaimed[0][@"page"]) == browser, @"promote exact page without duplicate delegate callback");
            gPromoted = browser.notify = NO;
            expect(DPPromoteDirectLittleDiaWindow(gClaimed[1][@"window"]) && gCreatedTabs == 1, @"deliver missing transfer callback once");
        }
        for (int i = 0; i < 2; i++) {
            reset(browser, arcApp);
            gAttach = i == 1;
            gClaim = !gAttach;
            DPOpenLinkInLittleDia(same);
            FakePage *page = arcApp.openedPopups.lastObject.createdPages.lastObject;
            expect(page && !page.navigationController && !gClaimed.count, @"failed attachment or claim closes the page");
        }
        NSAppleEventDescriptor *nullReply = [NSAppleEventDescriptor nullDescriptor];

        reset(browser, arcApp);
        [manager handleEvent:makeGetURL(@"https://docs.ankiweb.net/intro.html", getpid() + 1, YES) withReplyEvent:nullReply];
        expect(gClaimed.count == 1 && gOriginalEvents.count == 0, @"external https GURL routes directly to Little Dia");
        if (gClaimed.count == 1) {
            FakePage *p = gClaimed[0][@"page"];
            expect(p.navigationController.loadedURLs.count == 1
                   && [p.navigationController.loadedURLs[0].absoluteString isEqual:@"https://docs.ankiweb.net/intro.html"],
                   @"direct route navigates straight to target URL with no bootstrap bounce");
        }

        reset(browser, arcApp);
        [manager handleEvent:makeGetURL(@"  HTTPS://jisho.org/search/食べる [1] \n", getpid() + 1, YES) withReplyEvent:nullReply];
        expect(gClaimed.count == 1 && gOriginalEvents.count == 0, @"trimmed Unicode/spaced URL routes to Little Dia");
        if (gClaimed.count == 1) {
            FakePage *p = gClaimed[0][@"page"];
            NSString *encoded = p.navigationController.loadedURLs.firstObject.absoluteString ?: @"";
            expect([encoded hasPrefix:@"HTTPS://jisho.org/search/"] && [encoded containsString:@"%20"],
                   @"invalid characters percent-encoded in target URL");
        }

        reset(browser, arcApp);
        NSAppleEventDescriptor *list1 = [NSAppleEventDescriptor listDescriptor];
        [list1 insertDescriptor:[NSAppleEventDescriptor descriptorWithString:@"https://example.com/one"] atIndex:1];
        [manager handleEvent:makeEvent(kInternetEventClass, kAEGetURL, list1, getpid() + 1, YES, nil) withReplyEvent:nullReply];
        expect(gClaimed.count == 1 && gOriginalEvents.count == 0, @"1-item typeAEList routes to Little Dia");

        reset(browser, arcApp);
        NSAppleEventDescriptor *list2 = [NSAppleEventDescriptor listDescriptor];
        [list2 insertDescriptor:[NSAppleEventDescriptor descriptorWithString:@"https://example.com/a"] atIndex:1];
        [list2 insertDescriptor:[NSAppleEventDescriptor descriptorWithString:@"https://example.com/b"] atIndex:2];
        [manager handleEvent:makeEvent(kInternetEventClass, kAEGetURL, list2, getpid() + 1, YES, nil) withReplyEvent:nullReply];
        expect(gClaimed.count == 2 && gOriginalEvents.count == 0, @"2-item typeAEList routes both URLs to Little Dia");
        if (gClaimed.count == 2) {
            expect(gClaimed[0][@"window"] != gClaimed[1][@"window"], @"multi-link AEList creates distinct popup windows");
            FakePage *p0 = gClaimed[0][@"page"], *p1 = gClaimed[1][@"page"];
            expect([p0.navigationController.loadedURLs.firstObject.absoluteString isEqual:@"https://example.com/a"]
                   && [p1.navigationController.loadedURLs.firstObject.absoluteString isEqual:@"https://example.com/b"],
                   @"each direct popup receives its own link URL");
        }

        reset(browser, arcApp);
        [manager handleEvent:makeGetURL(@"file:///tmp/notes.html", getpid() + 1, YES) withReplyEvent:nullReply];
        [manager handleEvent:makeGetURL(@"mailto:test@example.com", getpid() + 1, YES) withReplyEvent:nullReply];
        [manager handleEvent:makeEvent(kCoreEventClass, kAEOpenDocuments, [NSAppleEventDescriptor descriptorWithString:@"https://example.com"], getpid() + 1, YES, nil) withReplyEvent:nullReply];
        expect(gClaimed.count == 0 && gOriginalEvents.count == 3, @"non-web schemes and non-GURL pass straight through");

        reset(browser, arcApp);
        [manager handleEvent:makeGetURL(@"https://example.com/self-spid", getpid(), YES) withReplyEvent:nullReply];
        expect(gClaimed.count == 0 && gOriginalEvents.count == 1, @"self-sent GURL via keySenderPIDAttr stays a tab");

        reset(browser, arcApp);
        pid_t me = getpid();
        NSAppleEventDescriptor *targetSelf = [NSAppleEventDescriptor descriptorWithDescriptorType:typeKernelProcessID bytes:&me length:sizeof(me)];
        [manager handleEvent:makeEvent(kInternetEventClass, kAEGetURL, [NSAppleEventDescriptor descriptorWithString:@"https://example.com/target-self"], 0, NO, targetSelf) withReplyEvent:nullReply];
        expect(gClaimed.count == 1 && gOriginalEvents.count == 0, @"incoming GURL targeted at self without spid still routes to Little Dia");

        reset(browser, arcApp);
        DPLittleDia.on = NO;
        [manager handleEvent:makeGetURL(@"https://example.com/off", getpid() + 1, YES) withReplyEvent:nullReply];
        [delegate application:NSApp openURLs:@[ [NSURL URLWithString:@"https://example.com/off-delegate"] ]];
        expect(gClaimed.count == 0 && gOriginalEvents.count == 1 && gOriginalOpenURLs.count == 1, @"off-tweak passes both GURL and openURLs untouched");

        reset(browser, arcApp);
        DPLittleDiaFollowRules.on = YES;
        [manager handleEvent:makeGetURL(@"https://example.com/rules", getpid() + 1, YES) withReplyEvent:nullReply];
        [delegate application:NSApp openURLs:@[ [NSURL URLWithString:@"https://example.com/rules-delegate"] ]];
        expect(gClaimed.count == 0 && gOriginalEvents.count == 1 && gOriginalOpenURLs.count == 1, @"Follow Rules passes both GURL and openURLs untouched");
        DPOpenLinkInLittleDia([NSURL URLWithString:@"https://example.com/context-menu"]);
        expect(gClaimed.count == 1, @"Follow Rules still allows explicit Open Link in Little Dia / Launcher");

        reset(browser, arcApp);
        DPLittleDiaFollowRules.on = YES;
        DPLittleDiaRulePopups.on = YES;
        FakeBrowser *selected = [[FakeBrowser alloc] initWithLabel:@"work" type:0];
        FakePage *tab = [selected createWebContents:nil];
        NSURL *target = [NSURL URLWithString:@"https://example.com/work"];
        tab.url = target;
        expect(!DPOpenRulePopup(tab, selected, selected.context, target, @{}) && !tab.closed, @"never replace a navigated tab");
        tab.url = nil;
        gClaim = NO;
        expect(!DPOpenRulePopup(tab, selected, selected.context, target, @{}) && !tab.closed, @"failed popup preserves the provisional tab");
        gClaim = YES;
        expect(DPOpenRulePopup(tab, selected, selected.context, target, @{}) && tab.closed &&
               arcApp.openedPopups.lastObject.context == selected.context && gClaimed.count == 1,
               @"use Dia’s selected profile even when the front browser differs, then close the blank tab");
        DPLittleDiaRulePopups.on = NO;

        reset(browser, arcApp);
        [delegate application:NSApp openURLs:@[ [NSURL URLWithString:@"https://example.com/direct"] ]];
        expect(gClaimed.count == 1 && gOriginalOpenURLs.count == 0, @"application:openURLs: routes external https URL to Little Dia");

        reset(browser, arcApp);
        NSURL *localFile = [NSURL URLWithString:@"file:///tmp/card.pdf"];
        NSURL *webLink = [NSURL URLWithString:@"https://example.com/card"];
        [delegate application:NSApp openURLs:@[ localFile, webLink ]];
        expect(gClaimed.count == 1 && gOriginalOpenURLs.count == 1 && [gOriginalOpenURLs[0] isEqual:@[ localFile ]],
               @"application:openURLs: splits web URL to Little Dia and forwards file URL to original");

        reset(browser, arcApp);
        gAllowDirectOpen = NO;
        [delegate application:NSApp openURLs:@[ webLink ]];
        expect(gClaimed.count == 0 && gOriginalOpenURLs.count == 1 && [gOriginalOpenURLs[0] isEqual:@[ webLink ]],
               @"application:openURLs: falls back to original when direct popup creation fails");

        reset(browser, arcApp);
        NSWindow *backWin = invisibleWindow(), *frontWin = invisibleWindow();
        FakeBrowser *frontBrowser = [[FakeBrowser alloc] initWithLabel:@"front" type:0];
        FakeBrowser *backBrowser = [[FakeBrowser alloc] initWithLabel:@"back" type:0];
        [gBrowserByWindow setObject:frontBrowser forKey:frontWin];
        [gBrowserByWindow setObject:backBrowser forKey:backWin];
        [backWin orderFront:nil];
        [frontWin orderFront:nil];
        [DPVeiled setObject:@1.0 forKey:backWin];
        [DPVeiled setObject:@1.0 forKey:frontWin];
        gCommandBrowser = nil;
        [manager handleEvent:makeGetURL(@"https://example.com/hidden-multi", getpid() + 1, YES) withReplyEvent:nullReply];
        expect(arcApp.openedPopups.count == 1 && [arcApp.openedPopups[0].context.userVisibleName isEqual:@"front"] && gOriginalEvents.count == 0,
               @"hidden multi-profile Dia routes via front put-away window browser context");
        expect(!frontWin.visible && !backWin.visible && DPPutAwayWindows().count == 2, @"hidden windows stay put away");
        [frontWin orderOut:nil];
        [backWin orderOut:nil];

        reset(browser, arcApp);
        gCommandBrowser = nil;
        gLaunchedAt = NSProcessInfo.processInfo.systemUptime;
        [manager handleEvent:makeGetURL(@"https://example.com/waits", getpid() + 1, YES) withReplyEvent:nullReply];
        expect(gClaimed.count == 0 && gOriginalEvents.count == 0, @"a link waits during launch when no normal browser context exists yet");
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.35]];
        DPLittleDia.on = NO;
        gCommandBrowser = browser;
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.35]];
        expect(gClaimed.count == 0 && gOriginalEvents.count == 1,
               @"a waiting link goes back to Dia once Little Dia is switched off");
        DPLittleDia.on = YES;
        expect(DPLittleDiaReady(), @"DPLittleDiaReady reports YES when ArcBrowserApplication, delegate, and normal browser are available");

        reset(browser, arcApp);
        NSPanel *fsOverlay = [[NSPanel alloc] initWithContentRect:NSMakeRect(140, 160, 640, 420)
                                                        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskNonactivatingPanel
                                                          backing:NSBackingStoreBuffered defer:NO];
        [gLittleWindows addObject:fsOverlay];
        [fsOverlay orderFront:nil];
        gLastOpenFrames = nil;
        DPOpenLinkInLittleDia([NSURL URLWithString:@"https://example.com/cascade-panel"]);
        expect(![NSApp.orderedWindows containsObject:fsOverlay]
               && [gLastOpenFrames containsObject:[NSValue valueWithRect:fsOverlay.frame]],
               @"DPLittleDiaFrame inspects NSApp.windows so visible NSPanel overlays cascade instead of stacking");
        [fsOverlay orderOut:nil];
        [gLittleWindows removeObject:fsOverlay];
    }
    if (failures) return 1;
    puts("PASS: Little Dia direct extension-free routing, AE lists, Unicode URLs, openURLs, and hidden multi-profile windows");
    return 0;
}
