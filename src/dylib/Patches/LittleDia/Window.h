#import "LittleDia.h"

typedef NS_ENUM(NSInteger, DPMediaFSPhase) {
    DPMediaFSPhaseEntering = 0,
    DPMediaFSPhaseActive,
    DPMediaFSPhaseExiting,
};

@interface DPMediaFullScreenWindow : NSPanel <NSWindowDelegate>
@property (nonatomic, weak) NSWindow *backingPopup;
@end

@interface DPMediaFullScreenState : NSObject
@property (nonatomic, weak) NSWindow *surface;
@property (nonatomic, weak) NSWindow *returnWindow;
@property (nonatomic) NSRect savedFrame;
@property (nonatomic) NSWindowAnimationBehavior savedSurfaceAnimationBehavior;
@property (nonatomic, strong) DPMediaFullScreenWindow *fsWindow;
@property (nonatomic, strong) NSView *origContent;
@property (nonatomic, weak) NSView *origRenderWidget;
@property (nonatomic) NSRect origRenderWidgetFrame;
@property (nonatomic, strong) NSView *hostView;
@property (nonatomic, strong) NSView *clipView;
@property (nonatomic) CGFloat barHeight;
@property (nonatomic, strong) NSMutableArray<NSView *> *hiddenBars;
@property (nonatomic) DPMediaFSPhase phase;
@property (nonatomic) BOOL exitPending;
@property (nonatomic) BOOL enterPending;
@property (nonatomic) BOOL tellWebContentsOnExit;
@property (nonatomic) BOOL closeAfterExit;
@property (nonatomic) BOOL promotedAfterExit;
@end

@interface DPLittleDiaFullScreenPanel : NSPanel
@property (nonatomic, weak) NSWindow *backingPopup;
@property (nonatomic) BOOL restoringContent;
@property (nonatomic) BOOL closing;
- (void)restoreContentView;
@end

extern char DPHostedPopupKey, DPPageKey, DPSourceKey, DPMediaFullScreenKey;
void DPRequestCloseBacking(NSWindow *backing, void (^onAllowed)(void));
void DPCloseBackingNow(NSWindow *backing);
BOOL DPActivateSourceApp(NSWindow *backing);
void DPFocusPage(NSWindow *window);
BOOL DPRectsClose(NSRect a, NSRect b, CGFloat tol);
void DPPerformInternalFrameChange(NSWindow *window, NSRect frame, BOOL display);
void DPNoteExternalGeometryChange(NSWindow *window, BOOL immediate);
void DPShowLittleDiaPanel(NSWindow *panel);
void DPFinishMediaFullScreenExit(NSWindow *backing, DPMediaFullScreenState *state, BOOL fromWillClose);
void DPApplyMediaFullScreenLayout(NSWindow *fsWindow, DPMediaFullScreenState *state);
