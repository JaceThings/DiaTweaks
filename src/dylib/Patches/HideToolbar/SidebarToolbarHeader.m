#import "SidebarToolbar.h"

// What keeps the docked header's rows in place while Dia and other tweaks lay the header out again.
static char DPRowKey;

// The header row also moves after Dia's header layout (Hide Toolbar lifts it to the window's corner, other tweaks trim it), so the
// field and nav group follow its frame, whichever hook moved it; only a real move attaches again.
@interface DPRowWatch : NSObject
@property (nonatomic, weak) NSView *row;
@property (nonatomic, strong) id token;
@end
@implementation DPRowWatch
- (void)dealloc { if (_token) [NSNotificationCenter.defaultCenter removeObserver:_token]; }
@end

void DPSidebarRowWatch(NSView *container, NSView *row) {
    DPRowWatch *watch = DPGet(container, &DPRowKey);
    if (watch.row == row) return;
    DPSet(container, &DPRowKey, nil);  // The old watch stops observing as it goes.
    if (!row) return;
    watch = [DPRowWatch new];
    watch.row = row;
    __weak NSView *weak = container;
    watch.token = [NSNotificationCenter.defaultCenter addObserverForName:NSViewFrameDidChangeNotification object:row queue:nil
                                                              usingBlock:^(NSNotification *note) { DPSidebarToolbarFollowRow(weak); }];
    DPSet(container, &DPRowKey, watch);
}

// Dia lays the header's stack out after the container does, so the rows follow it from here when it moved.
static void DPHeader_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPHeader_layout, self);
    NSView *container = self.superview;
    if (DPIsKind(container, DPDiaSidebarContainerRoot)) DPSidebarToolbarFollowRow(container);
}

// Dia putting its Downloads button back in a docked header's stack: the header's next layout moves it out again (SidebarToolbarDownloads.m).
static void DPDownloads_viewDidMoveToSuperview(NSView *self, SEL _cmd) {
    DPCallOriginal(DPDownloads_viewDidMoveToSuperview, self);
    NSView *header = self.superview.superview;
    if (DPIsKind(header, DPDiaSidebarHeader) && DPSidebarToolbarHolds(header.superview)) header.needsLayout = YES;
}

void DPInstallSidebarHeaderHooks(void) {
    DPHook(DPDiaSidebarHeader, @selector(layout), (IMP)DPHeader_layout);
    DPHook(DPDiaDownloadsButton, @selector(viewDidMoveToSuperview), (IMP)DPDownloads_viewDidMoveToSuperview);
}
