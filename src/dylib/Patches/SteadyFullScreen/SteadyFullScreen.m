#import "StdPatch/StdPatch.h"

// In full screen, Dia follows the menu bar as it drops: AppKit reports how far it has come down to a titlebar accessory
// of Dia's, and Dia pushes the web page and the sidebar down by that much, so every page reflows twice. Telling Dia the
// menu bar never moved keeps its layout where it was, and the menu bar slides over the top of the window instead.

extern DPPatch DPSteadyFullScreen;

static void DPReveal_setRevealAmount(id self, SEL _cmd, double amount) {
    DPCallOriginal(DPReveal_setRevealAmount, self, DPSteadyFullScreen.on ? 0 : amount);
}

static void DPInstallSteadyFullScreen(void) {
    DPHook(DPDiaMenuBarReveal, @selector(setRevealAmount:), (IMP)DPReveal_setRevealAmount);
}

static NSString *DPVerifySteadyFullScreen(DPPatch *patch) {
    Class cls = objc_getClass(DPDiaMenuBarReveal);
    if (cls && !DPIsHooked(cls, @selector(setRevealAmount:), (IMP)DPReveal_setRevealAmount))
        return @"menu bar reveal isn’t hooked";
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
