// The panel's trackers: nothing hooks Dia before Toolbar in Sidebar's .install; one active-page rule for the field and
// the panel, the focused pane first, Peek and Little Dia never; and the lock from Dia's own security report.
#import "Patches/HideToolbar/SitePanelContext.m"
#import "Patches/HideToolbar/SitePanelTrack.m"
#import "Patches/HideToolbar/SidebarToolbarURL.m"

id DPScriptTab(NSWindow *window, NSString *tabID) { return nil; }
NSString *DPActiveTabID(NSWindow *window) { return nil; }
id DPScriptWindow(NSWindow *window) { return nil; }
NSRect (*DPSitePanelFieldRect)(NSWindow *window);
NSRect DPSidebarFieldWindowRect(NSWindow *window) { return NSMakeRect(1, 2, 3, 4); }
// The sidebar theme DPInstallSitePanel hands the card: a window whose radius was read, else the standard.
static DPSidebarTheme *gTheme;
DPSidebarTheme *DPSidebarThemeFor(NSWindow *window) { return gTheme; }
const CGFloat DPSidebarTileRadius = 10;
CGFloat (*DPSitePanelThemeRadius)(NSWindow *window);
NSNotificationName DPSitePanelThemeNotification;
NSString *const DPSidebarThemeDidChange = @"DPSidebarThemeDidChange";
@implementation DPSidebarTheme
@end

