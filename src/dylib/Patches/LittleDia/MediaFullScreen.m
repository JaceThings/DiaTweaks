#import "Window.h"
#import <objc/message.h>

@implementation DPMediaFullScreenState
@end

static NSUInteger gMediaFullScreenCount;

@implementation DPMediaFullScreenWindow

- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return !(self.styleMask & NSWindowStyleMaskNonactivatingPanel); }

- (DPMediaFullScreenState *)activeState {
    NSWindow *backing = self.backingPopup;
    DPMediaFullScreenState *state = backing ? DPGet(backing, &DPMediaFullScreenKey) : nil;
    return (state && state.fsWindow == self) ? state : nil;
}

- (void)requestClosePopup {
    DPMediaFullScreenState *state = [self activeState];
    if (!state) return [super performClose:nil];
    state.closeAfterExit = YES;
    state.enterPending = NO;
    DPExitLittleDiaWindowMediaFullScreen(self.backingPopup, YES);
}

- (void)performClose:(id)sender {
    if (self.backingPopup) [self requestClosePopup];
    else [super performClose:sender];
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if (DPLittleDia.on && self.isKeyWindow && DPLittleDiaIsCloseKeyEquivalent(event)) {
        [self requestClosePopup];
        return YES;
    }
    return [super performKeyEquivalent:event];
}

- (BOOL)windowShouldClose:(NSWindow *)sender {
    NSWindow *backing = self.backingPopup;
    if (!backing) return YES;
    DPExitLittleDiaWindowMediaFullScreen(backing, YES);
    return NO;
}

- (void)windowDidResize:(NSNotification *)notification {
    DPMediaFullScreenState *state = [self activeState];
    if (state && state.phase != DPMediaFSPhaseExiting) DPApplyMediaFullScreenLayout(self, state);
}

- (void)windowDidEnterFullScreen:(NSNotification *)notification {
    DPMediaFullScreenState *state = [self activeState];
    if (!state) return;
    state.phase = DPMediaFSPhaseActive;
    DPApplyMediaFullScreenLayout(self, state);
    if (state.exitPending || state.closeAfterExit || state.promotedAfterExit) {
        DPExitLittleDiaWindowMediaFullScreen(self.backingPopup, state.tellWebContentsOnExit);
    } else {
        NSView *page = DPFindView(self.contentView, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaRenderWidget) && !view.isHiddenOrHasHiddenAncestor; });
        if (page) [self makeFirstResponder:page];
    }
}

- (void)windowDidFailToEnterFullScreen:(NSWindow *)window {
    DPMediaFullScreenState *state = [self activeState];
    if (!state) return;
    state.tellWebContentsOnExit = YES;
    state.enterPending = NO;
    DPFinishMediaFullScreenExit(self.backingPopup, state, NO);
}

- (void)windowWillExitFullScreen:(NSNotification *)notification {
    DPMediaFullScreenState *state = [self activeState];
    if (!state || state.phase == DPMediaFSPhaseExiting) return;
    state.phase = DPMediaFSPhaseExiting;
    state.tellWebContentsOnExit = YES;
}

- (void)windowDidExitFullScreen:(NSNotification *)notification {
    DPMediaFullScreenState *state = [self activeState];
    if (state) DPFinishMediaFullScreenExit(self.backingPopup, state, NO);
}

- (void)windowDidFailToExitFullScreen:(NSWindow *)window {
    DPMediaFullScreenState *state = [self activeState];
    if (state) DPFinishMediaFullScreenExit(self.backingPopup, state, NO);
}

@end

