#import "SidebarHold.h"
#import <math.h>

typedef void (*DPHoverUpdate)(CGPoint point, void *context __attribute__((swift_context))) __attribute__((swiftcall));

typedef struct {
    DPHoverUpdate update;
    void *context;
} DPHoverCallback;

static char DPSidebarHoldKey;

static void __attribute__((swiftcall)) DPPauseHoverUpdate(CGPoint point, void *context __attribute__((swift_context))) {}

static id DPHoverObject(id owner, const char *field, const char *expectedClass) {
    // These are strong Swift class references, including the optional reference fields.
    void **slot = DPIvar(owner, field);
    id value = slot ? (__bridge id)*slot : nil;
    return DPIsKind(value, expectedClass) ? value : nil;
}

static id DPHoverListener(NSView *anchor) {
    NSViewController *controller = anchor.window.contentViewController;
    if (!DPIsKind(controller, "_TtC6Window28PlatformWindowViewController")) {
        controller = nil;
        for (NSResponder *responder = anchor.nextResponder; responder && responder != anchor.window; responder = responder.nextResponder) {
            if (!DPIsKind(responder, "_TtC6Window28PlatformWindowViewController")) continue;
            controller = (NSViewController *)responder;
            break;
        }
    }
    id tracker = DPHoverObject(controller, "tabLayoutHoverTracker", "_TtC6Window21TabLayoutHoverTracker");
    id regions = DPHoverObject(tracker, "regionTracker", "_TtC5ARCUI18HoverRegionTracker");
    return DPHoverObject(regions, "mouseListener", "_TtC5ARCUI13MouseListener");
}

@interface DPSidebarHold : NSObject <DPCommandBarSidebarHold> {
@public
    id listener;
    __weak NSWindow *window;
    DPHoverCallback moved, stopped;
}
@end

@implementation DPSidebarHold
- (void)dealloc { [self endSidebarHold]; }

- (void)endSidebarHold {
    id activeListener = listener;
    if (!activeListener) return;
    listener = nil;
    DPSet(activeListener, &DPSidebarHoldKey, nil);
    DPHoverCallback *move = DPIvar(activeListener, "mouseMoved");
    DPHoverCallback *stop = DPIvar(activeListener, "mouseStopped");
    BOOL resumeMove = move && move->update == DPPauseHoverUpdate && move->context == moved.context;
    if (resumeMove) move->update = moved.update;
    if (stop && stop->update == DPPauseHoverUpdate && stop->context == stopped.context) stop->update = stopped.update;

    // Let Dia evaluate the pointer again even if it stays still after the command bar closes.
    __weak NSWindow *host = window;
    if (resumeMove) dispatch_async(dispatch_get_main_queue(), ^{
        DPHoverCallback *current = DPIvar(activeListener, "mouseMoved");
        CGPoint *lastPoint = DPIvar(activeListener, "lastKnownLocation");
        if (host.isKeyWindow && current && current->update && current->update != DPPauseHoverUpdate &&
            lastPoint && isfinite(lastPoint->x) && isfinite(lastPoint->y))
            current->update(*lastPoint, current->context);
    });
}
@end

id<DPCommandBarSidebarHold> DPHoldFloatingSidebar(NSView *anchor) {
    NSView *floating = anchor.superview;
    while (floating && !DPIsKind(floating, DPDiaFloatingSidebar)) floating = floating.superview;
    if (!floating) return nil;

    id listener = DPHoverListener(anchor);
    if (!listener) return nil;
    DPSidebarHold *hold = [(NSHashTable *)DPGet(listener, &DPSidebarHoldKey) anyObject];
    if (hold) return hold;

    DPHoverCallback *moved = DPIvar(listener, "mouseMoved");
    DPHoverCallback *stopped = DPIvar(listener, "mouseStopped");
    if (!moved || !moved->update || !stopped || !stopped->update) return nil;
    hold = [DPSidebarHold new];
    hold->listener = listener;
    hold->window = anchor.window;
    hold->moved = *moved;
    hold->stopped = *stopped;

    // Keep the native hover state as it was when the pill was clicked. The command bar still receives mouse events.
    moved->update = stopped->update = DPPauseHoverUpdate;
    NSHashTable *reference = [NSHashTable weakObjectsHashTable];
    [reference addObject:hold];
    DPSet(listener, &DPSidebarHoldKey, reference);
    return hold;
}
