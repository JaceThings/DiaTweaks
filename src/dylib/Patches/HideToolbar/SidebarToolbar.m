#import "SidebarToolbar.h"
#import "SidebarToolbarSpace.h"
#import "Patches/CommandBar/CommandBarOverlay.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"
#import "Patches/DestinationToggleEngineName/DestinationToggleEngineName.h"

const CGFloat DPSidebarRowHeight = 34, DPSidebarTileGap = 6, DPSidebarTileRadius = 10;

NSString *DPSidebarToolbarHost(NSString *urlString) {
    NSURLComponents *url = urlString.length ? [NSURLComponents componentsWithString:urlString] : nil;
    if ([url.scheme isEqualToString:@"file"]) return url.path.lastPathComponent.length ? url.path.lastPathComponent : nil;
    // NSURLComponents decodes an IDN host (xn--…) into its Unicode form; NSURL doesn't.
    NSString *host = url.host;
    if ([host hasPrefix:@"www."]) host = [host substringFromIndex:4];
    if (!host.length) return nil;
    return url.port ? [host stringByAppendingFormat:@":%@", url.port] : host;
}

// patch->on doesn't account for the parent, so Hide Toolbar has to be on and usable too.
static BOOL DPUsable(void) { return DPToolbarInSidebar.on && DPHideToolbar.on && !DPHideToolbar.unavailable; }

BOOL DPSidebarToolbarWants(NSView *container, BOOL closedWalk) {
    if (!DPUsable() || !container.window || container.hiddenOrHasHiddenAncestor || !DPSubview(container, DPDiaSidebarFooter)) return NO;
    return DPInFloatingSidebar(container) || !closedWalk || !DPSidebarClosed(container);
}

// The floating sidebar is out of sight once it has slid past the window's edge; it keeps the row, but Hide Toolbar may reveal.
static BOOL DPInSight(NSView *container) {
    return !DPInFloatingSidebar(container) || NSMaxX([container convertRect:container.bounds toView:nil]) > 1;
}

BOOL DPSidebarToolbarShowing(NSWindow *window) {
    if (!DPUsable() || !window) return NO;
    for (NSView *container in DPSidebarToolbarNoted())
        if (container.window == window && DPSidebarToolbarHolds(container) && DPInSight(container)) return YES;
    return NO;
}

// Hide Toolbar reads DPSidebarToolbarShowing only while a pane lays out, so a window where it changed has its panes laid out again:
// once, on a later turn, never inside the pass that changed it. The windows last seen showing are the state; nothing else is kept.
static NSHashTable<NSWindow *> *DPShowingWindows;
static BOOL DPPanesOwed;

void DPSidebarToolbarNoteShowing(NSWindow *window) {
    if (!DPShowingWindows) DPShowingWindows = [NSHashTable weakObjectsHashTable];
    BOOL changed = NO;
    if (window && DPSidebarToolbarShowing(window) != [DPShowingWindows containsObject:window]) {
        changed = YES;
        if ([DPShowingWindows containsObject:window]) [DPShowingWindows removeObject:window];
        else [DPShowingWindows addObject:window];
    }
    for (NSWindow *other in DPShowingWindows.allObjects)  // A container that left its window took the row with it.
        if (!DPSidebarToolbarShowing(other)) [DPShowingWindows removeObject:other], changed = YES;
    if (!changed || DPPanesOwed || DPSidebarRedockPending()) return;  // A redock to come lays every pane out.
    DPPanesOwed = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        DPPanesOwed = NO;
        if (!DPSidebarRedockPending()) DPRelayoutPanes();
    });
}

NSView *DPSidebarContainer(NSWindow *window) {
    return window ? DPFindView(window.contentView, ^BOOL(NSView *view) {
        return DPIsKind(view, DPDiaSidebarContainerRoot) && DPSidebarToolbarWants(view, YES);
    }) : nil;
}

static void DPApplySidebarToolbar(DPPatch *patch) {
    for (NSWindow *window in NSApp.windows) DPSidebarToolbarSync(window);
    DPRelayoutPanes();
}

static NSFont *DPSidebarFieldTextFont(NSWindow *window) {
    DPSidebarFieldView *field = (DPSidebarFieldView *)DPSidebarField(window);
    return [field isKindOfClass:DPSidebarFieldView.class] ? field.label.font : nil;
}

static void DPInstallSidebarToolbar(void) {
    DPToolbarHostedHook = DPSidebarToolbarShowing;
    DPToolbarSidebarSyncHook = DPSidebarToolbarSyncAll;
    DPCardRadius = DPSidebarStandardRadius;  // And takes the sidebar's corners.
    DPCardFieldRect = DPSidebarFieldWindowRect;  // A click on the field opens Command Bar's card over it,
    DPCardURL = DPSidebarToolbarURL;              // on the address and icon of the tab it shows.
    DPCardFavicon = DPSidebarFieldFavicon;
    DPCardSearchTemplate = DPEngineURLForWindow;
    DPCardTextFont = DPSidebarFieldTextFont;      // Its text in the field's size.
    DPInstallSidebarToolbarURL();  // The active page and the site panel's trackers: hooked here, never at load.
    DPInstallSidebarToolbarLayout();
    DPInstallSidebarHeaderHooks();
    DPInstallSidebarDownloads();
    DPInstallSidebarSpace();
    DPInstallSidebarPinned();
}

DP_PATCH(DPToolbarInSidebar) {
    .key = @"toolbarInSidebar",
    .order = 42,
    .title = @"Toolbar in Sidebar",
    .detail = @"Show back, forward, reload and the address at the top of the sidebar while the toolbar is hidden. Pinned "
              @"extensions show beside the address, Downloads moves to the footer and the space’s name moves under your pinned "
              @"tabs. ⚙︎ opens site settings. Needs tabs in the sidebar.",
    .symbol = @"sidebar.squares.left",
    .tint = @"systemIndigoColor",
    .requires = @"hideToolbar",
    .section = @"While It’s Hidden",
    .classes = DPClasses(DPDiaSidebarContainerRoot, DPDiaSidebarHeader, DPDiaToolbar, DPDiaToolbarController, DPDiaAddressField,
                         DPDiaPinnedExtensionsView),
    .install = DPInstallSidebarToolbar,
    .apply = DPApplySidebarToolbar,
    .verify = DPVerifySidebarToolbar,
};

// Clicking the address opens Command Bar's card over it.
DP_TURNS_ON(DPToolbarInSidebarNeeds, @"toolbarInSidebar", @"commandBar");
