#import "Patches/NativePeek/NativePeek.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import "Patches/CommandBar/Tabs.h"
#import "Settings/Settings.h"
#import <objc/message.h>
#import <dlfcn.h>
#import <pthread.h>

#pragma mark - Pages

@interface DPPeekWarmSlot : NSObject
@property (nonatomic, strong) id page;
@property (nonatomic, strong) NSView *view;
@property (nonatomic, copy) NSURL *url;
@property (nonatomic, weak) id source;
@property (nonatomic) NSUInteger stamp;
@end

@implementation DPPeekWarmSlot
@end

static char DPPeekTopBandKey;

// Chromium samples the top band once, while a warmed page is still hidden, so the colour is held until Dia's own view asks for it.
@interface DPPeekTopBandCatcher : NSObject
@property (nonatomic, strong) id color;
@property (nonatomic) BOOL sampled;
@property (nonatomic, weak) id delegate;
@end

@implementation DPPeekTopBandCatcher
- (void)webContents:(id)webContents didSampleTopBandColor:(id)color shouldCrossfade:(BOOL)shouldCrossfade {
    self.color = color;
    self.sampled = YES;
}
@end

static void DPPeekReplayTopBand(id page, DPPeekTopBandCatcher *catcher) {
    if (!catcher.sampled || !catcher.delegate) return;
    id delegate = catcher.delegate;
    SEL sel = @selector(webContents:didSampleTopBandColor:shouldCrossfade:);
    if ([delegate respondsToSelector:sel])
        ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(delegate, sel, page, catcher.color, NO);
}

static NSMapTable *DPPeekFactories;
static __weak id DPPeekLastFactory;
static NSMapTable<NSWindow *, DPPeekWarmSlot *> *DPPeekWarmSlots;
static char DPPeekWindowClosedKey;
static NSHashTable *DPPeekKnownPages;
static BOOL (*DPPeekNativePreloadEnabled)(void);
static BOOL (*DPPeekNativePeekOpen)(NSWindow *window);
NSTimeInterval DPPeekWarmIdle = 25;

static void DPPeekSend(id object, SEL sel) {
    if ([object respondsToSelector:sel]) ((void (*)(id, SEL))objc_msgSend)(object, sel);
}

static void DPPeekMarkNonTab(id page, BOOL nonTab) {
    if (page) objc_setAssociatedObject(page, NSSelectorFromString(@"dp_nonTabWebContents"), nonTab ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

void DPPeekTrackPage(id page) {
    if (!page) return;
    if (!DPPeekKnownPages) DPPeekKnownPages = [NSHashTable hashTableWithOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsObjectPointerPersonality];
    [DPPeekKnownPages addObject:page];
}

NSArray *DPPeekKnownWebContents(void) { return DPPeekKnownPages.allObjects ?: @[]; }

static NSView *DPPeekNativeViewOf(id page) {
    SEL sel = @selector(nativeView);
    NSView *view = [page respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(page, sel) : nil;
    return [view isKindOfClass:NSView.class] ? view : nil;
}

id DPPeekWebContentsUnder(NSView *container) {
    if (!container) return nil;
    for (id page in DPPeekKnownWebContents()) {
        NSView *view = DPPeekNativeViewOf(page);
        if (view && [view isDescendantOf:container]) return page;
    }
    return nil;
}

id DPPeekSourceWebContentsIn(NSWindow *window, NSView *excludingSubtree) {
    NSView *root = window.contentView;
    if (!root) return nil;
    NSString *active = DPActiveTabID(window);
    id fallback = nil;
    for (id page in DPPeekKnownWebContents()) {
        NSView *view = DPPeekNativeViewOf(page);
        if (!view || ![view isDescendantOf:root] || view.isHiddenOrHasHiddenAncestor) continue;
        if (excludingSubtree && [view isDescendantOf:excludingSubtree]) continue;
        NSString *pageID = DPPageID(page);
        if (active && [pageID isEqual:active]) return page;
        if (!fallback) fallback = page;
    }
    return fallback;
}

void DPPeekRegisterNativePreload(BOOL (*isEnabled)(void), BOOL (*hasOpenNativePeek)(NSWindow *window)) {
    DPPeekNativePreloadEnabled = isEnabled;
    DPPeekNativePeekOpen = hasOpenNativePeek;
}

BOOL DPPeekNativePreloadOn(void) { return DPPeekNativePreloadEnabled && DPPeekNativePreloadEnabled(); }

static void DPPeekRemember(id factory, id page) {
    if (!page) return;
    DPPeekTrackPage(page);
    [DPPeekFactories setObject:factory forKey:page];
    DPPeekLastFactory = factory;
}

static id DPContext_create(id self, SEL _cmd, id configuration) {
    id page = DPCallOriginal(DPContext_create, self, configuration);
    DPPeekRemember(self, page);
    return page;
}

static id DPBrowser_create(id self, SEL _cmd, id configuration) {
    id page = DPCallOriginal(DPBrowser_create, self, configuration);
    DPPeekRemember(self, page);
    return page;
}

static void DPPage_setTopBandColorDelegate(id self, SEL _cmd, id delegate) {
    DPCallOriginal(DPPage_setTopBandColorDelegate, self, delegate);
    DPPeekTopBandCatcher *catcher = DPGet(self, &DPPeekTopBandKey);
    if (!catcher || delegate == catcher) return;
    if (!delegate) return DPSet(self, &DPPeekTopBandKey, nil);
    catcher.delegate = delegate;
    DPPeekReplayTopBand(self, catcher);
}

static void DPPage_attach(id self, SEL _cmd, NSView *host) {
    DPCallOriginal(DPPage_attach, self, host);
    // The warm host's catcher has nothing to do once the page sits in Dia's own pane and Dia has subscribed to its colour.
    DPPeekTopBandCatcher *catcher = DPGet(self, &DPPeekTopBandKey);
    if (catcher.delegate) {
        DPSet(self, &DPPeekTopBandKey, nil);
        DPPeekReplayTopBand(self, catcher);
    }
}

// Looked up at run time so a harness that doesn't link GroupTabs still builds.
static id DPPeekBrowserOfContents(id page) {
    static id (*browserOf)(id);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ browserOf = dlsym(RTLD_DEFAULT, "DPBrowserOfContents"); });
    return browserOf ? browserOf(page) : nil;
}

static NSWindow *DPPeekWindowOf(id page) { return DPPeekNativeViewOf(page).window ?: NSApp.keyWindow; }

// Restored tabs' pages skip the hooked createWebContents, so they fall back to the browser that owns them, then to the one in front.
static id DPPeekFactoryFor(id source, NSWindow *window) {
    if (!source) return nil;
    return [DPPeekFactories objectForKey:source] ?: DPPeekBrowserOfContents(source) ?: DPBrowserOfWindow(window) ?: DPPeekLastFactory;
}

BOOL DPPeekCanOpen(id source) { return DPPeekFactoryFor(source, DPPeekWindowOf(source)) != nil; }

void DPPeekLoad(id page, NSURL *url) {
    id navigation = DPValueForKey(page, @"navigationController");
    SEL load = @selector(load:initiatorOrigin:);
    if (url && [navigation respondsToSelector:load]) ((id (*)(id, SEL, NSURL *, NSURL *))objc_msgSend)(navigation, load, url, nil);
}

static void DPPeekDetach(id page, NSView *host) {
    if (!host) return;
    [page detachFromPaneHostView:host];
    [host removeFromSuperview];
}

__attribute__((weak)) NSTimeInterval DPPeekBlankPollDelay(void) { return 0.05; }

// Some extensions crash Dia when a page closes while still showing a site, so it goes blank first.
static void DPPeekCloseWhenBlank(id page, int checks) {
    if (!page) return;
    id rawURL = DPValueForKey(page, @"url");
    NSString *urlString = [rawURL isKindOfClass:NSURL.class] ? [rawURL absoluteString] : nil;
    if (checks && ![urlString isEqual:@"about:blank"])
        return (void)dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(DPPeekBlankPollDelay() * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DPPeekCloseWhenBlank(page, checks - 1); });
    DPPeekSend(page, @selector(close));
}

static void DPPeekDiscard(id page, NSView *host) {
    if (!page) return;
    DPSet(page, &DPPeekTopBandKey, nil);
    DPPeekDetach(page, host);
    DPPeekLoad(page, [NSURL URLWithString:@"about:blank"]);
    DPPeekCloseWhenBlank(page, 40);
}