static BOOL DPRectCoversScreen(CGRect cg, CGFloat top, NSRect targetFull, NSRect targetVis, BOOL *outFull, BOOL *outNotched) {
    NSRect appKit = NSMakeRect(cg.origin.x, top - CGRectGetMaxY(cg), cg.size.width, cg.size.height);
    NSRect overlap = NSIntersectionRect(appKit, targetFull);
    if (NSWidth(overlap) < NSWidth(targetFull) - 2) return NO;
    BOOL full = NSHeight(overlap) >= NSHeight(targetFull) - 2;
    BOOL notched = NSHeight(overlap) >= NSHeight(targetVis) - 2 && NSMinY(appKit) <= NSMinY(targetVis) + 2;
    if (outFull) *outFull = full;
    if (outNotched) *outNotched = notched;
    return YES;
}

// Detect a foreign app's native fullscreen window covering `screen`, including notched MacBook Pro displays
// where the fullscreen content window fills visibleFrame (e.g. 1512x949 on a 1512x982 screen) while avoiding
// false positives on maximized Desktop windows.
static BOOL DPLittleDiaForeignFullScreenOnScreen(NSScreen *screen) {
    if (DPTesting) return NO;
    NSArray<NSScreen *> *screens = NSScreen.screens;
    if (!screen) screen = NSScreen.mainScreen ?: screens.firstObject;
    if (!screen || !screens.count) return NO;
    CGFloat top = NSMaxY(screens.firstObject.frame);
    NSRect targetFull = screen.frame, targetVis = screen.visibleFrame;
    pid_t myPID = getpid();
    BOOL hasDesktopOnScreen = NO, hasBackdropOnScreen = NO, hasFullWindow = NO, hasNotchedWindow = NO;
    NSArray *list = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
    for (NSDictionary *info in list) {
        NSInteger layer = [info[(id)kCGWindowLayer] integerValue];
        CGRect cg = CGRectZero;
        if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)info[(id)kCGWindowBounds], &cg)) continue;
        BOOL full = NO, notched = NO;
        if (!DPRectCoversScreen(cg, top, targetFull, targetVis, &full, &notched)) continue;
        if (layer < 0 && full) {
            NSString *owner = info[(id)kCGWindowOwnerName];
            NSString *name = info[(id)kCGWindowName];
            if ([owner isEqualToString:@"WindowManager"] && [name isEqualToString:@"Fullscreen Backdrop"]) hasBackdropOnScreen = YES;
            else if ([owner isEqualToString:@"Finder"] && !name.length) hasDesktopOnScreen = YES;
            continue;
        }
        if (layer != 0 || [info[(id)kCGWindowOwnerPID] intValue] == myPID) continue;
        hasFullWindow |= full;
        hasNotchedWindow |= notched;
    }
    return hasFullWindow || (hasNotchedWindow && (hasBackdropOnScreen || !hasDesktopOnScreen));
}

static BOOL DPPIDHasFullScreenWindowOnScreen(pid_t pid, NSScreen *screen) {
    if (pid <= 0 || !screen) return NO;
    NSArray<NSScreen *> *screens = NSScreen.screens;
    if (!screens.count) return NO;
    CGFloat top = NSMaxY(screens.firstObject.frame);
    NSRect targetFull = screen.frame, targetVis = screen.visibleFrame;
    NSArray *list = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionAll | kCGWindowListExcludeDesktopElements, kCGNullWindowID));
    for (NSDictionary *info in list) {
        if ([info[(id)kCGWindowOwnerPID] intValue] != pid || [info[(id)kCGWindowLayer] integerValue] != 0) continue;
        CGRect cg = CGRectZero;
        if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)info[(id)kCGWindowBounds], &cg)) continue;
        BOOL full = NO, notched = NO;
        if (DPRectCoversScreen(cg, top, targetFull, targetVis, &full, &notched) && (full || notched)) return YES;
    }
    return NO;
}

static NSWindow *DPOwnFullScreenWindowOnScreen(NSScreen *screen) {
    for (NSWindow *win in NSApp.windows) {
        if (!win.visible || !(win.styleMask & NSWindowStyleMaskFullScreen)) continue;
        if ([win isKindOfClass:DPMediaFullScreenWindow.class] || DPIsLittleDiaWindow(win)) continue;
        if (!win.isOnActiveSpace) continue;
        if (!screen || win.screen == screen || NSIntersectsRect(win.frame, screen.frame)) return win;
    }
    return nil;
}

