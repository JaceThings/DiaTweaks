#import "Patches/UnloadTab/Pages.h"

extern DPPatch DPDimUnloadedTabs;

static const CGFloat DPDimmedAlpha = 0.45;
static char DPStateKey, DPDimmedKey;
static NSUInteger DPRecheck, DPRecordedEpoch = NSUIntegerMax;

// A sidebar row dims its icon, title and close button and keeps its background; a pinned tab dims whole.
static NSView *DPDimTarget(NSView *tab) {
    if (DPIsKind(tab, DPDiaPinnedTab)) return tab;
    return DPFindView(tab, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaTabContentView); });
}

// Working out which page a tab shows reads Dia's Swift state, so each tab remembers the answer until a page unloads or loads.
static BOOL DPWantsDim(NSView *tab) {
    if (!DPEffectiveOn(&DPDimUnloadedTabs) || !tab.window) return NO;
    NSUInteger stamp = DPUnloadEpoch() * 1000 + DPRecheck;
    NSArray *memo = DPGet(tab, &DPStateKey);
    if (memo && [memo[0] unsignedIntegerValue] == stamp) return [memo[1] boolValue];
    // The tab menu does this before it looks a page up: pages Dia has since put on screen aren't mapped to their tab until then.
    if (DPRecordedEpoch != stamp) {
        DPRecordedEpoch = stamp;
        DPRecordVisiblePanePages();
    }
    BOOL unloaded = DPTabIsUnloaded(tab);
    DPSet(tab, &DPStateKey, @[ @(stamp), @(unloaded) ]);
    return unloaded;
}

static void DPFade(NSView *view, CGFloat alpha, BOOL animated) {
    if (!animated || !view.window) {
        view.alphaValue = alpha;
        return;
    }
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.2;
        view.animator.alphaValue = alpha;
    }];
}

static BOOL DPAlphaIs(NSView *view, CGFloat alpha) { return fabs(view.alphaValue - alpha) < 0.001; }

static void DPDimTab(NSView *tab, BOOL animated) {
    NSView *target = DPDimTarget(tab);
    if (!target) return;
    BOOL dimmed = DPGet(target, &DPDimmedKey) != nil;
    if (DPWantsDim(tab)) {
        // Dia can reset a view it reuses, so dim again when the alpha has gone.
        if (dimmed && DPAlphaIs(target, DPDimmedAlpha)) return;
        DPSet(target, &DPDimmedKey, @YES);
        DPFade(target, DPDimmedAlpha, animated);
        return;
    }
    if (!dimmed) return;
    DPSet(target, &DPDimmedKey, nil);
    // Leave a view whose alpha Dia has changed since we dimmed it.
    if (DPAlphaIs(target, DPDimmedAlpha)) DPFade(target, 1, animated);
}

static void DPRefreshDimmedTabs(void) {
    const char *kinds[2] = {DPDiaTabView, DPDiaPinnedTab};
    for (int i = 0; i < 2; i++)
        for (NSView *tab in DPFindViews(kinds[i])) DPDimTab(tab, YES);
}

static void DPTab_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPTab_layout, self);
    DPDimTab(self, NO);
}

static void DPInstallDimUnloadedTabs(void) {
    DPHook(DPDiaTabView, @selector(layout), (IMP)DPTab_layout);
    DPHook(DPDiaPinnedTab, @selector(layout), (IMP)DPTab_layout);
    [NSNotificationCenter.defaultCenter addObserverForName:DPUnloadStateDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) {
        DPRefreshDimmedTabs();
        // Dia can update a tab's own state after the page reports it, so look again once it has settled.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            DPRecheck++;
            DPRefreshDimmedTabs();
        });
    }];
}

static void DPApplyDimUnloadedTabs(DPPatch *patch) { DPRefreshDimmedTabs(); }

static NSString *DPVerifyDimUnloadedTabs(DPPatch *patch) {
    Class tabClass = NSClassFromString(@(DPDiaTabView)), dockClass = NSClassFromString(@(DPDiaPinnedTab));
    if (!DPIsHooked(tabClass, @selector(layout), (IMP)DPTab_layout) || !DPIsHooked(dockClass, @selector(layout), (IMP)DPTab_layout))
        return @"tabs aren't checked for being unloaded";
    DPRecordVisiblePanePages();
    const char *kinds[2] = {DPDiaTabView, DPDiaPinnedTab};
    for (int i = 0; i < 2; i++)
        for (NSView *tab in DPFindViews(kinds[i])) {
            NSView *target = tab.window && !tab.isHiddenOrHasHiddenAncestor ? DPDimTarget(tab) : nil;
            if (!target) continue;
            BOOL dimmed = DPGet(target, &DPDimmedKey) != nil, want = patch->on && DPTabIsUnloaded(tab);
            if (want && !dimmed) return @"an unloaded tab isn't dimmed";
            if (!want && dimmed) return @"a loaded tab is dimmed";
        }
    return nil;
}

DP_PATCH(DPDimUnloadedTabs) {
    .key = @"dimUnloadedTabs",
    .order = 89,
    .section = @"Tabs",
    .title = @"Dim Unloaded Tabs",
    .detail = @"Fade tabs and pinned tabs that aren’t loaded, as Brave and Helium do, so you can tell which ones are using memory. They return to normal when you open them.",
    .symbol = @"circle.lefthalf.filled",
    .tint = @"systemPinkColor",
    .requires = @"unloadTab",
    .classes = DPClasses(DPDiaWebContents, DPDiaTabView, DPDiaPinnedTab, DPDiaTabContentView),
    .install = DPInstallDimUnloadedTabs,
    .apply = DPApplyDimUnloadedTabs,
    .verify = DPVerifyDimUnloadedTabs,
};
