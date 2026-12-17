#import "SitePanelCard.h"
#import "SidebarToolbar.h"
#import <objc/message.h>

// What the panel reads that Dia has no getter for: each window's ArcBrowser, and each page's security state. Hooked from
// Toolbar in Sidebar's .install only, so safe mode, pause and processes that aren't Dia never see these hooks.
static NSMapTable<NSWindow *, id> *DPSiteBrowsers;
static char DPSecurityKey;

static void DPSiteBrowser_setWindow(id self, SEL _cmd, NSWindow *window) {
    DPCallOriginal(DPSiteBrowser_setWindow, self, window);
    if (window && NSThread.isMainThread) [DPSiteBrowsers setObject:self forKey:window];
}

id DPSiteBrowserForWindow(NSWindow *window) { return window ? [DPSiteBrowsers objectForKey:window] : nil; }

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