BOOL DPLittleDiaActiveFullScreenOnScreen(NSScreen *screen) {
    return DPOwnFullScreenWindowOnScreen(screen) != nil
        || DPLittleDiaForeignFullScreenOnScreen(screen);
}

static NSScreen *DPScreenForFrame(NSRect frame) {
    NSPoint center = NSMakePoint(NSMidX(frame), NSMidY(frame));
    for (NSScreen *screen in NSScreen.screens)
        if (NSMouseInRect(center, screen.frame, NO)) return screen;
    for (NSScreen *screen in NSScreen.screens)
        if (NSIntersectsRect(frame, screen.frame)) return screen;
    return NSScreen.mainScreen ?: NSScreen.screens.firstObject;
}

BOOL DPLittleDiaWindowIsMediaFullScreen(NSWindow *window) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    return backing && DPGet(backing, &DPMediaFullScreenKey) != nil;
}

BOOL DPLittleDiaAnyMediaFullScreen(void) {
    return gMediaFullScreenCount > 0;
}

static void DPCollectPopupBars(NSView *view, NSMutableArray<NSView *> *out) {
    if (!view) return;
    if (DPIsKind(view, DPDiaPopupBar)) [out addObject:view];
    for (NSView *sub in view.subviews) DPCollectPopupBars(sub, out);
}

static CGFloat DPTopBarHeight(NSView *content, NSArray<NSView *> *bars) {
    if (!content || !bars.count) return 0;
    CGFloat maxReclaim = 0;
    CGFloat contentH = NSHeight(content.bounds);
    for (NSView *bar in bars) {
        NSRect r = [bar convertRect:bar.bounds toView:content];
        BOOL atTop = content.isFlipped ? (NSMinY(r) <= 2.0) : (NSMaxY(r) >= contentH - 2.0);
        if (atTop && NSHeight(r) > 0 && NSHeight(r) <= 100.0) {
            maxReclaim = MAX(maxReclaim, round(NSHeight(r)));
        }
    }
    return maxReclaim;
}

void DPApplyMediaFullScreenLayout(NSWindow *fsWindow, DPMediaFullScreenState *state) {
    if (!fsWindow || !state || !state.hostView || !state.clipView || !state.origContent) return;
    NSRect bounds = state.hostView.bounds;
    CGFloat W = NSWidth(bounds), H = NSHeight(bounds);
    if (W <= 0 || H <= 0) return;
    NSScreen *screen = fsWindow.screen ?: DPScreenForFrame(fsWindow.frame);
    CGFloat topInset = 0;
    if (fsWindow.styleMask & NSWindowStyleMaskFullScreen) {
        topInset = MAX(0, state.hostView.safeAreaInsets.top);
        if (topInset <= 0 && screen && H >= NSHeight(screen.frame) - 1.0) {
            topInset = MAX(0, screen.safeAreaInsets.top);
        }
    }
    CGFloat contentH = MAX(100, H - topInset);
    state.clipView.frame = NSMakeRect(0, 0, W, contentH);
    state.origContent.translatesAutoresizingMaskIntoConstraints = YES;
    state.origContent.autoresizingMask = NSViewNotSizable;
    state.origContent.frame = NSMakeRect(0, 0, W, contentH + state.barHeight);
}

