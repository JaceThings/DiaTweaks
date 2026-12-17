#import "StdPatch/StdPatch.h"
#import "StdPatch/HoverShield.h"

// Here, not in a patch folder, so any tweak whose view floats over the sidebar can shield it without owning the fix.
// Dia hovers its rows from tracking areas in the browser window, and mouseMoved: goes to that key window whatever floats
// over it: a view on top or a child window doesn't stop the rows below from hovering, opening a tab's preview
// (TabContentView's PreviewHoverTracker) or a pinned tab's card.

static NSHashTable<NSView *> *DPShields;  // nil while no shield is up, so every hook returns at once.
static BOOL DPCardsBlocked;
static char DPOwnCardKey;

static BOOL DPWindowUnder(NSWindow *window, NSWindow *shieldWindow) {
    for (NSWindow *w = shieldWindow; w; w = w.parentWindow)
        if (w == window) return YES;
    return NO;
}

NSView *DPHoverShieldOver(NSPoint point, NSView *view) {
    for (NSView *shield in DPShields) {
        NSWindow *window = shield.window;
        if (!window.isVisible || shield.isHiddenOrHasHiddenAncestor) continue;
        if (view && ([view isDescendantOf:shield] || !DPWindowUnder(view.window, window))) continue;
        if (NSPointInRect(point, [window convertRectToScreen:[shield convertRect:shield.bounds toView:nil]])) return shield;
    }
    return nil;
}

static BOOL DPBlocked(NSView *view, NSEvent *event) {
    if (!view) return NO;
    NSPoint point = event.window ? [event.window convertPointToScreen:event.locationInWindow] : event.locationInWindow;
    return DPHoverShieldOver(point, view) != nil;
}

static BOOL DPFlag(id object, const char *name) {
    BOOL *flag = DPDiaIvar(object, name, sizeof(BOOL));
    return flag && *flag;
}

// Dia's mouseExited: reads event.trackingArea (ViewHoverTracker matches it against its own), and AppKit throws on that for
// any event that isn't an enter or exit: an exit we send is a real one, from the area Dia's handler owns. A throw anyway
// stays here, logged: it must never reach Dia's run loop, where an uncaught exception aborts the app.
static NSTrackingArea *DPAreaOf(NSView *view, id owner) {
    id kept = DPDiaObject(owner, "trackingArea");  // ViewHoverTracker's own, which its exit compares with the event's.
    if ([kept isKindOfClass:NSTrackingArea.class]) return kept;
    for (NSTrackingArea *area in view.trackingAreas)
        if (area.owner == owner) return area;
    return nil;
}

static void DPSendExit(id target, NSView *view, NSEvent *event) {
    @try {
        NSTrackingArea *area = DPAreaOf(view, target);
        // trackingNumber is how AppKit carries the area: the exit's trackingArea is this one (or nil without one).
        NSEvent *exit = [NSEvent enterExitEventWithType:NSEventTypeMouseExited location:event.locationInWindow
                                          modifierFlags:event.modifierFlags timestamp:event.timestamp
                                           windowNumber:event.windowNumber context:nil eventNumber:0
                                         trackingNumber:(NSInteger)(__bridge void *)area userData:NULL];
        [target mouseExited:exit];
    } @catch (NSException *exception) {
        NSLog(@"DiaPatches: hover shield: %@ threw on our exit: %@", NSStringFromClass([target class]), exception.reason);
    }
}

// ARCUI.ViewHoverTracker: the rows' and pinned tabs' hover.
// Its `weak var view` is read through Swift's reflection, not as Objective-C weak storage, which Swift doesn't promise it is.
static BOOL DPTrackerShielded(id tracker, NSEvent *event) {
    if (!DPShields) return NO;
    id view = DPSwiftValue(tracker, @"view");
    if (![view isKindOfClass:NSView.class] || !DPBlocked(view, event)) return NO;
    if (DPFlag(tracker, "isHovered")) DPSendExit(tracker, view, event);
    return YES;
}

