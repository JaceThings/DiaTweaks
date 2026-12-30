#import "Window.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import <objc/message.h>

char DPHostedPopupKey, DPPageKey, DPSourceKey, DPMediaFullScreenKey;
static char DPLittleKey, DPNotLittleKey, DPChromeKey, DPPromotedKey, DPPromotePendingKey, DPClosedKey, DPPageClosedKey, DPCloseInFlightUntilKey, DPProfileKey,
            DPJoinedFullScreenKey, DPOverWindowKey, DPLiveResizingKey, DPHostPanelKey,
            DPBaselineFrameKey, DPInternalFrameKey, DPPendingGeometryKey;

static BOOL DPCloseOwnedLittleDiaPopup(NSWindow *backing, id page) {
    if (!page || !DPIsLittleDiaWindow(backing) || DPGet(backing, &DPPageClosedKey)
        || DPGet(backing, &DPPromotedKey) || DPGet(backing, &DPPromotePendingKey)) return NO;
    id owner = DPBrowserOfContents(page);
    id popBrowser = DPBrowserOfWindow(backing) ?: owner;
    if (!DPLittleDiaIsPopupBrowser(popBrowser) || (owner && owner != popBrowser)) return NO;
    DPSet(backing, &DPPageClosedKey, @YES);
    BOOL closed = NO;
    if ([page respondsToSelector:@selector(close)]) {
        ((void (*)(id, SEL))objc_msgSend)(page, @selector(close));
        closed = YES;
    }
    if ([popBrowser respondsToSelector:@selector(tryToCloseSkipBeforeUnloadHandlers:callback:)]) {
        ((void (*)(id, SEL, BOOL, void (^)(BOOL)))objc_msgSend)(
            popBrowser, @selector(tryToCloseSkipBeforeUnloadHandlers:callback:), YES, ^(BOOL ok) {});
        closed = YES;
    }
    return closed;
}

void DPRequestCloseBacking(NSWindow *backing, void (^onAllowed)(void)) {
    if (!backing || !onAllowed) return;
    if (DPGet(backing, &DPPromotePendingKey)) return;
    if (DPGet(backing, &DPPromotedKey)) {
        onAllowed();
        return;
    }
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    NSNumber *until = DPGet(backing, &DPCloseInFlightUntilKey);
    if (until && (backing.attachedSheet || now < until.doubleValue)) return;

    id page = DPGet(backing, &DPPageKey);
    id popBrowser = DPBrowserOfWindow(backing) ?: (page ? DPBrowserOfContents(page) : nil);
    if (popBrowser && DPLittleDiaIsPopupBrowser(popBrowser)
        && [popBrowser respondsToSelector:@selector(tryToCloseSkipBeforeUnloadHandlers:callback:)]) {
        NSNumber *deadline = @(now + 3.0);
        DPSet(backing, &DPCloseInFlightUntilKey, deadline);
        __weak NSWindow *weakBacking = backing;
        ((void (*)(id, SEL, BOOL, void (^)(BOOL)))objc_msgSend)(
            popBrowser, @selector(tryToCloseSkipBeforeUnloadHandlers:callback:), NO, ^(BOOL canClose) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    NSWindow *b = weakBacking;
                    if (!b || ![DPGet(b, &DPCloseInFlightUntilKey) isEqual:deadline]) return;
                    DPSet(b, &DPCloseInFlightUntilKey, nil);
                    if (!canClose || DPGet(b, &DPClosedKey)) return;
                    onAllowed();
                });
            });
        return;
    }
    if ([backing.delegate respondsToSelector:@selector(windowShouldClose:)] && ![backing.delegate windowShouldClose:backing]) {
        return;
    }
    onAllowed();
}

void DPCloseBackingNow(NSWindow *backing) {
    if (!backing || DPGet(backing, &DPClosedKey)) return;
    id page = DPGet(backing, &DPPageKey);
    [backing close];
    DPCloseOwnedLittleDiaPopup(backing, page);
}

BOOL DPActivateSourceApp(NSWindow *backing) {
    pid_t source = [DPGet(backing, &DPSourceKey) intValue];
    if (source <= 0 || source == getpid()) return NO;
    NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:source];
    if (!app || app.terminated) return NO;
    [app activateFromApplication:NSRunningApplication.currentApplication options:0];
    return YES;
}

static NSMapTable *DPLittleWindowsByPage;

static BOOL DPOtherLittleDiaVisible(NSWindow *closing) {
    for (NSWindow *backing in DPLittleWindowsByPage.objectEnumerator) {
        if (backing == closing || DPLittleDiaWindowIsClosed(backing) || DPLittleDiaWindowIsPromoted(backing)) continue;
        NSWindow *surface = DPActiveLittleDiaWindow(backing);
        if (surface.visible && !surface.miniaturized && surface.onActiveSpace) return YES;
    }
    return NO;
}