void DPFinishMediaFullScreenExit(NSWindow *backing, DPMediaFullScreenState *state, BOOL fromWillClose) {
    if (!backing || !state) return;
    if (DPGet(backing, &DPMediaFullScreenKey) != state) return;

    BOOL tellWeb = state.tellWebContentsOnExit;
    BOOL enterAgain = state.enterPending && !state.closeAfterExit && !state.promotedAfterExit;
    BOOL closeAfter = state.closeAfterExit;
    BOOL promotedAfter = state.promotedAfterExit;
    NSWindow *surface = state.surface ?: DPActiveLittleDiaWindow(backing);
    DPMediaFullScreenWindow *fsWindow = state.fsWindow;
    id page = DPGet(backing, &DPPageKey);

    DPSet(backing, &DPMediaFullScreenKey, nil);
    if (gMediaFullScreenCount > 0) gMediaFullScreenCount--;

    for (NSView *bar in state.hiddenBars) bar.hidden = NO;
    if (surface) {
        surface.animationBehavior = state.savedSurfaceAnimationBehavior;
        if (surface.alphaValue < 1.0) surface.alphaValue = 1.0;
    }
    if (surface && state.origContent) {
        [state.origContent removeFromSuperview];
        state.origContent.translatesAutoresizingMaskIntoConstraints = YES;
        state.origContent.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        state.origContent.frame = NSMakeRect(0, 0, NSWidth(state.savedFrame), NSHeight(state.savedFrame));
        if (state.origRenderWidget && !NSIsEmptyRect(state.origRenderWidgetFrame)) {
            state.origRenderWidget.frame = state.origRenderWidgetFrame;
        }
        surface.contentView = state.origContent;
        [state.origContent setNeedsLayout:YES];
    }
    if (fsWindow) {
        fsWindow.delegate = nil;
        fsWindow.backingPopup = nil;
        fsWindow.contentView = [[NSView alloc] initWithFrame:NSZeroRect];
        fsWindow.alphaValue = 0;
        fsWindow.ignoresMouseEvents = YES;
        DPSet(fsWindow, &DPHostedPopupKey, nil);
        [fsWindow orderOut:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            [fsWindow close];
        });
    }
    DPSyncLittleDiaEscape();

    if (tellWeb && !enterAgain && page && [page respondsToSelector:@selector(exitFullscreen)]) {
        ((void (*)(id, SEL))objc_msgSend)(page, @selector(exitFullscreen));
    }

    if (fromWillClose) return;

    if (promotedAfter) {
        DPPromoteLittleDiaWindow(backing);
        return;
    }

    if (surface && !DPLittleDiaWindowIsClosed(backing)) {
        NSScreen *restoreScreen = DPScreenForFrame(state.savedFrame);
        NSRect target = restoreScreen ? DPLittleDiaFitFrameInRect(state.savedFrame, restoreScreen.visibleFrame) : state.savedFrame;
        DPPerformInternalFrameChange(surface, target, YES);
        BOOL isOverlay = [surface isKindOfClass:DPLittleDiaFullScreenPanel.class];
        NSWindow *returnWin = state.returnWindow;
        BOOL hasOwnFS = isOverlay && returnWin && returnWin.visible && (returnWin.styleMask & NSWindowStyleMaskFullScreen);
        __weak NSWindow *weakSurface = surface;
        __weak NSWindow *weakBacking = backing;
        void (^finishPresent)(void) = ^{
            NSWindow *s = weakSurface;
            NSWindow *b = weakBacking;
            if (!s || !b || DPLittleDiaWindowIsClosed(b) || DPLittleDiaWindowIsMediaFullScreen(b)) return;
            if (!DPRectsClose(s.frame, target, 1.0)) DPPerformInternalFrameChange(s, target, YES);
            if (isOverlay) DPShowLittleDiaPanel(s);
            else [s makeKeyAndOrderFront:nil];
            DPFocusPage(s);
            DPRefreshLittleDiaBarForWindow(s);
            DPTouchLittleDiaAutoClose(s);
            if (closeAfter) {
                if (isOverlay) [(DPLittleDiaFullScreenPanel *)s performClose:nil];
                else DPRequestCloseBacking(b, ^{ DPCloseBackingNow(weakBacking); });
                return;
            }
            if (enterAgain && DPLittleDia.on && !DPLittleDiaWindowIsPromoted(b)) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (DPLittleDia.on && !DPLittleDiaWindowIsClosed(b) && !DPLittleDiaWindowIsPromoted(b)) {
                        DPEnterLittleDiaMediaFullScreen(page);
                    }
                });
            }
        };
        if (isOverlay) {
            BOOL switchingBack = NO;
            if (hasOwnFS) {
                if (!returnWin.isOnActiveSpace) {
                    [returnWin makeKeyAndOrderFront:nil];
                    switchingBack = YES;
                }
            } else {
                pid_t source = [DPGet(backing, &DPSourceKey) intValue];
                if (source > 0 && source != getpid() && DPPIDHasFullScreenWindowOnScreen(source, restoreScreen)
                    && !DPLittleDiaWindowIsPromoted(backing) && !DPLittleDiaWindowIsPromotionPending(backing)) {
                    switchingBack = DPActivateSourceApp(backing);
                }
            }
            if (switchingBack) {
                // Keep `surface` off Space 1 until WindowServer returns to the source fullscreen Space.
                __block BOOL done = NO;
                __block id observer = nil;
                NSNotificationCenter *wsCenter = NSWorkspace.sharedWorkspace.notificationCenter;
                void (^complete)(void) = ^{
                    if (done) return;
                    done = YES;
                    if (observer) {
                        [wsCenter removeObserver:observer];
                        observer = nil;
                    }
                    finishPresent();
                };
                __weak NSWindow *weakReturn = hasOwnFS ? returnWin : nil;
                observer = [wsCenter addObserverForName:NSWorkspaceActiveSpaceDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                    NSWindow *rw = weakReturn;
                    if (rw && rw.visible && (rw.styleMask & NSWindowStyleMaskFullScreen) && !rw.isOnActiveSpace) return;
                    dispatch_async(dispatch_get_main_queue(), complete);
                }];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 900 * NSEC_PER_MSEC), dispatch_get_main_queue(), complete);
                return;
            }
        }
        finishPresent();
    }
}

