#import "Capture.h"

// Capture Part of a Page: ⇧⌘2 or File → Capture… starts a selection, and so does ⇧⌘-dragging on the page.

static id DPAreaKeyMonitor, DPAreaDragMonitor;
static NSEvent *DPAreaPendingDown;
static __weak id DPAreaPendingPage;

static NSDictionary *DPAreaDefaultShortcut(void) {
    return @{ @"keyCode" : @19, @"modifiers" : @(NSEventModifierFlagShift | NSEventModifierFlagCommand), @"key" : @"2" };
}

static void DPAreaBegin(void) {
    if (DPCapActive()) return DPCapCancel();
    DPCapStart(DPCapFrontPage());
}

// A ⇧⌘-click that never drags goes to the page as it was, so ⇧⌘-clicking a link still opens it in a new tab.
static NSEvent *DPAreaDrag(NSEvent *event) {
    if (!DPCaptureAreaOn() || DPCapActive()) {
        DPAreaPendingDown = nil;
        return event;
    }
    NSEventModifierFlags flags = event.modifierFlags & (NSEventModifierFlagShift | NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl);
    if (event.type == NSEventTypeLeftMouseDown) {
        DPAreaPendingDown = nil;
        if (flags != (NSEventModifierFlagShift | NSEventModifierFlagCommand) || event.clickCount > 1) return event;
        id page = DPCapPageAt(event.window, event.locationInWindow);
        if (!page) return event;
        DPAreaPendingDown = event;
        DPAreaPendingPage = page;
        return nil;
    }
    NSEvent *down = DPAreaPendingDown;
    if (!down) return event;
    if (event.type == NSEventTypeLeftMouseDragged) {
        NSPoint a = down.locationInWindow, b = event.locationInWindow;
        if (hypot(b.x - a.x, b.y - a.y) < 4) return nil;
        DPAreaPendingDown = nil;
        id page = DPAreaPendingPage;
        if (page) DPCapStartDragging(page, down);
        return page ? event : nil;  // The new session's monitor takes the drag from here.
    }
    // Mouse-up without a drag: give the page the click it would have had.
    DPAreaPendingDown = nil;
    [down.window sendEvent:down];
    return event;
}

void DPCaptureSyncArea(void) {
    BOOL on = DPCaptureAreaOn();
    if (!on) DPCapCancel();
    DPCaptureSyncMenu();
    DPSyncMonitor(&DPAreaKeyMonitor, on, NSEventMaskKeyDown, ^NSEvent *(NSEvent *event) {
        if (!DPCaptureAreaOn() || !DPShortcutMatches(event, &DPCaptureArea)) return event;
        if (!event.isARepeat) DPAreaBegin();
        return nil;
    });
    DPSyncMonitor(&DPAreaDragMonitor, on, NSEventMaskLeftMouseDown | NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp, ^NSEvent *(NSEvent *event) {
        return DPAreaDrag(event);
    });
}

static void DPAreaApply(DPPatch *patch) { DPCaptureSyncArea(); }

static void DPAreaInstall(void) {
    DPCapInstallPages();
    DPCaptureAreaItem = DPMenuItem(@"Capture…", ^{ DPAreaBegin(); });
    DPOnLaunch(^{ DPCaptureSyncArea(); });
}

static NSString *DPAreaVerify(DPPatch *patch) {
    NSMenu *file = [NSApp.mainMenu itemWithTitle:@"File"].submenu;
    BOOL shown = file && [file indexOfItem:DPCaptureAreaItem] >= 0;
    if (shown == DPCaptureAreaOn()) return nil;
    return shown ? @"Capture… stays in the File menu" : @"the File menu has no Capture…";
}

DP_PATCH(DPCaptureArea) {
    .key = @"captureArea",
    .defaultOn = YES,
    .title = @"Capture Part of a Page",
    .detail = @"Press ⇧⌘2 unless you set another, choose File → Capture…, or ⇧⌘-drag on the page. Hover to pick an element or drag an area, "
              @"then Copy, Save to Downloads, Share or Retake. Press esc to cancel.",
    .symbol = @"camera.viewfinder camera",
    .tint = @"systemBlueColor",
    .requires = @"capture",
    .classes = DPClasses(DPDiaWebContents),
    .install = DPAreaInstall,
    .apply = DPAreaApply,
    .shortcut = @"captureAreaShortcut",
    .defaultShortcut = DPAreaDefaultShortcut,
    .verify = DPAreaVerify,
};
