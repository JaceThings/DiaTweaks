#import "StdPatch/StdPatch.h"
#import "Patches/HideToolbar/HideToolbar.h"
#import "CornerGap.h"

extern DPPatch DPWindowControlsInSidebar, DPHideTrafficLights;
static char DPNavFrameKey;
static NSHashTable<NSView *> *DPShifted;

BOOL DPIsCornerHeader(NSView *header) { return DPIsKind(header.superview, DPDiaSidebarCorner); }

// The sidebar is closed when the page reaches under the corner header; while it's open the page starts at the sidebar's edge.
BOOL DPSidebarClosed(NSView *corner) {
    if (!corner.window) return NO;
    CGFloat edge = NSMaxX([corner convertRect:corner.bounds toView:nil]) - 0.5;
    __block BOOL page = NO;
    NSView *besideSidebar = DPFindView(corner.window.contentView, ^BOOL(NSView *view) {
        if (!DPIsKind(view, DPDiaContentContainer) || view.hiddenOrHasHiddenAncestor) return NO;
        page = YES;
        return NSMinX([view convertRect:view.bounds toView:nil]) >= edge;
    });
    return page && !besideSidebar;
}

static NSView *DPWindowRoot(NSWindow *window) { return window.contentView.superview ?: window.contentView; }

// Dia's hover reveal shows the closed sidebar floating over the page, with its own header.
BOOL DPSidebarFloating(NSWindow *window) {
    return window && DPFindView(DPWindowRoot(window), ^BOOL(NSView *view) {
               if (!DPIsKind(view, DPDiaSidebarHeader) || DPIsCornerHeader(view) || view.hiddenOrHasHiddenAncestor) return NO;
               for (NSView *v = view.superview; v; v = v.superview)
                   if (DPIsKind(v, DPDiaFloatingSidebar)) return YES;
               return NO;
           }) != nil;
}

static NSView *DPCornerHeaderIn(NSWindow *window) {
    return window ? DPFindView(DPWindowRoot(window), ^BOOL(NSView *view) {
        return DPIsKind(view, DPDiaSidebarHeader) && DPIsCornerHeader(view) && !view.hiddenOrHasHiddenAncestor;
    })
                  : nil;
}

static NSStackView *DPRowIn(NSView *header) {
    for (NSView *sub in header.subviews)
        if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

// Detached views stay in the row's views, so the lights are found even while out of the row.
static NSView *DPLightsOf(NSStackView *row) {
    for (NSView *view in row.views)
        if (DPIsKind(view, DPDiaTrafficLights)) return view;
    return nil;
}

// How far the toolbar's leading group moves left: the lights' share of the corner, once they've left its row.
static CGFloat DPGapFor(NSWindow *window) {
    if (!window || (window.styleMask & NSWindowStyleMaskFullScreen) || DPTabsAtTop(window)) return 0;
    if (!DPWindowControlsInSidebar.on && !DPHideTrafficLights.on) return 0;
    NSView *header = DPCornerHeaderIn(window);
    if (!header || !DPSidebarClosed(header) || DPSidebarFloating(window)) return 0;
    NSStackView *row = DPRowIn(header);
    NSView *lights = DPLightsOf(row);
    BOOL shown = lights && lights.superview == row && !lights.hidden && [row visibilityPriorityForView:lights] != NSStackViewVisibilityPriorityNotVisible;
    if (!lights || shown) return 0;
    CGFloat width = NSWidth(lights.frame) > 0 ? NSWidth(lights.frame) : lights.fittingSize.width;
    CGFloat spacing = [row customSpacingAfterView:lights];
    if (spacing == NSStackViewSpacingUseDefault) spacing = row.spacing;
    return MAX(0, width + spacing);
}

static NSView *DPTitleIn(NSView *bar) {
    return DPFindView(bar, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaAddressField); });
}

static NSRect DPNavDiaFrame(NSView *view) { return [DPDiaValue(view, &DPNavFrameKey, @(view.frame)) rectValue]; }

static void DPPlace(NSView *view, NSRect dia, NSRect ours) {
    DPOverride(view, &DPNavFrameKey, @(dia), @(ours));
    if (!DPShifted) DPShifted = [NSHashTable weakObjectsHashTable];
    [DPShifted addObject:view];
    if (!NSEqualRects(view.frame, ours)) view.frame = ours;
}

static void DPRestore(NSView *view) {
    if (!DPGet(view, &DPNavFrameKey)) return;
    NSRect dia = DPNavDiaFrame(view);
    DPSet(view, &DPNavFrameKey, nil);
    [DPShifted removeObject:view];
    if (!NSEqualRects(view.frame, dia)) view.frame = dia;
}