static BOOL DPReturnOverlayToSource(NSWindow *backing) {
    if (!backing || !NSApp.isActive || DPOtherLittleDiaVisible(backing)) return NO;
    if ([DPGet(backing, &DPPromotedKey) boolValue] || [DPGet(backing, &DPPromotePendingKey) boolValue]) return NO;
    return DPActivateSourceApp(backing);
}

@implementation DPLittleDiaFullScreenPanel

- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return NO; }

- (BOOL)dpShouldSuppressOrderIn {
    return self.closing || DPGet(self, &DPClosedKey) != nil || DPLittleDiaWindowIsMediaFullScreen(self.backingPopup);
}

- (void)orderFront:(id)sender {
    if ([self dpShouldSuppressOrderIn]) return;
    [super orderFront:sender];
}

- (void)makeKeyAndOrderFront:(id)sender {
    if ([self dpShouldSuppressOrderIn]) return;
    [super makeKeyAndOrderFront:sender];
}

- (void)orderFrontRegardless {
    if ([self dpShouldSuppressOrderIn]) return;
    [super orderFrontRegardless];
}

- (void)orderWindow:(NSWindowOrderingMode)place relativeTo:(NSInteger)otherWin {
    if (place != NSWindowOut && [self dpShouldSuppressOrderIn]) return;
    [super orderWindow:place relativeTo:otherWin];
}

- (void)restoreContentView {
    if (self.restoringContent) return;
    self.restoringContent = YES;
    NSWindow *backing = self.backingPopup;
    if (backing && self.contentView && self.contentView != backing.contentView) {
        NSView *content = self.contentView;
        self.contentView = [[NSView alloc] initWithFrame:NSZeroRect];
        backing.contentView = content;
    }
    if (backing) DPSet(backing, &DPHostPanelKey, nil);
    DPSet(self, &DPHostedPopupKey, nil);
    self.backingPopup = nil;
    self.restoringContent = NO;
}

static void DPTeardownOverlayPanel(DPLittleDiaFullScreenPanel *panel, NSWindow *backing) {
    if (!panel || panel.closing) return;
    DPNoteExternalGeometryChange(panel, YES);
    panel.closing = YES;
    DPSet(panel, &DPClosedKey, @YES);
    DPTeardownLittleDiaAddressForWindow(panel);
    DPTeardownLittleDiaBarForWindow(panel);
    DPCancelLittleDiaAutoClose(panel);
    DPReturnOverlayToSource(backing);
    [panel restoreContentView];
    [panel orderOut:nil];
    [panel close];
}

static void DPFinalizeCloseOverlayPanel(DPLittleDiaFullScreenPanel *panel, NSWindow *backing) {
    if (!panel || !backing || panel.closing) return;
    DPSet(backing, &DPCloseInFlightUntilKey, nil);
    DPCancelLittleDiaAutoClose(backing);
    DPTeardownOverlayPanel(panel, backing);
    // Hidden backing windows can ignore -[NSWindow performClose:] in AppKit, silently stranding playing media.
    // After beforeunload/windowShouldClose has already allowed closing, close the backing window and guarantee owned page teardown.
    DPCloseBackingNow(backing);
}

- (void)performClose:(id)sender {
    NSWindow *backing = self.backingPopup;
    if (!backing) {
        [super performClose:sender];
        return;
    }
    if (self.closing) return;
    DPMediaFullScreenState *state = DPGet(backing, &DPMediaFullScreenKey);
    if (state) {
        state.closeAfterExit = YES;
        state.enterPending = NO;
        DPExitLittleDiaWindowMediaFullScreen(backing, YES);
        return;
    }
    __weak DPLittleDiaFullScreenPanel *weakSelf = self;
    __weak NSWindow *weakBacking = backing;
    DPRequestCloseBacking(backing, ^{
        DPLittleDiaFullScreenPanel *p = weakSelf;
        NSWindow *b = weakBacking;
        if (!p || !b || p.closing || DPGet(b, &DPClosedKey)) return;
        DPFinalizeCloseOverlayPanel(p, b);
    });
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if (DPLittleDia.on && self.isKeyWindow && !self.closing && DPLittleDiaIsCloseKeyEquivalent(event)) {
        [self performClose:nil];
        return YES;
    }
    return [super performKeyEquivalent:event];
}

- (void)close {
    NSWindow *backing = self.backingPopup;
    if (backing && !self.closing && !DPGet(backing, &DPClosedKey)) {
        DPFinalizeCloseOverlayPanel(self, backing);
        return;
    }
    [self restoreContentView];
    [super close];
}

@end

NSWindow *DPLittleDiaBackingPopup(NSWindow *window) {
    if (!window) return nil;
    NSWindow *backing = DPGet(window, &DPHostedPopupKey);
    return backing ?: window;
}

