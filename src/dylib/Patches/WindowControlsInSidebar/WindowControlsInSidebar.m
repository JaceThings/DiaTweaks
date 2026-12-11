#import "StdPatch/StdPatch.h"
#import "Patches/HideToolbar/HideToolbar.h"

extern DPPatch DPWindowControlsInSidebar, DPHideTrafficLights;
// Corner: the lights and stack we hid. Sidebar: Dia's shouldDisplayWindowControls, saved when we turned it on.
static char DPCornerLightsKey, DPDiaShowsKey;

static BOOL DPIsLights(NSView *view) { return DPIsKind(view, DPDiaTrafficLights); }

// With the sidebar hidden Dia shows the lights in a second header inside the toolbar's corner view.
static BOOL DPIsCornerHeader(NSView *header) { return DPIsKind(header.superview, DPDiaSidebarCorner); }

static BOOL DPControlsInSidebar(NSWindow *window) {
    return DPWindowControlsInSidebar.on && !DPHideTrafficLights.on && window && !(window.styleMask & NSWindowStyleMaskFullScreen) &&
           !DPTabsAtTop(window);
}

static BOOL DPCornerHeaderShowing(NSWindow *window) {
    return window && DPFindView(window.contentView, ^BOOL(NSView *view) {
               return DPIsKind(view, DPDiaSidebarHeader) && DPIsCornerHeader(view) && !view.hiddenOrHasHiddenAncestor;
           });
}

// Out of the stack the lights aren't subviews, so cache them on the header, as Hide Window Controls does.
static void DPHoldCornerLights(NSView *header, BOOL active) {
    NSArray *held = DPGet(header, &DPCornerLightsKey);
    if (!active && !held) return;
    NSView *lights = held.firstObject ?: DPFindView(header, ^BOOL(NSView *view) { return DPIsLights(view); });
    NSStackView *stack = held.lastObject ?: (NSStackView *)lights.superview;
    if (![stack isKindOfClass:NSStackView.class] || ![stack.views containsObject:lights]) return DPSet(header, &DPCornerLightsKey, nil);
    if (!active) {
        // Hide Window Controls writes NotVisible on this same stack, so leave it to that.
        if (!DPHideTrafficLights.on && [stack visibilityPriorityForView:lights] != NSStackViewVisibilityPriorityMustHold)
            [stack setVisibilityPriority:NSStackViewVisibilityPriorityMustHold forView:lights];
        return DPSet(header, &DPCornerLightsKey, nil);
    }
    // Writing a priority the stack already has re-invalidates its layout, so only write a new one.
    if ([stack visibilityPriorityForView:lights] == NSStackViewVisibilityPriorityNotVisible) return;
    [stack setVisibilityPriority:NSStackViewVisibilityPriorityNotVisible forView:lights];
    if (!held) DPSet(header, &DPCornerLightsKey, @[ lights, stack ]);
}

static void DPShowSidebarLights(NSView *header, BOOL active) {
    BOOL *shows = DPIvar(header, "shouldDisplayWindowControls");
    NSNumber *dia = DPGet(header, &DPDiaShowsKey);
    if (!shows || (!active && !dia) || (active && *shows)) return;
    NSView *lights = DPFindView(header, ^BOOL(NSView *view) { return DPIsLights(view); });
    if (active) {
        if (!dia) DPSet(header, &DPDiaShowsKey, @(*shows));
        *shows = YES;
        lights.hidden = NO;
    } else {
        // Dia's setter does nothing when the value doesn't change, so a YES it wrote while we held YES went unseen:
        // only hand back its NO while Dia is showing the lights in the corner, where that NO came from.
        if (DPCornerHeaderShowing(header.window)) *shows = dia.boolValue;
        BOOL *leadingHidden = DPIvar(header, "isLeadingControlsHidden");
        lights.hidden = !*shows || (leadingHidden && *leadingHidden);
        DPSet(header, &DPDiaShowsKey, nil);
    }
    header.needsLayout = YES;
}