static void DPTracker_mouseEntered(id self, SEL _cmd, NSEvent *event) {
    if (!DPTrackerShielded(self, event)) DPCallOriginal(DPTracker_mouseEntered, self, event);
}

static void DPTracker_mouseMoved(id self, SEL _cmd, NSEvent *event) {
    if (!DPTrackerShielded(self, event)) DPCallOriginal(DPTracker_mouseMoved, self, event);
}

// TabUI.TabContentView: a tab row's preview opens from its mouseMoved: after a debounce and closes on mouseExited:.
static void DPTabContent_mouseMoved(NSView *self, SEL _cmd, NSEvent *event) {
    if (!DPShields || !DPBlocked(self, event)) return (void)DPCallOriginal(DPTabContent_mouseMoved, self, event);
    id tracker = DPDiaObject(self, "$__lazy_storage_$_hoverTracker");
    if (tracker && DPFlag(tracker, "isRegionHovered")) DPSendExit(self, self, event);
}

// ARCUI.HoverableControl: the sidebar's buttons.
static void DPControl_mouseEntered(NSView *self, SEL _cmd, NSEvent *event) {
    if (!DPShields || !DPBlocked(self, event)) return (void)DPCallOriginal(DPControl_mouseEntered, self, event);
    if (DPFlag(self, "isHovered")) DPSendExit(self, self, event);
}

// TabPreviewUI's hover card for pinned tabs and folders, which a mouse listener opens by location, not a tracking area. Never
// ordered out here: Dia's presenter skips re-adding a card whose parent is unchanged, so one we hid could stay hidden.
static void DPCard_orderWindow(NSWindow *self, SEL _cmd, NSWindowOrderingMode place, NSInteger other) {
    BOOL ours = DPHoverShieldIsOwnCard(self);
    if (place != NSWindowOut && !ours && (DPCardsBlocked || (DPShields && DPHoverShieldOver(NSEvent.mouseLocation, nil)))) return;
    DPCallOriginal(DPCard_orderWindow, self, place, other);
}

void DPHoverShieldTagCard(NSWindow *window) {
    if (window) objc_setAssociatedObject(window, &DPOwnCardKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
BOOL DPHoverShieldIsOwnCard(NSWindow *window) { return window && [objc_getAssociatedObject(window, &DPOwnCardKey) boolValue]; }

static void DPHookIf(const char *name, SEL sel, IMP imp) {
    if (objc_getClass(name)) DPHook(name, sel, imp);
}

static void DPHoverShieldInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPHookIf(DPDiaHoverTracker, @selector(mouseEntered:), (IMP)DPTracker_mouseEntered);
        DPHookIf(DPDiaHoverTracker, @selector(mouseMoved:), (IMP)DPTracker_mouseMoved);
        DPHookIf(DPDiaTabContentView, @selector(mouseMoved:), (IMP)DPTabContent_mouseMoved);
        DPHookIf(DPDiaHoverableControl, @selector(mouseEntered:), (IMP)DPControl_mouseEntered);
        DPHookIf(DPDiaPinnedTabCard, @selector(orderWindow:relativeTo:), (IMP)DPCard_orderWindow);
    });
}

void DPHoverShieldBlockCards(BOOL block) {
    if (block) DPHoverShieldInstall();
    DPCardsBlocked = block;
}
BOOL DPHoverShieldBlocksCards(void) { return DPCardsBlocked; }

void DPHoverShieldAdd(NSView *view) {
    if (!view) return;
    DPHoverShieldInstall();
    if (!DPShields) DPShields = [NSHashTable weakObjectsHashTable];
    [DPShields addObject:view];
}

void DPHoverShieldRemove(NSView *view) {
    [DPShields removeObject:view];
    if (!DPShields.anyObject) DPShields = nil;
}

BOOL DPHoverShielded(NSView *view) {
    return view && [DPShields containsObject:view];
}
