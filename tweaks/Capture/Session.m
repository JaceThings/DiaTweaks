#import "Session.h"

static DPCapSession *DPCapCurrent;

// Dia rounds the page's corners on a view a little above it; the overlay follows them.
static CGFloat DPCapCornerRadius(NSView *view) {
    for (int depth = 0; view && depth < 4; depth++, view = view.superview)
        if (view.layer.cornerRadius > 0) return view.layer.cornerRadius;
    return 0;
}

@implementation DPCapSession

- (NSRect)bounds { return (NSRect){NSZeroPoint, self.pageView.bounds.size}; }

- (NSPoint)pointFor:(NSEvent *)event {
    NSView *view = self.pageView;
    NSPoint point = [view convertPoint:event.locationInWindow fromView:nil];
    point.x -= view.bounds.origin.x;
    point.y = view.isFlipped ? point.y - view.bounds.origin.y : NSMaxY(view.bounds) - point.y;
    return point;
}

- (BOOL)beginOn:(id)page {
    NSView *view = DPCapPageView(page);
    NSWindow *window = view.window;
    if (!view || !window || NSIsEmptyRect(view.bounds)) return NO;
    self.page = page;
    self.pageView = view;
    self.window = window;

    NSRect frame = [window convertRectToScreen:[view convertRect:view.bounds toView:nil]];
    NSPanel *panel = [[NSPanel alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                                  backing:NSBackingStoreBuffered defer:NO];
    panel.opaque = NO;
    panel.backgroundColor = NSColor.clearColor;
    panel.hasShadow = NO;
    panel.ignoresMouseEvents = YES;
    panel.releasedWhenClosed = NO;
    DPCapOverlayView *overlay = [[DPCapOverlayView alloc] initWithFrame:(NSRect){NSZeroPoint, frame.size}];
    overlay.backingScale = window.backingScaleFactor;
    overlay.wantsLayer = YES;
    overlay.layer.cornerRadius = DPCapCornerRadius(view);
    overlay.layer.masksToBounds = overlay.layer.cornerRadius > 0;
    panel.contentView = overlay;
    self.panel = panel;
    self.overlay = overlay;
    [window addChildWindow:panel ordered:NSWindowAbove];

    self.savedMouseMoved = window.acceptsMouseMovedEvents;
    window.acceptsMouseMovedEvents = YES;
    __weak DPCapSession *weakSelf = self;
    NSEventMask mask = NSEventMaskMouseMoved | NSEventMaskLeftMouseDown | NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp | NSEventMaskRightMouseDown
                     | NSEventMaskRightMouseUp | NSEventMaskOtherMouseDown | NSEventMaskKeyDown | NSEventMaskCursorUpdate | NSEventMaskScrollWheel;
    self.monitor = [NSEvent addLocalMonitorForEventsMatchingMask:mask handler:^NSEvent *(NSEvent *event) {
        DPCapSession *session = weakSelf;
        return session && !session.ended ? [session handle:event] : event;
    }];

    // Anything that moves the page out from under the selection ends it, except while its menu is open.
    self.observers = [NSMutableArray array];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    void (^cancel)(NSNotification *) = ^(NSNotification *note) {
        DPCapSession *session = weakSelf;
        if (session && !session.overlay.frozen) [session end];
    };
    for (NSNotificationName name in @[ NSWindowDidResizeNotification, NSWindowDidResignKeyNotification, NSWindowWillCloseNotification, NSWindowDidChangeScreenNotification ])
        [self.observers addObject:[center addObserverForName:name object:window queue:nil usingBlock:cancel]];
    [self.observers addObject:[center addObserverForName:NSApplicationDidResignActiveNotification object:nil queue:nil usingBlock:cancel]];

    [NSCursor.crosshairCursor set];
    NSPoint mouse = [view convertPoint:window.mouseLocationOutsideOfEventStream fromView:nil];
    if (!view.isFlipped) mouse.y = NSMaxY(view.bounds) - mouse.y;
    if (NSPointInRect(mouse, self.bounds)) [self askHoverAt:mouse];
    return YES;
}

- (void)end {
    if (self.ended) return;
    self.ended = YES;
    if (self.monitor) [NSEvent removeMonitor:self.monitor];
    self.monitor = nil;
    for (id observer in self.observers) [NSNotificationCenter.defaultCenter removeObserver:observer];
    [self.observers removeAllObjects];
    NSWindow *window = self.window;
    window.acceptsMouseMovedEvents = self.savedMouseMoved;
    [window removeChildWindow:self.panel];
    [self.panel orderOut:nil];
    [NSCursor.arrowCursor set];
    if (DPCapCurrent == self) DPCapCurrent = nil;
}

- (void)redraw {
    DPCapOverlayView *overlay = self.overlay;
    if (!overlay.dragging && !overlay.frozen) {
        overlay.selection = self.hover;
        overlay.selectionRadius = self.hoverRadius;
    }
    overlay.needsDisplay = YES;
}

@end

BOOL DPCapActive(void) { return DPCapCurrent && !DPCapCurrent.ended; }

void DPCapCancel(void) { [DPCapCurrent end]; }

void DPCapStart(id page) {
    DPCapCancel();
    if (!page) return NSBeep();
    DPCapSession *session = [DPCapSession new];
    if (![session beginOn:page]) return NSBeep();
    DPCapCurrent = session;
}

void DPCapStartDragging(id page, NSEvent *mouseDown) {
    DPCapStart(page);
    DPCapSession *session = DPCapCurrent;
    if (session && mouseDown.window == session.window) [session startDragAt:[session pointFor:mouseDown]];
}
