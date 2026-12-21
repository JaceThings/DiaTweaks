#import "StdPatch/StdPatch.h"
#include <simd/simd.h>

extern DPPatch DPHideToolbar, DPRevealToolbarOnHover, DPShowToolbarWithSidebar, DPShowToolbarOnNewTab, DPShowToolbarWithTopTabs, DPPlainSelectedTab, DPKeepBookmarksBar;
extern DPPatch DPShowLoadingProgress;
extern NSHashTable<NSView *> *DPPanes;

@interface DPToolbarHover : NSObject
@property (nonatomic, weak) NSView *pane, *bar, *bookmarks;
@property (nonatomic, strong) NSTrackingArea *tracking, *paneTracking;
@property (nonatomic, strong) NSTimer *animation, *hideTimer, *inPlaceAnimation;
@property (nonatomic, strong) NSHashTable<NSPopover *> *permissionPopovers;
@property (nonatomic) BOOL revealed, inPlace, touched, barsLowered;
@property (nonatomic) BOOL inPeek;  // In a Peek while Hide URL Bar in Peek is on or fading, which hides the bar whatever keeps it in place.
@property (nonatomic) CGFloat progress, inPlaceProgress;
+ (DPToolbarHover *)forPane:(NSView *)pane;
+ (DPToolbarHover *)attachToPane:(NSView *)pane;
- (void)updateForBar:(NSView *)bar bookmarks:(NSView *)bookmarks;
- (BOOL)pointerAbovePage;
- (void)stopInPlace;
- (void)detach;
@end

NSRect DPLaidOutFrame(NSView *view);
CGFloat DPTop(NSView *pane, NSRect r);
CGFloat DPBottom(NSView *pane, NSRect r);
NSView *DPBookmarksUnder(NSView *pane, NSView *bar);
BOOL DPKeptInPlace(NSView *pane);
extern BOOL (*DPToolbarHostedHook)(NSWindow *window);
// Called after the panes relayout (Hide Toolbar toggled, tabs moved): Toolbar in Sidebar re-checks every window.
extern void (*DPToolbarSidebarSyncHook)(void);
BOOL DPToolbarHostedInSidebar(NSWindow *window);
BOOL DPPaneHostedInSidebar(NSView *pane);
// Whether Toolbar in Sidebar is in use for a window, its sidebar open or not: then Peek's and split panes' toolbars stay.
extern BOOL (*DPToolbarStandInHook)(NSWindow *window);
BOOL DPWindowSplit(NSWindow *window);  // Two or more of its pages side by side, Peek aside.
// A pane laid out, came, went, hid or showed: Toolbar in Sidebar looks whether the window's split changed.
extern void (*DPToolbarPaneHook)(NSWindow *window);
BOOL DPTabsAtTop(NSWindow *window);
NSString *DPVerifyKeptInPlace(DPPatch *patch);
void DPApplyToolbar(NSView *pane);
void DPApplyToolbarOpacity(DPToolbarHover *hover);
BOOL DPToolbarHasPermissionRequest(DPToolbarHover *hover);
NSString *DPVerifyToolbarHidden(NSView *pane, NSView *bar, BOOL hidden);
void DPInstallToolbarPermissionReveal(void);
void DPRelayoutPanes(void);
void DPApplyRelayoutPanes(DPPatch *patch);
void DPRepaintTabs(NSWindow *window);
extern NSHashTable<NSView *> *DPToolbarHeaders;
void DPInstallToolbarHeaderHook(void);
CGFloat DPHiddenToolbarHeaderAmount(NSWindow *window);
void DPRelayoutToolbarHeaders(NSWindow *window);
NSView *DPToolbarCorner(NSWindow *window);
BOOL DPWindowSidebarDocked(NSWindow *window);
BOOL DPCornerFollowsToolbar(NSView *corner, NSView *bar);
BOOL DPToolbarCornerFaded(NSView *corner);

void DPShowCopyToast(NSView *pane, NSString *message);

void DPShowProgressLine(NSView *pane, CGFloat fraction);
void DPFinishProgressLine(NSView *pane);
void DPRemoveProgressLine(NSView *pane);
BOOL DPShowsProgressLine(NSView *pane);

CAMetalLayer *DPProgressShaderLayer(void);
void DPDrawProgressShader(CAMetalLayer *layer, CGFloat progress, CGFloat cycle, simd_float3 primary, simd_float3 secondary);
BOOL DPProgressColorSlots(NSUInteger slots[2]);

NSMenu *DPProgressColorChoices(void);
void DPProgressColors(NSView *pane, NSString *choice, simd_float3 *primary, simd_float3 *secondary);
void DPInstallProgressColors(void);
extern BOOL DPSamplesProgressColors;
