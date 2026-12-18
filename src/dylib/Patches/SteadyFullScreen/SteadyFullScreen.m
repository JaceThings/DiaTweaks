#import "StdPatch/StdPatch.h"

// In full screen, Dia follows the menu bar as it drops: AppKit reports how far it has come down to a titlebar accessory
// of Dia's, and the window's titlebar coordinator turns that into two things. One is a height, the amount times the
// menu bar height it keeps, which pushes the web page and the sidebar down so every page reflows twice. The other is
// the amount itself, which is what brings a hidden sidebar out with the menu bar. Emptying the kept height leaves
// Dia's layout where it was while it still hears the menu bar arrive, and the menu bar slides over the top of the
// window instead. It's what Dia does by itself on a screen with a notch.

static const char *const DPCoordinatorSlot = "$__lazy_storage_$_fullscreenTitlebarCoordinator";
static const void *DPKeptHeightKey = &DPKeptHeightKey;

extern DPPatch DPSteadyFullScreen;

// The menu bar height kept by the coordinator that owns this accessory, or NULL if Dia no longer keeps one there.
static double *DPMenuBarHeight(id reveal) {
    for (NSWindow *window in NSApp.windows) {
        if (!DPIsKind(window, DPDiaWindow)) continue;
        void **slot = DPIvar(window, DPCoordinatorSlot);
        id coordinator = slot ? (__bridge id)*slot : nil;
        void **accessory = coordinator ? DPIvar(coordinator, "revealAccessoryViewController") : NULL;
        if (accessory && *accessory == (__bridge void *)reveal) return DPIvar(coordinator, "cachedMenuBarHeight");
    }
    return NULL;
}

static void DPReveal_setRevealAmount(id self, SEL _cmd, double amount) {
    double *height = DPMenuBarHeight(self);
    NSNumber *kept = objc_getAssociatedObject(self, DPKeptHeightKey);
    if (!height) {
        // Without the height to empty, the only way to keep the layout still is to say the menu bar never moved.
        if (DPSteadyFullScreen.on) amount = 0;
    } else if (DPSteadyFullScreen.on) {
        if (*height > 0) objc_setAssociatedObject(self, DPKeptHeightKey, @(*height), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        *height = 0;
    } else if (kept) {
        if (*height == 0) *height = kept.doubleValue;
        objc_setAssociatedObject(self, DPKeptHeightKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    DPCallOriginal(DPReveal_setRevealAmount, self, amount);
}

static void DPInstallSteadyFullScreen(void) {
    DPHook(DPDiaMenuBarReveal, @selector(setRevealAmount:), (IMP)DPReveal_setRevealAmount);
}

static NSString *DPVerifySteadyFullScreen(DPPatch *patch) {
    Class cls = objc_getClass(DPDiaMenuBarReveal);
    if (cls && !DPIsHooked(cls, @selector(setRevealAmount:), (IMP)DPReveal_setRevealAmount))
        return @"menu bar reveal isn’t hooked";
    Class coordinator = objc_getClass(DPDiaFullScreenTitlebar);
    if (coordinator && !(class_getInstanceVariable(coordinator, "cachedMenuBarHeight")
                         && class_getInstanceVariable(coordinator, "revealAccessoryViewController")))
        return @"Dia no longer keeps the menu bar height where this looks for it";
    return nil;
}

DP_PATCH(DPSteadyFullScreen) {
    .key = @"steadyFullScreen",
    .order = 99,
    .title = @"Steady Full Screen",
    .detail = @"Keep pages still in full screen when the menu bar drops down. The menu bar covers the top of the window instead of pushing it down.",
    .symbol = @"menubar.rectangle",
    .tint = @"systemBrownColor",
    .section = @"Window",
    .classes = DPClasses(DPDiaMenuBarReveal),
    .install = DPInstallSteadyFullScreen,
    .verify = DPVerifySteadyFullScreen,
};
