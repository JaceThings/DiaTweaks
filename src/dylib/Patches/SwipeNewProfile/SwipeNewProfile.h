#import "StdPatch/StdPatch.h"

extern DPPatch DPSwipeNewProfile;

// Pull.m: takes a swipe that starts on the last profile toward the next, and follows it past the edge.
BOOL DPStartsPull(NSEvent *event);
void DPStartPull(NSEvent *event, NSView *sidebar);
NSEvent *DPPullEvent(NSEvent *event, BOOL *handled);
void DPEndPull(BOOL open);
BOOL DPIsPullIndicator(NSView *view);

// Page.m: slides the last profile's page with the pull, and eases it back.
void DPSlidePage(NSView *sidebar, CGFloat pulled);
void DPSettlePage(void);

// Events.m: Dia's New Profile command.
BOOL DPHasNewProfileItem(void);
void DPOpenNewProfile(NSWindow *window);

// Theme.m: the color to draw the pull in for a window's profile theme. themed is NO when the theme has no color
// and it falls back to the label color.
NSColor *DPPullInk(NSWindow *window, NSAppearance *appearance, BOOL *themed);

// Glow.m: the curved glow for the sidebar's right edge in ink, width points wide, kept for reuse.
id DPEdgeGlow(CGFloat width, CGFloat height, CGFloat scale, NSColor *ink, BOOL themed);

// Badge.m: the + in a ring that fills with the pull. The ring and its fill take ink; the + stays the label color.
@interface DPPullBadge : CALayer
@property (nonatomic) CGFloat fill;  // 0–1, how much of the ring is drawn.
@property (nonatomic) BOOL full;
- (void)colorFor:(NSAppearance *)appearance ink:(NSColor *)ink scale:(CGFloat)scale;
@end

// Covers the sidebar while a swipe pulls past the last profile: a glow from the right edge, and a +
// that slides out with the pull and fills. It never takes clicks.
@interface DPPullIndicator : NSView
@property (nonatomic, readonly) BOOL full;
// How far past the last profile, where 1 is enough to create one. Call it every frame: it eases toward this.
- (void)pullTo:(CGFloat)progress;
// Plays the exit, then removes itself.
- (void)finish:(BOOL)created;
@end