@interface ArcBrowser : NSObject
@property id context;
- (void)setWindow:(NSWindow *)window;
@end
@implementation ArcBrowser
- (void)setWindow:(NSWindow *)window {}
@end
// The Swift-ish chains Dia answers: a browser's context.id, and the window controller's viewModel.delegate.committedFocusedBrowserContextID.profileID.
@interface Node : NSObject
@property id id, viewModel, delegate, committedFocusedBrowserContextID, profileID;
@property NSString *directoryBasename;
@end
@implementation Node
- (id)safeSwiftValueForKey:(NSString *)key { return [self valueForKey:key]; }
@end
@interface FakeController : NSWindowController
@property id viewModel;
@end
@implementation FakeController
- (id)safeSwiftValueForKey:(NSString *)key { return [self valueForKey:key]; }
@end
static Node *Profile(NSString *name) { Node *node = [Node new]; node.directoryBasename = name; return node; }
static ArcBrowser *BrowserOf(NSString *profile) {
    ArcBrowser *browser = [ArcBrowser new];
    Node *context = [Node new];
    context.id = Profile(profile);
    browser.context = context;
    return browser;
}
static void Focus(NSWindow *window, NSString *profile) {
    Node *focused = [Node new], *delegate = [Node new], *model = [Node new];
    focused.profileID = profile ? Profile(profile) : nil;
    delegate.committedFocusedBrowserContextID = focused;
    model.delegate = delegate;
    ((FakeController *)window.windowController).viewModel = model;
}
@interface ArcWebContents : NSObject
@property NSView *nativeView;
@property NSInteger visibility;
@property NSURL *url;
@property BOOL hasFocus;
- (void)setUIDelegate:(id)delegate;
@end
@implementation ArcWebContents
- (void)setUIDelegate:(id)delegate {}
@end
@interface ArcSecureContext : NSObject
@property NSUInteger state;
@end
@implementation ArcSecureContext
@end
@interface _TtC4ADK220WebContentController : NSObject  // A delegate class Dia set before the install.
@end
@implementation _TtC4ADK220WebContentController
- (void)webContents:(id)contents didChangeVisibleSecurityState:(ArcSecureContext *)context {}
@end
@interface DPLateDelegate : _TtC4ADK220WebContentController
@end
@implementation DPLateDelegate
@end
@interface DPOtherDelegate : NSObject
@end
@implementation DPOtherDelegate
- (void)webContents:(id)contents didChangeVisibleSecurityState:(ArcSecureContext *)context {}
@end
@interface _TtC15TabPresentation12PeekHostView : NSView
@end
@implementation _TtC15TabPresentation12PeekHostView
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static ArcWebContents *Page(NSView *host, NSString *url) {
    ArcWebContents *page = [ArcWebContents new];
    page.nativeView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 10, 10)];
    [host addSubview:page.nativeView];
    page.url = [NSURL URLWithString:url];
    return page;
}
static void Show(ArcWebContents *page, NSInteger visibility) { page.visibility = visibility; [page setVisibility:visibility]; }
static void Report(id delegate, id page, NSUInteger state) {
    ArcSecureContext *context = [ArcSecureContext new];
    context.state = state;
    [delegate webContents:page didChangeVisibleSecurityState:context];
}
static DPSiteContext *ContextFor(NSString *url) { return DPSiteContextWith(nil, nil, Page(nil, url)); }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSRect frame = NSMakeRect(-30000, -30000, 300, 200);
        NSWindow *window = [[NSWindow alloc] initWithContentRect:frame styleMask:0 backing:NSBackingStoreBuffered defer:NO];
        NSWindow *little = [[NSWindow alloc] initWithContentRect:frame styleMask:0 backing:NSBackingStoreBuffered defer:NO];
        Class web = ArcWebContents.class, early = _TtC4ADK220WebContentController.class;
        SEL security = @selector(webContents:didChangeVisibleSecurityState:), shown = @selector(setVisibility:);
        IMP diaShow = class_getMethodImplementation(web, shown);

        // Loading the code hooks nothing, nor does asking; only Toolbar in Sidebar's .install does.
        ArcBrowser *browser = [ArcBrowser new];
        [browser setWindow:window];
        ArcWebContents *a = Page(window.contentView, @"https://a.example/x"), *b = Page(window.contentView, @"https://b.example/");
        Show(a, 2);
        CHECK(DPSiteBrowserForWindow(window) == nil && [DPSiteContext contextForWindow:window].webContents == nil, "nothing is tracked before the install");
        CHECK(!DPIsHooked(ArcBrowser.class, @selector(setWindow:), (IMP)DPSiteBrowser_setWindow) && !DPIsHooked(web, shown, (IMP)DPPage_setVisibility)
              && !DPIsHooked(web, @selector(setUIDelegate:), (IMP)DPSitePage_setUIDelegate) && !DPIsHooked(early, security, (IMP)DPSiteDelegate_didChangeSecurity)
              && !DPSitePanelFieldRect, "no Dia class is hooked at load");
        DPInstallSidebarToolbarURL();  // What DPInstallSidebarToolbar calls.
        CHECK(DPSitePanelThemeRadius == DPSiteThemeRadius && DPSitePanelThemeRadius(window) == 10, "the card takes the sidebar's radius: the standard until one is read");
        gTheme = [DPSidebarTheme new];
        gTheme.tileRadius = 8;
        CHECK(DPSitePanelThemeRadius(window) == 8, "then the pinned tiles' itemCornerRadius");
        gTheme = nil;
        CHECK(DPIsHooked(ArcBrowser.class, @selector(setWindow:), (IMP)DPSiteBrowser_setWindow) && DPIsHooked(web, @selector(setUIDelegate:), (IMP)DPSitePage_setUIDelegate)
              && DPIsHooked(early, security, (IMP)DPSiteDelegate_didChangeSecurity), "the install hooks the browser, the page and the delegate Dia had");
        CHECK(DPOriginalIMP(a, shown, (IMP)DPPage_setVisibility) == diaShow, "one tracker: setVisibility: is hooked once, by the field's");
        CHECK(DPSitePanelFieldRect == DPSidebarFieldWindowRect, "the card's field rect is registered, not looked up by name");
        [browser setWindow:window];
        CHECK(DPSiteBrowserForWindow(window) == browser, "then the window's browser is known");

        // A window holds a browser per profile: the focused profile's, nothing when that's unknown, one alone as it is.
        [browser setWindow:nil];
        CHECK(DPSiteBrowserForWindow(window) == nil, "a browser set to no window is dropped");
        FakeController *controller = [FakeController new];  // The window holds its controller weakly
        window.windowController = controller;
        ArcBrowser *main = BrowserOf(@"Default"), *test = BrowserOf(@"Profile 1");
        [main setWindow:window];
        CHECK(DPSiteBrowserForWindow(window) == main, "one browser on the window is returned, focus unknown");
        [test setWindow:window];
        CHECK(DPSiteBrowserForWindow(window) == nil, "several browsers with an unknown focus: none, never a guess");
        Focus(window, @"Profile 1");
        CHECK(DPSiteBrowserForWindow(window) == test, "the focused profile's browser");
        Focus(window, @"Default");
        CHECK(DPSiteBrowserForWindow(window) == main, "focus moves, the browser follows");
        Focus(window, @"Profile 9");
        CHECK(DPSiteBrowserForWindow(window) == nil, "a focus with no browser here: none");
        Focus(window, @"Profile 1");
        [test setWindow:nil];
        CHECK(DPSiteBrowserForWindow(window) == main && DPSiteBrowserForWindow(little) == nil, "a dropped browser is gone; other windows have none");
        ArcBrowser *other = BrowserOf(@"Profile 1");
        [other setWindow:little];
        CHECK(DPSiteBrowserForWindow(little) == other && DPSiteBrowserForWindow(window) == main, "each window has its own");
        [other setWindow:nil];
        [main setWindow:nil];
        [browser setWindow:window];

        // One rule. No focus: the one shown last. A split's focused pane wins. Peek and Little Dia never count.
        Show(a, 2), Show(b, 2);
        CHECK(DPSidebarActivePage(window) == b, "no focus: the page shown last");
        a.hasFocus = YES;
        CHECK(DPSidebarActivePage(window) == a, "the focused pane of a split wins over the one shown last");
        NSView *peekHost = [[_TtC15TabPresentation12PeekHostView alloc] initWithFrame:frame];
        [window.contentView addSubview:peekHost];
        ArcWebContents *peek = Page(peekHost, @"https://peek.example/"), *popup = Page(little.contentView, @"https://little.example/");
        peek.hasFocus = popup.hasFocus = YES;
        Show(peek, 2), Show(popup, 2);
        CHECK(DPSidebarActivePage(window) == a, "a focused Peek or Little Dia page, shown last, never counts");
        a.hasFocus = NO;
        CHECK(DPSidebarActivePage(window) == b || DPSidebarActivePage(window) == a, "nor without focus in the window");
        CHECK(DPSidebarActivePage(window) != peek && DPSidebarActivePage(window) != popup, "Peek's page is never the active one");
        a.hasFocus = YES;
        DPSiteContext *ctx = [DPSiteContext contextForWindow:window];
        CHECK(ctx.webContents == a && [DPSidebarToolbarURL(window) isEqual:a.url.absoluteString] && ctx.browser == browser,
              "the field and the panel name the same page");
        Show(a, 0);
        CHECK(DPSidebarActivePage(window) == b && [DPSidebarToolbarURL(window) isEqual:@"https://b.example/"], "a hidden page isn't active");
        CHECK(DPSidebarActivePage(nil) == nil, "no window, no page");

        // The lock shows only what Dia reported, never the scheme's guess.
        CHECK(ctx.security == 0 && DPSiteSecurityOf(b) == 0, "https with no report is unknown: the lock hides");
        _TtC4ADK220WebContentController *delegate = [_TtC4ADK220WebContentController new];
        Report(delegate, a, 1);
        CHECK([DPSiteContext contextForWindow:window].security == 0 && DPSiteSecurityOf(a) == 1, "a secure report is kept for its page");
        Report(delegate, b, 2);
        CHECK([DPSiteContext contextForWindow:window].security == 2, "an insecure https page says Not Secure");
        Report(delegate, b, 0);
        CHECK(DPSiteSecurityOf(b) == 0, "a None report is unknown again");
        [b setUIDelegate:[DPOtherDelegate new]];
        Report([DPOtherDelegate new], b, 1);
        CHECK(DPSiteSecurityOf(b) == 1, "a delegate class set after the install is hooked as it's set");
        [b setUIDelegate:[DPLateDelegate new]];
        CHECK(class_getMethodImplementation(DPLateDelegate.class, security) == (IMP)DPSiteDelegate_didChangeSecurity, "a subclass isn't hooked twice");

        CHECK([ContextFor(@"https://Example.com/a/b?c=1#d").origin.absoluteString isEqual:@"https://example.com"], "origin drops path and query");
        CHECK([ContextFor(@"http://localhost:3000/x").origin.absoluteString isEqual:@"http://localhost:3000"], "origin keeps port");
        CHECK(ContextFor(nil).origin == nil && ContextFor(@"about:blank").origin == nil, "no url gives no origin");
        CHECK(ContextFor(@"https://a.com").security == 0 && ContextFor(@"http://a.com").security == 0, "the scheme alone says nothing");
    }
    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("site-panel-track: ok\n");
    return 0;
}
