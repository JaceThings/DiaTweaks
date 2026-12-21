#import "SitePanelCard.h"
#import "StdPatch/HoverShield.h"

// Owns one card, in its child window over the browser window, and everything watching it. `finish` releases all of it, once.
// Its close triggers stay off until a runloop turn after it shows, so the opening click's churn can't close it.
@interface DPSitePanel : NSObject
@property(strong) DPSitePanelCard *card;
@property(strong) NSWindow *window;  // Strong while observed, so KVO is always removed from a live window.
@property(weak) NSView *anchor;
@property(weak) NSResponder *responder;  // The window's first responder once armed. A move away from it is a tab switch.
@property(strong) NSView *guard;  // On the anchor: the field leaving the window, or hiding, closes the card.
@property(strong) NSArray *observers;
@property(strong) id eventMonitor;
@property BOOL armed, finished;
@property(readonly) BOOL live;  // The current panel, armed and not finished: its close triggers count.
@end

static DPSitePanel *gPanel;
static CFTimeInterval gClosedAt;
NSNotificationName const DPSitePanelDidChangeNotification = @"DPSitePanelDidChange";

static BOOL DPPanelUp(DPSitePanel *panel) { return panel && !panel.finished && panel.card.window != nil; }

// The browser window and what it opened (a sheet, the share picker's popover) are inside it.
static BOOL DPInsidePanel(DPSitePanel *panel, NSWindow *window) {
    for (; panel.window && window; window = window.sheetParent ?: window.parentWindow)
        if (window == panel.window) return YES;
    return NO;
}

@implementation DPSitePanel
- (BOOL)live { return self == gPanel && self.armed && !self.finished; }
- (void)watch:(NSWindow *)window {
    self.window = window;
    __weak DPSitePanel *weakSelf = self;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    id resign = [center addObserverForName:NSWindowDidResignKeyNotification object:window queue:nil usingBlock:^(NSNotification *note) {
        dispatch_async(dispatch_get_main_queue(), ^{  // Once AppKit has picked the new key window.
            DPSitePanel *panel = weakSelf;
            if (panel.live && !DPInsidePanel(panel, NSApp.keyWindow)) DPCloseSitePanel();
        });
    }];
    // A closing window may never resign key first; armed or not, its card goes with it.
    id closing = [center addObserverForName:NSWindowWillCloseNotification object:window queue:nil usingBlock:^(NSNotification *note) {
        [weakSelf finishAnimated:NO];
    }];
    self.observers = @[ resign, closing ];
    self.guard = DPSitePanelGuard(self.anchor, ^{ [weakSelf finish]; });
    NSEventMask mask = NSEventMaskKeyDown | NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown | NSEventMaskOtherMouseDown;
    self.eventMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:mask handler:^NSEvent *(NSEvent *event) { return DPSitePanelEvent(event); }];
    [window addObserver:self forKeyPath:@"firstResponder" options:0 context:NULL];  // A tab switch moves it.
}
- (void)arm {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.finished) self.responder = self.window.firstResponder, self.armed = YES;
    });
}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    NSResponder *now = self.window.firstResponder;
    if (!self.live || now == self.responder) return;
    if ([now isKindOfClass:NSView.class] && [(NSView *)now isDescendantOf:self.card]) return;
    DPCloseSitePanel();
}
- (void)finish { [self finishAnimated:YES]; }
// The panel is gone at once (its triggers, its shield, the block on Dia's cards); its window may fade out after.
- (void)finishAnimated:(BOOL)animated {
    if (self.finished) return;
    self.finished = YES;
    gClosedAt = CACurrentMediaTime();
    for (id observer in self.observers) [NSNotificationCenter.defaultCenter removeObserver:observer];
    if (self.eventMonitor) [NSEvent removeMonitor:self.eventMonitor];
    NSWindow *window = self.window;
    [window removeObserver:self forKeyPath:@"firstResponder"];
    self.observers = nil, self.eventMonitor = nil, self.window = nil;
    DPSitePanelUnguard(self.guard);
    DPSitePanelCard *card = self.card;
    DPHoverShieldBlockCards(NO);
    DPSitePanelDetach(card, animated);  // Off the browser window and off screen: no orphan window.
    dispatch_async(dispatch_get_main_queue(), ^{ (void)card; (void)self; });  // A click inside may have closed it: outlive the handler.
    if (gPanel == self) gPanel = nil;  // The block above holds the panel past this release.
    [NSNotificationCenter.defaultCenter postNotificationName:DPSitePanelDidChangeNotification object:window];
}
@end

NSView *DPSitePanelCardView(void) { return DPPanelUp(gPanel) ? gPanel.card : nil; }
BOOL DPSitePanelShownIn(NSWindow *window) { return window && DPPanelUp(gPanel) && gPanel.window == window; }

// The live panel's browser window, card and anchor, for its event monitor (SitePanelOpen.m); nil when none is live.
NSWindow *DPSitePanelLive(NSView **card, NSView **anchor) {
    DPSitePanel *panel = gPanel;
    if (!panel.live) return nil;
    *card = panel.card, *anchor = panel.anchor;
    return panel.window;
}

void DPCloseSitePanel(void) { [gPanel finish]; }
BOOL DPSitePanelJustClosed(void) { return CACurrentMediaTime() - gClosedAt < 0.3; }

// Takes over a card DPSitePanelAttach has put under `anchor`: the close triggers, the guard on the anchor, the notifications.
void DPSitePanelOpen(NSView *card, NSView *anchor) {
    DPSitePanel *panel = gPanel = [DPSitePanel new];
    panel.card = (DPSitePanelCard *)card;
    panel.anchor = anchor;
    DPHoverShieldBlockCards(YES);  // Dia's own hover card stays away while ours is up, wherever the pointer is.
    [panel watch:anchor.window];
    [panel arm];
    [NSNotificationCenter.defaultCenter postNotificationName:DPSitePanelDidChangeNotification object:anchor.window];
}
