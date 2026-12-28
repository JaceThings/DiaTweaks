#import <objc/message.h>
#import "LittleDia.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import <mach-o/dyld.h>
#import <mach-o/getsect.h>

extern DPPatch DPLittleDiaRulePopups;
static NSMutableArray<NSDictionary *> *pendingLinks;
static NSMapTable *newPages;
static NSCountedSet *routingWindows;
static uintptr_t externalCaller;

static BOOL DPRulesEnabled(void) {
    return NSThread.isMainThread && DPLittleDia.on && DPLittleDiaFollowRules.on && DPLittleDiaRulePopups.on;
}

// A matching URL alone could also be an ordinary navigation. Identify Dia's
// external-link call in __text, ignoring the relative branch displacement.
static uintptr_t DPExternalCaller(void) {
    const struct mach_header_64 *header = (const void *)_dyld_get_image_header(0);
    if (header->cputype != CPU_TYPE_ARM64) return 0;
    unsigned long size = 0;
    const uint8_t *code = getsectiondata(header, "__TEXT", "__text", &size);
    const uint32_t args[] = {0x91064268, 0xaa1703e0, 0xa9480a61, 0xaa1603f4}; // Dia 94068
    if (!code || size < 32) return 0;
    const uint8_t *site = memmem(code, size, args, sizeof args);
    if (!site || site > code + size - 32 || (uintptr_t)site % 4) return 0;
    if (memmem(site + 4, code + size - site - 4, args, sizeof args)) return 0;
    const uint32_t *words = (const void *)site;
    if ((words[4] & 0xfc000000) != 0x94000000 || words[5] != 0xaa1603e0 || words[7] != 0xa9420668) return 0;
    return (uintptr_t)(words + 5);
}

void DPTrackRuleLinks(NSArray<NSURL *> *urls) {
    if (!DPRulesEnabled() || !pendingLinks) return;
    NSDictionary *stack = DPNoteStackForLink();
    for (NSURL *url in urls) {
        NSDictionary *entry = @{@"url":url, @"stack":stack};
        [pendingLinks addObject:entry];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            [pendingLinks removeObjectIdenticalTo:entry];
        });
    }
}

static id DPRule_create(id self, SEL _cmd, id config) {
    id page = DPCallOriginal(DPRule_create, self, config);
    if (DPRulesEnabled() && pendingLinks.count && [page respondsToSelector:@selector(navigationController)]) {
        id nav = DPMsg(page, @selector(navigationController));
        if (nav) [newPages setObject:page forKey:nav];
    }
    return page;
}

static void DPRule_order(NSWindow *self, SEL _cmd, id sender) {
    if (routingWindows.count && [routingWindows containsObject:self] && !self.onActiveSpace) return;
    DPCallOriginal(DPRule_order, self, sender);
}

static BOOL DPBlankRulePage(id page) {
    if (![page respondsToSelector:@selector(url)] || ![page respondsToSelector:@selector(closeWithForegroundCommitTiming:)]) return NO;
    NSURL *url = DPMsg(page, @selector(url));
    return !url || ([url isKindOfClass:NSURL.class] && [url.absoluteString isEqual:@"about:blank"]);
}

static BOOL DPOpenRulePopup(id source, id browser, id context, NSURL *url, NSDictionary *stack) {
    if (!DPRulesEnabled() || DPBrowserOfContents(source) != browser ||
        ![DPValueForKey(browser, @"context") isEqual:context] || !DPBlankRulePage(source)) return NO;
    if (!DPOpenLittleDiaInContext(context, url, DPLittleDiaFrame(), stack, nil)) return NO;
    if (DPBlankRulePage(source) && DPBrowserOfContents(source) == browser)
        ((void (*)(id, SEL, NSInteger))objc_msgSend)(source, @selector(closeWithForegroundCommitTiming:), 0);
    return YES;
}