static id DPPeekMakePage(NSWindow *window, id source, void (^attach)(id page)) {
    id factory = DPPeekFactoryFor(source, window);
    Class configuration = objc_getClass(DPDiaWebContentsConfiguration);
    if (!window || !factory || !configuration) return nil;
    id page = ((id (*)(id, SEL, id))objc_msgSend)(factory, @selector(createWebContents:), [configuration new]);
    if (!page) return nil;
    DPPeekMarkNonTab(page, YES);
    DPPeekSend(page, @selector(bootstrapRendering));
    attach(page);
    if ([page respondsToSelector:@selector(setTopBandColorDelegate:)]) {
        DPPeekTopBandCatcher *catcher = [DPPeekTopBandCatcher new];
        DPSet(page, &DPPeekTopBandKey, catcher);
        ((void (*)(id, SEL, id))objc_msgSend)(page, @selector(setTopBandColorDelegate:), catcher);
    }
    DPPeekSend(page, @selector(bootstrapRenderingComplete));
    return page;
}

// A warmed page holds a hidden renderer, and Chromium only reports a link once, so leaving it unopened must not keep it alive.
static void DPPeekArmCool(NSWindow *window, DPPeekWarmSlot *slot) {
    NSUInteger stamp = ++slot.stamp;
    __weak NSWindow *weakWindow = window;
    __weak DPPeekWarmSlot *weakSlot = slot;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(DPPeekWarmIdle * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSWindow *owner = weakWindow;
        DPPeekWarmSlot *held = weakSlot;
        if (owner && held && held.stamp == stamp && [DPPeekWarmSlots objectForKey:owner] == held) DPPeekCoolIn(owner);
    });
}

// Another tab's page may belong to another profile, so only the source it was warmed for, or a caller naming none, can take it.
static BOOL DPPeekWarmServes(DPPeekWarmSlot *slot, id source) { return !source || !slot.source || slot.source == source; }

void DPPeekWarm(NSWindow *window, id source, NSURL *url) {
    if (!window || [DPGet(window, &DPPeekWindowClosedKey) boolValue]) return;
    DPPeekWarmSlot *warm = [DPPeekWarmSlots objectForKey:window];
    if ([url isEqual:warm.url] && DPPeekWarmServes(warm, source)) return DPPeekArmCool(window, warm);
    if (DPPeekNativePeekOpen && DPPeekNativePeekOpen(window)) return;
    DPPeekCoolIn(window);
    __block NSView *host = nil;
    id page = DPPeekMakePage(window, source, ^(id page) { host = DPPeekWarmHost(window, page); });
    if (!page) return;
    if (!host) return DPPeekDiscard(page, nil);
    DPPeekLoad(page, url);
    DPPeekWarmSlot *slot = [DPPeekWarmSlot new];
    slot.page = page;
    slot.view = host;
    slot.url = url;
    slot.source = source;
    if (!DPPeekWarmSlots) DPPeekWarmSlots = [NSMapTable weakToStrongObjectsMapTable];
    [DPPeekWarmSlots setObject:slot forKey:window];
    DPPeekArmCool(window, slot);
}

static DPPeekWarmSlot *DPPeekTakeWarm(NSWindow *window) {
    DPPeekWarmSlot *slot = window ? [DPPeekWarmSlots objectForKey:window] : nil;
    if (slot) [DPPeekWarmSlots removeObjectForKey:window];
    return slot;
}

id DPPeekTakeWarmForSource(NSWindow *window, id source, NSURL *url) {
    DPPeekWarmSlot *slot = DPPeekTakeWarm(window);
    if (!slot) return nil;
    if (![url isEqual:slot.url] || !DPPeekWarmServes(slot, source)) {
        DPPeekDiscard(slot.page, slot.view);
        return nil;
    }
    id page = slot.page;
    DPPeekDetach(page, slot.view);
    DPPeekMarkNonTab(page, NO);
    return page;
}

id DPPeekTakeWarmForURL(NSWindow *window, NSURL *url) { return DPPeekTakeWarmForSource(window, nil, url); }

void DPPeekDiscardPage(id page, NSView *host) { DPPeekDiscard(page, host); }

void DPPeekCoolIn(NSWindow *window) {
    DPPeekWarmSlot *slot = DPPeekTakeWarm(window);
    if (slot) DPPeekDiscard(slot.page, slot.view);
}

void DPPeekCool(void) {
    for (NSWindow *window in DPPeekWarmSlots.keyEnumerator.allObjects) DPPeekCoolIn(window);
}

BOOL DPPeekHasWarm(void) { return DPPeekWarmSlots.count > 0; }

void DPPeekInstallPages(void) {
    static BOOL installed;
    if (installed) return;
    installed = YES;
    DPPeekFactories = [NSMapTable weakToWeakObjectsMapTable];
    DPHook(DPDiaBrowserContext, @selector(createWebContents:), (IMP)DPContext_create);
    DPHook(DPDiaBrowser, @selector(createWebContents:), (IMP)DPBrowser_create);
    DPHook(DPDiaWebContents, @selector(attachToPaneHostView:), (IMP)DPPage_attach);
    DPHook(DPDiaWebContents, @selector(setTopBandColorDelegate:), (IMP)DPPage_setTopBandColorDelegate);
    [NSNotificationCenter.defaultCenter addObserverForName:NSWindowWillCloseNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (note.object) DPSet(note.object, &DPPeekWindowClosedKey, @YES);
        DPPeekCoolIn(note.object);
    }];
}

#pragma mark - Shift-hover look-ahead

static NSURL *DPPeekHovered;
static __weak id DPPeekHoveredPage;
static NSUInteger DPPeekLookAheadTurn;

static BOOL DPPeekHoverOn(void) { return DPPeekNativePreloadOn(); }

static void DPNativePeek_didCreate(id self, SEL _cmd, id webContents, id newWebContent, NSURL *url, NSInteger disposition) {
    DPPeekTrackPage(webContents);
    DPPeekTrackPage(newWebContent);
    DPCallOriginal(DPNativePeek_didCreate, self, webContents, newWebContent, url, disposition);
}

static NSInteger DPNativePeek_decidePolicy(id self, SEL _cmd, id webContents, id action) {
    DPPeekTrackPage(webContents);
    return DPCallOriginal(DPNativePeek_decidePolicy, self, webContents, action);
}

static BOOL DPPeekLookAheadWanted(id page, NSURL *url) {
    NSEventModifierFlags mods = NSEvent.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask & ~NSEventModifierFlagCapsLock;
    return DPPeekHoverOn() && mods == NSEventModifierFlagShift && url && page && DPPeekCanOpen(page);
}

// A test that compiles this file in defines DP_PEEK_LOOK_AHEAD_DELAY and its own DPPeekLookAheadDelay.
#ifndef DP_PEEK_LOOK_AHEAD_DELAY
__attribute__((weak)) NSTimeInterval DPPeekLookAheadDelay(void) { return 0.2; }
#endif

static NSWindow *DPPeekWindowOfPage(id page) {
    id view = [page respondsToSelector:@selector(nativeView)] ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(nativeView)) : nil;
    return [view isKindOfClass:NSView.class] ? ((NSView *)view).window : nil;
}

// Shift also types capitals, so wait for it to stand alone; the recheck covers Shift released with nothing to cancel it.
// Hovering off a link only cools its own window's page, while letting go of Shift cools every window's.
static void DPPeekLookAhead(BOOL released) {
    id page = DPPeekHoveredPage;
    NSURL *url = DPPeekHovered;
    NSUInteger turn = ++DPPeekLookAheadTurn;
    if (!DPPeekLookAheadWanted(page, url)) {
        NSWindow *window = released ? nil : DPPeekWindowOfPage(page);
        return window ? DPPeekCoolIn(window) : DPPeekCool();
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(DPPeekLookAheadDelay() * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (turn == DPPeekLookAheadTurn && page == DPPeekHoveredPage && [url isEqual:DPPeekHovered] && DPPeekLookAheadWanted(page, url))
            DPPeekWarm(DPPeekWindowOfPage(page) ?: NSApp.keyWindow, page, url);
    });
}

