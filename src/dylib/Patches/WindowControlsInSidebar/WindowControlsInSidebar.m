#import "StdPatch/StdPatch.h"
#import "Patches/HideToolbar/HideToolbar.h"

extern DPPatch DPWindowControlsInSidebar, DPHideTrafficLights;
// On lights we hold: the hidden value we hold them at, and Dia's own, kept current while we hold ours.
// On a corner row we keep from collapsing: Dia's detachesHiddenViews. On a header: the lights we hold, which Hide Window
// Controls can take out of the row.
static char DPHeldHiddenKey, DPDiaHiddenKey, DPDiaDetachesKey, DPHeaderLightsKey;
static NSHashTable<NSView *> *DPHeaders, *DPHeld;
static BOOL DPWriting;

static BOOL DPBusy(void) { return DPWindowControlsInSidebar.on || DPHeld.count; }

static BOOL DPIsLights(NSView *view) { return DPIsKind(view, DPDiaTrafficLights); }

// Dia keeps a second header in the toolbar's corner view. From 1.61 it draws the lights there even while the sidebar is
// open, over the sidebar's own header, which keeps its lights hidden.
static BOOL DPIsCornerHeader(NSView *header) { return DPIsKind(header.superview, DPDiaSidebarCorner); }

static BOOL DPInFloatingSidebar(NSView *view) {
    for (NSView *v = view.superview; v; v = v.superview)
        if (DPIsKind(v, DPDiaFloatingSidebar)) return YES;
    return NO;
}

static BOOL DPControlsInSidebar(NSWindow *window) {
    return DPWindowControlsInSidebar.on && !DPHideTrafficLights.on && window && !(window.styleMask & NSWindowStyleMaskFullScreen) &&
           !DPTabsAtTop(window);
}

// The sidebar is closed when the page reaches under the corner header; while it's open the page starts at the sidebar's edge.
static BOOL DPSidebarClosed(NSView *corner) {
    CGFloat edge = NSMaxX([corner convertRect:corner.bounds toView:nil]) - 0.5;
    __block BOOL page = NO;
    NSView *besideSidebar = DPFindView(corner.window.contentView, ^BOOL(NSView *view) {
        if (!DPIsKind(view, DPDiaContentContainer) || view.hiddenOrHasHiddenAncestor) return NO;
        page = YES;
        return NSMinX([view convertRect:view.bounds toView:nil]) >= edge;
    });
    return page && !besideSidebar;
}

static NSView *DPLightsIn(NSView *header) {
    return DPFindView(header, ^BOOL(NSView *view) { return DPIsLights(view); });
}

static void DPSetLightsHidden(NSView *lights, BOOL hidden) {
    if (lights.hidden == hidden) return;
    DPWriting = YES;
    lights.hidden = hidden;
    DPWriting = NO;
}

// Holds the lights at `hidden`, or hands back Dia's own value. A hidden view keeps its place in a row that doesn't detach
// hidden views, so hiding the corner's lights leaves its toggle, and the toolbar's space for it, where Dia put them.
static void DPHoldLights(NSView *lights, BOOL hold, BOOL hidden) {
    NSStackView *row = [lights.superview isKindOfClass:NSStackView.class] ? (NSStackView *)lights.superview : nil;
    NSNumber *dia = DPGet(lights, &DPDiaHiddenKey);
    if (!hold) {
        if (!dia) return;
        [DPHeld removeObject:lights];
        DPSet(lights, &DPHeldHiddenKey, nil);
        DPSet(lights, &DPDiaHiddenKey, nil);
        DPSetLightsHidden(lights, dia.boolValue);
        NSNumber *detaches = DPGet(row, &DPDiaDetachesKey);
        if (detaches) {
            row.detachesHiddenViews = detaches.boolValue;
            DPSet(row, &DPDiaDetachesKey, nil);
        }
        lights.superview.needsLayout = YES;
        return;
    }
    if (!dia) DPSet(lights, &DPDiaHiddenKey, @(lights.hidden));
    DPSet(lights, &DPHeldHiddenKey, @(hidden));
    if (!DPHeld) DPHeld = [NSHashTable weakObjectsHashTable];
    [DPHeld addObject:lights];
    if (hidden && row.detachesHiddenViews && [row.views containsObject:lights]) {
        DPSet(row, &DPDiaDetachesKey, @YES);
        row.detachesHiddenViews = NO;
    }
    DPSetLightsHidden(lights, hidden);
}

