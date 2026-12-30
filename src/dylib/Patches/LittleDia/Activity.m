#import "LittleDia.h"
#import "Commands/GroupTabs/GroupTabs.h"

#define DPDiaDownloadBridge "_TtC3ADK36BrowserContextDownloadDelegateBridge"

// Activity belongs to the backing popup even while another panel hosts its page.
static char DPMediaKey, DPSharingKey, DPPipKey, DPDownloadsKey;
static BOOL DPSafetyHooksInstalled;

static void DPNotifyPageActivity(NSWindow *window) {
    if (!window) return;
    NSWindow *surface = DPActiveLittleDiaWindow(window);
    if (surface != window && window.title.length && ![surface.title isEqualToString:window.title]) surface.title = window.title;
    DPRefreshLittleDiaBarForWindow(surface);
    DPTouchLittleDiaAutoClose(surface);
}

static char DPSecurityKey;

static void DPSecurityChanged(id self, SEL _cmd, id page, id context) {
    DPCallOriginal(DPSecurityChanged, self, page, context);
    if (DPLittleDiaWindowForPage(page)) DPSet(page, &DPSecurityKey, context);
}

NSString *DPLittleDiaConnectionLabel(id page) {
    id context = DPGet(page, &DPSecurityKey);
    if (!DPIsKind(context, "ArcSecureContext") || ![context respondsToSelector:@selector(state)]) return nil;
    switch ([DPValueForKey(context, @"state") unsignedIntegerValue]) {
        case 1: return @"Connection is secure";
        case 2: return @"Connection is not secure";
        default: return nil;
    }
}

static void DPNav_changed(id self, SEL _cmd, id page, id nav) {
    DPCallOriginal(DPNav_changed, self, page, nav);
    NSWindow *window = DPLittleDiaWindowForPage(page);
    if (window && _cmd == @selector(webContents:didStartProvisionalNavigation:)) DPSet(page, &DPSecurityKey, nil);
    DPNotifyPageActivity(window);
}

static void DPNav_didCommit(id self, SEL _cmd, id page, id nav) {
    DPCallOriginal(DPNav_didCommit, self, page, nav);
    NSWindow *window = DPLittleDiaWindowForPage(page);
    if (window && DPLittleDiaWindowIsMediaFullScreen(window)
        && DPSelectorReturns(page, @selector(isFullscreen), 'B') && !DPMsgBool(page, @selector(isFullscreen))) {
        DPExitLittleDiaWindowMediaFullScreen(window, NO);
    }
    DPNotifyPageActivity(window);
}

static void DPSetActivity(id page, const void *key, BOOL active) {
    NSWindow *window = DPLittleDiaWindowForPage(page);
    if (!window) return;
    DPSet(window, key, active ? @YES : nil);
    DPTouchLittleDiaAutoClose(DPActiveLittleDiaWindow(window));
}

static void DPMedia_stateChanged(id self, SEL _cmd, id page, NSUInteger state) {
    DPCallOriginal(DPMedia_stateChanged, self, page, state);
    DPSetActivity(page, &DPMediaKey, state != 0);
}

static void DPShare_stateChanged(id self, SEL _cmd, id page, BOOL sharing) {
    DPCallOriginal(DPShare_stateChanged, self, page, sharing);
    DPSetActivity(page, &DPSharingKey, sharing);
}

static void DPPip_created(id self, SEL _cmd, id page, id controller) {
    DPCallOriginal(DPPip_created, self, page, controller);
    DPSetActivity(page, &DPPipKey, YES);
}

static void DPPip_closed(id self, SEL _cmd, id page) {
    DPCallOriginal(DPPip_closed, self, page);
    DPSetActivity(page, &DPPipKey, NO);
}

static id DPSafeDownloadKey(id item) {
    if (DPSelectorReturns(item, @selector(id), '@')) {
        id dlID = DPMsg(item, @selector(id));
        if (dlID && dlID != NSNull.null) return dlID;
    }
    return [NSValue valueWithPointer:(__bridge const void *)item];
}