static void DPSidebarHeader_layout(NSView *self, SEL _cmd) {
    if (!DPWindowControlsInSidebar.on && !DPGet(self, &DPCornerLightsKey) && !DPGet(self, &DPDiaShowsKey)) return DPCallOriginal(DPSidebarHeader_layout, self);
    BOOL corner = DPIsCornerHeader(self);
    // Before Dia's layout, so its 12 pt inset for the lights follows the value we write.
    if (!corner) DPShowSidebarLights(self, DPControlsInSidebar(self.window));
    DPCallOriginal(DPSidebarHeader_layout, self);
    // After, so the priority Hide Window Controls hands back as it turns off is the one we see, whichever hook runs first.
    if (corner) DPHoldCornerLights(self, DPControlsInSidebar(self.window));
}

static void DPTrafficLights_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    if (hidden && DPWindowControlsInSidebar.on) {
        NSView *header = self.superview;
        while (header && !DPIsKind(header, DPDiaSidebarHeader)) header = header.superview;
        if (header && !DPIsCornerHeader(header) && DPControlsInSidebar(self.window)) hidden = NO;
    }
    DPCallOriginal(DPTrafficLights_setHidden, self, hidden);
}

static void DPInstallWindowControlsInSidebar(void) {
    DPHook(DPDiaSidebarHeader, @selector(layout), (IMP)DPSidebarHeader_layout);
    DPHook(DPDiaTrafficLights, @selector(setHidden:), (IMP)DPTrafficLights_setHidden);
}

static void DPApplyWindowControlsInSidebar(DPPatch *patch) {
    for (NSView *header in DPFindViews(DPDiaSidebarHeader)) header.needsLayout = YES;
}

static NSString *DPVerifyWindowControlsInSidebar(DPPatch *patch) {
    for (NSView *header in DPFindViews(DPDiaSidebarHeader)) {
        if (!patch->on) {
            if (DPGet(header, &DPCornerLightsKey) || DPGet(header, &DPDiaShowsKey)) return @"window control state left after turning off";
            continue;
        }
        if (header.hiddenOrHasHiddenAncestor || !DPControlsInSidebar(header.window)) continue;
        NSArray *held = DPGet(header, &DPCornerLightsKey);
        NSView *lights = held.firstObject ?: DPFindView(header, ^BOOL(NSView *view) { return DPIsLights(view); });
        if (!lights) continue;
        if (!DPIsCornerHeader(header)) {
            if (lights.hidden) return @"window controls are hidden in the sidebar";
            continue;
        }
        NSStackView *stack = held.lastObject ?: (NSStackView *)lights.superview;
        BOOL shown = [stack isKindOfClass:NSStackView.class] && [stack.views containsObject:lights]
                         ? [stack visibilityPriorityForView:lights] != NSStackViewVisibilityPriorityNotVisible && !lights.hidden
                         : lights.superview && !lights.hiddenOrHasHiddenAncestor;
        if (shown) return @"window controls still show in the toolbar";
    }
    return nil;
}

DP_PATCH(DPWindowControlsInSidebar) {
    .key = @"windowControlsInSidebar",
    .order = 97,
    .title = @"Window Controls in Sidebar",
    .detail = @"Keep the close, minimize and zoom buttons in the sidebar when it’s hidden, instead of in the toolbar.",
    .symbol = @"circle.grid.2x1.left.filled",
    .tint = @"systemBrownColor",
    .section = @"Window",
    .disabledBy = @"hideTrafficLights",
    .classes = DPClasses(DPDiaTrafficLights, DPDiaSidebarHeader, DPDiaSidebarCorner),
    .install = DPInstallWindowControlsInSidebar,
    .apply = DPApplyWindowControlsInSidebar,
    .verify = DPVerifyWindowControlsInSidebar,
};
