#import "LittleDia.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import <objc/message.h>

static __weak id gArcApp;
static __weak id gArcAppDelegate;
static __weak id gLastNormalBrowser;
static __weak id gTransferPage;
static BOOL gTransferSawDidCreate;
static NSTimeInterval gLaunchedAt;
static const NSTimeInterval DPLaunchTime = 20;

BOOL DPLittleDiaIsNormalBrowser(id browser) {
    if (!browser || ![browser respondsToSelector:@selector(type)]) return NO;
    return ((long (*)(id, SEL))objc_msgSend)(browser, @selector(type)) == 0;
}

static id DPBrowserContext(id browser) {
    return [browser respondsToSelector:@selector(context)] ? DPMsg(browser, @selector(context)) : nil;
}

static id DPApp_init(id self, SEL _cmd, id delegate) {
    id result = DPCallOriginal(DPApp_init, self, delegate);
    gArcApp = result ?: self;
    if (delegate) gArcAppDelegate = delegate;
    return result;
}

static void DPApp_setDelegate(id self, SEL _cmd, id delegate) {
    gArcApp = self;
    gArcAppDelegate = delegate;
    DPCallOriginal(DPApp_setDelegate, self, delegate);
}

void DPNoteLittleDiaDidCreateWebContents(id browser, id page) {
    if (gTransferPage && page == gTransferPage && DPLittleDiaIsNormalBrowser(browser)) gTransferSawDidCreate = YES;
}

static void DPDropLegacyLittleDiaExtensions(void) {
    NSString *parent = DPAppSupport(@"DiaPatches");
    NSFileManager *files = NSFileManager.defaultManager;
    for (NSString *name in [files contentsOfDirectoryAtPath:parent error:nil]) {
        if ([name rangeOfString:@"^little-dia-[0-9a-f]{8}$" options:NSRegularExpressionSearch].location == NSNotFound) continue;
        NSString *path = [parent stringByAppendingPathComponent:name];
        DPDropExtension(path);
        [files removeItemAtPath:path error:nil];
    }
}

void DPInstallLittleDiaBridge(void) {
    gLaunchedAt = NSProcessInfo.processInfo.systemUptime;
    DPDropLegacyLittleDiaExtensions();
    DPHook("ArcBrowserApplication", @selector(init:), (IMP)DPApp_init);
    DPHook("ArcBrowserApplication", @selector(setBrowserApplicationDelegate:), (IMP)DPApp_setDelegate);
}

static BOOL gCreatingDirectPopup;
static BOOL gSuppressPopupOrderFront;
BOOL DPLittleDiaIsCreatingDirectPopup(void) { return gCreatingDirectPopup; }
BOOL DPLittleDiaShouldSuppressPopupOrderFront(void) { return gSuppressPopupOrderFront; }

static BOOL DPCanCreateDirectPopup(id app, id appDelegate) {
    return app && appDelegate
        && [app respondsToSelector:@selector(createPopupBrowser:withDelegate:)]
        && [appDelegate respondsToSelector:@selector(didCreateNewBrowser:)]
        && objc_getClass(DPDiaWebContentsConfiguration) != Nil;
}

// A profile name is editable and need not be unique. Transfer only within the same context.
static BOOL DPMatchesBrowser(id browser, id context) {
    if (!DPLittleDiaIsNormalBrowser(browser)) return NO;
    id candidate = DPBrowserContext(browser);
    return candidate && (!context || [candidate isEqual:context]);
}

static id DPLittleDiaNormalBrowser(id context) {
    for (NSWindow *window in NSApp.orderedWindows) {
        if (!window.visible && !window.miniaturized) continue;
        id browser = DPBrowserOfWindow(window);
        if (DPMatchesBrowser(browser, context)) return browser;
    }
    for (NSWindow *window in DPPutAwayWindows()) {
        id browser = DPBrowserOfWindow(window);
        if (DPMatchesBrowser(browser, context)) return browser;
    }
    id command = DPCommandBrowser();
    if (DPMatchesBrowser(command, context)) return command;
    for (NSWindow *window in NSApp.windows) {
        id browser = DPBrowserOfWindow(window);
        if (DPMatchesBrowser(browser, context)) return browser;
    }
    return DPMatchesBrowser(gLastNormalBrowser, context) ? gLastNormalBrowser : nil;
}