static NSDictionary *DPMediaCGWindowInfo(NSWindow *window) {
    if (!window || window.windowNumber <= 0) return nil;
    NSArray *list = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionIncludingWindow, (CGWindowID)window.windowNumber));
    return list.firstObject;
}

static BOOL DPMediaWindowIsOnScreen(NSWindow *window) {
    NSDictionary *info = DPMediaCGWindowInfo(window);
    return info && [info[(id)kCGWindowIsOnscreen] boolValue];
}

static BOOL DPMediaWindowIsMappedAt(NSWindow *window, NSRect expected) {
    NSDictionary *info = DPMediaCGWindowInfo(window);
    if (!info || ![info[(id)kCGWindowIsOnscreen] boolValue]) return NO;
    CGRect cg = CGRectZero;
    if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)info[(id)kCGWindowBounds], &cg)) return NO;
    return fabs(CGRectGetWidth(cg) - NSWidth(expected)) <= 2.0 && fabs(CGRectGetHeight(cg) - NSHeight(expected)) <= 2.0;
}

static void DPStartMediaFullScreenWhenMapped(DPMediaFullScreenWindow *w, NSWindow *b, NSWindow *s, int triesLeft) {
    if (!w || !b) return;
    DPMediaFullScreenState *st = DPGet(b, &DPMediaFullScreenKey);
    if (!st || st.fsWindow != w || st.phase != DPMediaFSPhaseEntering) return;
    if (st.exitPending || st.closeAfterExit || st.promotedAfterExit) {
        DPFinishMediaFullScreenExit(b, st, NO);
        return;
    }
    BOOL needReschedule = NO;
    if (!DPTesting && (!w.isOnActiveSpace || !DPMediaWindowIsMappedAt(w, st.savedFrame))) {
        // Never start a transition from a missing or misplaced host.
        if (!triesLeft) return [w windowDidFailToEnterFullScreen:w];
        needReschedule = YES;
    } else if (s && s != w) {
        if (s.visible) {
            s.animationBehavior = NSWindowAnimationBehaviorNone;
            s.alphaValue = 0;
            [s orderOut:nil];
        }
        // Wait for WindowServer to unmap `s` before toggleFullScreen: captures the outgoing Space.
        needReschedule = (!DPTesting && triesLeft > 0 && DPMediaWindowIsOnScreen(s));
    }
    if (needReschedule) {
        __weak DPMediaFullScreenWindow *weakFS = w;
        __weak NSWindow *weakBacking = b;
        __weak NSWindow *weakSurface = s;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 16 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            DPStartMediaFullScreenWhenMapped(weakFS, weakBacking, weakSurface, triesLeft - 1);
        });
        return;
    }
    BOOL overlay = [s isKindOfClass:DPLittleDiaFullScreenPanel.class];
    w.collectionBehavior = overlay
        ? (NSWindowCollectionBehaviorFullScreenPrimary | NSWindowCollectionBehaviorFullScreenAuxiliary)
        : NSWindowCollectionBehaviorFullScreenPrimary;
    [w toggleFullScreen:nil];
}