NSWindow *DPActiveLittleDiaWindow(NSWindow *window) {
    if (!window) return nil;
    NSWindow *panel = DPGet(window, &DPHostPanelKey);
    return panel ?: window;
}

static NSTimeInterval gScreenChangeSuppressUntil;
static const NSTimeInterval DPScreenChangeGrace = 0.6;
static const NSTimeInterval DPGeometrySettleDelay = 0.15;

NSWindow *DPLittleDiaWindowForPage(id page) {
    return page ? [DPLittleWindowsByPage objectForKey:page] : nil;
}

BOOL DPIsLittleDiaWindow(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    return backing && DPIsKind(backing, DPDiaPopupWindow) && [DPGet(backing, &DPLittleKey) boolValue];
}

BOOL DPLittleDiaWindowIsPromoted(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    return backing && [DPGet(backing, &DPPromotedKey) boolValue];
}

BOOL DPLittleDiaWindowIsPromotionPending(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    return backing && [DPGet(backing, &DPPromotePendingKey) boolValue];
}

BOOL DPLittleDiaWindowIsClosed(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    return backing && [DPGet(backing, &DPClosedKey) boolValue];
}

id DPLittleDiaPage(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    if (!DPIsLittleDiaWindow(backing)) return nil;
    id page = DPGet(backing, &DPPageKey);
    BOOL usable = [page respondsToSelector:@selector(url)] && [page respondsToSelector:@selector(title)]
        && [page respondsToSelector:@selector(canGoBack)] && [page respondsToSelector:@selector(canGoForward)];
    return usable ? page : nil;
}

NSString *DPLittleDiaProfileName(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    return DPGet(DPGet(backing, &DPPageKey), &DPProfileKey);
}

static NSString *DPProfileNameOf(id browser) {
    id context = [browser respondsToSelector:@selector(context)] ? DPMsg(browser, @selector(context)) : nil;
    return [context respondsToSelector:@selector(userVisibleName)] ? DPText(DPMsg(context, @selector(userVisibleName))) : nil;
}

// Fail closed: nil, normal (0), or unknown browser is NEVER treated as a popup.
// Direct createPopupBrowser:withDelegate: creates type 1 (no session restore ID); legacy extension popups used type 2.
BOOL DPLittleDiaIsPopupBrowser(id browser) {
    if (!browser || ![browser respondsToSelector:@selector(type)]) return NO;
    long type = ((long (*)(id, SEL))objc_msgSend)(browser, @selector(type));
    return type == 1 || type == 2;
}

static void DPSetChrome(NSWindow *window, BOOL little) {
    if (little && !DPIsKind(window, DPDiaPopupWindow)) return;
    NSView *titlebar = [window standardWindowButton:NSWindowCloseButton].superview.superview;
    NSDictionary *saved = DPGet(window, &DPChromeKey);
    if (little == (saved != nil)) return;
    if (!little) {
        DPSet(window, &DPChromeKey, nil);
        window.styleMask = ([saved[@"mask"] unsignedIntegerValue] & ~NSWindowStyleMaskFullScreen) | (window.styleMask & NSWindowStyleMaskFullScreen);
        window.movableByWindowBackground = [saved[@"movable"] boolValue];
        window.titlebarAppearsTransparent = [saved[@"transparent"] boolValue];
        window.titleVisibility = [saved[@"title"] integerValue];
        window.minSize = [saved[@"minSize"] sizeValue];
        window.collectionBehavior = [saved[@"behavior"] unsignedIntegerValue];
    } else {
        DPSet(window, &DPChromeKey, @{@"mask" : @(window.styleMask), @"movable" : @(window.movableByWindowBackground),
                                      @"transparent" : @(window.titlebarAppearsTransparent), @"title" : @(window.titleVisibility),
                                      @"behavior" : @(window.collectionBehavior), @"minSize" : [NSValue valueWithSize:window.minSize]});
        window.styleMask |= NSWindowStyleMaskFullSizeContentView | NSWindowStyleMaskMiniaturizable;
        window.minSize = NSMakeSize(DPLittleDiaMinWidth, DPLittleDiaMinHeight);
        window.movableByWindowBackground = YES;
        window.titlebarAppearsTransparent = YES;
        window.titleVisibility = NSWindowTitleHidden;
        // Keep the compact popup itself out of native fullscreen; video fullscreen uses DPMediaFullScreenWindow.
        window.collectionBehavior = (window.collectionBehavior & ~NSWindowCollectionBehaviorFullScreenPrimary) | NSWindowCollectionBehaviorFullScreenNone;
    }
    for (NSWindowButton kind = NSWindowCloseButton; kind <= NSWindowZoomButton; kind++) [window standardWindowButton:kind].hidden = little;
    titlebar.hidden = little;
}