// Chromium drops http:// from the status text of http links, so 127.0.0.1:8765/a and example.com/a arrive as bare hosts.
// A scheme that isn't a port number belongs to a real non-web link, which never warms.
static NSURL *DPStatusWebURL(NSString *text) {
    if (!text.length || [text rangeOfCharacterFromSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].location != NSNotFound) return nil;
    // Only a scheme before the first : / ? or # is explicit; a :// further on belongs to a query or path.
    NSRange stop = [text rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@":/?#"]];
    if (stop.location != NSNotFound && [[text substringFromIndex:stop.location] hasPrefix:@"://"]) {
        NSURL *url = [NSURL URLWithString:text];
        return DPIsWebURL(url) ? url : nil;
    }
    NSRange end = [text rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/?#"]];
    NSString *head = end.location == NSNotFound ? text : [text substringToIndex:end.location];
    if (!head.length) return nil;
    NSCharacterSet *digits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"];
    NSString *hostPart = head, *portPart = nil;
    if ([head hasPrefix:@"["]) {
        NSRange close = [head rangeOfString:@"]:"];
        if (close.location != NSNotFound) {
            hostPart = [head substringToIndex:NSMaxRange(close) - 1];
            portPart = [head substringFromIndex:NSMaxRange(close)];
        }
    } else {
        NSRange colon = [head rangeOfString:@":"];
        if (colon.location != NSNotFound) {
            hostPart = [head substringToIndex:colon.location];
            portPart = [head substringFromIndex:NSMaxRange(colon)];
        }
    }
    if (!hostPart.length) return nil;
    if (portPart && (!portPart.length || [portPart rangeOfCharacterFromSet:digits.invertedSet].location != NSNotFound)) return nil;
    BOOL localhost = [hostPart caseInsensitiveCompare:@"localhost"] == NSOrderedSame;
    BOOL bracketed = [hostPart hasPrefix:@"["] && [hostPart hasSuffix:@"]"];
    BOOL dotted = [hostPart containsString:@"."] && ![hostPart hasPrefix:@"."] && ![hostPart hasSuffix:@"."];
    if (!localhost && !bracketed && !dotted) return nil;
    NSURL *url = [NSURL URLWithString:[@"http://" stringByAppendingString:text]];
    return DPIsWebURL(url) ? url : nil;
}

static void DPNativePeek_status(id self, SEL _cmd, id webContents, NSString *text) {
    DPCallOriginal(DPNativePeek_status, self, webContents, text);
    DPPeekTrackPage(webContents);
    if (!DPPeekHoverOn()) return;
    if (!text.length && webContents != DPPeekHoveredPage) return;
    NSURL *url = DPStatusWebURL(text);
    DPPeekHovered = url;
    DPPeekHoveredPage = webContents;
    DPPeekLookAhead(NO);
}

static id DPPeekMonitor;

static void DPPeekSyncMonitor(BOOL on) {
    DPSyncMonitor(&DPPeekMonitor, on, NSEventMaskFlagsChanged | NSEventMaskKeyDown, ^NSEvent *(NSEvent *event) {
        if (!DPPeekHoverOn()) return event;
        if (event.type == NSEventTypeKeyDown) DPPeekLookAheadTurn++;
        else DPPeekLookAhead(YES);
        return event;
    });
}

void DPPeekSyncHoverMonitor(void) { DPPeekSyncMonitor(DPPeekHoverOn()); }

#pragma mark - Warm host

NSView *DPPeekPane(NSWindow *window, NSRect area) {
    NSView *pane = nil, *under = nil;
    CGFloat overlap = 0;
    for (NSView *candidate in DPFindViews(DPDiaContentPane)) {
        if (candidate.window != window) continue;
        NSRect hit = NSIntersectionRect([window convertRectToScreen:[candidate convertRect:candidate.bounds toView:nil]], area);
        if (!candidate.isHiddenOrHasHiddenAncestor && NSWidth(hit) * NSHeight(hit) > overlap) {
            under = candidate;
            overlap = NSWidth(hit) * NSHeight(hit);
        }
        if (NSWidth(candidate.bounds) * NSHeight(candidate.bounds) > NSWidth(pane.bounds) * NSHeight(pane.bounds)) pane = candidate;
    }
    return under ?: pane;
}

NSView *DPPeekHolder(NSWindow *window, NSView *pane) {
    NSView *chatHolder = DPPeekChatHolder(window, pane);
    if (chatHolder) return chatHolder;
    for (NSView *view = pane; view && view != window.contentView; view = view.superview)
        if (view.layer.cornerRadius > 0 && view.layer.masksToBounds) return view;
    return window.contentView;
}


// A test that compiles this file in defines DP_PEEK_WARM_HOST and its own DPPeekWarmHost.
#ifndef DP_PEEK_WARM_HOST
static NSRect DPPeekCardRect(NSRect area) {
    CGFloat insetX = MIN(MAX(NSWidth(area) * 0.09, 48), NSWidth(area) * 0.18);
    return NSInsetRect(area, insetX, MAX(10, NSHeight(area) * 0.012));
}

NSView *DPPeekWarmHost(NSWindow *window, id<DPPeekPage> page) {
    NSView *host = [page createPaneHostView], *pane = DPPeekPane(window, (NSRect){NSEvent.mouseLocation, {1, 1}});
    if (!host || !pane) return nil;
    NSView *holder = DPPeekHolder(window, pane);
    NSRect area = [holder convertRect:pane.bounds fromView:pane];
    host.frame = NSOffsetRect(DPPeekCardRect((NSRect){NSZeroPoint, area.size}), NSMinX(area), NSMinY(area));
    [holder addSubview:host positioned:NSWindowBelow relativeTo:nil];
    [page attachToPaneHostView:host];
    return host;
}
#endif

#pragma mark - Shortcuts

BOOL DPPeekIsShortcut(NSEvent *event, NSMenuItem *item) {
    NSString *key = item.keyEquivalent;
    if (!key.length) return NO;
    NSEventModifierFlags all = NSEventModifierFlagCommand | NSEventModifierFlagShift | NSEventModifierFlagOption | NSEventModifierFlagControl;
    NSEventModifierFlags mask = item.keyEquivalentModifierMask & all, held = event.modifierFlags & all;
    // A capital key equivalent implies Shift; ⌘+ matches without it, as the menu does.
    if (![key isEqual:key.lowercaseString]) mask |= NSEventModifierFlagShift;
    if ([key isEqual:@"+"]) mask &= ~NSEventModifierFlagShift, held &= ~NSEventModifierFlagShift;
    return held == mask && DPEventIsKey(event, key);
}

#pragma mark - Chat

NSView *DPPeekChatHolder(NSWindow *window, NSView *pane) {
    NSView *prev = nil;
    for (NSView *view = pane; view && view != window.contentView; prev = view, view = view.superview)
        if ([NSStringFromClass(view.class) containsString:@"AssistantSidebarContentContainerView"])
            return prev && prev != pane ? prev : view;
    return nil;
}

static BOOL DPPeekIsChatClassName(Class cls) {
    if (!cls) return NO;
    NSString *name = NSStringFromClass(cls);
    return [name containsString:@"ExtensionSidePanel"] || [name containsString:@"AssistantPanel"];
}

BOOL DPPeekResponderInChat(id responder) {
    if (![responder isKindOfClass:NSView.class]) return NO;
    for (NSView *view = responder; view; view = view.superview) {
        if (DPIsKind(view, DPDiaAssistantPanel) || DPIsKind(view, DPDiaChatHeader)) return YES;
        if (DPIsKind(view, DPDiaPopover) && DPIsFloatingChat(view)) return YES;
        if (DPPeekIsChatClassName(view.class) || DPPeekIsChatClassName([view.nextResponder class])) return YES;
    }
    return NO;
}

static char DPPeekChatKVOContext;
static _Thread_local NSInteger DPPeekChatReading;
static _Thread_local NSInteger DPPeekChipSyncing;

static BOOL (*DPPeekProviderEnabled)(void);
static DPPeekChatWindowLookup DPPeekProviderInWindow;
static DPPeekChatSourceLookup DPPeekProviderForSource;

typedef struct { NSInteger *depth; } DPPeekChatScope;
static void DPPeekChatLeave(DPPeekChatScope *scope) { (*scope->depth)--; }
#define DPPeekChatEnter(depth) DPPeekChatScope dp_scope __attribute__((cleanup(DPPeekChatLeave))) = { &(depth) }; (depth)++

// The composer's current-page chip is an AttachmentCellView fed by a Combine subject over the tab's cached attributes, so opening
// Peek never re-reads the tab; the cell's own rendered title/domain are the only stable handle.
static char DPPeekChipTitleKey, DPPeekChipSubtitleKey, DPPeekChipIconKey;
// Cells we have rewritten, so one Dia detaches from the window while Peek is open still gets its own text back.
static NSHashTable<NSView *> *DPPeekClaimedChips;

static id DPPeekRead(id object, SEL getter) {
    return [object respondsToSelector:getter] ? ((id (*)(id, SEL))objc_msgSend)(object, getter) : nil;
}

static Ivar DPPeekChipIvar(Class cls, const char *lazy, const char *plain) {
    return class_getInstanceVariable(cls, lazy) ?: class_getInstanceVariable(cls, plain);
}