static id DPRule_load(id self, SEL _cmd, NSURL *url, id origin) {
    id page = DPRulesEnabled() && pendingLinks.count ? [newPages objectForKey:self] : nil;
    if (page) [newPages removeObjectForKey:self];
    NSDictionary *match = nil;
    if (page && !origin && DPBlankRulePage(page)) {
        for (NSDictionary *entry in pendingLinks)
            if ([entry[@"url"] isEqual:url]) { match = entry; break; }
    }
    if (!match || ![NSThread.callStackReturnAddresses containsObject:@(externalCaller)])
        return DPCallOriginal(DPRule_load, self, url, origin);
    id browser = DPBrowserOfContents(page);
    id context = DPValueForKey(browser, @"context");
    id identifier = DPValueForKey(context, @"id");
    if (!DPLittleDiaIsNormalBrowser(browser) || ![identifier respondsToSelector:@selector(isIncognito)]
        || DPMsgBool(identifier, @selector(isIncognito)))
        return DPCallOriginal(DPRule_load, self, url, origin);

    [pendingLinks removeObjectIdenticalTo:match];
    NSWindow *window = DPBrowserWindow(browser);
    if (window) [routingWindows addObject:window];
    // Let Dia finish attaching its provisional tab before closing it.
    __weak id weakPage = page, weakNav = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (window) [routingWindows removeObject:window];
        id source = weakPage, nav = weakNav;
        if (!nav || !DPBlankRulePage(source) || DPMsg(source, @selector(navigationController)) != nav) return;
        if (!DPOpenRulePopup(source, browser, context, url, match[@"stack"]) && DPBlankRulePage(source)) {
            (void)DPCallOriginal(DPRule_load, nav, url, origin);
            if (!window.onActiveSpace) [window makeKeyAndOrderFront:nil];
        }
    });
    return nil;
}

static void DPApplyRulePopups(DPPatch *patch) {
    patch->progress = patch->on;
    if (!patch->on) {
        [pendingLinks removeAllObjects];
        [newPages removeAllObjects];
        return;
    }
    if (pendingLinks || patch->unavailable) return;
    externalCaller = DPExternalCaller();
    if (externalCaller) {
        DPHook(DPDiaBrowser, @selector(createWebContents:), (IMP)DPRule_create);
        DPHook(DPDiaNavigationController, @selector(load:initiatorOrigin:), (IMP)DPRule_load);
        DPHook(DPDiaWindow, @selector(makeKeyAndOrderFront:), (IMP)DPRule_order);
        if (DPIsHooked(objc_getClass(DPDiaBrowser), @selector(createWebContents:), (IMP)DPRule_create)
            && DPIsHooked(objc_getClass(DPDiaWindow), @selector(makeKeyAndOrderFront:), (IMP)DPRule_order)
            && DPIsHooked(objc_getClass(DPDiaNavigationController), @selector(load:initiatorOrigin:), (IMP)DPRule_load)) {
            pendingLinks = [NSMutableArray array];
            newPages = [NSMapTable weakToWeakObjectsMapTable];
            routingWindows = [NSCountedSet set];
            return;
        }
    }
    patch->unavailable = YES;
    patch->progress = patch->on = NO;
}

static void DPInstallRulePopups(void) { DPApplyRulePopups(&DPLittleDiaRulePopups); }

DP_PATCH(DPLittleDiaRulePopups) {
    .key = @"littleDiaRulePopups",
    .order = 104,
    .title = @"Open in Little Dia",
    .detail = @"Opens links in a popup using the profile chosen by Dia’s Link Rules. Unsupported routes stay in regular tabs.",
    .symbol = @"macwindow",
    .tint = @"systemMintColor",
    .requires = @"littleDiaFollowRules",
    .classes = DPClasses(DPDiaBrowser, DPDiaNavigationController, DPDiaWindow),
    .install = DPInstallRulePopups,
    .apply = DPApplyRulePopups,
};