void DPFocusPage(NSWindow *window) {
    if (!DPLittleDia.on || !DPIsLittleDiaWindow(window) || DPLittleDiaWindowIsPromoted(window) || !window.isKeyWindow) return;
    if (window.firstResponder && window.firstResponder != window) return;
    NSView *page = DPFindView(window.contentView, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaRenderWidget) && !view.isHiddenOrHasHiddenAncestor; });
    if (page) [window makeFirstResponder:page];
}

NSWindow *DPLittleDiaNativeWindowOfPage(id page) {
    if (!page || ![page respondsToSelector:@selector(nativeView)]) return nil;
    id view = DPMsg(page, @selector(nativeView));
    if (![view isKindOfClass:NSView.class]) return nil;
    NSWindow *win = ((NSView *)view).window;
    return win && DPIsKind(win, DPDiaPopupWindow) ? win : nil;
}

#pragma mark - Input-Independent User Geometry Persistence

BOOL DPRectsClose(NSRect a, NSRect b, CGFloat tol) {
    return fabs(NSMinX(a) - NSMinX(b)) <= tol && fabs(NSMinY(a) - NSMinY(b)) <= tol
        && fabs(NSWidth(a) - NSWidth(b)) <= tol && fabs(NSHeight(a) - NSHeight(b)) <= tol;
}

static BOOL DPFrameIsPlausibleOnAnyScreen(NSRect frame) {
    if (!isfinite(frame.origin.x) || !isfinite(frame.origin.y) || !isfinite(frame.size.width) || !isfinite(frame.size.height)) return NO;
    if (frame.size.width < DPLittleDiaMinWidth || frame.size.height < DPLittleDiaMinHeight) return NO;
    NSArray<NSScreen *> *screens = NSScreen.screens;
    if (!screens.count) return YES;
    for (NSScreen *screen in screens) {
        NSRect overlap = NSIntersectionRect(frame, screen.visibleFrame);
        if (NSWidth(overlap) >= MIN(120, NSWidth(frame) * 0.25) && NSHeight(overlap) >= MIN(80, NSHeight(frame) * 0.25)) return YES;
    }
    return NO;
}

static BOOL DPCanPersistUserGeometry(NSWindow *window) {
    if (!DPLittleDia.on || !window || !DPIsLittleDiaWindow(window)) return NO;
    // A fullscreen host is the user's window. Its hidden backing popup must never save a frame.
    if (DPGet(window, &DPJoinedFullScreenKey) || DPGet(DPLittleDiaBackingPopup(window), &DPOverWindowKey)) return NO;
    if (DPLittleDiaWindowIsMediaFullScreen(window) || DPLittleDiaWindowIsPromoted(window) || DPLittleDiaWindowIsClosed(window)) return NO;
    if (window.miniaturized || (window.styleMask & NSWindowStyleMaskFullScreen)) return NO;
    return YES;
}

static void DPClearPendingOnWindow(NSWindow *window) {
    DPSet(window, &DPPendingGeometryKey, nil);
    DPSet(window, &DPBaselineFrameKey, [NSValue valueWithRect:window.frame]);
}

void DPClearLittleDiaPendingGeometry(void) {
    for (NSWindow *window in NSApp.windows)
        if (DPIsLittleDiaWindow(window)) DPClearPendingOnWindow(window);
}

void DPPerformInternalFrameChange(NSWindow *window, NSRect frame, BOOL display) {
    id previous = DPGet(window, &DPInternalFrameKey);
    DPSet(window, &DPInternalFrameKey, @YES);
    [window setFrame:frame display:display];
    DPClearPendingOnWindow(window);
    DPSet(window, &DPInternalFrameKey, previous);
}

// Read the final frame once. Accessibility tools can move and resize in separate steps.
void DPNoteExternalGeometryChange(NSWindow *window, BOOL immediate) {
    if (!DPCanPersistUserGeometry(window) || DPGet(window, &DPInternalFrameKey)) return;
    if (!immediate && DPGet(window, &DPLiveResizingKey)) return;
    NSValue *baseline = DPGet(window, &DPBaselineFrameKey);
    if (!baseline || NSProcessInfo.processInfo.systemUptime < gScreenChangeSuppressUntil)
        return DPClearPendingOnWindow(window);
    NSRect before = baseline.rectValue, frame = window.frame;
    DPSet(window, &DPPendingGeometryKey, nil);
    if (DPRectsClose(before, frame, 1) || !DPFrameIsPlausibleOnAnyScreen(frame)) return;
    if (!immediate) {
        NSObject *token = [NSObject new];
        DPSet(window, &DPPendingGeometryKey, token);
        __weak NSWindow *weakWindow = window;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, DPGeometrySettleDelay * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            NSWindow *w = weakWindow;
            if (w && DPGet(w, &DPPendingGeometryKey) == token && !DPGet(w, &DPLiveResizingKey))
                DPNoteExternalGeometryChange(w, YES);
        });
        return;
    }
    DPClearPendingOnWindow(window);
    BOOL resized = fabs(NSWidth(frame) - NSWidth(before)) > 1 || fabs(NSHeight(frame) - NSHeight(before)) > 1;
    // Resizing from the bottom right changes AppKit's origin but leaves the top left anchored.
    BOOL moved = fabs(NSMinX(frame) - NSMinX(before)) > 1 ||
        (fabs(NSMinY(frame) - NSMinY(before)) > 1 && fabs(NSMaxY(frame) - NSMaxY(before)) > 1);
    if (resized && DPLittleDiaRemember.on) DPSaveLittleDiaUserSize(frame.size);
    if (moved && DPLittleDiaRememberPosition.on) DPSaveLittleDiaUserOrigin(frame.origin);
}