// Swift stores these as raw Optional pointers with no ObjC type encoding, so object_getIvar: is unsafe; read the slot and bridge without retaining.
static id DPPeekChipSlot(id object, Ivar ivar) {
    if (!object || !ivar) return nil;
    void *raw = *(void **)((char *)(__bridge void *)object + ivar_getOffset(ivar));
    return (__bridge id)raw;
}

typedef struct { NSTextField *title, *subtitle; NSImageView *icon; } DPPeekChipViews;

static DPPeekChipViews DPPeekChipViewsOf(NSView *cell) {
    static Class cached;
    static Ivar title, subtitle, icon;
    if (cached != cell.class) {
        title = DPPeekChipIvar(cell.class, "$__lazy_storage_$_titleView", "titleView");
        subtitle = DPPeekChipIvar(cell.class, "$__lazy_storage_$_subtitleView", "subtitleView");
        icon = DPPeekChipIvar(cell.class, "$__lazy_storage_$_iconView", "iconView");
        cached = cell.class;
    }
    return (DPPeekChipViews){DPPeekChipSlot(cell, title), DPPeekChipSlot(cell, subtitle), DPPeekChipSlot(cell, icon)};
}

static NSString *DPPeekChipDomain(NSURL *url) {
    NSString *host = url.host.lowercaseString;
    if (!host.length) return nil;
    if ([host hasPrefix:@"www."]) host = [host substringFromIndex:4];
    return host.length ? host : nil;
}

static BOOL DPPeekChipTitleMatches(NSString *shown, NSString *title) {
    if (!shown.length || !title.length) return NO;
    if ([shown isEqualToString:title]) return YES;
    NSString *trimmed = [shown stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    BOOL dots = [trimmed hasSuffix:@"..."];
    if (!dots && ![trimmed hasSuffix:@"…"]) return NO;
    NSString *prefix = [trimmed substringToIndex:trimmed.length - (dots ? 3 : 1)];
    prefix = [prefix stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    return prefix.length >= 4 && [title hasPrefix:prefix];
}

// Dia's own value for a field we may have replaced, so a re-render by Dia becomes the new original instead of being matched against Peek's page.
static NSString *DPPeekChipDiaText(NSTextField *field, const void *key) {
    if (!field) return nil;
    NSArray *saved = DPGet(field, key);
    NSString *current = field.stringValue ?: @"";
    if (!saved) return current;
    return [current isEqual:saved[0]] || [current isEqual:saved[1]] ? saved[0] : current;
}

static void DPPeekChipSetText(NSTextField *field, const void *key, NSString *ours) {
    if (!field) return;
    NSString *current = field.stringValue ?: @"";
    NSArray *saved = DPGet(field, key);
    NSString *dia = DPPeekChipDiaText(field, key);
    if (ours) {
        DPSet(field, key, @[ dia ?: @"", ours ]);
        if (![current isEqual:ours]) field.stringValue = ours;
    } else {
        if (saved) DPSet(field, key, nil);
        if (dia && ![current isEqual:dia]) field.stringValue = dia;
    }
}

static void DPPeekChipSetIcon(NSImageView *view, const void *key, NSImage *ours) {
    if (!view) return;
    NSImage *current = view.image;
    NSArray *saved = DPGet(view, key);
    NSImage *dia = saved ? saved[0] : current;
    if (saved && current != saved[0] && current != saved[1]) dia = current;
    if (ours && dia) {
        DPSet(view, key, @[ dia, ours ]);
        if (current != ours) view.image = ours;
    } else {
        if (saved) DPSet(view, key, nil);
        if (dia && current != dia) view.image = dia;
    }
}

// Only the current-page chip mirrors the active tab, so its rendered title and domain tell it from an @-mentioned tab, PDF or screenshot;
// once claimed, the domain alone keeps it so a re-render by Dia can't drop the chip back to the background page.
static BOOL DPPeekChipIsCurrentPage(id<DPPeekChatSession> peek, NSString *title, NSString *subtitle, BOOL claimed) {
    id source = peek.source;
    if (!source) return NO;
    NSString *tabTitle = DPPeekRead(source, @selector(title));
    NSString *tabDomain = DPPeekChipDomain(DPPeekRead(source, @selector(url)));
    BOOL domain = subtitle.length && tabDomain.length && [subtitle caseInsensitiveCompare:tabDomain] == NSOrderedSame;
    BOOL name = DPPeekChipTitleMatches(title, tabTitle);
    if (claimed) return domain || name;
    if (subtitle.length && tabDomain.length) return domain && (name || !title.length);
    return name;
}

static void DPPeekChatSyncChip(id<DPPeekChatSession> peek, NSView *cell) {
    DPPeekChipViews views = DPPeekChipViewsOf(cell);
    if (![views.title isKindOfClass:NSTextField.class] && ![views.subtitle isKindOfClass:NSTextField.class]) return;
    BOOL claimed = DPGet(views.title, &DPPeekChipTitleKey) || DPGet(views.subtitle, &DPPeekChipSubtitleKey);
    BOOL current = peek && DPPeekChatEnabled() && DPPeekChipIsCurrentPage(peek, DPPeekChipDiaText(views.title, &DPPeekChipTitleKey),
                                                               DPPeekChipDiaText(views.subtitle, &DPPeekChipSubtitleKey), claimed);
    NSString *ourTitle = nil, *ourSubtitle = nil;
    NSImage *ourIcon = nil;
    if (current) {
        if (!DPPeekClaimedChips) DPPeekClaimedChips = [NSHashTable weakObjectsHashTable];
        [DPPeekClaimedChips addObject:cell];
        id page = peek.page;
        NSString *pageTitle = DPPeekRead(page, @selector(title));
        NSString *domain = DPPeekChipDomain(DPPeekRead(page, @selector(url)));
        ourTitle = pageTitle.length ? pageTitle : domain;
        ourSubtitle = domain;
        id favicon = DPPeekRead(page, @selector(favicon));
        if ([favicon isKindOfClass:NSImage.class]) ourIcon = favicon;
    } else [DPPeekClaimedChips removeObject:cell];
    DPPeekChipSetText(views.title, &DPPeekChipTitleKey, ourTitle);
    DPPeekChipSetText(views.subtitle, &DPPeekChipSubtitleKey, ourSubtitle);
    DPPeekChipSetIcon(views.icon, &DPPeekChipIconKey, ourIcon);
}

BOOL DPPeekChatEnabled(void) { return DPPeekProviderEnabled && DPPeekProviderEnabled(); }

void DPPeekRegisterChatProvider(BOOL (*isEnabled)(void), DPPeekChatWindowLookup inWindow, DPPeekChatSourceLookup forSource) {
    DPPeekProviderEnabled = isEnabled;
    DPPeekProviderInWindow = inWindow;
    DPPeekProviderForSource = forSource;
}

static BOOL DPPeekSessionLive(id<DPPeekChatSession> session) {
    return session && !session.closing && session.window && !session.isHiddenOrHasHiddenAncestor;
}

static id<DPPeekChatSession> DPPeekChatSessionIn(NSWindow *window) {
    if (!window) return nil;
    if (!DPPeekProviderEnabled || !DPPeekProviderEnabled() || !DPPeekProviderInWindow) return nil;
    id<DPPeekChatSession> session = DPPeekProviderInWindow(window);
    return session.window == window && DPPeekSessionLive(session) ? session : nil;
}

static void DPPeekChatSyncChipsIn(NSView *view, Class cellClass, id<DPPeekChatSession> peek) {
    if (!view) return;
    if ([view isKindOfClass:cellClass]) DPPeekChatSyncChip(peek, view);
    for (NSView *child in view.subviews) DPPeekChatSyncChipsIn(child, cellClass, peek);
}

static void DPPeekChatSyncChips(NSWindow *window) {
    if (!window || DPPeekChipSyncing) return;
    Class cellClass = objc_getClass(DPDiaAttachmentCell);
    if (!cellClass) return;
    id<DPPeekChatSession> peek = DPPeekChatEnabled() ? DPPeekChatSessionIn(window) : nil;
    DPPeekChipSyncing++;
    DPPeekChatSyncChipsIn(window.contentView, cellClass, peek);
    DPPeekChipSyncing--;
}

static void DPPeekChatSyncAllChips(void) {
    if (DPPeekChipSyncing) return;
    for (NSWindow *window in NSApp.windows) DPPeekChatSyncChips(window);
    DPPeekChipSyncing++;
    for (NSView *cell in DPPeekClaimedChips.allObjects)
        if (!cell.window || ![cell isDescendantOf:cell.window.contentView]) DPPeekChatSyncChip(nil, cell);
    DPPeekChipSyncing--;
}

void DPPeekChatSyncWindow(NSWindow *window) { DPPeekChatSyncChips(window); }
void DPPeekChatSyncAll(void) { DPPeekChatSyncAllChips(); }

// Dia re-renders the chip from its own state on every layout pass, so re-apply there.
static void DPPeekChip_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPPeekChip_layout, self);
    if (DPPeekChipSyncing) return;
    NSWindow *window = self.window;
    if (!window) return;
    DPPeekChipSyncing++;
    DPPeekChatSyncChip(DPPeekChatEnabled() ? DPPeekChatSessionIn(window) : nil, self);
    DPPeekChipSyncing--;
}