static void DPTrackDownload(id item) {
    id page = [item respondsToSelector:@selector(webContents)] ? DPMsg(item, @selector(webContents)) : nil;
    NSWindow *window = DPLittleDiaWindowForPage(page);
    if (!window) return;
    id key = DPSafeDownloadKey(item);
    BOOL done = [item respondsToSelector:@selector(isDone)] && DPMsgBool(item, @selector(isDone));
    NSMutableSet *active = DPGet(window, &DPDownloadsKey);
    if (done) {
        if (![active containsObject:key]) return;
        [active removeObject:key];
    } else {
        if ([active containsObject:key]) return;
        if (!active) {
            active = [NSMutableSet set];
            DPSet(window, &DPDownloadsKey, active);
        }
        [active addObject:key];
    }
    DPTouchLittleDiaAutoClose(DPActiveLittleDiaWindow(window));
}

static void DPDownload_changed(id self, SEL _cmd, id ctx, id item) {
    DPCallOriginal(DPDownload_changed, self, ctx, item);
    DPTrackDownload(item);
}

BOOL DPLittleDiaSafetyHooksReady(void) { return DPSafetyHooksInstalled; }

BOOL DPLittleDiaPageHasActiveMedia(id page) {
    NSWindow *window = DPLittleDiaWindowForPage(page);
    if (!window || DPGet(window, &DPMediaKey) || DPGet(window, &DPSharingKey) || DPGet(window, &DPPipKey)) return YES;
    if ([page respondsToSelector:@selector(mediaSession)]) {
        id ms = DPMsg(page, @selector(mediaSession));
        if ([ms respondsToSelector:@selector(pipController)] && DPMsg(ms, @selector(pipController)) != nil) return YES;
    }
    return NO;
}

BOOL DPLittleDiaPageHasActiveDownload(id page) {
    NSWindow *window = DPLittleDiaWindowForPage(page);
    return !window || [DPGet(window, &DPDownloadsKey) count] > 0;
}

static void DPWatchActivity(const char *className, SEL sel, IMP hook) {
    DPHook(className, sel, hook);
    if (!DPIsHooked(objc_getClass(className), sel, hook)) DPSafetyHooksInstalled = NO;
}

void DPInstallLittleDiaActivity(void) {
    DPHook(DPDiaWebContent, @selector(webContents:didChangeVisibleSecurityState:), (IMP)DPSecurityChanged);
    DPHook(DPDiaWebContent, @selector(webContents:didStartProvisionalNavigation:), (IMP)DPNav_changed);
    DPHook(DPDiaWebContent, @selector(webContents:didCommitNavigation:), (IMP)DPNav_didCommit);
    DPHook(DPDiaWebContent, @selector(webContents:didFinishNavigation:), (IMP)DPNav_changed);
    DPHook(DPDiaWebContent, @selector(webContents:didFinishInPageNavigation:), (IMP)DPNav_changed);

    DPSafetyHooksInstalled = YES;
    DPWatchActivity(DPDiaWebContent, @selector(webContents:didChangeMediaSessionState:), (IMP)DPMedia_stateChanged);
    DPWatchActivity(DPDiaWebContent, @selector(webContents:onShareThisTabStateChanged:), (IMP)DPShare_stateChanged);
    DPWatchActivity(DPDiaWebContent, @selector(webContents:pipControllerCreated:), (IMP)DPPip_created);
    DPWatchActivity(DPDiaWebContent, @selector(webContentsClosePiP:), (IMP)DPPip_closed);
    DPWatchActivity(DPDiaDownloadBridge, @selector(browserContext:onDownloadCreated:), (IMP)DPDownload_changed);
    DPWatchActivity(DPDiaDownloadBridge, @selector(browserContext:onDownloadUpdated:), (IMP)DPDownload_changed);
}
