#import "CompactAddressBar.h"
#import "Patches/CommandBar/CommandBarOverlay.h"

static id DPCABKeys;
static __weak NSMenuItem *DPCABAddressItem;
static BOOL DPCABReconcileQueued;

BOOL DPCompactDismissAddress(NSWindow *window, BOOL repeated) {
    if (!DPCompactEnabled(window) || window.attachedSheet) return NO;
    NSResponder *responder = window.firstResponder;
    if (![responder isKindOfClass:NSTextView.class]) return NO;
    BOOL commandBar = NO;
    for (NSView *view = (NSView *)responder; view; view = view.superview) {
        if (DPIsKind(view, DPDiaNewTabPage) || DPIsKind(view, "DPCommandBarOverlay")) return NO;
        if (DPIsKind(view, DPDiaCommandBar)) commandBar = YES;
        if (!DPIsKind(view, DPDiaPopover)) continue;
        if (!commandBar || DPIsFloatingChat(view)) return NO;
        if (!repeated) [(NSTextView *)responder doCommandBySelector:@selector(cancelOperation:)];
        return YES;
    }
    return NO;
}

static NSMenuItem *DPCABShortcut(void) {
    NSMenu *root = DPCABAddressItem.menu;
    while (root.supermenu) root = root.supermenu;
    if (!DPCABAddressItem || root != NSApp.mainMenu || ![DPCABAddressItem.title isEqual:@"Open Command Bar"])
        DPCABAddressItem = DPMenuItemTitled(NSApp.mainMenu, @"Open Command Bar");
    return DPCABAddressItem;
}

static void DPCABBar_willMoveToWindow(NSView *self, SEL _cmd, NSWindow *window) {
    if (window != self.window) DPCABDetach(DPGet(self, &DPCABToolbarKey));
    DPCallOriginal(DPCABBar_willMoveToWindow, self, window);
}

static void DPCABBar_willMoveToSuperview(NSView *self, SEL _cmd, NSView *parent) {
    if (parent != self.superview) DPCABDetach(DPGet(self, &DPCABToolbarKey));
    DPCallOriginal(DPCABBar_willMoveToSuperview, self, parent);
}

// Both layout passes use the original height to calculate native padding.
static DPCABToolbar *DPCABBeginLayout(NSView *bar) {
    DPCABToolbar *state = DPGet(bar, &DPCABToolbarKey);
    if (!state.active || state.applying) return nil;
    state.applying = YES;
    bar.frame = DPCompactOriginalFrame(bar);
    if (state.content.superview == bar) state.content.frame = bar.bounds;
    return state;
}

static void DPCABPane_layout(NSView *self, SEL _cmd) {
    DPCABToolbar *state = DPCABBeginLayout(DPSubview(self, DPDiaToolbar));
    DPCallOriginal(DPCABPane_layout, self);
    state.applying = NO;
    NSView *bar = DPSubview(self, DPDiaToolbar);
    if (bar) DPCABRoute(bar);
}

static void DPCABBar_layout(NSView *self, SEL _cmd) {
    DPCABToolbar *state = DPCABBeginLayout(self);
    DPCallOriginal(DPCABBar_layout, self);
    state.applying = NO;
    DPCABRoute(self);
}

static DPCABToolbar *DPCABParentToolbar(NSView *control) {
    for (NSView *view = control.superview; view; view = view.superview) {
        DPCABToolbar *state = DPGet(view, &DPCABToolbarKey);
        if (state) return state;
    }
    return nil;
}

static void DPCABControl_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABControl_layout, self);
    if (!DPCompactAddressBar.on) return;
    DPCABToolbar *state = DPCABParentToolbar(self);
    if (state.active && !state.applying) DPCABRoute(state.bar);
}

static void DPCABHoverable_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    BOOL was = self.hidden;
    DPCallOriginal(DPCABHoverable_setHidden, self, hidden);
    if (!DPCompactAddressBar.on || was == hidden) return;
    DPCABToolbar *state = DPGet(self.superview, &DPCABToolbarKey);
    if (state.active && !state.applying) DPCABRoute(state.bar);
}

static void DPCABCapsule_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABCapsule_layout, self);
    if (!DPCompactAddressBar.on) return;
    DPCABToolbar *state = DPCABParentToolbar(self);
    if (state.active) DPCompactCapsuleLayout(state.pane, self);
}

static void DPCABLayoutChanged(NSView *self, SEL _cmd, NSWindow *window) {
    DPCallOriginal(DPCABLayoutChanged, self, window);
    if (!DPCompactAddressBar.on) return;
    DPCABWindowFor(self.window).known = NO;
    DPCABWindowFor(window).known = NO;
    // Reconcile surviving windows without retaining the one being torn down.
    if (DPCABReconcileQueued) return;
    DPCABReconcileQueued = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        DPCABReconcileQueued = NO;
        for (NSWindow *target in NSApp.windows) DPCABWindowFor(target).known = NO;
        for (NSView *bar in DPCABBars.allObjects) if (bar.window) DPCABRoute(bar);
        DPCompactUpdateEditors();
        for (NSWindow *target in NSApp.windows)
            if (DPCompactEnabled(target)) target.contentView.needsLayout = YES;
    });
}