// A reused cell keeps its lazily created subviews, so the saved originals would make the next row look claimed; hand it back to Dia unclaimed.
static void DPPeekChip_prepareForReuse(NSView *self, SEL _cmd) {
    DPPeekChipViews views = DPPeekChipViewsOf(self);
    [DPPeekClaimedChips removeObject:self];
    DPPeekChipSyncing++;
    if ([views.title isKindOfClass:NSTextField.class]) DPPeekChipSetText(views.title, &DPPeekChipTitleKey, nil);
    if ([views.subtitle isKindOfClass:NSTextField.class]) DPPeekChipSetText(views.subtitle, &DPPeekChipSubtitleKey, nil);
    if ([views.icon isKindOfClass:NSImageView.class]) DPPeekChipSetIcon(views.icon, &DPPeekChipIconKey, nil);
    DPPeekChipSyncing--;
    DPCallOriginal(DPPeekChip_prepareForReuse, self);
}

static id<DPPeekChatSession> DPPeekChatSessionFor(id webContents) {
    if (!webContents) return nil;
    if (!DPPeekProviderEnabled || !DPPeekProviderEnabled() || !DPPeekProviderForSource) return nil;
    id<DPPeekChatSession> session = DPPeekProviderForSource(webContents);
    return DPPeekSessionLive(session) && session.page && session.page != webContents ? session : nil;
}

static id DPPeekTarget(id webContents) { return DPPeekChatSessionFor(webContents).page ?: webContents; }

// Dia's page context is built inside the assistant's own extraction call, the only place a read of title/url/favicon
// can be told apart from the tab row, address bar and session store reading the same properties.
static id DPPeekContextTarget(id webContents) { return DPPeekChatReading ? DPPeekTarget(webContents) : webContents; }

// Re-runs Dia's page capture: the composer chip and prompt context subscribe to these keys, and PrefetchCacheEntry's input timestamp gates the cached scrape.
static void DPPeekNotifySource(id source, BOOL selection) {
    static NSString *const keys[] = { @"selectedText", @"title", @"url", @"favicon", @"inputEvent" };
    if (!source) return;
    for (size_t i = selection ? 0 : 1; i < sizeof keys / sizeof *keys; i++) {
        [source willChangeValueForKey:keys[i]];
        [source didChangeValueForKey:keys[i]];
    }
}

@interface DPPeekChatBridge : NSObject
@property (nonatomic, weak) id<DPPeekChatSession> peek;
@property (nonatomic, strong) id page;
@property (nonatomic, weak) id source;
@property (nonatomic, copy) NSArray<NSString *> *keys;
- (void)detach;
@end

@implementation DPPeekChatBridge

- (instancetype)initWithPeek:(id<DPPeekChatSession>)peek {
    if (!(self = [super init])) return nil;
    _peek = peek;
    _page = peek.page;
    _source = peek.source;
    NSMutableArray<NSString *> *observed = [NSMutableArray array];
    for (NSString *key in @[ @"selectedText", @"isLoading", @"url", @"title", @"favicon" ]) {
        if (![_page respondsToSelector:NSSelectorFromString(key)]) continue;
        [_page addObserver:self forKeyPath:key options:0 context:&DPPeekChatKVOContext];
        [observed addObject:key];
    }
    _keys = observed;
    return self;
}

- (void)handleKey:(NSString *)keyPath {
    id page, source;
    @synchronized (self) {
        page = _page;
        source = _source;
    }
    id<DPPeekChatSession> peek = self.peek;
    if (!DPPeekChatEnabled() || !page || !source || !peek || peek.closing || peek.isHiddenOrHasHiddenAncestor) return;
    if ([keyPath isEqualToString:@"isLoading"] && [DPValueForKey(page, @"isLoading") boolValue]) return;
    DPPeekNotifySource(source, [keyPath isEqualToString:@"selectedText"]);
    DPPeekChatSyncAllChips();
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context != &DPPeekChatKVOContext) return [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
    if (NSThread.isMainThread) [self handleKey:keyPath];
    else {
        __weak DPPeekChatBridge *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf handleKey:keyPath]; });
    }
}

- (void)detach {
    id page;
    NSArray<NSString *> *keys;
    @synchronized (self) {
        page = _page;
        keys = _keys;
        _page = nil;
        _keys = nil;
        _source = nil;
    }
    for (NSString *key in keys) [page removeObserver:self forKeyPath:key context:&DPPeekChatKVOContext];
}

- (void)dealloc { [self detach]; }

@end

void DPPeekChatAttach(id<DPPeekChatSession> peek) {
    DPPeekChatDetachQuiet(peek);
    if (!DPPeekChatEnabled() || !peek || peek.closing || !peek.page || !peek.source || peek.page == peek.source) return;
    peek.chatBridge = [[DPPeekChatBridge alloc] initWithPeek:peek];
    DPPeekNotifySource(peek.source, YES);
    DPPeekChatSyncAllChips();
}

void DPPeekChatDetachQuiet(id<DPPeekChatSession> peek) {
    DPPeekChatBridge *bridge = peek.chatBridge;
    if (!bridge) return;
    peek.chatBridge = nil;
    [bridge detach];
}

void DPPeekChatDetach(id<DPPeekChatSession> peek) {
    DPPeekChatBridge *bridge = peek.chatBridge;
    if (!bridge) return;
    BOOL wasHidden = peek.isHiddenOrHasHiddenAncestor;
    id source = peek.source;
    DPPeekChatDetachQuiet(peek);
    if (!wasHidden) DPPeekNotifySource(source, YES);
    DPPeekChatSyncAllChips();
}

static void DPPageExtract_get(id self, SEL _cmd, id webContents, id completion) {
    id target = DPPeekTarget(webContents);
    id wrapped = completion;
    if (target != webContents && completion) {
        wrapped = ^(id content) {
            DPPeekChatEnter(DPPeekChatReading);
            ((void (^)(id))completion)(content);
        };
    }
    DPPeekChatEnter(DPPeekChatReading);
    DPCallOriginal(DPPageExtract_get, self, target, wrapped);
}

static void DPWeb_execReason(id self, SEL _cmd, NSString *script, NSString *reason, id completion) {
    id target = DPPeekTarget(self);
    DPCallOriginal(DPWeb_execReason, target, script, reason, completion);
}

static void DPWeb_exec(id self, SEL _cmd, NSString *script, id completion) {
    id target = DPPeekTarget(self);
    DPCallOriginal(DPWeb_exec, target, script, completion);
}

static NSString *DPWeb_selectedText(id self, SEL _cmd) {
    id target = DPPeekTarget(self);
    return DPCallOriginal(DPWeb_selectedText, target);
}

static void DPWeb_captureViewport(id self, SEL _cmd, id completion) {
    id target = DPPeekTarget(self);
    DPCallOriginal(DPWeb_captureViewport, target, completion);
}

static void DPWeb_captureFullPage(id self, SEL _cmd, id completion) {
    id target = DPPeekTarget(self);
    DPCallOriginal(DPWeb_captureFullPage, target, completion);
}

static void DPWeb_captureRegion(id self, SEL _cmd, CGRect region, id completion) {
    id target = DPPeekTarget(self);
    DPCallOriginal(DPWeb_captureRegion, target, region, completion);
}

static NSString *DPWeb_mimeType(id self, SEL _cmd) {
    id target = DPPeekTarget(self);
    return DPCallOriginal(DPWeb_mimeType, target);
}

static id DPWeb_pdfController(id self, SEL _cmd) {
    id target = DPPeekTarget(self);
    return DPCallOriginal(DPWeb_pdfController, target);
}

static NSString *DPWeb_a11yRoot(id self, SEL _cmd) {
    id target = DPPeekTarget(self);
    return DPCallOriginal(DPWeb_a11yRoot, target);
}

