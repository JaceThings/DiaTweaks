#import "SitePanel.h"
#import "Patches/CommandBar/Tabs.h"
#import <objc/message.h>

static NSURL *DPSiteURLOf(id webContents) {
    for (NSString *name in @[ @"url", @"URL", @"lastCommittedURL", @"visibleURL" ]) {
        id value = [webContents respondsToSelector:NSSelectorFromString(name)] ? DPValueForKey(webContents, name) : nil;
        if ([value isKindOfClass:NSURL.class]) return value;
    }
    return nil;
}

static NSURL *DPSiteOriginOf(NSURL *url) {
    if (!url.scheme.length || !url.host.length) return nil;
    NSURLComponents *parts = [NSURLComponents new];
    parts.scheme = url.scheme.lowercaseString;
    parts.host = url.host.lowercaseString;
    parts.port = url.port;
    return parts.URL;
}

static NSString *DPSiteStringOf(id object, NSArray<NSString *> *names) {
    for (NSString *name in names) {
        id value = object && [object respondsToSelector:NSSelectorFromString(name)] ? DPValueForKey(object, name) : nil;
        if ([value isKindOfClass:NSString.class] && [value length]) return value;
    }
    return nil;
}

// Only when the page offers one: the header leaves the favicon out otherwise.
static NSImage *DPSiteFaviconOf(id webContents) {
    for (NSString *name in @[ @"favicon", @"faviconImage" ]) {
        id value = webContents && [webContents respondsToSelector:NSSelectorFromString(name)] ? DPValueForKey(webContents, name) : nil;
        if ([value isKindOfClass:NSImage.class] && [value size].width > 0) return value;
    }
    return nil;
}

@implementation DPSiteContext
@synthesize window = _window, browser = _browser, webContents = _webContents, url = _url, origin = _origin, hasVideo = _hasVideo, security = _security,
    title = _title, favicon = _favicon;

static DPSiteContext *DPSiteContextWith(NSWindow *window, id browser, id webContents) {
    DPSiteContext *ctx = [DPSiteContext new];
    ctx->_window = window;
    ctx->_browser = browser;
    ctx->_webContents = webContents;
    ctx->_url = DPSiteURLOf(webContents);
    ctx->_title = DPSiteStringOf(webContents, @[ @"title", @"pageTitle" ]);
    ctx->_favicon = DPSiteFaviconOf(webContents);
    if ((!ctx->_url || !ctx->_title) && window) {  // AppleScript's active tab knows the URL and title even when the page wasn't seen.
        id tab = DPScriptTab(window, DPActiveTabID(window));
        id url = ctx->_url ?: DPValueForKey(tab, @"URL");
        ctx->_url = [url isKindOfClass:NSURL.class] ? url : ([url isKindOfClass:NSString.class] ? [NSURL URLWithString:url] : nil);
        ctx->_title = ctx->_title ?: DPSiteStringOf(tab, @[ @"title", @"name" ]);
    }
    ctx->_origin = DPSiteOriginOf(ctx->_url);
    ctx->_security = DPSiteSecurityOf(webContents);  // What Dia reported, never guessed from the scheme.
    id media = [webContents respondsToSelector:@selector(mediaSession)] ? [webContents performSelector:@selector(mediaSession)] : nil;
    if ([media respondsToSelector:@selector(getMediaContentTypes:)]) {
        NSError *error = nil;
        NSIndexSet *types = ((id (*)(id, SEL, NSError **))objc_msgSend)(media, @selector(getMediaContentTypes:), &error);
        ctx->_hasVideo = [types isKindOfClass:NSIndexSet.class] && ([types containsIndex:2] || [types containsIndex:3]);
    }
    return ctx;
}

// The page is the one the sidebar field shows (SidebarToolbarURL.m's tracker), so the card always acts on the site it names.
+ (instancetype)contextForWindow:(NSWindow *)window {
    return DPSiteContextWith(window, DPSiteBrowserForWindow(window), DPSidebarActivePage(window));
}
@end
