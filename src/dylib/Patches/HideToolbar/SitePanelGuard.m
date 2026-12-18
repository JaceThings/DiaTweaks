#import "SitePanelCard.h"

// Never drawn, never hit, never in accessibility: only told when its anchor leaves the window or hides.
@interface DPSitePanelGuardView : NSView
@property(weak) NSWindow *home;
@property(copy) void (^gone)(void);
@end
@implementation DPSitePanelGuardView
- (NSView *)hitTest:(NSPoint)point { return nil; }
- (BOOL)isAccessibilityElement { return NO; }
- (void)fire {
    void (^gone)(void) = self.gone;
    self.gone = nil;
    if (gone) gone();
}
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; if (self.window != self.home) [self fire]; }
- (void)viewDidHide { [super viewDidHide]; [self fire]; }
@end

NSView *DPSitePanelGuard(NSView *anchor, void (^gone)(void)) {
    if (!anchor.window) return nil;
    DPSitePanelGuardView *guard = [[DPSitePanelGuardView alloc] initWithFrame:NSZeroRect];
    guard.home = anchor.window;
    [anchor addSubview:guard];
    guard.gone = gone;  // After it's in: moving in isn't leaving.
    return guard;
}

// Later, not inside AppKit's walk over the anchor's subviews that may have called `gone`.
void DPSitePanelUnguard(NSView *guard) {
    ((DPSitePanelGuardView *)guard).gone = nil;
    if (guard) dispatch_async(dispatch_get_main_queue(), ^{ [guard removeFromSuperview]; });
}
