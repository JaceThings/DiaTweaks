#import "StdPatch/StdPatch.h"
#import <objc/message.h>

extern DPPatch DPCapture, DPCaptureArea, DPCaptureFullPage;

// Capture.m: an option's own switch stays on while Capture is off, so these say whether each tool is really on.
BOOL DPCaptureAreaOn(void);
BOOL DPCaptureFullPageOn(void);
// The File menu items, shown while their tool is on.
void DPCaptureSyncMenu(void);
extern NSMenuItem *DPCaptureAreaItem, *DPCaptureFullPageItem;
// Area.m and FullPage.m: menu item, shortcut and gesture brought in line with whether the tool is on.
void DPCaptureSyncArea(void);
void DPCaptureSyncFullPage(void);

// Pages.m: Dia's ArcWebContents, tracked as they show, and the one the user means.
void DPCapInstallPages(void);
id DPCapFrontPage(void);
id DPCapPageAt(NSWindow *window, NSPoint pointInWindow);
NSView *DPCapPageView(id page);
void DPCapCaptureViewport(id page, void (^done)(NSImage *image));
void DPCapCaptureFullPage(id page, void (^done)(NSImage *image));
void DPCapRunJavaScript(id page, NSString *script, void (^done)(id result));

// Session.m: one selection at a time.
void DPCapStart(id page);
// ⇧⌘-drag: starts a session whose drag already began at this mouse-down.
void DPCapStartDragging(id page, NSEvent *mouseDown);
BOOL DPCapActive(void);
void DPCapCancel(void);

// Output.m: what happens to a capture.
NSData *DPCapPNG(NSImage *image);
NSURL *DPCapSaveToDownloads(NSImage *image, NSData *png, id page);
// Share hands other apps a file, so captures waiting to be shared are written here and removed when Dia quits.
NSURL *DPCapTemporaryFolder(void);
NSURL *DPCapWriteTemporary(NSData *png, id page);
void DPCapCopy(NSImage *image, NSData *png);

// ToastView.m: a toast at the top middle of the page, like Dia's copy toast.
void DPCapToast(NSWindow *window, NSView *over, NSString *text);
// With Save and Share. Save writes to Downloads, then offers Show in Finder.
void DPCapCopiedToast(NSWindow *window, NSView *over, NSString *text, NSImage *image, NSData *png, id page);
// Something already saved, with Show in Finder.
void DPCapSavedToast(NSWindow *window, NSView *over, NSString *text, NSURL *saved);
