#import "SitePanelCard.h"
#import "SidebarToolbar.h"
#import <objc/message.h>

// What the panel reads that Dia has no getter for: each window's ArcBrowsers, and each page's security state. Hooked from
// Toolbar in Sidebar's .install only, so safe mode, pause and processes that aren't Dia never see these hooks.
static NSMapTable<id, NSWindow *> *DPSiteBrowsers;  // Browser to window: a window holds one browser per profile
static char DPSecurityKey;

static void DPSiteBrowser_setWindow(id self, SEL _cmd, NSWindow *window) {
    DPCallOriginal(DPSiteBrowser_setWindow, self, window);
    if (!NSThread.isMainThread) return;
    if (window) [DPSiteBrowsers setObject:window forKey:self];
    else [DPSiteBrowsers removeObjectForKey:self];
}

static id DPSiteSend(id object, SEL sel) { return [object respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(object, sel) : nil; }

static NSString *DPSiteString(id value) { return [value isKindOfClass:NSString.class] ? value : nil; }

// The profile a browser is for, and the one the window has focused (Dia's Swift view model), as their directory names.
static NSString *DPSiteBrowserProfile(id browser) {
    return DPSiteString(DPSiteSend(DPSiteSend(DPSiteSend(browser, @selector(context)), @selector(id)), @selector(directoryBasename)));
}

static NSString *DPSiteFocusedProfile(NSWindow *window) {
    id delegate = DPSwiftValue(DPSwiftValue(window.windowController, @"viewModel"), @"delegate");
    id focused = DPSwiftValue(delegate, @"committedFocusedBrowserContextID");
    return DPSiteString(DPSwiftValue(DPSwiftValue(focused, @"profileID"), @"directoryBasename"));
}

// The window's only browser; of several, the one for its focused profile; nil if that isn't known, never another profile's.
id DPSiteBrowserForWindow(NSWindow *window) {
    if (!window) return nil;
    NSMutableArray *shown = [NSMutableArray new];
    for (id browser in DPSiteBrowsers.keyEnumerator.allObjects)
        if ([DPSiteBrowsers objectForKey:browser] == window) [shown addObject:browser];
    if (shown.count < 2) return shown.firstObject;
    NSString *focused = DPSiteFocusedProfile(window);
    if (!focused) return nil;
    for (id browser in shown)
        if ([DPSiteBrowserProfile(browser) isEqual:focused]) return browser;
    return nil;
}

// Chromium tells the page's UI delegate when its security state changes; Dia keeps it in Swift. Remember the last report.
static void DPSiteDelegate_didChangeSecurity(id self, SEL _cmd, id webContents, id context) {
    DPCallOriginal(DPSiteDelegate_didChangeSecurity, self, webContents, context);
    if (!NSThread.isMainThread || !webContents) return;
    SEL state = @selector(state);
    NSUInteger value = [context respondsToSelector:state] ? ((NSUInteger (*)(id, SEL))objc_msgSend)(context, state) : 0;
    DPSet(webContents, &DPSecurityKey, value == 1 || value == 2 ? @(value) : nil);  // ArcSecureContextState Secure, Insecure
}

NSInteger DPSiteSecurityOf(id webContents) { return webContents ? [DPGet(webContents, &DPSecurityKey) integerValue] : 0; }

static void DPSiteHookSecurity(Class cls) {
    SEL sel = @selector(webContents:didChangeVisibleSecurityState:);
    if (!cls || ![cls instancesRespondToSelector:sel] || DPIsHooked(cls, sel, (IMP)DPSiteDelegate_didChangeSecurity)) return;
    DPHookClass(cls, sel, (IMP)DPSiteDelegate_didChangeSecurity);
}

// Whichever class Dia makes a page's UI delegate gets the security hook, as it's set.
static void DPSitePage_setUIDelegate(id self, SEL _cmd, id delegate) {
    DPCallOriginal(DPSitePage_setUIDelegate, self, delegate);
    if (delegate && NSThread.isMainThread) DPSiteHookSecurity([delegate class]);
}

// Dia's pinned tile itemCornerRadius, as Toolbar in Sidebar last read it for the window.
static CGFloat DPSiteThemeRadius(NSWindow *window) { return DPSidebarThemeFor(window).tileRadius ?: DPSidebarTileRadius; }

void DPInstallSitePanel(NSRect (*fieldRect)(NSWindow *window)) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPSitePanelFieldRect = fieldRect;
        DPSitePanelThemeRadius = DPSiteThemeRadius;
        DPSitePanelThemeNotification = DPSidebarThemeDidChange;
        DPSiteBrowsers = [NSMapTable weakToWeakObjectsMapTable];
        if (objc_getClass(DPDiaBrowser)) DPHook(DPDiaBrowser, @selector(setWindow:), (IMP)DPSiteBrowser_setWindow);
        if (!objc_getClass(DPDiaWebContents)) return;
        DPHook(DPDiaWebContents, @selector(setUIDelegate:), (IMP)DPSitePage_setUIDelegate);
        DPSiteHookSecurity(objc_getClass(DPDiaWebContentsUIDelegate));  // Delegates set before the install.
        DPSiteHookSecurity(objc_getClass(DPDiaTablessUIDelegate));
    });
}