BOOL DPLittleDiaReady(void) {
    id app = gArcApp, del = gArcAppDelegate;
    if (!DPCanCreateDirectPopup(app, del)) return NO;
    return DPLittleDiaNormalBrowser(nil) != nil;
}

BOOL DPLittleDiaStarting(void) {
    if (DPLittleDiaReady()) return NO;
    return NSProcessInfo.processInfo.systemUptime - gLaunchedAt < DPLaunchTime;
}

static void DPCloseUnownedPopup(id browser, id page) {
    if (page && [page respondsToSelector:@selector(close)]) {
        ((void (*)(id, SEL))objc_msgSend)(page, @selector(close));
    }
    NSWindow *win = browser ? DPBrowserWindow(browser) : nil;
    if (win && DPIsKind(win, DPDiaPopupWindow)) {
        [win close];
    }
    if (browser && DPLittleDiaIsPopupBrowser(browser) && [browser respondsToSelector:@selector(tryToCloseSkipBeforeUnloadHandlers:callback:)]) {
        ((void (*)(id, SEL, BOOL, id))objc_msgSend)(browser, @selector(tryToCloseSkipBeforeUnloadHandlers:callback:), YES, ^(BOOL ok) {});
    }
}

BOOL DPOpenDirectLittleDia(NSURL *url, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *window)) {
    id normal = DPLittleDiaNormalBrowser(nil);
    if (normal) gLastNormalBrowser = normal;
    return DPOpenLittleDiaInContext(DPBrowserContext(normal), url, frame, noted, claimed);
}

BOOL DPOpenLittleDiaInContext(id ctx, NSURL *url, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *)) {
    if (!DPLittleDia.on || !ctx || !url.absoluteString.length) return NO;
    id app = gArcApp, appDel = gArcAppDelegate;
    if (!DPCanCreateDirectPopup(app, appDel)) return NO;

    BOOL isBlank = [url.absoluteString caseInsensitiveCompare:@"about:blank"] == NSOrderedSame;
    id popBrowser = ((id (*)(id, SEL, id, id))objc_msgSend)(app, @selector(createPopupBrowser:withDelegate:), ctx, nil);
    if (!popBrowser || ![popBrowser respondsToSelector:@selector(createWebContents:)] || !DPLittleDiaIsPopupBrowser(popBrowser)
        || ![DPBrowserContext(popBrowser) isEqual:ctx]) {
        DPCloseUnownedPopup(popBrowser, nil);
        return NO;
    }

    ((void (*)(id, SEL, id))objc_msgSend)(appDel, @selector(didCreateNewBrowser:), popBrowser);
    id popDel = DPGroupingDelegate(popBrowser);
    if (!popDel || ![popDel respondsToSelector:@selector(browser:didCreateNewWebContents:isActive:)]) {
        DPCloseUnownedPopup(popBrowser, nil);
        return NO;
    }

    Class cfgClass = objc_getClass(DPDiaWebContentsConfiguration);
    id cfg = [cfgClass new];
    id page = cfg ? ((id (*)(id, SEL, id))objc_msgSend)(popBrowser, @selector(createWebContents:), cfg) : nil;
    id nav = (page && [page respondsToSelector:@selector(navigationController)]) ? DPMsg(page, @selector(navigationController)) : nil;
    if (!page || (!isBlank && ![nav respondsToSelector:@selector(load:initiatorOrigin:)])) {
        DPCloseUnownedPopup(popBrowser, page);
        return NO;
    }

    NSScreen *targetScreen = DPLittleDiaScreenAtPoint(NSMakePoint(NSMidX(frame), NSMidY(frame)));
    BOOL overFS = [noted[@"overFullScreen"] boolValue] || DPLittleDiaActiveFullScreenOnScreen(targetScreen);
    NSMutableDictionary *claimNoted = [(noted ?: @{}) mutableCopy];
    if (overFS) claimNoted[@"overFullScreen"] = @YES;

    gCreatingDirectPopup = YES;
    gSuppressPopupOrderFront = overFS;
    ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(popDel, @selector(browser:didCreateNewWebContents:isActive:), popBrowser, page, YES);
    gSuppressPopupOrderFront = NO;
    gCreatingDirectPopup = NO;

    NSWindow *window = DPLittleDiaNativeWindowOfPage(page) ?: DPBrowserWindow(popBrowser);
    if (!window || !DPClaimDirectLittleDiaWindow(window, popBrowser, page, frame, claimNoted, claimed)) {
        DPCloseUnownedPopup(popBrowser, page);
        return NO;
    }

    if (!isBlank) {
        ((id (*)(id, SEL, NSURL *, id))objc_msgSend)(nav, @selector(load:initiatorOrigin:), url, nil);
    }
    return YES;
}

