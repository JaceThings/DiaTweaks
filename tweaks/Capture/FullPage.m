#import "Capture.h"

// Capture Full Page: File → Capture Full Page captures the whole page, top to bottom. By default it copies it and a toast
// offers Save and Share, as Arc's did; it can save to Downloads instead, or do both.

static id DPFullPageKeyMonitor;
static NSString *const DPFullPageSave = @"save", *const DPFullPageCopy = @"copy", *const DPFullPageBoth = @"both";

static void DPFullPageBegin(void) {
    id page = DPCapFrontPage();
    if (!page) return NSBeep();
    NSView *view = DPCapPageView(page);
    NSWindow *window = view.window;
    NSString *choice = DPChoice(&DPCaptureFullPage) ?: DPFullPageCopy;
    DPCapCaptureFullPage(page, ^(NSImage *image) {
        if (!image) return DPCapToast(window, view, @"Couldn’t capture this page");
        // A long page is a big PNG, so encode it off the main thread.
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSData *png = DPCapPNG(image);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!png) return DPCapToast(window, view, @"Couldn’t capture this page");
                BOOL copy = ![choice isEqualToString:DPFullPageSave], save = ![choice isEqualToString:DPFullPageCopy];
                if (copy) DPCapCopy(image, png);
                if (!save) return DPCapCopiedToast(window, view, @"Screenshot copied to clipboard", image, png, page);
                NSURL *url = DPCapSaveToDownloads(image, png, page);
                if (!url) return DPCapToast(window, view, copy ? @"Copied, but couldn’t save to Downloads" : @"Couldn’t save to Downloads");
                DPCapSavedToast(window, view, copy ? @"Copied and saved to Downloads" : @"Saved to Downloads", url);
            });
        });
    });
}

void DPCaptureSyncFullPage(void) {
    DPCaptureSyncMenu();
    DPSyncMonitor(&DPFullPageKeyMonitor, DPCaptureFullPageOn(), NSEventMaskKeyDown, ^NSEvent *(NSEvent *event) {
        if (!DPCaptureFullPageOn() || !DPShortcutMatches(event, &DPCaptureFullPage)) return event;
        if (!event.isARepeat) DPFullPageBegin();
        return nil;
    });
}

static void DPFullPageApply(DPPatch *patch) { DPCaptureSyncFullPage(); }

static void DPFullPageInstall(void) {
    DPCapInstallPages();
    DPCaptureFullPageItem = DPMenuItem(@"Capture Full Page", ^{ DPFullPageBegin(); });
    DPOnLaunch(^{ DPCaptureSyncFullPage(); });
}

static NSMenu *DPFullPageChoices(void) {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"After Capturing"];
    [menu addItemWithTitle:@"Copy, with a Save Button" action:nil keyEquivalent:@""].representedObject = DPFullPageCopy;
    [menu addItemWithTitle:@"Save to Downloads" action:nil keyEquivalent:@""].representedObject = DPFullPageSave;
    [menu addItemWithTitle:@"Copy and Save to Downloads" action:nil keyEquivalent:@""].representedObject = DPFullPageBoth;
    return menu;
}

static NSString *DPFullPageVerify(DPPatch *patch) {
    NSMenu *file = [NSApp.mainMenu itemWithTitle:@"File"].submenu;
    BOOL shown = file && [file indexOfItem:DPCaptureFullPageItem] >= 0;
    if (shown == DPCaptureFullPageOn()) return nil;
    return shown ? @"Capture Full Page stays in the File menu" : @"the File menu has no Capture Full Page";
}

DP_PATCH(DPCaptureFullPage) {
    .key = @"captureFullPage",
    .defaultOn = YES,
    .title = @"Capture Full Page",
    .detail = @"File → Capture Full Page copies the whole page, top to bottom, and a toast offers Save and Share. "
              @"Choose to save to Downloads instead, or both, and set a shortcut if you want one.",
    .symbol = @"rectangle.dashed.and.paperclip rectangle.dashed",
    .tint = @"systemBlueColor",
    .requires = @"capture",
    .classes = DPClasses(DPDiaWebContents),
    .install = DPFullPageInstall,
    .apply = DPFullPageApply,
    .choice = @"captureFullPageChoice",
    .defaultChoice = DPFullPageCopy,
    .choices = DPFullPageChoices,
    .shortcut = @"captureFullPageShortcut",
    .verify = DPFullPageVerify,
};