static id DPWeb_a11yTree(id self, SEL _cmd, NSString *treeId) {
    id target = DPPeekTarget(self);
    return DPCallOriginal(DPWeb_a11yTree, target, treeId);
}

static NSString *DPWeb_title(id self, SEL _cmd) {
    id target = DPPeekContextTarget(self);
    return DPCallOriginal(DPWeb_title, target);
}

static NSURL *DPWeb_url(id self, SEL _cmd) {
    id target = DPPeekContextTarget(self);
    return DPCallOriginal(DPWeb_url, target);
}

static id DPWeb_favicon(id self, SEL _cmd) {
    id target = DPPeekContextTarget(self);
    return DPCallOriginal(DPWeb_favicon, target);
}

// These sit on every JS, capture and title/url/favicon read in Dia, so they go in only once Peek is on.
static void DPPeekEachWebHook(void (^visit)(SEL sel, IMP imp)) {
    visit(@selector(executeJavascript:reason:completion:), (IMP)DPWeb_execReason);
    visit(@selector(executeJavascript:completion:), (IMP)DPWeb_exec);
    visit(@selector(selectedText), (IMP)DPWeb_selectedText);
    visit(@selector(captureViewport:), (IMP)DPWeb_captureViewport);
    visit(@selector(captureFullPage:), (IMP)DPWeb_captureFullPage);
    visit(@selector(captureRegion:completion:), (IMP)DPWeb_captureRegion);
    visit(@selector(contentsMimeType), (IMP)DPWeb_mimeType);
    visit(@selector(pdfController), (IMP)DPWeb_pdfController);
    visit(@selector(rootFrameAccessibilityTreeId), (IMP)DPWeb_a11yRoot);
    visit(@selector(accessibilityTreeForTreeId:), (IMP)DPWeb_a11yTree);
    visit(@selector(title), (IMP)DPWeb_title);
    visit(@selector(url), (IMP)DPWeb_url);
    visit(@selector(favicon), (IMP)DPWeb_favicon);
}

void DPPeekEnableChatContext(void) {
    if (!objc_getClass(DPDiaWebContents)) return;
    static BOOL hooked;
    if (hooked) return;
    hooked = YES;
    DPPeekEachWebHook(^(SEL sel, IMP imp) { DPHook(DPDiaWebContents, sel, imp); });
}

NSString *DPPeekChatContextProblem(void) {
    Class cls = objc_getClass(DPDiaWebContents);
    __block BOOL missing = NO;
    DPPeekEachWebHook(^(SEL sel, IMP imp) { if (class_getInstanceMethod(cls, sel) && !DPIsHooked(cls, sel, imp)) missing = YES; });
    return missing ? @"chat doesn't read the Peek page" : nil;
}

void DPPeekInstallChatContext(void) {
    DPHook(DPDiaAttachmentCell, @selector(layout), (IMP)DPPeekChip_layout);
    DPHook(DPDiaAttachmentCell, @selector(prepareForReuse), (IMP)DPPeekChip_prepareForReuse);
    DPHook(DPDiaPageContentExtraction, @selector(getExtractedContentForWebContents:completion:), (IMP)DPPageExtract_get);
}

#pragma mark - Tab badge

static BOOL DPTabSelected(NSView *tab) { return DPStateSelected(DPTabState(tab)); }

static NSView *DPPeekOriginTab(NSWindow *window, id source) { return DPTabShowing(window, DPPageID(source), NO); }

static BOOL DPPeekOwnerParked(id<DPPeekBadgeOwner> owner) {
    return [owner respondsToSelector:@selector(parked)] && owner.parked;
}

NSString *DPPeekTabContentKey(NSView *tab) {
    NSString *state = [DPTabState(tab) description];
    NSRange mark = [state rangeOfString:@"contentIDs: ["];
    if (mark.location == NSNotFound || state.length < NSMaxRange(mark) + 36) return nil;
    NSString *key = [state substringWithRange:NSMakeRange(NSMaxRange(mark), 36)];
    return [key containsString:@"-"] ? key : nil;
}

static NSView *DPPeekTabWithContent(NSWindow *window, NSString *key) {
    return DPFindTabIn(window, ^BOOL(NSView *tab) { return [[DPTabState(tab) description] containsString:key]; });
}

static BOOL DPTabIsTop(NSView *tab) {
    for (NSView *view = tab; view; view = view.superview)
        if ([NSStringFromClass(view.class) containsString:@"TabStrip"]) return YES;
    return NO;
}

@interface DPPeekTabBadge : NSView
@property (nonatomic, weak) id<DPPeekBadgeOwner> owner;
@property (nonatomic, strong) NSTextField *eyes;
@property (nonatomic, copy) NSString *contentKey;
@property (nonatomic) BOOL pinned;
@property (nonatomic, strong) NSTrackingArea *tabTracking;
@property (nonatomic, weak) NSView *trackedTab;
@end

@implementation DPPeekTabBadge
- (NSView *)hitTest:(NSPoint)point { return nil; }

- (void)clearTracking {
    if (self.tabTracking) [self.trackedTab removeTrackingArea:self.tabTracking];
    self.tabTracking = nil;
    self.trackedTab = nil;
}

- (void)viewDidMoveToSuperview {
    [super viewDidMoveToSuperview];
    [self clearTracking];
    self.hidden = NO;
    if (!self.superview || self.pinned) return;
    self.tabTracking = [[NSTrackingArea alloc] initWithRect:self.superview.bounds
        options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect owner:self userInfo:nil];
    [self.superview addTrackingArea:self.tabTracking];
    self.trackedTab = self.superview;
}

- (void)dealloc { [self clearTracking]; }
- (void)mouseEntered:(NSEvent *)event { if (!self.pinned) self.hidden = YES; }
- (void)mouseExited:(NSEvent *)event { self.hidden = NO; }
@end

static void DPPeekPlaceBadge(DPPeekTabBadge *badge, NSView *tab) {
    if (!badge || !tab) return;
    BOOL pinned = DPIsKind(tab, DPDiaPinnedTab), top = DPTabIsTop(tab);
    badge.pinned = pinned;
    badge.eyes.font = [NSFont systemFontOfSize:pinned ? 11 : 12];
    [badge.eyes sizeToFit];
    CGFloat w = NSWidth(badge.eyes.frame), h = NSHeight(badge.eyes.frame);
    NSRect frame;
    NSAutoresizingMaskOptions resize;
    if (pinned) {
        frame = NSMakeRect(top ? NSMidX(tab.bounds) - w / 2 : NSMaxX(tab.bounds) - w - 2, tab.isFlipped ? 2 : NSMaxY(tab.bounds) - h - 2, w, h);
        resize = (top ? NSViewMinXMargin | NSViewMaxXMargin : NSViewMinXMargin) | (tab.isFlipped ? NSViewMaxYMargin : NSViewMinYMargin);
    } else {
        frame = NSMakeRect(NSMaxX(tab.bounds) - w - 6, NSMidY(tab.bounds) - h / 2, w, h);
        resize = NSViewMinXMargin | NSViewMinYMargin | NSViewMaxYMargin;
    }
    badge.frame = frame;
    badge.autoresizingMask = resize;
    badge.eyes.frame = NSOffsetRect(badge.bounds, 0, !pinned && top ? 2 : 0);
    badge.hidden = NO;
    if (badge.superview != tab) [tab addSubview:badge];
}

static DPPeekTabBadge *DPPeekMakeBadge(id<DPPeekBadgeOwner> owner) {
    DPPeekTabBadge *badge = [DPPeekTabBadge new];
    badge.owner = owner;
    NSTextField *eyes = [NSTextField labelWithString:@"👀"];
    eyes.alignment = NSTextAlignmentCenter;
    eyes.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    badge.eyes = eyes;
    [badge addSubview:eyes];
    owner.tabBadge = badge;
    return badge;
}

static void DPPeekPlaceNewBadge(DPPeekTabBadge *badge, NSView *tab) {
    if (!tab) return;
    badge.contentKey = DPPeekTabContentKey(tab);
    DPPeekPlaceBadge(badge, tab);
}

void DPPeekShowTabBadgeOnTab(id<DPPeekBadgeOwner> owner, NSView *tab) {
    DPPeekTabBadge *badge = DPPeekMakeBadge(owner);
    NSWindow *window = owner.window ?: owner.originWindow;
    if (!tab && window) tab = DPFindTabIn(window, ^BOOL(NSView *candidate) { return DPTabSelected(candidate); });
    DPPeekPlaceNewBadge(badge, tab);
}

