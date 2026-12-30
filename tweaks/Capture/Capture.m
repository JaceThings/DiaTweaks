#import "Capture.h"

// Arc's Capture for Dia: one switch, with Capture Full Page and Capture Part of a Page as options under it, so it takes a
// single row in Settings.

NSMenuItem *DPCaptureAreaItem, *DPCaptureFullPageItem;

BOOL DPCaptureAreaOn(void) { return DPCapture.on && DPCaptureArea.on; }

BOOL DPCaptureFullPageOn(void) { return DPCapture.on && DPCaptureFullPage.on; }

// Both items go back in the same order, after Save Page As… or else just above Print…, whichever tool changed first.
void DPCaptureSyncMenu(void) {
    NSMenu *file = [NSApp.mainMenu itemWithTitle:@"File"].submenu;
    if (!file) return;
    NSMutableArray<NSMenuItem *> *items = [NSMutableArray array];
    if (DPCaptureFullPageItem && DPCaptureFullPageOn()) [items addObject:DPCaptureFullPageItem];
    if (DPCaptureAreaItem && DPCaptureAreaOn()) [items addObject:DPCaptureAreaItem];
    for (NSMenuItem *item in @[ DPCaptureFullPageItem ?: NSNull.null, DPCaptureAreaItem ?: NSNull.null ])
        if ([item isKindOfClass:NSMenuItem.class] && [file indexOfItem:item] >= 0) [file removeItem:item];
    NSInteger index = [file indexOfItemWithTitle:@"Save Page As…"];
    if (index >= 0) index++;
    else index = [file indexOfItemWithTitle:@"Print…"] >= 0 ? [file indexOfItemWithTitle:@"Print…"] : file.numberOfItems;
    for (NSMenuItem *item in items) [file insertItem:item atIndex:index++];
}

// Turning Capture off or on changes both tools, whatever their own switches say.
static void DPCaptureApply(DPPatch *patch) {
    DPCaptureSyncArea();
    DPCaptureSyncFullPage();
}

static void DPCaptureInstall(void) {
    DPCapInstallPages();
    DPOnQuit(^{ [NSFileManager.defaultManager removeItemAtURL:DPCapTemporaryFolder() error:nil]; });
}

DP_PATCH(DPCapture) {
    .key = @"capture",
    .title = @"Capture",
    .detail = @"Capture pages like Arc. Capture Full Page copies the whole page, top to bottom, and a toast offers Save and Share. "
              @"Capture Part of a Page picks an element or an area.",
    .symbol = @"camera.viewfinder camera",
    .tint = @"systemBlueColor",
    .section = @"Page",
    .classes = DPClasses(DPDiaWebContents),
    .install = DPCaptureInstall,
    .apply = DPCaptureApply,
};