// Only move at presentation. A transient floating panel follows Dia into its fullscreen Space.
void DPShowLittleDiaPanel(NSWindow *panel) {
    NSWindowCollectionBehavior pinned = NSWindowCollectionBehaviorManaged |
        NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
    panel.collectionBehavior = pinned | NSWindowCollectionBehaviorMoveToActiveSpace;
    [panel makeKeyAndOrderFront:nil];
    panel.collectionBehavior = pinned;
}

static void DPPresentClaimedWindow(NSWindow *window, NSRect frame, NSDictionary *noted) {
    if ([noted[@"overWindow"] boolValue]) DPSet(window, &DPOverWindowKey, @YES);
    BOOL overFS = [noted[@"overFullScreen"] boolValue];
    NSWindow *surface = window;
    if (overFS) {
        // Only a nonactivating NSPanel with FullScreenAuxiliary can appear and take keyboard input
        // over another app's native fullscreen Space without activating Dia and switching Spaces.
        DPLittleDiaFullScreenPanel *panel = [[DPLittleDiaFullScreenPanel alloc]
            initWithContentRect:frame
                      styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
                                | NSWindowStyleMaskFullSizeContentView | NSWindowStyleMaskNonactivatingPanel
                        backing:NSBackingStoreBuffered
                          defer:NO];
        panel.releasedWhenClosed = NO;
        panel.worksWhenModal = YES;
        panel.hidesOnDeactivate = NO;
        panel.movableByWindowBackground = YES;
        panel.titlebarAppearsTransparent = YES;
        panel.titleVisibility = NSWindowTitleHidden;
        for (NSWindowButton kind = NSWindowCloseButton; kind <= NSWindowZoomButton; kind++)
            [panel standardWindowButton:kind].hidden = YES;
        [panel standardWindowButton:NSWindowCloseButton].superview.superview.hidden = YES;
        panel.animationBehavior = NSWindowAnimationBehaviorNone;
        // Let the source app come forward normally once its fullscreen Space disappears.
        panel.level = NSNormalWindowLevel;
        panel.title = window.title ?: @"";
        panel.backingPopup = window;
        DPSet(panel, &DPHostedPopupKey, window);
        panel.minSize = window.minSize;
        DPSet(window, &DPHostPanelKey, panel);
        DPSet(window, &DPJoinedFullScreenKey, @YES);

        NSView *content = window.contentView;
        if (content) {
            window.contentView = [[NSView alloc] initWithFrame:NSZeroRect];
            panel.contentView = content;
        }
        [window orderOut:nil];
        surface = panel;
    }
    DPPerformInternalFrameChange(surface, frame, YES);
    if (overFS) {
        DPShowLittleDiaPanel(surface);
    } else {
        [surface makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
        DPRestoreStack(surface, noted);
    }
    DPTouchLittleDiaAutoClose(surface);
    __weak NSWindow *weakSurface = surface;
    __weak NSWindow *weakBacking = window;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        NSWindow *s = weakSurface;
        NSWindow *b = weakBacking;
        if (!DPLittleDia.on || !s || !b || s.miniaturized || DPGet(b, &DPPromotedKey) || DPGet(b, &DPClosedKey)) return;
        // Re-apply initial frame only if AppKit nudged it away from the opening frame without a newer internal or user change.
        if (!DPLittleDiaWindowIsMediaFullScreen(b)) {
            NSValue *baseline = DPGet(s, &DPBaselineFrameKey);
            if (baseline && DPRectsClose(baseline.rectValue, frame, 2.0) && !DPRectsClose(s.frame, frame, 2.0)
                && !DPGet(s, &DPPendingGeometryKey) && !DPGet(s, &DPLiveResizingKey)) {
                DPPerformInternalFrameChange(s, frame, YES);
            }
        }
        if (!overFS) DPRestoreStack(s, noted);
        DPFocusPage(s);
    });
}

static void DPPopupWindow_orderFront(NSWindow *self, SEL _cmd, id sender) {
    if (DPLittleDiaShouldSuppressPopupOrderFront() || DPGet(self, &DPHostPanelKey) || DPLittleDiaWindowIsMediaFullScreen(self)) return;
    DPCallOriginal(DPPopupWindow_orderFront, self, sender);
}

