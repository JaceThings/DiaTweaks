#import "Patches/AutoUnloadTabs/AutoUnloadTabs.h"
#import "Patches/UnloadTab/Pages.h"
#import "Patches/CommandBar/Tabs.h"

enum { DPPageHidden = 0 };

static const NSTimeInterval DPScanEvery = 15, DPRetryAfter = 300, DPLowMemoryIdle = 60;

static NSHashTable *DPWatched;
static NSTimer *DPTimer;
static char DPHiddenSinceKey, DPTriedKey;

// Uptime stops while the Mac sleeps, so a night's sleep doesn't unload every tab on wake.
static NSTimeInterval DPNow(void) { return NSProcessInfo.processInfo.systemUptime; }

static NSTimeInterval DPIdleSeconds(void) { return MAX(60, DPChoice(&DPAutoUnloadTabs).doubleValue); }

static void DPWebContents_setVisibility(id self, SEL _cmd, NSInteger visibility) {
    DPCallOriginal(DPWebContents_setVisibility, self, visibility);
    if (![self respondsToSelector:@selector(discard)]) return;
    [DPWatched addObject:self];
    if (visibility != DPPageHidden) return DPSet(self, &DPHiddenSinceKey, nil);
    if (!DPGet(self, &DPHiddenSinceKey)) DPSet(self, &DPHiddenSinceKey, @(DPNow()));
}

// The page each window is on, which Dia may report as hidden or covered, is never idle.
static NSSet<NSURL *> *DPFrontURLs(void) {
    NSMutableSet *urls = [NSMutableSet set];
    for (NSWindow *window in NSApp.windows) {
        NSString *tabID = DPActiveTabID(window);
        NSURL *url = tabID ? DPScriptTabURL(window, tabID) : nil;
        if (url) [urls addObject:url];
    }
    return urls;
}

static NSView *DPViewOf(id page) {
    id view = [page respondsToSelector:@selector(nativeView)] ? DPValueForKey(page, @"nativeView") : nil;
    return [view isKindOfClass:NSView.class] ? view : nil;
}

static BOOL DPIsIdle(id page, NSTimeInterval now, NSTimeInterval idle) {
    NSNumber *since = DPGet(page, &DPHiddenSinceKey), *tried = DPGet(page, &DPTriedKey);
    if (!since || now - since.doubleValue < idle) return NO;
    if (tried && now - tried.doubleValue < DPRetryAfter) return NO;
    if (!DPPageIsTracked(page) || DPPageIsDiscarded(page) || DPPageIsVisible(page)) return NO;
    return DPIsWebURL(DPValueForKey(page, @"url"));
}

static NSArray *DPCandidates(NSTimeInterval idle) {
    NSTimeInterval now = DPNow();
    NSMutableArray *idlePages = [NSMutableArray array];
    for (id page in DPWatched.allObjects) if (DPIsIdle(page, now, idle)) [idlePages addObject:page];
    if (!idlePages.count) return idlePages;
    NSSet *front = DPFrontURLs();
    NSWindow *anyWindow = NSApp.mainWindow ?: NSApp.windows.firstObject;
    NSMutableArray *list = [NSMutableArray array];
    for (id page in idlePages) {
        NSView *view = DPViewOf(page);
        if ([front containsObject:DPValueForKey(page, @"url")] || view.window.miniaturized) continue;
        if (DPPageInPinnedRow(view.window ?: anyWindow, page)) continue;
        [list addObject:page];
    }
    [list sortUsingComparator:^NSComparisonResult(id a, id b) {
        return [DPGet(a, &DPHiddenSinceKey) compare:DPGet(b, &DPHiddenSinceKey)];
    }];
    return list;
}

void DPAutoUnloadScan(void) {
    if (!DPEffectiveOn(&DPAutoUnloadTabs)) return;
    BOOL pressure = DPMemoryIsLow();
    NSArray *pages = DPCandidates(pressure ? MIN(DPLowMemoryIdle, DPIdleSeconds()) : DPIdleSeconds());
    // Under pressure, free the longest idle tab and look again next scan, as Firefox does.
    if (pressure && pages.count > 1) pages = @[pages.firstObject];
    for (id page in pages) {
        DPSet(page, &DPTriedKey, @(DPNow()));
        DPUnloadPage(page, nil);
    }
}

static void DPApplyAutoUnloadTabs(DPPatch *patch) {
    if (patch->on && !DPTimer) {
        DPTimer = [NSTimer scheduledTimerWithTimeInterval:DPScanEvery repeats:YES block:^(NSTimer *timer) { DPAutoUnloadScan(); }];
        DPTimer.tolerance = 5;
    } else if (!patch->on && DPTimer) {
        [DPTimer invalidate];
        DPTimer = nil;
    }
}

static void DPInstallAutoUnloadTabs(void) {
    DPWatched = [NSHashTable weakObjectsHashTable];
    DPHook(DPDiaWebContents, @selector(setVisibility:), (IMP)DPWebContents_setVisibility);
}

static NSMenu *DPIdleChoices(void) {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Unload after"];
    NSArray *times = @[ @[ @"15 minutes", @"900" ], @[ @"30 minutes", @"1800" ], @[ @"1 hour", @"3600" ], @[ @"2 hours", @"7200" ],
                        @[ @"4 hours", @"14400" ], @[ @"8 hours", @"28800" ], @[ @"24 hours", @"86400" ] ];
    for (NSArray<NSString *> *time in times) [menu addItemWithTitle:time[0] action:nil keyEquivalent:@""].representedObject = time[1];
    return menu;
}

static NSString *DPVerifyAutoUnloadTabs(DPPatch *patch) {
    Class cls = NSClassFromString(@(DPDiaWebContents));
    if (!DPIsHooked(cls, @selector(setVisibility:), (IMP)DPWebContents_setVisibility)) return @"tabs aren't watched for going idle";
    if (patch->on && !DPTimer) return @"idle tabs aren't checked";
    return !patch->on && DPTimer ? @"idle tabs are still checked" : nil;
}

DP_PATCH(DPAutoUnloadTabs) {
    .key = @"autoUnloadTabs",
    .order = 87,
    .section = @"Tabs",
    .title = @"Auto-Unload Idle Tabs",
    .detail = @"Unload tabs you haven’t looked at for a while to free their memory, as Chrome’s Memory Saver and Edge’s sleeping tabs do. Tabs stay in the sidebar and load again when you open them. Pinned tabs, the tab you’re on in each window and tabs playing audio are left alone.",
    .symbol = @"moon.zzz",
    .tint = @"systemPinkColor",
    .requires = @"unloadTab",
    .classes = DPClasses(DPDiaWebContents),
    .choice = @"autoUnloadTabsAfter",
    .defaultChoice = @"3600",
    .choices = DPIdleChoices,
    .install = DPInstallAutoUnloadTabs,
    .apply = DPApplyAutoUnloadTabs,
    .verify = DPVerifyAutoUnloadTabs,
};
