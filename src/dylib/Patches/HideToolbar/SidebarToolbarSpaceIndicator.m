#import "SidebarToolbarSpace.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

// Hide the header's indicator the way Hide Sidebar Button hides its toggle: the stack drops it, so the others close up. The
// priority Dia had is kept on the first hide and is what comes back, so a header where Dia had dropped it keeps it dropped.
void DPSidebarSpaceIndicator(NSView *container, DPSpaceState *state, BOOL hidden) {
    NSView *header = DPSubview(container, DPDiaSidebarHeader);
    NSStackView *stack = state.stack;
    NSView *wrapper = state.wrapper;
    if ((!stack || !wrapper) && hidden) {
        stack = header ? DPHeaderRow(header) : nil;
        for (NSView *view in [stack.views arrayByAddingObjectsFromArray:stack.detachedViews])
            if (DPIsKind(view, DPDiaProfileIndicatorWrapper)) wrapper = view;
        state.stack = stack;
        state.wrapper = wrapper;
    }
    if (!stack || !wrapper || !([stack.views containsObject:wrapper] || [stack.detachedViews containsObject:wrapper])) return;
    DPSidebarLent(wrapper, nil, nil);  // Let go while we set it, so our own calls don't give it back.
    if (!hidden && !state.diaPriority) return;  // We never dropped it (or gave it back already): the priority is Dia's.
    DPSidebarStackTry("hiding the profile indicator", ^{
        NSStackViewVisibilityPriority now = [stack visibilityPriorityForView:wrapper];
        if (hidden && !state.diaPriority) state.diaPriority = @(now);
        NSStackViewVisibilityPriority priority = hidden ? NSStackViewVisibilityPriorityNotVisible : state.diaPriority.floatValue;
        if (!hidden) state.diaPriority = nil;
        if (now == priority) return;
        [stack setVisibilityPriority:priority forView:wrapper];
        header.needsLayout = YES;
    });
    if (hidden) DPSidebarLent(wrapper, stack, container);  // Dropped, not moved: Dia's own calls still give its priority back first.
}

NSView *DPSidebarSpaceIndicatorButton(NSView *container) {
    return DPSubview(DPSidebarSpaceStateOf(container).wrapper, DPDiaProfileIndicatorButton);
}

static void DPForwardClick(NSView *button, NSView *container) {
    if ([button isKindOfClass:NSControl.class] && ((NSControl *)button).target && ((NSControl *)button).action) {
        [NSApp sendAction:((NSControl *)button).action to:((NSControl *)button).target from:button];
    } else if ([button isKindOfClass:NSButton.class]) {  // Its mouseDown: would wait in a tracking loop for a mouse-up that never comes.
        [(NSButton *)button performClick:nil];
    } else {  // A made-up click: if Dia's handler asks it for something only another kind of event has, AppKit throws.
        NSInteger number = button.window.windowNumber ?: container.window.windowNumber;
        NSPoint point = button.window ? [button convertPoint:NSMakePoint(NSMidX(button.bounds), NSMidY(button.bounds)) toView:nil] : NSZeroPoint;
        NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
        @try {
            [button mouseDown:[NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:point modifierFlags:0 timestamp:now
                                             windowNumber:number context:nil eventNumber:0 clickCount:1 pressure:1]];
            [button mouseUp:[NSEvent mouseEventWithType:NSEventTypeLeftMouseUp location:point modifierFlags:0 timestamp:now
                                           windowNumber:number context:nil eventNumber:0 clickCount:1 pressure:0]];
        } @catch (NSException *exception) {
            NSLog(@"DiaPatches: Toolbar in Sidebar: %@ threw on our click: %@", NSStringFromClass(button.class), exception.reason);
        }
    }
}

// Dia's button, which opens the profile menu. Its wrapper is dropped from the header, so it has no window, and Dia's menu won't
// open from a button without one: it comes back for the click. The menu opens under the row, and the wrapper is dropped again
// as it opens (the menu's own loop runs before the turn's commit would), or at the latest before the turn's commit.
void DPSidebarSpaceClick(NSView *container, DPSpaceNameRow *row) {
    DPSpaceState *state = DPSidebarSpaceStateOf(container);
    NSView *button = DPSidebarSpaceIndicatorButton(container);
    if (!button) return;
    void (^opening)(void) = nil;
    if (!button.window && state.diaPriority && container.window) {
        DPSidebarSpaceIndicator(container, state, NO);
        if (DPMayAdjust(state.stack)) [state.stack layoutSubtreeIfNeeded];
        DPSidebarToolbarRetakeSoon(container);  // The attach drops it again.
        __weak NSView *weakContainer = container;
        opening = ^{
            NSView *held = weakContainer;
            DPSpaceState *now = held && DPSidebarToolbarHolds(held) ? DPSidebarSpaceStateOf(held) : nil;
            if (now) DPSidebarSpaceIndicator(held, now, YES);
        };
    }
    DPSidebarSpaceMenuUnder(row, opening, ^{ DPForwardClick(button, container); });
}
