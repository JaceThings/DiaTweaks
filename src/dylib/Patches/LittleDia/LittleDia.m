#import "LittleDia.h"

static void DPInstallLittleDia(void) {
    DPInstallLittleDiaBridge();
    DPInstallLittleDiaRoute();
    DPInstallLittleDiaWindows();
    DPInstallLittleDiaOver();
    DPInstallLittleDiaLinkMenu();
    DPInstallLittleDiaNewWindow();
    DPInstallLittleDiaShortcuts();
    [NSNotificationCenter.defaultCenter addObserverForName:DPPatchesDidChangeNotification object:nil queue:nil
                                               usingBlock:^(NSNotification *note) { DPSyncLittleDiaAutoClose(); }];
}

static void DPApplyLittleDia(DPPatch *patch) {
    if (!patch->on) {
        DPHideLittleDiaLauncher();
        DPUncoverAllLittleDia();
        DPRestoreLittleDiaStack();
    }
    DPSyncLittleDiaOver();
    DPSyncLittleDiaEscape();
    DPSyncLittleDiaAutoClose();
    DPRefreshLittleDiaWindows();
    DPRefreshLittleDiaNewWindow();
}

static NSString *DPVerifyLittleDia(DPPatch *patch) {
    for (NSView *bar in DPFindViews(DPDiaPopupBar)) {
        BOOL little = DPIsLittleDiaWindow(bar.window);
        NSView *button = DPFindView(bar, ^BOOL(NSView *view) { return DPHasLabel(view, @"Open in Dia"); });
        if (patch->on && little && !button) return @"Open in Dia button missing";
        if (!patch->on && button) return @"Open in Dia button still showing";
        if (patch->on && little && bar.window.titleVisibility != NSWindowTitleHidden) return @"title bar still showing";
    }
    return DPLittleDiaNewWindowProblem() ?: (patch->on ? DPLittleDiaLinkMenuProblem() ?: DPLittleDiaShortcutsProblem() : nil);
}

DP_PATCH(DPLittleDia) {
    .key = @"littleDia",
    .order = 104,
    .section = @"Links",
    .title = @"Little Dia",
    .detail = @"Opens external links in a small window. In Dia, right-click a link and choose Open Link in Little Dia. Hover over the address to copy it or click to edit. Press ⌘O to keep the page as a tab. Option-click an external link to open a regular tab.",
    .symbol = @"macwindow.on.rectangle rectangle.on.rectangle",
    .tint = @"systemMintColor",
    .classes = DPClasses(DPDiaOpenURLEvents, DPDiaPopupWindow, DPDiaPopupBar, DPDiaPopupTitle, "ArcBrowserApplication", DPDiaWebContentsConfiguration),
    .settings = DPSettingList({DPSettingNumber, @"littleDiaWidth", .defaultNumber = DPLittleDiaDefaultWidth, .min = DPLittleDiaMinWidth, .max = DPLittleDiaMaxWidth},
                              {DPSettingNumber, @"littleDiaHeight", .defaultNumber = DPLittleDiaDefaultHeight, .min = DPLittleDiaMinHeight, .max = DPLittleDiaMaxHeight},
                              {DPSettingString, @"littleDiaPlacement", .defaultString = DPLittleDiaDefaultPlacement},
                              {DPSettingNumber, @"littleDiaAutoCloseMinutes", .defaultNumber = 0, .min = 0, .max = DPLittleDiaMaxAutoCloseMinutes}),
    .shortcut = @"littleDiaShortcut",
    .sharesShortcutWith = @"dpNewLittleDiaWindow:",
    .defaultShortcut = DPDefaultLittleDiaShortcut,
    .rows = DPLittleDiaRows,
    .install = DPInstallLittleDia,
    .apply = DPApplyLittleDia,
    .verify = DPVerifyLittleDia,
};