// Dia can rebuild or move a row while the pointer is on it, and then mouseExited never comes to bring the 👀 back.
static void DPPeekUnstickBadge(DPPeekTabBadge *badge) {
    NSView *tab = badge.superview;
    if (!badge.hidden || !tab) return;
    id hovered = DPSwiftValue(DPTabState(tab), @"isHovered") ?: DPSwiftValue(tab, @"isHovered");
    if (tab.isHiddenOrHasHiddenAncestor || ([hovered respondsToSelector:@selector(boolValue)] && ![hovered boolValue])) badge.hidden = NO;
}

void DPPeekRefreshTabBadge(id<DPPeekBadgeOwner> peek) {
    DPPeekTabBadge *badge = (DPPeekTabBadge *)peek.tabBadge;
    if (!badge || peek.closing) return;
    NSWindow *window = peek.window ?: peek.originWindow;
    if (!window) return;
    if (badge.contentKey) {
        NSView *current = badge.superview;
        if (current.window == window && [[DPTabState(current) description] containsString:badge.contentKey]) return DPPeekUnstickBadge(badge);
        NSView *tab = DPPeekTabWithContent(window, badge.contentKey);
        if (tab && DPIsKind(tab, DPDiaPinnedTab) && objc_getClass(DPDiaPinnedPeekTile)) tab = nil;
        if (tab) DPPeekPlaceBadge(badge, tab);
        else [badge removeFromSuperview];
        return;
    }
    if (badge.superview.window == window) return DPPeekUnstickBadge(badge);
    // The selected tab belongs to whatever is in front, which a parked Peek isn't.
    if (peek.hidden || DPPeekOwnerParked(peek)) return;
    NSView *tab = DPPeekOriginTab(window, peek.source);
    if (!tab) return;
    if (DPIsKind(tab, DPDiaPinnedTab) && objc_getClass(DPDiaPinnedPeekTile)) return;
    badge.contentKey = DPPeekTabContentKey(tab);
    DPPeekPlaceBadge(badge, tab);
}

void DPPeekHideTabBadge(id<DPPeekBadgeOwner> peek) {
    DPPeekTabBadge *badge = (DPPeekTabBadge *)peek.tabBadge;
    [badge clearTracking];
    [badge removeFromSuperview];
    peek.tabBadge = nil;
}

#pragma mark - Genie

const CAFrameRateRange DPPeekFrameRate = {80, 120, 120};  // Without it, ProMotion starts these at 60 Hz.

CASpringAnimation *DPPeekSpring(NSString *keyPath, CFTimeInterval response, CGFloat dampingRatio) {
    CGFloat w = 2 * M_PI / response;
    CASpringAnimation *spring = [CASpringAnimation animationWithKeyPath:keyPath];
    spring.stiffness = w * w;
    spring.damping = 2 * dampingRatio * w;
    spring.duration = spring.settlingDuration;
    return spring;
}

CGFloat DPPeekRemaining(CFTimeInterval t, CFTimeInterval response) {
    if (t <= 0) return 1;
    CGFloat w = 2 * M_PI / response;
    return (1 + w * t) * exp(-w * t);
}

typedef struct { CGFloat x, y, z; } DPPoint3D;
typedef struct { CGPoint from; DPPoint3D to; } DPMeshVertex;
typedef struct { unsigned int indices[4]; float w[4]; } DPMeshFace;

static id DPMesh(const CGPoint to[9]) {
    DPMeshVertex vertices[9];
    for (int i = 0; i < 9; i++) vertices[i] = (DPMeshVertex){{(i % 3) / 2.0, (i / 3) / 2.0}, {to[i].x, to[i].y, 0}};
    DPMeshFace faces[4];
    for (int f = 0; f < 4; f++) {
        unsigned int i = (f / 2) * 3 + f % 2;
        faces[f] = (DPMeshFace){{i, i + 1, i + 4, i + 3}, {0, 0, 0, 0}};
    }
    static Class meshClass;
    static SEL meshSel;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        meshClass = NSClassFromString(@"CAMeshTransform");
        meshSel = NSSelectorFromString(@"meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:");
    });
    id (*make)(Class, SEL, NSUInteger, DPMeshVertex *, NSUInteger, DPMeshFace *, NSString *) = (void *)objc_msgSend;
    return make(meshClass, meshSel, 9, vertices, 4, faces, @"none");
}

static CAKeyframeAnimation *DPPeekKeyframes(NSString *keyPath, NSArray *values, NSArray *times, CFTimeInterval duration, BOOL opening) {
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:keyPath];
    animation.values = values;
    animation.keyTimes = times;
    animation.duration = duration;
    animation.fillMode = kCAFillModeBoth;
    animation.preferredFrameRateRange = DPPeekFrameRate;
    animation.removedOnCompletion = opening;  // Closing holds its end, or the card flashes back.
    return animation;
}

CFTimeInterval DPPeekGenieRows(DPPeekGenieSpec spec, CFTimeInterval rows[3]) {
    CFTimeInterval duration = 0;
    CGFloat ay = 2 * MIN(1, MAX(0, NSMidY(spec.link) / MAX(1, NSHeight(spec.area)))) - 1;
    CGFloat g = !spec.genie ? 0 : ay >= 0 ? ay : 0.75 * ay;
    if (!spec.opening) g = -g;
    for (int r = 0; r < 3; r++) {
        CGFloat v = r / 2.0, n = g < 0 ? 1 - sqrt(1 - v) : sqrt(v);
        rows[r] = spec.response * (1 - 0.5 * g + g * n);
        duration = MAX(duration, DPPeekSpring(@"meshTransform", rows[r], 1).settlingDuration);
    }
    return duration;
}

static BOOL DPPeekSameSpec(DPPeekGenieSpec a, DPPeekGenieSpec b) {
    return NSEqualRects(a.card, b.card) && NSEqualRects(a.outer, b.outer) && NSEqualRects(a.link, b.link) && NSEqualRects(a.area, b.area) &&
           a.response == b.response && a.radius == b.radius && a.linkRadius == b.linkRadius && a.shadow == b.shadow && a.genie == b.genie &&
           a.opening == b.opening && a.flipped == b.flipped && a.fadesShadow == b.fadesShadow && a.skipMesh == b.skipMesh;
}

// Core Animation sets beginTime on an animation once it's attached, so the cache hands out copies and keeps the sampled values to itself.
static NSDictionary<NSString *, CAKeyframeAnimation *> *DPPeekCopies(NSDictionary<NSString *, CAKeyframeAnimation *> *animations) {
    NSMutableDictionary *copies = [NSMutableDictionary dictionaryWithCapacity:animations.count];
    for (NSString *key in animations) copies[key] = [animations[key] copy];
    return copies;
}