static void DPSidebarHeader_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPSidebarHeader_layout, self);
    if (!DPBusy()) return;
    NSView *lights = DPGet(self, &DPHeaderLightsKey) ?: DPLightsIn(self);
    if (!lights || (!DPWindowControlsInSidebar.on && !DPGet(lights, &DPDiaHiddenKey))) return;
    if (!DPHeaders) DPHeaders = [NSHashTable weakObjectsHashTable];
    [DPHeaders addObject:self];
    BOOL active = DPControlsInSidebar(self.window) && !self.hiddenOrHasHiddenAncestor;
    if (DPIsCornerHeader(self)) DPHoldLights(lights, active && DPSidebarClosed(self), YES);
    else DPHoldLights(lights, active && DPInFloatingSidebar(self), NO);
    DPSet(self, &DPHeaderLightsKey, DPGet(lights, &DPDiaHiddenKey) ? lights : nil);
}

static void DPTrafficLights_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    NSNumber *held = DPWriting ? nil : DPGet(self, &DPHeldHiddenKey);
    if (held) {
        DPSet(self, &DPDiaHiddenKey, @(hidden));
        hidden = held.boolValue;
    }
    DPCallOriginal(DPTrafficLights_setHidden, self, hidden);
}

static void DPRelayoutHeaders(NSWindow *window) {
    for (NSView *header in DPHeaders.allObjects)
        if (!window || header.window == window) header.needsLayout = YES;
}

// Opening or closing the sidebar moves the page's left edge, and Dia doesn't lay the corner header out again for it.
static void DPContainer_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    CGFloat wasX = NSMinX(self.frame);
    DPCallOriginal(DPContainer_setFrame, self, frame);
    if (DPBusy() && fabs(wasX - NSMinX(self.frame)) >= 0.5) DPRelayoutHeaders(self.window);
}

// The sidebar's header moves into the floating sidebar when Dia shows it over the page.
static void DPFloatingSidebar_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPFloatingSidebar_layout, self);
    if (!DPWindowControlsInSidebar.on) return;
    DPFindView(self, ^BOOL(NSView *view) {
        if (DPIsKind(view, DPDiaSidebarHeader)) view.needsLayout = YES;
        return NO;
    });
}

static void DPInstallWindowControlsInSidebar(void) {
    DPHook(DPDiaSidebarHeader, @selector(layout), (IMP)DPSidebarHeader_layout);
    DPHook(DPDiaTrafficLights, @selector(setHidden:), (IMP)DPTrafficLights_setHidden);
    DPHook(DPDiaContentContainer, @selector(setFrame:), (IMP)DPContainer_setFrame);
    DPHook(DPDiaFloatingSidebar, @selector(layout), (IMP)DPFloatingSidebar_layout);
}

static void DPApplyWindowControlsInSidebar(DPPatch *patch) {
    for (NSView *header in DPFindViews(DPDiaSidebarHeader)) header.needsLayout = YES;
}

static NSString *DPVerifyWindowControlsInSidebar(DPPatch *patch) {
    for (NSView *header in DPFindViews(DPDiaSidebarHeader)) {
        NSView *lights = DPLightsIn(header);
        if (!lights) continue;
        BOOL held = DPGet(lights, &DPDiaHiddenKey) != nil;
        if (!patch->on) {
            if (held) return @"window control state left after turning off";
            continue;
        }
        if (header.hiddenOrHasHiddenAncestor || !DPControlsInSidebar(header.window)) continue;
        if (DPIsCornerHeader(header)) {
            if (DPSidebarClosed(header)) {
                if (!lights.hiddenOrHasHiddenAncestor) return @"window controls still show in the toolbar";
            } else if (held || lights.hidden) {
                return @"window controls changed while the sidebar is open";
            }
        } else if (DPInFloatingSidebar(header)) {
            if (lights.hidden) return @"window controls are hidden in the floating sidebar";
        } else if (held) {
            return @"window controls changed while the sidebar is open";
        }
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
