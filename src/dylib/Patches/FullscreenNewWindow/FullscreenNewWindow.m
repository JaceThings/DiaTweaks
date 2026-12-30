#import "StdPatch/StdPatch.h"
#import "Commands/GroupTabs/GroupTabs.h"

extern DPPatch DPFullscreenNewWindow;
static NSHashTable<NSWindow *> *DPSeenWindows;
static __weak NSWindow *DPLastMainWindow;
static __weak NSWindow *DPShortcutSource;
static NSTimeInterval DPShortcutTime;

static NSEvent *DPNoteWindowShortcut(NSEvent *event) {
    NSEventModifierFlags flags = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
    flags &= ~NSEventModifierFlagCapsLock;
    if (!event.isARepeat && [event.charactersIgnoringModifiers.lowercaseString isEqual:@"n"] &&
        (flags == NSEventModifierFlagCommand || flags == (NSEventModifierFlagCommand | NSEventModifierFlagShift)) &&
        DPIsKind(event.window, DPDiaWindow) && (event.window.styleMask & NSWindowStyleMaskFullScreen)) {
        DPShortcutSource = event.window;
        DPShortcutTime = NSProcessInfo.processInfo.systemUptime;
    }
    return event;
}

static void DPEnterFullscreen(NSWindow *window, NSUInteger attempts) {
    if (!DPFullscreenNewWindow.on || !window.isMainWindow || !window.isVisible ||
        window.attachedSheet || window.parentWindow || (window.styleMask & NSWindowStyleMaskFullScreen)) return;
    // Dia can make the window main before it attaches the browser.
    if (!DPBrowserOfWindow(window)) {
        if (attempts) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            DPEnterFullscreen(window, attempts - 1);
        });
        return;
    }
    [window toggleFullScreen:nil];
}

static void DPNewWindow_makeKeyAndOrderFront(NSWindow *self, SEL _cmd, id sender) {
    NSWindow *previous = DPLastMainWindow;
    BOOL fromShortcut = previous && previous == DPShortcutSource &&
        NSProcessInfo.processInfo.systemUptime - DPShortcutTime < 1;
    if (DPFullscreenNewWindow.on && (previous.styleMask & NSWindowStyleMaskFullScreen) &&
        !self.isVisible && !self.parentWindow && !self.attachedSheet && !self.isSheet &&
        !(self.styleMask & NSWindowStyleMaskFullScreen) && ![DPSeenWindows containsObject:self] &&
        (fromShortcut || DPBrowserOfWindow(self))) {
        // Request a separate Space before AppKit orders the window over the current one.
        NSWindowCollectionBehavior behavior = self.collectionBehavior;
        if (!(behavior & NSWindowCollectionBehaviorFullScreenNone)) {
            self.collectionBehavior = (behavior & ~NSWindowCollectionBehaviorFullScreenAuxiliary) |
                                      NSWindowCollectionBehaviorFullScreenPrimary;
            DPShortcutSource = nil;
            [DPSeenWindows addObject:self];
            [self toggleFullScreen:nil];
            // A hidden window can decline the request. Retry once it has a browser.
            if (!(self.styleMask & NSWindowStyleMaskFullScreen))
                dispatch_async(dispatch_get_main_queue(), ^{ DPEnterFullscreen(self, 20); });
        }
    }
    DPCallOriginal(DPNewWindow_makeKeyAndOrderFront, self, sender);
}

static void DPWindowBecameMain(NSWindow *window) {
    if (!DPIsKind(window, DPDiaWindow) || window.parentWindow) return;
    NSWindow *previous = DPLastMainWindow;
    DPLastMainWindow = window;
    DPShortcutSource = nil;
    // Returning to a window after leaving full screen should never put it back.
    if ([DPSeenWindows containsObject:window]) return;
    [DPSeenWindows addObject:window];
    if (!DPFullscreenNewWindow.on || !(previous.styleMask & NSWindowStyleMaskFullScreen)) return;
    // Some windows reach this notification without going through makeKeyAndOrderFront:.
    dispatch_async(dispatch_get_main_queue(), ^{ DPEnterFullscreen(window, 20); });
}

static NSString *DPVerifyFullscreenNewWindow(DPPatch *patch) {
    if (!DPIsHooked(objc_getClass(DPDiaWindow), @selector(makeKeyAndOrderFront:), (IMP)DPNewWindow_makeKeyAndOrderFront))
        return @"new windows bypass the early full screen request";
    return nil;
}

static void DPInstallFullscreenNewWindow(void) {
    DPSeenWindows = [NSHashTable weakObjectsHashTable];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) {
        return DPNoteWindowShortcut(event);
    }];
    DPHook(DPDiaWindow, @selector(makeKeyAndOrderFront:), (IMP)DPNewWindow_makeKeyAndOrderFront);
    for (NSWindow *window in NSApp.windows)
        if (DPIsKind(window, DPDiaWindow) && window.isVisible) [DPSeenWindows addObject:window];
    if (DPIsKind(NSApp.mainWindow, DPDiaWindow)) DPWindowBecameMain(NSApp.mainWindow);
    [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidBecomeMainNotification object:nil queue:nil
        usingBlock:^(NSNotification *note) { DPWindowBecameMain(note.object); }];
}

DP_PATCH(DPFullscreenNewWindow) {
    .key = @"fullscreenNewWindow",
    .defaultOn = NO,
    .order = 98,
    .title = @"Full Screen New Windows",
    .detail = @"Open a new regular or private window in its own full screen space when the previous Dia window was in full screen.",
    .symbol = @"arrow.up.left.and.arrow.down.right",
    .tint = @"systemBrownColor",
    .section = @"Window",
    .classes = DPClasses(DPDiaWindow),
    .install = DPInstallFullscreenNewWindow,
    .verify = DPVerifyFullscreenNewWindow,
};