// Dia's PlatformPopupWindow adds +40 pt height / -40 pt origin.y on non-animated setFrame:display:animate:,
// which compounds every time AppKit re-adjusts a Little Dia window (e.g. after exiting a native fullscreen Space).
static void DPPopupWindow_setFrameDisplayAnimate(NSWindow *self, SEL _cmd, NSRect frame, BOOL display, BOOL animate) {
    if (!animate && DPLittleDia.on && DPIsLittleDiaWindow(self) && !DPLittleDiaWindowIsPromoted(self)) {
        Class popupClass = objc_getClass(DPDiaPopupWindow);
        Class superClass = popupClass ? class_getSuperclass(popupClass) : Nil;
        IMP superIMP = superClass ? class_getMethodImplementation(superClass, _cmd) : NULL;
        if (superIMP && superIMP != (IMP)DPPopupWindow_setFrameDisplayAnimate) {
            ((void (*)(id, SEL, NSRect, BOOL, BOOL))superIMP)(self, _cmd, frame, display, animate);
            return;
        }
    }
    DPCallOriginal(DPPopupWindow_setFrameDisplayAnimate, self, frame, display, animate);
}

BOOL DPClaimDirectLittleDiaWindow(NSWindow *window, id browser, id page, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *window)) {
    if (!DPLittleDia.on || !window || !page || !browser) return NO;
    if (!DPIsKind(window, DPDiaPopupWindow) || DPGet(window, &DPLittleKey) || DPGet(window, &DPNotLittleKey) || DPGet(window, &DPClosedKey)) return NO;
    if (!DPLittleDiaIsPopupBrowser(browser)) return NO;
    id winBrowser = DPBrowserOfWindow(window);
    id owner = DPBrowserOfContents(page);
    if ((winBrowser && winBrowser != browser) || (owner && owner != browser) || DPLittleDiaWindowForPage(page)) return NO;

    DPSet(window, &DPLittleKey, @YES);
    if ([noted[@"source"] intValue]) DPSet(window, &DPSourceKey, noted[@"source"]);
    DPSet(page, &DPProfileKey, DPProfileNameOf(browser));
    DPSet(window, &DPPageKey, page);
    [DPLittleWindowsByPage setObject:window forKey:page];
    DPSetChrome(window, YES);
    DPPresentClaimedWindow(window, frame, noted ?: @{});
    DPRefreshLittleDiaWindows();
    DPFocusPage(DPActiveLittleDiaWindow(window));
    if (claimed) claimed(window);
    return YES;
}

static void DPBrowser_didCreate(id self, SEL _cmd, id browser, id page, BOOL active) {
    DPCallOriginal(DPBrowser_didCreate, self, browser, page, active);
    DPNoteLittleDiaDidCreateWebContents(browser, page);
}

static void DPPage_viewDidMoveToWindow(NSView *self, SEL _cmd) {
    DPCallOriginal(DPPage_viewDidMoveToWindow, self);
    NSWindow *window = self.window;
    if (!DPLittleDia.on || !window || !DPIsLittleDiaWindow(window)) return;
    __weak NSWindow *weakWindow = window;
    dispatch_async(dispatch_get_main_queue(), ^{ DPFocusPage(weakWindow); });
}

// Only plain new-tab links stay; sized popups keep their opener for sign-in flows.
static BOOL DPStaysInLittleDia(id page, NSInteger disposition) {
    if (!page || disposition != DPForegroundTab || (NSEvent.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagShift))) return NO;
    NSWindow *window = [DPLittleWindowsByPage objectForKey:page];
    return DPIsLittleDiaWindow(window) && DPLittleDiaPage(window) == page;
}

@interface DPStayingLink : NSProxy
@property (nonatomic, strong) id action;
@end

@implementation DPStayingLink
- (NSInteger)navigationDisposition { return DPCurrentTab; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)selector { return [self.action methodSignatureForSelector:selector]; }
- (void)forwardInvocation:(NSInvocation *)invocation { [invocation invokeWithTarget:self.action]; }
- (BOOL)respondsToSelector:(SEL)selector { return selector == @selector(navigationDisposition) || [self.action respondsToSelector:selector]; }
- (BOOL)conformsToProtocol:(Protocol *)protocol { return [self.action conformsToProtocol:protocol]; }
- (BOOL)isKindOfClass:(Class)cls { return [self.action isKindOfClass:cls]; }
@end

static NSInteger DPPage_decidePolicy(id self, SEL _cmd, id page, id action) {
    if (!DPLittleDia.on || !DPStaysInLittleDia(page, [DPValueForKey(action, @"navigationDisposition") integerValue]))
        return DPCallOriginal(DPPage_decidePolicy, self, page, action);
    DPStayingLink *staying = [DPStayingLink alloc];
    staying.action = action;
    return DPCallOriginal(DPPage_decidePolicy, self, page, staying);
}