// Dia places the toolbar's buttons from a leading width it measured once, with the lights in it. After each of its layout
// passes, the group before the title moves left by the lights' share and the title widens into it, measured from the frames
// Dia just set, so passes never add up. Its right edge and everything after it stay where Dia put them.
static void DPLayoutLeadingGroup(NSView *bar) {
    NSView *title = DPTitleIn(bar), *content = title.superview;
    if (!content) return;
    CGFloat gap = DPGapFor(bar.window);
    NSRect titleDia = DPNavDiaFrame(title);
    NSMutableArray<NSView *> *group = [NSMutableArray array];
    CGFloat leftmost = CGFLOAT_MAX;
    for (NSView *sub in content.subviews) {
        if (sub == title) continue;
        NSRect dia = DPNavDiaFrame(sub);
        if (gap > 0 && !sub.hidden && NSWidth(dia) > 0 && NSMaxX(dia) <= NSMinX(titleDia) + 0.5) {
            [group addObject:sub];
            leftmost = MIN(leftmost, NSMinX(dia));
        } else {
            DPRestore(sub);
        }
    }
    if (group.count) gap = MIN(gap, leftmost);
    if (gap <= 0 || !group.count) {
        for (NSView *sub in group) DPRestore(sub);
        return DPRestore(title);
    }
    for (NSView *sub in group) DPPlace(sub, DPNavDiaFrame(sub), NSOffsetRect(DPNavDiaFrame(sub), -gap, 0));
    NSRect wider = titleDia;
    wider.origin.x -= gap;
    wider.size.width += gap;
    DPPlace(title, titleDia, wider);
}

static void DPToolbarController_viewWillLayout(NSViewController *self, SEL _cmd) {
    DPCallOriginal(DPToolbarController_viewWillLayout, self);
    if (!DPWindowControlsInSidebar.on && !DPHideTrafficLights.on && !DPShifted.count) return;
    if (self.viewLoaded) DPLayoutLeadingGroup(self.view);
}

void DPRelayoutToolbars(void) {
    for (NSView *bar in DPFindViews(DPDiaToolbar)) bar.needsLayout = YES;
}

void DPRelayoutCorner(NSView *header) {
    NSView *corner = header.superview;
    corner.superview.needsLayout = YES;
    corner.needsLayout = header.needsLayout = YES;
    for (NSView *bar in DPFindViews(DPDiaToolbar))
        if (bar.window == header.window) bar.needsLayout = YES;
}

// The floating sidebar coming and going decides whether the toolbar closes up.
static void DPFloatingSidebar_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPFloatingSidebar_layout, self);
    if (!DPWindowControlsInSidebar.on && !DPHideTrafficLights.on && !DPShifted.count) return;
    for (NSView *bar in DPFindViews(DPDiaToolbar))
        if (bar.window == self.window) bar.needsLayout = YES;
}

void DPInstallCornerGap(void) {
    DPHook(DPDiaToolbarController, @selector(viewWillLayout), (IMP)DPToolbarController_viewWillLayout);
    DPHook(DPDiaFloatingSidebar, @selector(layout), (IMP)DPFloatingSidebar_layout);
}

// While the sidebar is closed without lights in the corner, the leading group and the title's left edge sit the lights' share
// left of where Dia put them; otherwise everything is where Dia put it.
NSString *DPVerifyCornerGap(void) {
    for (NSView *bar in DPFindViews(DPDiaToolbar)) {
        if (bar.hiddenOrHasHiddenAncestor) continue;
        NSView *title = DPTitleIn(bar), *content = title.superview;
        if (!content) continue;
        CGFloat gap = DPGapFor(bar.window);
        NSRect titleDia = DPNavDiaFrame(title);
        BOOL moved = NO;
        for (NSView *sub in content.subviews) {
            NSRect dia = DPNavDiaFrame(sub);
            BOOL leading = sub != title && !sub.hidden && NSWidth(dia) > 0 && NSMaxX(dia) <= NSMinX(titleDia) + 0.5;
            CGFloat expected = NSMinX(dia) - (gap > 0 && (leading || sub == title) ? MIN(gap, NSMinX(dia)) : 0);
            if (sub == title && gap > 0) expected = NSMinX(dia) - gap;
            if (fabs(NSMinX(sub.frame) - expected) > 0.5) moved = YES;
        }
        if (moved) return gap > 0 ? @"the toolbar keeps the window controls' space" : @"toolbar buttons moved";
    }
    return nil;
}