static void DPOpenURLInNewNormalWindow(NSURL *url, NSWindow *popup) {
    if (!url) return NSBeep();
    __weak NSWindow *weakWindow = popup;
    [NSWorkspace.sharedWorkspace openURLs:@[ url ]
                     withApplicationAtURL:NSBundle.mainBundle.bundleURL
                            configuration:[NSWorkspaceOpenConfiguration configuration]
                        completionHandler:^(NSRunningApplication *app, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSWindow *w = weakWindow;
            if (error || !w || !DPIsLittleDiaWindow(w) || DPLittleDiaWindowIsClosed(w)) {
                if (error) NSBeep();
                return;
            }
            // Opening a URL leaves the original page in the popup. Respect beforeunload.
            [w performClose:nil];
        });
    }];
}

BOOL DPPromoteDirectLittleDiaWindow(NSWindow *window) {
    if (!DPIsLittleDiaWindow(window) || DPLittleDiaWindowIsPromoted(window) || DPLittleDiaWindowIsClosed(window)) return NO;
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    id page = DPLittleDiaPage(window);
    if (!page) return NO;
    id popBrowser = DPBrowserOfWindow(backing) ?: DPBrowserOfContents(page);
    id ctx = DPBrowserContext(popBrowser);
    if (!ctx || DPLittleDiaWindowIsPromotionPending(window)) return NO;
    id dest = DPLittleDiaNormalBrowser(ctx);
    id destDel = dest ? DPGroupingDelegate(dest) : nil;

    if (!dest || !destDel || ![dest respondsToSelector:@selector(takeOwnershipOfWebContents:)]
        || ![destDel respondsToSelector:@selector(browser:didCreateNewWebContents:isActive:)]) {
        NSURL *url = DPAddressURL(DPLittleDiaURL(window));
        if (!url) return NO;
        DPOpenURLInNewNormalWindow(url, window);
        return YES;
    }

    DPBeginPromoteLittleDiaWindow(window);
    gTransferPage = page;
    gTransferSawDidCreate = NO;
    ((void (*)(id, SEL, id))objc_msgSend)(dest, @selector(takeOwnershipOfWebContents:), page);
    BOOL sawDidCreate = gTransferSawDidCreate;
    gTransferPage = nil;
    gTransferSawDidCreate = NO;

    if (DPBrowserOfContents(page) != dest) {
        DPCancelPromoteLittleDiaWindow(window);
        return NO;
    }
    if (!sawDidCreate) {
        ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(destDel, @selector(browser:didCreateNewWebContents:isActive:), dest, page, YES);
    }

    DPPromoteLittleDiaWindow(window);
    [window performClose:nil];
    return YES;
}