static void DPWebContent_didClose(id self, SEL _cmd, id page, id sessionID) {
    NSWindow *backing = DPLittleDiaWindowForPage(page);
    if (backing) DPSet(backing, &DPPageClosedKey, @YES);
    DPCallOriginal(DPWebContent_didClose, self, page, sessionID);
}

static void DPWebContent_enterFS(id self, SEL _cmd, id page, int64_t displayId, id origin) {
    DPCallOriginal(DPWebContent_enterFS, self, page, displayId, origin);
    if (DPLittleDia.on) DPEnterLittleDiaMediaFullScreen(page);
}

static void DPWebContent_exitFS(id self, SEL _cmd, id page) {
    DPCallOriginal(DPWebContent_exitFS, self, page);
    DPExitLittleDiaMediaFullScreen(page, NO);
}

void DPPromoteLittleDiaWindow(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    if (!DPIsLittleDiaWindow(backing)) return;
    DPMediaFullScreenState *state = DPGet(backing, &DPMediaFullScreenKey);
    if (state) {
        state.promotedAfterExit = YES;
        state.enterPending = NO;
        DPExitLittleDiaWindowMediaFullScreen(backing, YES);
        return;
    }
    DPSet(backing, &DPPromotePendingKey, nil);
    DPSet(backing, &DPPromotedKey, @YES);
    NSWindow *host = DPActiveLittleDiaWindow(backing);
    DPCancelLittleDiaAutoClose(host);
    DPCancelLittleDiaAutoClose(backing);
}

void DPBeginPromoteLittleDiaWindow(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    if (!DPIsLittleDiaWindow(backing) || DPGet(backing, &DPPromotedKey)) return;
    DPSet(backing, &DPPromotePendingKey, @YES);
}

void DPCancelPromoteLittleDiaWindow(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    if (!backing) return;
    DPSet(backing, &DPPromotePendingKey, nil);
}

static void DPShowMainWindow(void) {
    for (NSWindow *window in NSApp.orderedWindows)
        if (DPIsKind(window, DPDiaWindow) && window.visible && !window.miniaturized && window.level == NSNormalWindowLevel && window.alphaValue > 0.01) {
            [NSApp activateIgnoringOtherApps:YES];
            [window makeKeyAndOrderFront:nil];
            return;
        }
}

void DPRefreshLittleDiaWindows(void) {
    for (NSWindow *window in NSApp.windows)
        if (DPIsLittleDiaWindow(window)) DPSetChrome(window, DPLittleDia.on);
    DPRelayoutLittleDiaBars();
}

static void DPWindowWillClose(NSWindow *window) {
    if (!DPIsLittleDiaWindow(window) || DPGet(window, &DPClosedKey)) return;
    DPMediaFullScreenState *mediaState = DPGet(window, &DPMediaFullScreenKey);
    if (mediaState) {
        mediaState.closeAfterExit = YES;
        mediaState.enterPending = NO;
        DPFinishMediaFullScreenExit(window, mediaState, YES);
    }
    DPLittleDiaFullScreenPanel *hostPanel = DPGet(window, &DPHostPanelKey);
    if (hostPanel) DPTeardownOverlayPanel(hostPanel, window);
    DPNoteExternalGeometryChange(window, YES);
    DPSet(window, &DPClosedKey, @YES);
    DPSet(window, &DPCloseInFlightUntilKey, nil);
    DPCancelLittleDiaAutoClose(window);
    DPTeardownLittleDiaAddressForWindow(window);
    DPTeardownLittleDiaBarForWindow(window);
    if (DPGet(window, &DPPromotePendingKey)) {
        DPSet(window, &DPPromotePendingKey, nil);
        DPSet(window, &DPPromotedKey, @YES);
    }
    id page = DPGet(window, &DPPageKey);
    BOOL promoted = [DPGet(window, &DPPromotedKey) boolValue];
    if (page) {
        DPCloseOwnedLittleDiaPopup(window, page);
        [DPLittleWindowsByPage removeObjectForKey:page];
    }
    pid_t source = [DPGet(window, &DPSourceKey) intValue];
    BOOL key = window.isKeyWindow;
    BOOL joinedFS = [DPGet(window, &DPJoinedFullScreenKey) boolValue];
    DPSet(window, &DPJoinedFullScreenKey, nil);
    DPSet(window, &DPPageKey, nil);
    DPSet(window, &DPBaselineFrameKey, nil);
    DPSet(window, &DPPendingGeometryKey, nil);
    if (!DPLittleDia.on) return;
    if (!promoted && joinedFS) return;
    NSArray<NSDictionary *> *stack = !promoted && key && source ? DPWindowStack() : nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (promoted) {
            DPBringBackPutAway(nil);
            DPShowMainWindow();
        } else if (!DPOtherLittleDiaVisible(window) && !DPHideAgain() && key && source) DPReturnToSource(source, window, stack);
    });
}

