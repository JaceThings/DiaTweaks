#import "Session.h"
#import <Carbon/Carbon.h>

// The session's event monitor: hovering asks the page what's under the mouse, a click takes that element, a drag takes an
// area, and the page still scrolls underneath. Clicks outside the page, or esc, end it.

static const CGFloat DPCapDragThreshold = 4;

@implementation DPCapSession (Events)

- (NSEvent *)key:(NSEvent *)event {
    if (event.keyCode == kVK_Escape) {
        [self end];
        return nil;
    }
    if (self.overlay.frozen) return event;
    // A ⌘ shortcut leaves capture and does what it always does; other keys would type into the page underneath.
    if (event.modifierFlags & NSEventModifierFlagCommand) {
        [self end];
        return event;
    }
    return nil;
}

- (void)askAfterScroll {
    __weak DPCapSession *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DPCapSession *session = weakSelf;
        if (!session || session.ended || session.mouseDown || session.overlay.frozen) return;
        [NSCursor.crosshairCursor set];
        [session askHoverAt:session.lastPoint];
    });
}

- (NSEvent *)handle:(NSEvent *)event {
    if (event.type == NSEventTypeKeyDown) return [self key:event];
    if (self.overlay.frozen) return event.type == NSEventTypeScrollWheel ? nil : event;
    if (event.window != self.window) {
        if (event.type == NSEventTypeLeftMouseDown || event.type == NSEventTypeRightMouseDown) [self end];
        return event;
    }
    NSPoint point = [self pointFor:event];
    BOOL inside = NSPointInRect(point, self.bounds);
    switch (event.type) {
    case NSEventTypeMouseMoved:
        if (!inside) {
            self.hover = NSZeroRect;
            [self redraw];
            return event;
        }
        [NSCursor.crosshairCursor set];
        [self askHoverAt:point];
        return nil;
    case NSEventTypeCursorUpdate:
        if (inside) [NSCursor.crosshairCursor set];
        return inside ? nil : event;
    case NSEventTypeLeftMouseDown:
        if (!inside) [self end];
        else [self startDragAt:point];
        return inside ? nil : event;
    case NSEventTypeLeftMouseDragged:
        if (self.mouseDown) [self dragTo:point];
        return nil;
    case NSEventTypeLeftMouseUp:
        if (!self.mouseDown) return nil;
        self.mouseDown = NO;
        if (self.overlay.dragging) [self finish:self.overlay.selection];
        else if (!NSIsEmptyRect(self.hover)) [self finish:self.hover];
        return nil;
    case NSEventTypeRightMouseDown:
    case NSEventTypeOtherMouseDown:
        [self end];
        return nil;
    case NSEventTypeScrollWheel:
        [self askAfterScroll];
        return event;
    default:
        return inside ? nil : event;
    }
}

- (void)startDragAt:(NSPoint)anchor {
    self.mouseDown = YES;
    self.anchor = anchor;
}

- (void)dragTo:(NSPoint)point {
    NSSize size = self.bounds.size;
    point.x = MIN(MAX(point.x, 0), size.width);
    point.y = MIN(MAX(point.y, 0), size.height);
    NSPoint anchor = self.anchor;
    DPCapOverlayView *overlay = self.overlay;
    if (!overlay.dragging && hypot(point.x - anchor.x, point.y - anchor.y) < DPCapDragThreshold) return;
    overlay.dragging = YES;
    overlay.selectionRadius = 0;
    overlay.selection = NSMakeRect(MIN(anchor.x, point.x), MIN(anchor.y, point.y), fabs(point.x - anchor.x), fabs(point.y - anchor.y));
    overlay.needsDisplay = YES;
    [NSCursor.crosshairCursor set];
}

@end
