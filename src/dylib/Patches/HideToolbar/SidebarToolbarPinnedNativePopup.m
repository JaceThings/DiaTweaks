#import "SidebarToolbarPinnedNative.h"

// Dia places an extension's popup against an anchor view. If that turns out to be the toolbar's old spot rather than the cell
// that was clicked in the sidebar, the popup moves under that cell; when Dia anchors it to the cell, nothing changes.
static __weak NSView *DPClickedCell, *DPAnchorCell;
static CFTimeInterval DPClickedAt;

static BOOL DPInHost(NSView *cell) {
    for (NSView *view = cell.superview; view; view = view.superview) if ([view isKindOfClass:DPPinnedNativeHost.class]) return YES;
    return NO;
}

static void DPCell_mouseUp(NSView *self, SEL _cmd, NSEvent *event) {
    if (DPInHost(self)) { DPClickedCell = self; DPClickedAt = CACurrentMediaTime(); }
    DPCallOriginal(DPCell_mouseUp, self, event);
}

static void DPReanchor(void) {
    NSView *cell = DPAnchorCell;
    Class popupClass = objc_getClass(DPDiaExtensionPopupWindow);
    if (!cell.window || !popupClass || !DPInHost(cell)) return;
    NSRect anchor = [cell.window convertRectToScreen:[cell convertRect:cell.bounds toView:nil]];
    NSRect screen = (cell.window.screen ?: NSScreen.mainScreen).visibleFrame;
    for (NSWindow *popup in NSApp.windows) {
        if (![popup isKindOfClass:popupClass] || !popup.visible || (popup.parentWindow && popup.parentWindow != cell.window)) continue;
        NSRect frame = popup.frame;
        BOOL under = fabs(NSMaxY(frame) - NSMinY(anchor)) < 24 && NSMaxX(frame) > NSMinX(anchor) - 8 && NSMinX(frame) < NSMaxX(anchor) + 8;
        if (under) continue;
        CGFloat x = MAX(NSMinX(screen), MIN(NSMinX(anchor), NSMaxX(screen) - NSWidth(frame)));
        [popup setFrameTopLeftPoint:NSMakePoint(x, NSMinY(anchor) - 4)];
    }
}

static void DPBrowser_didOpenPopup(id self, SEL _cmd, id browser, id popup, id contents) {
    DPCallOriginal(DPBrowser_didOpenPopup, self, browser, popup, contents);
    DPAnchorCell = CACurrentMediaTime() - DPClickedAt < 3 ? DPClickedCell : nil;
    dispatch_async(dispatch_get_main_queue(), ^{ DPReanchor(); });
}
static void DPBrowser_didResizePopup(id self, SEL _cmd, id browser, id popup, NSSize size) {
    DPCallOriginal(DPBrowser_didResizePopup, self, browser, popup, size);
    dispatch_async(dispatch_get_main_queue(), ^{ DPReanchor(); });
}
static void DPBrowser_didClosePopup(id self, SEL _cmd, id browser, id popup) {
    DPCallOriginal(DPBrowser_didClosePopup, self, browser, popup);
    DPAnchorCell = nil;
}

void DPInstallSidebarPinnedNativePopup(void) {
    Class cell = objc_getClass(DPDiaPinnedExtension), browser = objc_getClass(DPDiaBrowserDelegate);
    DPHookClass(cell, @selector(mouseUp:), (IMP)DPCell_mouseUp);
    DPHookClass(browser, NSSelectorFromString(@"browser:didOpenExtensionPopup:webContents:"), (IMP)DPBrowser_didOpenPopup);
    DPHookClass(browser, NSSelectorFromString(@"browser:didResizeExtensionPopup:size:"), (IMP)DPBrowser_didResizePopup);
    DPHookClass(browser, NSSelectorFromString(@"browser:didCloseExtensionPopup:"), (IMP)DPBrowser_didClosePopup);
}