static NSDictionary<NSString *, CAKeyframeAnimation *> *DPPeekBuildGenie(DPPeekGenieSpec spec) {
    CFTimeInterval rows[3], duration = DPPeekGenieRows(spec, rows);
    NSRect card = spec.card, outer = spec.outer, link = spec.link;
    NSRect source = NSMakeRect((NSMinX(link) - NSMinX(card)) / NSWidth(card), (NSMinY(link) - NSMinY(card)) / NSHeight(card),
                               NSWidth(link) / NSWidth(card), NSHeight(link) / NSHeight(card));
    NSRect inner = NSMakeRect((NSMinX(card) - NSMinX(outer)) / NSWidth(outer), (NSMinY(card) - NSMinY(outer)) / NSHeight(outer),
                              NSWidth(card) / NSWidth(outer), NSHeight(card) / NSHeight(outer));
    CGFloat largest = MIN(NSWidth(card), NSHeight(card)) / 2;
    // Core Animation interpolates the mesh on the GPU at the display rate, so about 60 samples a second are plenty to send.
    int frames = MIN(48, MAX(28, (int)ceil(duration * 60)));
    NSUInteger count = frames + 1;
    NSMutableArray *meshes = [NSMutableArray arrayWithCapacity:count], *radii = [NSMutableArray arrayWithCapacity:count],
                   *shadows = [NSMutableArray arrayWithCapacity:count], *fades = [NSMutableArray arrayWithCapacity:count],
                   *times = [NSMutableArray arrayWithCapacity:count];
    for (int i = 0; i <= frames; i++) {
        CFTimeInterval t = duration * i / frames;
        CGPoint to[9];
        CGFloat away[3];
        for (int r = 0; r < 3; r++) {
            CGFloat remaining = DPPeekRemaining(t, rows[r]), start = spec.hasAwayFrom ? spec.awayFrom[r] : spec.opening ? 1 : 0;
            away[r] = spec.opening ? start * remaining : 1 - (1 - start) * remaining;
            for (int c = 0; c < 3 && !spec.skipMesh; c++) {
                CGFloat x = (c / 2.0 - NSMinX(inner)) / NSWidth(inner), y = (r / 2.0 - NSMinY(inner)) / NSHeight(inner);
                CGFloat px = NSMinX(inner) + (x + (NSMinX(source) + x * NSWidth(source) - x) * away[r]) * NSWidth(inner);
                CGFloat py = NSMinY(inner) + (y + (NSMinY(source) + y * NSHeight(source) - y) * away[r]) * NSHeight(inner);
                to[(spec.flipped ? r : 2 - r) * 3 + c] = CGPointMake(px, spec.flipped ? py : 1 - py);
            }
        }
        if (!spec.skipMesh) [meshes addObject:DPMesh(to)];
        CGFloat scale = MIN(1 + (NSWidth(source) - 1) * away[1], 1 + (NSHeight(source) - 1) * away[1]);
        [radii addObject:@(MIN(largest, (spec.radius + (spec.linkRadius - spec.radius) * away[1]) / MAX(0.01, scale)))];
        [shadows addObject:@(spec.shadow * (spec.fadesShadow ? 1 - away[1] : MAX(0, MIN(1, scale))))];
        CGFloat left = MAX(0, MIN(1, (1 - MIN(away[0], MIN(away[1], away[2]))) / 0.4));
        [fades addObject:@(left * left * (3 - 2 * left))];
        [times addObject:@((double)i / frames)];
    }
    NSMutableDictionary *animations = [NSMutableDictionary dictionaryWithDictionary:@{
        @"cornerRadius" : DPPeekKeyframes(@"cornerRadius", radii, times, duration, spec.opening),
        @"shadowOpacity" : DPPeekKeyframes(@"shadowOpacity", shadows, times, duration, spec.opening),
    }];
    if (!spec.skipMesh) animations[@"meshTransform"] = DPPeekKeyframes(@"meshTransform", meshes, times, duration, spec.opening);
    if (!spec.opening) animations[@"opacity"] = DPPeekKeyframes(@"opacity", fades, times, duration, spec.opening);
    return animations;
}

NSDictionary<NSString *, CAKeyframeAnimation *> *DPPeekGenieAnimations(DPPeekGenieSpec spec) {
    static struct { DPPeekGenieSpec spec; NSDictionary<NSString *, CAKeyframeAnimation *> *animations; } cache[4];
    static int next;
    if (spec.hasAwayFrom || !pthread_main_np()) return DPPeekBuildGenie(spec);
    for (int i = 0; i < 4; i++)
        if (cache[i].animations && DPPeekSameSpec(cache[i].spec, spec)) return DPPeekCopies(cache[i].animations);
    NSDictionary<NSString *, CAKeyframeAnimation *> *built = DPPeekBuildGenie(spec);
    cache[next].spec = spec;
    cache[next].animations = built;
    next = (next + 1) % 4;
    return DPPeekCopies(built);
}

CASpringAnimation *DPPeekDim(BOOL dimming, CFTimeInterval response) {
    CASpringAnimation *dim = DPPeekSpring(@"opacity", response * 0.314 / 0.24, 1);
    dim.fromValue = dimming ? @0 : @1;
    dim.toValue = dimming ? @1 : @0;
    dim.fillMode = kCAFillModeBoth;
    dim.preferredFrameRateRange = DPPeekFrameRate;
    dim.removedOnCompletion = dimming;
    return dim;
}


#pragma mark - Settings rows

double DPPeekSetting(NSString *key, double fallback) {
    id value = [DPSettingsDefaults() objectForKey:key];
    return value ? [value doubleValue] : fallback;
}

@interface DPPeekTuneRow : NSStackView <NSTextFieldDelegate>
@property (copy) NSString *key;
@property double scale;
@property NSSlider *slider;
@property NSTextField *field;
@property void (*changed)(void);
@end

static double DPPeekArrowStep(SEL command) {
    if (command == @selector(moveUp:)) return 1;
    if (command == @selector(moveDown:)) return -1;
    if (command == @selector(moveUpAndModifySelection:)) return 10;
    if (command == @selector(moveDownAndModifySelection:)) return -10;
    return 0;
}

@implementation DPPeekTuneRow
- (void)tune:(NSControl *)control {
    double shown = [control isKindOfClass:NSSwitch.class] ? ((NSSwitch *)control).state
                                                          : round(MIN(MAX(control.doubleValue, self.slider.minValue), self.slider.maxValue));
    self.slider.doubleValue = shown;
    self.field.doubleValue = shown;
    [DPSettingsDefaults() setDouble:shown / self.scale forKey:self.key];
    if (self.changed) self.changed();
}

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)command {
    double step = DPPeekArrowStep(command);
    if (!step) return NO;
    self.field.doubleValue = textView.string.doubleValue + step;
    [self tune:self.field];
    [textView selectAll:nil];
    return YES;
}
@end

static DPPeekTuneRow *DPPeekRow(NSString *title, NSString *key, double scale, NSView *control) {
    NSTextField *label = [NSTextField labelWithString:title];
    [label setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    DPPeekTuneRow *row = [DPPeekTuneRow stackViewWithViews:@[ label, control ]];
    row.key = key;
    row.scale = scale;
    return row;
}

NSView *DPPeekSliderRow(NSString *title, NSString *key, double fallback, double min, double max, double scale, NSString *unit, void (*changed)(void)) {
    double shown = round(DPPeekSetting(key, fallback) * scale);
    NSSlider *slider = [NSSlider sliderWithValue:shown minValue:min maxValue:max target:nil action:@selector(tune:)];
    [slider setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSNumberFormatter *whole = [NSNumberFormatter new];
    whole.maximumFractionDigits = 0;
    NSTextField *field = [NSTextField textFieldWithString:@""];
    field.formatter = whole;
    field.doubleValue = shown;
    field.alignment = NSTextAlignmentRight;
    field.action = @selector(tune:);
    [field.widthAnchor constraintEqualToConstant:44].active = YES;
    NSStackView *controls = [NSStackView stackViewWithViews:@[ slider, field, [NSTextField labelWithString:unit] ]];
    DPPeekTuneRow *row = DPPeekRow(title, key, scale, controls);
    row.orientation = NSUserInterfaceLayoutOrientationVertical;
    row.alignment = NSLayoutAttributeLeading;
    [controls.widthAnchor constraintEqualToAnchor:row.widthAnchor].active = YES;
    row.slider = slider;
    row.field = field;
    row.changed = changed;
    slider.target = field.target = field.delegate = row;
    return row;
}

NSView *DPPeekSwitchRow(NSString *title, NSString *detail, NSString *key, double fallback, void (*changed)(void)) {
    NSSwitch *toggle = [NSSwitch new];
    toggle.controlSize = NSControlSizeSmall;
    toggle.state = DPPeekSetting(key, fallback) ? NSControlStateValueOn : NSControlStateValueOff;
    toggle.action = @selector(tune:);
    NSStackView *lines = DPColumn(@[DPLabel(title, 13, NSFontWeightRegular, NSColor.labelColor),
                                    DPLabel(detail, 11, NSFontWeightRegular, NSColor.secondaryLabelColor)], 2);
    [lines setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    [lines setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    DPPeekTuneRow *row = [DPPeekTuneRow stackViewWithViews:@[ lines, toggle ]];
    row.key = key;
    row.scale = 1;
    row.changed = changed;
    row.distribution = NSStackViewDistributionFill;
    row.spacing = 12;
    toggle.target = row;
    return row;
}


#pragma mark - Install

// Dia's delegate is a Swift class that may not exist yet at install, so this runs again at launch; hooking twice is a no-op.
static void DPNativePeekHookDelegate(void) {
    DPHook(DPDiaWebContent, @selector(webContents:didCreateNewWebContent:targetURL:disposition:), (IMP)DPNativePeek_didCreate);
    DPHook(DPDiaWebContent, @selector(webContents:decidePolicyForNavigationAction:), (IMP)DPNativePeek_decidePolicy);
    DPHook(DPDiaWebContent, @selector(webContents:didChangeStatusText:), (IMP)DPNativePeek_status);
}

void DPNativePeekInstall(void) {
    static BOOL installed;
    if (installed) return;
    installed = YES;
    DPPeekInstallPages();
    // Hooked before the tweaks' own delegate hooks so theirs stay outermost.
    if (objc_getClass(DPDiaWebContent)) DPNativePeekHookDelegate();
    DPOnLaunch(^{ DPNativePeekHookDelegate(); });
    DPPeekSyncHoverMonitor();
}