static void DPCABApply(DPPatch *patch) {
    DPSyncMonitor(&DPCABKeys, DPCompactAddressBar.on, NSEventMaskKeyDown, ^NSEvent *(NSEvent *event) {
        NSEventModifierFlags mask = NSEventModifierFlagCommand | NSEventModifierFlagShift | NSEventModifierFlagControl | NSEventModifierFlagOption;
        if (!DPCompactAddressBar.on || DPCompactAddressBar.unavailable || !(event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption))) return event;
        NSMenuItem *item = DPCABShortcut();
        if (!item.keyEquivalent.length || (event.modifierFlags & mask) != item.keyEquivalentModifierMask
            || [event.charactersIgnoringModifiers caseInsensitiveCompare:item.keyEquivalent] != NSOrderedSame) return event;
        return DPCompactDismissAddress(event.window, event.isARepeat) ? nil : event;
    });
    for (NSWindow *window in NSApp.windows) DPCABWindowFor(window).known = NO;
    for (NSView *bar in DPFindAllViews(DPDiaToolbar)) DPCABRoute(bar);
    for (NSView *header in DPFindAllViews(DPDiaSidebarHeader)) header.needsLayout = YES;
    DPCompactUpdateEditors();
    for (NSWindow *window in NSApp.windows) window.contentView.needsLayout = YES;
}

static void DPCABRespectHiddenToolbar(void) {
    if (DPHideToolbar.on && DPCompactAddressBar.on && !DPTesting) DPSetPatch(&DPCompactAddressBar, NO, YES);
}

static void DPCABInstall(void) {
    DPCABBars = [NSHashTable weakObjectsHashTable];
    DPInstallCompactHeader();
    [NSNotificationCenter.defaultCenter addObserverForName:DPPatchesDidChangeNotification object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *note) {
        DPCABRespectHiddenToolbar();
    }];
    DPInstallCompactField();
    DPInstallCompactEditor();
    DPHook(DPDiaPinnedExtensions, @selector(layout), (IMP)DPCABControl_layout);
    DPHook(DPDiaHoverableControl, @selector(layout), (IMP)DPCABControl_layout);
    DPHook(DPDiaHoverableControl, @selector(setHidden:), (IMP)DPCABHoverable_setHidden);
    DPHook(DPDiaTouchTransparent, @selector(layout), (IMP)DPCABControl_layout);
    DPHook(DPDiaCapsuleButton, @selector(layout), (IMP)DPCABCapsule_layout);
    DPHook(DPDiaContentPane, @selector(layout), (IMP)DPCABPane_layout);
    DPHook(DPDiaToolbar, @selector(layout), (IMP)DPCABBar_layout);
    DPHook(DPDiaToolbar, @selector(viewWillMoveToWindow:), (IMP)DPCABBar_willMoveToWindow);
    DPHook(DPDiaToolbar, @selector(viewWillMoveToSuperview:), (IMP)DPCABBar_willMoveToSuperview);
    DPHook(DPDiaSidebarContainerRoot, @selector(viewWillMoveToWindow:), (IMP)DPCABLayoutChanged);
    DPHook(DPDiaSidebarFooter, @selector(viewWillMoveToWindow:), (IMP)DPCABLayoutChanged);
    DPHook(DPDiaTabStrip, @selector(viewWillMoveToWindow:), (IMP)DPCABLayoutChanged);
    DPCABRespectHiddenToolbar();
    if (DPCompactAddressBar.on) DPCABApply(&DPCompactAddressBar);
}

static NSString *DPCABVerify(DPPatch *patch) {
    for (NSView *bar in DPFindViews(DPDiaToolbar)) {
        DPCABToolbar *state = DPGet(bar, &DPCABToolbarKey);
        if (!DPCompactEnabled(bar.window)) {
            if (state.active) return @"compact state remained active";
            if (!DPHideToolbar.on && DPHideToolbar.progress <= 0 && !bar.hiddenOrHasHiddenAncestor && NSHeight(bar.frame) < 38)
                return @"toolbar did not restore native height";
            continue;
        }
        if (fabs(NSHeight(bar.frame) - 32) > 0.5) return @"toolbar has not compacted";
        if (!DPFindView(bar, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaAddressField); })) return @"native address field is missing";
    }
    return nil;
}

DP_PATCH(DPCompactAddressBar) {
    .key = @"compactAddressBar", .order = 47,
    .title = @"Compact Toolbar for Vertical Tabs",
    .detail = @"Center the address in a slimmer toolbar with Dia’s native hover controls. Press ⌘L again to close the address editor. Horizontal tabs keep Dia’s normal toolbar.",
    .symbol = @"rectangle.compress.vertical", .tint = @"systemIndigoColor", .section = @"Toolbar",
    .coveredBy = @"hideToolbar",
    .classes = DPClasses(DPDiaToolbar, DPDiaAddressField, DPDiaSidebarContainerRoot, DPDiaContentPane, DPDiaAssistantBarTitle),
    .installLate = YES, .install = DPCABInstall, .apply = DPCABApply, .verify = DPCABVerify,
};