void DPEnterLittleDiaMediaFullScreen(id page) {
    if (!DPLittleDia.on || !page) return;
    NSWindow *backing = DPLittleDiaWindowForPage(page);
    if (!backing || !DPIsLittleDiaWindow(backing) || DPLittleDiaWindowIsPromoted(backing) || DPLittleDiaWindowIsClosed(backing)) return;
    NSWindow *surface = DPActiveLittleDiaWindow(backing);
    if (!surface) return;
    NSScreen *screen = surface.screen ?: DPScreenForFrame(surface.frame);
    if (!screen) return;

    DPMediaFullScreenState *existing = DPGet(backing, &DPMediaFullScreenKey);
    if (existing) {
        if (existing.phase == DPMediaFSPhaseExiting) {
            existing.enterPending = YES;
        } else if (existing.fsWindow) {
            DPApplyMediaFullScreenLayout(existing.fsWindow, existing);
        }
        return;
    }

    NSView *origContent = surface.contentView;
    if (!origContent) return;

    BOOL isOverlay = [surface isKindOfClass:DPLittleDiaFullScreenPanel.class];
    DPMediaFullScreenState *state = [DPMediaFullScreenState new];
    state.surface = surface;
    state.returnWindow = isOverlay ? DPOwnFullScreenWindowOnScreen(screen) : nil;
    DPNoteExternalGeometryChange(surface, YES);
    state.savedFrame = surface.frame;
    state.savedSurfaceAnimationBehavior = surface.animationBehavior;
    state.hiddenBars = [NSMutableArray array];
    state.phase = DPMediaFSPhaseEntering;
    state.origContent = origContent;
    NSView *origRW = DPFindView(origContent, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaRenderWidget); });
    if (origRW) {
        state.origRenderWidget = origRW;
        state.origRenderWidgetFrame = origRW.frame;
    }

    DPTeardownLittleDiaAddressForWindow(surface);
    NSMutableArray<NSView *> *bars = [NSMutableArray array];
    DPCollectPopupBars(origContent, bars);
    state.barHeight = DPTopBarHeight(origContent, bars);
    for (NSView *bar in bars) {
        if (!bar.hidden) {
            [state.hiddenBars addObject:bar];
            bar.hidden = YES;
        }
    }

    NSWindowStyleMask fsStyle = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
                              | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
    if (isOverlay) fsStyle |= NSWindowStyleMaskNonactivatingPanel;
    DPMediaFullScreenWindow *fsWindow = [[DPMediaFullScreenWindow alloc]
        initWithContentRect:state.savedFrame styleMask:fsStyle backing:NSBackingStoreBuffered defer:NO];
    fsWindow.releasedWhenClosed = NO;
    fsWindow.animationBehavior = NSWindowAnimationBehaviorNone;
    if (isOverlay) {
        fsWindow.floatingPanel = YES;
        fsWindow.hidesOnDeactivate = NO;
        fsWindow.worksWhenModal = YES;
        fsWindow.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary;
    } else {
        fsWindow.collectionBehavior = NSWindowCollectionBehaviorDefault;
    }
    fsWindow.level = NSNormalWindowLevel;
    fsWindow.backgroundColor = NSColor.blackColor;
    fsWindow.titlebarAppearsTransparent = YES;
    fsWindow.titleVisibility = NSWindowTitleHidden;
    fsWindow.title = backing.title.length ? backing.title : @"Little Dia";
    fsWindow.backingPopup = backing;
    fsWindow.delegate = fsWindow;
    DPSet(fsWindow, &DPHostedPopupKey, backing);

    NSView *hostView = [[NSView alloc] initWithFrame:fsWindow.contentView.bounds];
    hostView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    hostView.wantsLayer = YES;
    hostView.layer.backgroundColor = NSColor.blackColor.CGColor;
    hostView.layer.masksToBounds = YES;

    NSView *clipView = [[NSView alloc] initWithFrame:hostView.bounds];
    clipView.wantsLayer = YES;
    clipView.layer.masksToBounds = YES;
    clipView.autoresizingMask = NSViewNotSizable;

    fsWindow.contentView = hostView;
    [hostView addSubview:clipView];
    surface.contentView = [[NSView alloc] initWithFrame:NSZeroRect];
    [clipView addSubview:origContent];

    state.fsWindow = fsWindow;
    state.hostView = hostView;
    state.clipView = clipView;
    DPApplyMediaFullScreenLayout(fsWindow, state);

    DPSet(backing, &DPMediaFullScreenKey, state);
    gMediaFullScreenCount++;
    DPCancelLittleDiaAutoClose(surface);
    DPCancelLittleDiaAutoClose(backing);
    DPSyncLittleDiaEscape();

    [fsWindow setFrame:state.savedFrame display:YES];
    [fsWindow makeKeyAndOrderFront:nil];
    [fsWindow displayIfNeeded];
    if (!isOverlay) [NSApp activateIgnoringOtherApps:YES];
    // Wait until WindowServer maps fsWindow at savedFrame on the active Space so toggleFullScreen:
    // expands from the visible popup frame with no blank blink or ghost popup.
    __weak DPMediaFullScreenWindow *weakFS = fsWindow;
    __weak NSWindow *weakBacking = backing;
    __weak NSWindow *weakSurface = surface;
    dispatch_async(dispatch_get_main_queue(), ^{
        DPStartMediaFullScreenWhenMapped(weakFS, weakBacking, weakSurface, 25);
    });
}

void DPExitLittleDiaWindowMediaFullScreen(NSWindow *window, BOOL tellWebContents) {
    NSWindow *backing = DPLittleDiaBackingPopup(window);
    if (!backing) return;
    DPMediaFullScreenState *state = DPGet(backing, &DPMediaFullScreenKey);
    if (!state) return;
    state.tellWebContentsOnExit |= tellWebContents;
    state.enterPending = NO;

    if (state.phase == DPMediaFSPhaseEntering) {
        state.exitPending = YES;
        return;
    }
    if (state.phase == DPMediaFSPhaseExiting) {
        return;
    }
    state.phase = DPMediaFSPhaseExiting;
    if (state.fsWindow && (state.fsWindow.styleMask & NSWindowStyleMaskFullScreen)) {
        [state.fsWindow toggleFullScreen:nil];
        return;
    }
    DPFinishMediaFullScreenExit(backing, state, NO);
}

void DPExitLittleDiaMediaFullScreen(id page, BOOL tellWebContents) {
    if (!page) return;
    NSWindow *backing = DPLittleDiaWindowForPage(page);
    if (backing) DPExitLittleDiaWindowMediaFullScreen(backing, tellWebContents);
}
