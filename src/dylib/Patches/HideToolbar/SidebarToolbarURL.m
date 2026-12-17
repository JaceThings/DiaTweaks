#import "SidebarToolbar.h"
#import "SitePanel.h"
#import "Patches/CommandBar/Tabs.h"
#import <objc/message.h>

NSString *const DPSidebarToolbarURLDidChange = @"DPSidebarToolbarURLDidChange";
NSString *(*DPSidebarToolbarURLSource)(NSWindow *window);
static NSHashTable *DPPages;   // Every web contents Dia has told us about; weak.
static __weak id DPShownLast;  // The one that became visible last.
static BOOL DPChangePending;

static id DPSend(id page, SEL sel) { return ((id (*)(id, SEL))objc_msgSend)(page, sel); }
static NSInteger DPVisibility(id page) { return ((NSInteger (*)(id, SEL))objc_msgSend)(page, @selector(visibility)); }

void DPSidebarToolbarURLChanged(void) {
    DPChangePending = NO;
    [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarToolbarURLDidChange object:nil];
}

// Dia reports a tab switch or a navigation many times over; the fields refresh once per turn.
static void DPQueueChange(void) {
    if (DPChangePending) return;
    DPChangePending = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ DPSidebarToolbarURLChanged(); });
}

static BOOL DPNote(id page) {
    if (![page respondsToSelector:@selector(nativeView)] || ![page respondsToSelector:@selector(visibility)] || ![page respondsToSelector:@selector(url)]
        || ![page respondsToSelector:@selector(hasFocus)]) return NO;
    [DPPages addObject:page];
    return YES;
}

// The tables aren't thread-safe, and Dia shows and navigates pages on the main thread.
static void DPPage_setVisibility(id self, SEL _cmd, NSInteger visibility) {
    DPCallOriginal(DPPage_setVisibility, self, visibility);
    if (!NSThread.isMainThread || !DPNote(self)) return;
    if (visibility == 2) DPShownLast = self;
    DPQueueChange();
}

static void DPPage_setUrl(id self, SEL _cmd, NSURL *url) {
    DPCallOriginal(DPPage_setUrl, self, url);
    if (NSThread.isMainThread && DPNote(self) && DPVisibility(self) == 2) DPQueueChange();
}

// Toolbar in Sidebar's .install: the active-page tracker, and the site panel's, so pages are known from launch and nothing
// hooks Dia in safe mode, while paused or outside Dia. (The field's own call, once a field exists, is then a no-op.)
void DPInstallSidebarToolbarURL(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPPages = [NSHashTable weakObjectsHashTable];
        DPInstallSitePanel(DPSidebarFieldWindowRect);
        if (!objc_getClass(DPDiaWebContents)) return;
        DPHook(DPDiaWebContents, @selector(setVisibility:), (IMP)DPPage_setVisibility);
        DPHook(DPDiaWebContents, @selector(setUrl:), (IMP)DPPage_setUrl);
    });
}

static BOOL DPPageInPeek(NSView *view) {
    const char *host = DPPeekHostViewName();
    for (NSView *up = view.superview; up; up = up.superview)
        if (DPIsKind(up, host)) return YES;
    return NO;
}

// The one rule for the active page, which the field shows and the site panel acts on: of the window's visible pages outside
// Peek, the focused one (a split's focused pane), else the one shown last, else any. Little Dia's pages are in their own
// window, so they never count. *known says whether Dia has told us about any page in the window.
static id DPPickPage(NSWindow *window, BOOL *known) {
    id focused = nil, last = nil, any = nil;
    for (id page in window ? DPPages : nil) {
        NSView *view = DPSend(page, @selector(nativeView));
        if (![view isKindOfClass:NSView.class] || view.window != window) continue;
        if (known) *known = YES;
        if (DPVisibility(page) != 2 || DPPageInPeek(view)) continue;
        if (!focused && ((BOOL (*)(id, SEL))objc_msgSend)(page, @selector(hasFocus))) focused = page;
        if (page == DPShownLast) last = page;
        any = any ?: page;
    }
    return focused ?: last ?: any;
}

id DPSidebarActivePage(NSWindow *window) { return DPPickPage(window, NULL); }

NSString *DPSidebarToolbarURL(NSWindow *window) {
    if (DPSidebarToolbarURLSource) return DPSidebarToolbarURLSource(window);
    BOOL known = NO;
    id shown = DPPickPage(window, &known), url = shown ? DPSend(shown, @selector(url)) : nil;
    if (known || !window) return [url isKindOfClass:NSURL.class] ? [url absoluteString] : nil;
    // Nothing has changed since the field appeared: ask the script bridge once, not on every refresh.
    id value = DPValueForKey(DPValueForKey(DPScriptWindow(window), @"activeTab"), @"URL");
    return [value isKindOfClass:NSString.class] ? value : [value isKindOfClass:NSURL.class] ? [value absoluteString] : nil;
}