void DPInstallLittleDiaWindows(void) {
    DPLittleWindowsByPage = [NSMapTable weakToWeakObjectsMapTable];
    DPHook(DPDiaPopupWindow, @selector(makeKeyAndOrderFront:), (IMP)DPPopupWindow_orderFront);
    DPHook(DPDiaPopupWindow, @selector(orderFront:), (IMP)DPPopupWindow_orderFront);
    DPHook(DPDiaPopupWindow, @selector(setFrame:display:animate:), (IMP)DPPopupWindow_setFrameDisplayAnimate);
    DPHook(DPDiaRenderWidget, @selector(viewDidMoveToWindow), (IMP)DPPage_viewDidMoveToWindow);
    DPHook(DPDiaBrowserDelegate, @selector(browser:didCreateNewWebContents:isActive:), (IMP)DPBrowser_didCreate);
    DPOnLaunch(^{
        DPHook(DPDiaWebContent, @selector(webContents:decidePolicyForNavigationAction:), (IMP)DPPage_decidePolicy);
        DPInstallLittleDiaActivity();
        DPHook(DPDiaWebContent, @selector(webContents:didCloseWithSessionID:), (IMP)DPWebContent_didClose);
        DPHook(DPDiaWebContent, @selector(webContentsDidRequestEnterFullscreen:withDisplayId:requestingOrigin:), (IMP)DPWebContent_enterFS);
        DPHook(DPDiaWebContent, @selector(webContentsDidRequestExitFullscreen:), (IMP)DPWebContent_exitFS);
    });
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:NSApplicationDidChangeScreenParametersNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        gScreenChangeSuppressUntil = NSProcessInfo.processInfo.systemUptime + DPScreenChangeGrace;
        for (NSWindow *window in NSApp.windows) {
            if (!DPIsLittleDiaWindow(window)) continue;
            if (DPLittleDiaWindowIsMediaFullScreen(window)) {
                DPMediaFullScreenState *state = DPGet(DPLittleDiaBackingPopup(window), &DPMediaFullScreenKey);
                if (state && state.fsWindow) DPApplyMediaFullScreenLayout(state.fsWindow, state);
            } else {
                DPClearPendingOnWindow(window);
            }
        }
    }];
    [center addObserverForName:NSWindowDidChangeScreenNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        NSWindow *w = note.object;
        if (DPCanPersistUserGeometry(w) && NSProcessInfo.processInfo.systemUptime < gScreenChangeSuppressUntil) {
            DPClearPendingOnWindow(w);
        }
    }];
    [center addObserverForName:NSWindowDidBecomeKeyNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (!DPLittleDia.on || DPLittleDiaIsCreatingDirectPopup()) return;
        NSWindow *w = note.object;
        if (DPIsLittleDiaWindow(w)) {
            DPFocusPage(w);
            DPRefreshLittleDiaBarForWindow(w);
            DPTouchLittleDiaAutoClose(w);
        } else if (DPIsKind(w, DPDiaPopupWindow) && !DPGet(w, &DPLittleKey)) {
            DPSet(w, &DPNotLittleKey, @YES);
        }
    }];
    [center addObserverForName:NSWindowDidResignKeyNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (DPLittleDia.on && DPIsLittleDiaWindow(note.object)) {
            DPTouchLittleDiaAutoClose(note.object);
        }
    }];
    [center addObserverForName:NSWindowWillStartLiveResizeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (DPCanPersistUserGeometry(note.object)) DPSet(note.object, &DPLiveResizingKey, @YES);
    }];
    [center addObserverForName:NSWindowDidEndLiveResizeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        NSWindow *w = note.object;
        if (!DPGet(w, &DPLiveResizingKey)) return;
        DPSet(w, &DPLiveResizingKey, nil);
        DPNoteExternalGeometryChange(w, YES);
    }];
    [center addObserverForName:NSWindowDidResizeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        DPNoteExternalGeometryChange(note.object, NO);
    }];
    [center addObserverForName:NSWindowDidMoveNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        DPNoteExternalGeometryChange(note.object, NO);
    }];
    [center addObserverForName:NSWindowWillMiniaturizeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (DPIsLittleDiaWindow(note.object)) DPTeardownLittleDiaBarForWindow(note.object);
    }];
    [center addObserverForName:NSWindowDidDeminiaturizeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        if (DPLittleDia.on && DPIsLittleDiaWindow(note.object)) {
            DPRefreshLittleDiaBarForWindow(note.object);
            DPTouchLittleDiaAutoClose(note.object);
        }
    }];
    [center addObserverForName:NSWindowWillCloseNotification object:nil queue:nil usingBlock:^(NSNotification *note) { DPWindowWillClose(note.object); }];
    DPInstallLittleDiaBar();
    DPInstallLittleDiaStack();
}
