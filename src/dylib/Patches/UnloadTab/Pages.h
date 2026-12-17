#import "StdPatch/StdPatch.h"

extern DPPatch DPUnloadTab;

void DPInstallUnloadPages(void);
void DPRecordVisiblePanePages(void);
id DPPageForPane(NSWindow *window, NSString *contentID);
id DPPageByURL(NSString *tabID, NSString *contentID, NSURL *url);
NSURL *DPScriptTabURL(NSWindow *window, NSString *tabID);
NSCountedSet<NSURL *> *DPScriptTabURLCounts(void);
BOOL DPPageIsDiscarded(id page);
BOOL DPPageIsVisible(id page);
BOOL DPPageIsTracked(id page);
void DPUnloadPage(id page, id before);

// Posted on the main queue whenever a page is unloaded or loads again.
extern NSNotificationName const DPUnloadStateDidChangeNotification;
NSUInteger DPUnloadEpoch(void);
NSUInteger DPTrackedPageCount(void);
BOOL DPTabIsUnloaded(NSView *tab);
