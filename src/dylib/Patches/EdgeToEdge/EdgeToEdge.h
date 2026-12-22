#import "StdPatch/StdPatch.h"

extern DPPatch DPEdgeToEdge, DPSquareSidebarCorners, DPWindowCorners, DPFullScreenOnly, DPSidebarHiddenOnly;
extern const CGFloat DPWindowPadding;
enum { DPMaxPageFrameWidth = 12 };
#define DPPageFrameWidthKey @"pageFrameWidth"
#define DPSquareSidebarCornersKey @"squareSidebarCorners"

static inline CGFloat DPSavedPageFrameWidth(void) {
    id saved = [DPSettingsDefaults() objectForKey:DPPageFrameWidthKey];
    CGFloat width = [saved isKindOfClass:NSNumber.class] ? [saved doubleValue] : -1;
    return isfinite(width) && width >= 0 ? round(MIN(width, DPMaxPageFrameWidth)) : -1;
}
extern NSHashTable<NSView *> *DPContainers;
extern char DPRoundedBaseKey;
static const CACornerMask DPLeftCorners = kCALayerMinXMinYCorner | kCALayerMinXMaxYCorner;
static const CACornerMask DPRightCorners = kCALayerMaxXMinYCorner | kCALayerMaxXMaxYCorner;

static inline BOOL DPEdgeToEdgeActive(void) { return DPEdgeToEdge.on || DPEdgeToEdge.progress > 0 || DPWindowCorners.on; }

NSValue *DPRequestedFrame(NSView *container);
NSView *DPPageViewIn(NSView *container);
CGFloat DPEdgeToEdgeAmount(NSView *view);
CGFloat DPFramelessAmount(NSView *container);
CGFloat DPNativePageFrameWidth(NSView *container, NSRect frame);
CGFloat DPPageFrameWidth(void);
void DPInstallPageFrameWidth(void);
NSArray<NSView *> *DPPageFrameRows(void);
BOOL DPWindowFullScreen(NSWindow *window);
void DPRelayoutContainers(void);
void DPRelayoutWindow(NSWindow *window);
NSView *DPRoundedContent(NSView *container);
BOOL DPLayerHasSavedRadius(CALayer *layer);
NSString *DPVerifyWindowPageCorners(NSWindow *window);
NSView *DPChatCard(NSView *container);
CGFloat DPBaseCornerRadius(NSView *container);
void DPSyncCornerRadius(NSView *container);
void DPAnimateLayer(NSView *container, CALayer *layer, NSString *key, id value);
void DPInstallRestyle(void);
void DPInstallPopover(void);
void DPRestyleContainer(NSView *container);
void DPApplySquareCorners(NSView *container);
void DPRoundCornerControls(NSView *container);
CGPathRef DPReshapeSetPath(CALayer *layer, BOOL shadow, CGPathRef path);
CAAnimation *DPReshapeDiaAnimation(CALayer *layer, CAAnimation *animation);
BOOL DPBesideSidebar(NSView *container);
BOOL DPSidebarPage(NSView *container);
BOOL DPCornersRound(CALayer *layer, BOOL right);
void DPEdgeClips(NSView *container, CALayer **left, CALayer **right);
BOOL DPFullScreen(NSView *container);
CGFloat DPWindowCornerGrowth(NSWindow *window);
CGPathRef DPReshapeCorners(CGPathRef path, CGFloat extent, CGFloat rightScale, CGFloat leftScale);
