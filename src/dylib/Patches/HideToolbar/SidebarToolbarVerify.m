#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"
#import "StdPatch/HoverShield.h"

// Everything is looked up with DPFindViews, not through our own state or hooks, so a restore that never ran shows as a failure.
static NSUInteger DPCountIn(NSWindow *window, const char *className) {
    NSUInteger count = 0;
    for (NSView *view in DPFindViews(className)) count += view.window == window;
    return count;
}

static BOOL DPInside(NSView *view, const char *className) {
    for (NSView *up = view.superview; up; up = up.superview) if (DPIsKind(up, className)) return YES;
    return NO;
}

static BOOL DPVerifyInPeek(NSView *view) { return DPInside(view, DPPeekHostViewName()); }

// Off, tabs at the top or no sidebar: none of our views, and every Dia view we move back where Dia keeps it.
static NSString *DPVerifyGivenBack(NSWindow *window) {
    for (NSString *ours in @[@"DPSidebarFieldView", @"DPSidebarNavView", @"DPSpaceNameRow", @"DPPinnedNativeHost"])
        if (DPCountIn(window, ours.UTF8String)) return [ours stringByAppendingString:@" is left in the sidebar"];
    for (NSView *bar in DPFindViews(DPDiaToolbar))
        for (NSControl *control in bar.window == window ? DPNavControlsOf(bar.nextResponder) : nil)
            if (![control isDescendantOf:bar]) return @"Dia's back, forward or reload isn't back in its toolbar";
    for (NSView *pinned in DPFindViews(DPDiaPinnedExtensionsView))
        if (pinned.window == window && !DPInside(pinned, DPDiaToolbar)) return @"Dia's pinned extensions aren't back in its toolbar";
    for (NSView *downloads in DPFindViews(DPDiaDownloadsButton))
        if (downloads.window == window && DPInside(downloads, DPDiaSidebarFooter)) return @"Downloads is still in the sidebar footer";
    for (NSView *header in DPFindViews(DPDiaSidebarHeader)) {
        NSStackView *row = header.window == window ? DPHeaderRow(header) : nil;
        for (NSView *item in [row.views arrayByAddingObjectsFromArray:row.detachedViews])
            if (DPIsKind(item, DPDiaProfileIndicatorWrapper) && [row visibilityPriorityForView:item] == NSStackViewVisibilityPriorityNotVisible)
                return @"the profile indicator is still hidden";
        NSArray<NSView *> *leading = DPInFloatingSidebar(header) ? [row viewsInGravity:NSStackViewGravityLeading] : nil;
        NSView *toggle = DPSidebarToggleOf(header);
        for (NSUInteger i = 0; i + 1 < leading.count; i++)
            if (DPIsKind(leading[i], DPDiaTrafficLights) && DPSidebarIsToggle(leading[i + 1], toggle)
                && [row customSpacingAfterView:leading[i]] == DPSidebarToggleGap)
                return @"the floating sidebar's toggle is still after the lights";
    }
    for (NSView *container in DPFindViews(DPDiaSidebarContainerRoot)) {
        NSView *tab = container.window == window ? DPSidebarTabArea(container) : nil;
        if (tab && NSMinY(tab.frame) >= DPSidebarFieldTop(container) + DPSidebarRowHeight - 0.5) return @"the tab area is still moved down";
    }
    // The site card's window: Dia's tab hover card carrying ours (tagged for HoverShield), or our fallback panel. Dia's own hover
    // cards for its tabs aren't tagged.
    Class card = objc_getClass("DPSitePanelWindow");
    for (NSWindow *child in window.childWindows)
        if (child.visible && ((card && [child isKindOfClass:card]) || DPHoverShieldIsOwnCard(child))) return @"the site card is still open";
    return nil;
}

// Showing: one field and one nav group; a main pane's own controls in the group and none of Peek's; Dia's pinned view, wherever
// it is out of the toolbar, in our host.
static NSString *DPVerifyShown(NSWindow *window, NSView *container) {
    NSUInteger fields = DPCountIn(window, "DPSidebarFieldView"), navs = DPCountIn(window, "DPSidebarNavView");
    if (fields != 1) return [NSString stringWithFormat:@"%lu address fields in the sidebar, expected one", (unsigned long)fields];
    if (navs != 1) return @"no back, forward and reload group in the sidebar";
    BOOL controls = NO, moved = NO;
    for (NSView *bar in DPFindViews(DPDiaToolbar)) {
        NSArray<NSControl *> *own = bar.window == window ? DPNavControlsOf(bar.nextResponder) : nil;
        BOOL in = own && DPIsKind(own[0].superview, "DPSidebarNavView");
        if (in && DPVerifyInPeek(bar)) return @"Peek's back, forward and reload are in the sidebar";
        controls |= own != nil && !DPVerifyInPeek(bar);
        moved |= in;
    }
    BOOL split = DPWindowSplit(window);  // Then each pane's toolbar shows, with its own controls.
    if (split && moved) return @"a split pane's back, forward and reload are in the sidebar";
    if (controls && !moved && !split && NSWidth(container.bounds) >= 200) return @"Dia's back, forward and reload aren't in the sidebar";
    for (NSView *pinned in DPFindViews(DPDiaPinnedExtensionsView))
        if (pinned.window == window && !DPInside(pinned, DPDiaToolbar) && !DPIsKind(pinned.superview, "DPPinnedNativeHost"))
            return @"Dia's pinned extensions are neither in its toolbar nor in the sidebar";
    return nil;
}

NSString *DPVerifySidebarToolbar(DPPatch *patch) {
    for (NSWindow *window in NSApp.windows) {
        if (!window.isVisible) continue;
        NSView *container = patch->on ? DPSidebarContainer(window) : nil;
        if (container && !DPSidebarToolbarLaidOut(container)) continue;  // Mid-move: the row catches up at the next layout.
        NSString *problem = container ? DPVerifyShown(window, container) : DPVerifyGivenBack(window);
        if (problem) return problem;
    }
    return nil;
}
