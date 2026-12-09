#import "EdgeToEdge.h"

static char DPChatKey, DPPendingRestyleKey, DPCheckChatKey, DPFullScreenPageFrameKey, DPFullScreenSizedKey;

static void DPFitFullScreenView(NSView *view, NSRect stock, BOOL resize) {
    if (!view) return;
    NSArray *saved = DPGet(view, &DPFullScreenPageFrameKey);
    NSRect current = view.frame;
    BOOL stillOverridden = saved && NSEqualRects(current, [saved[1] rectValue]);
    NSRect dia = stillOverridden ? [saved[0] rectValue] : current;
    BOOL fillsPage = NSEqualPoints(dia.origin, stock.origin)
        && fabs(NSWidth(dia) - NSWidth(stock)) <= DPMaxPageFrameWidth
        && fabs(NSHeight(dia) - NSHeight(stock)) <= DPMaxPageFrameWidth;
    // Docking can change the container's size before Dia updates its child views.
    if (stillOverridden && !fillsPage) dia = stock;
    NSRect target = resize && (fillsPage || stillOverridden) ? view.superview.bounds : dia;
    BOOL override = !NSEqualRects(target, dia);
    BOOL changed = !NSEqualRects(current, target);
    if (!changed && (override ? stillOverridden && fillsPage : !saved)) return;
    // Restoration clears the override before setting the frame, so it only runs once.
    if (override && changed && !DPMayAdjust(view)) return;
    DPSet(view, &DPFullScreenPageFrameKey, override ? @[@(dia), @(target)] : nil);
    if (changed) {
        view.frame = target;
        view.needsLayout = YES;
    }
}

// Dia lays out the clipping view, shadow, and assistant sidebar's page host separately.
static void DPSyncFullScreenPageFrame(NSView *container) {
    BOOL sized = DPGet(container, &DPFullScreenSizedKey) != nil;
    BOOL fullScreen = DPWindowFullScreen(container.window);
    if (!sized && !fullScreen) return;
    NSValue *requested = DPRequestedFrame(container);
    NSRect stock = {container.bounds.origin, requested.rectValue.size};
    BOOL resize = requested && fullScreen
        && !NSEqualSizes(container.bounds.size, stock.size) && !DPChatCard(container);
    if (!resize && !sized) return;
    NSView *rounded = DPRoundedContent(container);
    if (rounded.superview != container) return;

    if (resize != sized) DPSet(container, &DPFullScreenSizedKey, resize ? @YES : nil);
    DPFitFullScreenView(rounded, stock, resize);
    DPFitFullScreenView(DPSubview(container, DPDiaShadowView), stock, resize);
    for (NSView *child in rounded.subviews) {
        if (![NSStringFromClass(child.class) containsString:DPDiaAssistantSidebarRootFragment]) continue;
        DPFitFullScreenView(child, stock, resize);
        break;
    }
}

static void DPRestyleContainerBody(NSView *container, BOOL allowFrame) {
    if (allowFrame) DPSyncFullScreenPageFrame(container);
    DPApplySquareCorners(container);
    if (!allowFrame || !DPEdgeToEdgeActive()) return;
    NSValue *requested = DPRequestedFrame(container);
    if (requested && !NSEqualRects(container.frame, requested.rectValue) && DPChatCard(container) && DPMayAdjust(container))
        container.frame = requested.rectValue;
}

void DPRestyleContainer(NSView *container) { DPRestyleContainerBody(container, YES); }

static void DPQueueRestyle(NSView *container, BOOL checkChat) {
    if (checkChat) DPSet(container, &DPCheckChatKey, @YES);
    if ([DPGet(container, &DPPendingRestyleKey) boolValue]) return;
    DPSet(container, &DPPendingRestyleKey, @YES);
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL check = [DPGet(container, &DPCheckChatKey) boolValue];
        DPSet(container, &DPPendingRestyleKey, nil);
        DPSet(container, &DPCheckChatKey, nil);
        if (check && DPEdgeToEdgeActive()) {
            BOOL chat = DPChatCard(container) != nil;
            if ([DPGet(container, &DPChatKey) boolValue] != chat) {
                DPSet(container, &DPChatKey, @(chat));
                NSValue *requested = DPRequestedFrame(container);
                if (requested) container.frame = requested.rectValue;
            }
        }
        DPRestyleContainer(container);
    });
}

static void DPContainer_layoutOrUpdateLayer(NSView *self, SEL _cmd) {
    if (_cmd == @selector(layout)) DPSyncCornerRadius(self);
    DPCallOriginal(DPContainer_layoutOrUpdateLayer, self);
    DPRestyleContainerBody(self, _cmd != @selector(updateLayer));
    if (DPEdgeToEdgeActive()) DPQueueRestyle(self, NO);
}

static void DPShadow_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPShadow_layout, self);
    if (!DPEdgeToEdgeActive()) return;
    NSView *container = self;
    while (container && !DPIsKind(container, DPDiaContentContainer)) container = container.superview;
    if (container) DPQueueRestyle(container, YES);
}

void DPInstallRestyle(void) {
    DPHook(DPDiaContentContainer, @selector(layout), (IMP)DPContainer_layoutOrUpdateLayer);
    DPHook(DPDiaContentContainer, @selector(updateLayer), (IMP)DPContainer_layoutOrUpdateLayer);
    DPHook(DPDiaShadowView, @selector(layout), (IMP)DPShadow_layout);
    // AppKit flips the style mask just after each will, and a screen-sized window doesn't lay out.
    NSArray<NSNotificationName> *names = @[NSWindowWillEnterFullScreenNotification, NSWindowDidEnterFullScreenNotification,
                                           NSWindowWillExitFullScreenNotification, NSWindowDidExitFullScreenNotification];
    for (NSNotificationName name in names)
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
            NSWindow *window = note.object;
            if (window) dispatch_async(dispatch_get_main_queue(), ^{ if (DPEdgeToEdgeActive()) DPRelayoutWindow(window); });
        }];
}
