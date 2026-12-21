#import "AddressPill.h"
#import "Patches/CommandBar/CommandBarOverlay.h"

extern DPPatch DPSidebarAddress;

enum { DPPillHeight = 34, DPPillInset = 5, DPPillTop = 4, DPPillBottom = 8, DPReservedHeight = DPPillHeight + DPPillTop + DPPillBottom };
static NSHashTable<NSView *> *DPSidebarHosts;
static NSTimer *DPAddressTimer;
static char DPPillKey, DPBodyKey, DPBodyFrameKey;

static NSRect DPBodyFrame(NSView *body) {
    if (!body) return NSZeroRect;
    NSRect frame = body.frame;
    NSNumber *shiftedTop = DPGet(body, &DPBodyFrameKey);
    // Footer tweaks can resize the tab list from the bottom while the pill is attached.
    if (shiftedTop && NSMinY(frame) == shiftedTop.doubleValue) {
        frame.origin.y -= DPReservedHeight;
        frame.size.height += DPReservedHeight;
    }
    return frame;
}

static NSView *DPSidebarBody(NSView *sidebar) {
    NSView *header = DPSubview(sidebar, DPDiaSidebarHeader);
    NSView *footer = DPSubview(sidebar, DPDiaSidebarFooter);
    if (!sidebar.isFlipped || !header || !footer) return nil;
    NSView *body = nil;
    CGFloat headerEnd = NSMaxY(header.frame), tallest = 0;
    for (NSView *child in sidebar.subviews) {
        if (child == header || child == footer || child.hidden || child == DPGet(sidebar, &DPPillKey)) continue;
        NSRect frame = DPBodyFrame(child);
        if (fabs(NSMinY(frame) - headerEnd) <= 1 && NSHeight(frame) > tallest) {
            body = child;
            tallest = NSHeight(frame);
        }
    }
    return body;
}

static void DPRestoreBody(NSView *body) {
    if (!DPGet(body, &DPBodyFrameKey)) return;
    NSRect frame = DPBodyFrame(body);
    DPSet(body, &DPBodyFrameKey, nil);
    if (!NSEqualRects(body.frame, frame)) body.frame = frame;
}

static void DPLayoutSidebarAddress(NSView *sidebar) {
    DPSidebarAddressRow *pill = DPGet(sidebar, &DPPillKey);
    NSView *body = DPSidebarAddress.on && sidebar.window ? DPSidebarBody(sidebar) : nil;
    NSView *previous = [(NSHashTable *)DPGet(sidebar, &DPBodyKey) anyObject];
    if (previous != body) {
        DPRestoreBody(previous);
        NSHashTable *reference = body ? [NSHashTable weakObjectsHashTable] : nil;
        if (body) [reference addObject:body];
        DPSet(sidebar, &DPBodyKey, reference);
    }

    NSRect base = DPBodyFrame(body);
    if (!body || NSHeight(base) <= DPReservedHeight || NSWidth(base) <= 2 * DPPillInset) {
        DPRestoreBody(body);
        if (pill) DPCloseAnchoredCommandBar(pill.address);
        [pill removeFromSuperview];
        DPSet(sidebar, &DPPillKey, nil);
        return;
    }

    NSRect frame = NSMakeRect(NSMinX(base), NSMinY(base) + DPReservedHeight, NSWidth(base), NSHeight(base) - DPReservedHeight);
    if (!NSEqualRects(body.frame, frame)) {
        if (!DPMayAdjust(body)) return;
        DPSet(body, &DPBodyFrameKey, @(NSMinY(frame)));
        body.frame = frame;
    }
    frame = NSMakeRect(NSMinX(base) + DPPillInset, NSMinY(base) + DPPillTop,
                       NSWidth(base) - 2 * DPPillInset, DPPillHeight);
    if (!pill) {
        [DPSidebarHosts addObject:sidebar];
        pill = [[DPSidebarAddressRow alloc] initWithFrame:frame];
        DPSet(sidebar, &DPPillKey, pill);
        [sidebar addSubview:pill positioned:NSWindowAbove relativeTo:nil];
        [pill.address refreshAddress];
    } else if (!NSEqualRects(pill.frame, frame)) {
        pill.frame = frame;
    }
}

static void DPSidebarAddress_viewDidLayout(NSViewController *self, SEL _cmd) {
    DPCallOriginal(DPSidebarAddress_viewDidLayout, self);
    if (DPSidebarAddress.on) DPLayoutSidebarAddress(self.view);
}

static void DPApplySidebarAddress(DPPatch *patch) {
    NSArray<NSView *> *hosts = patch->on ? DPFindAllViews(DPDiaSidebarContainerRoot) : DPSidebarHosts.allObjects;
    for (NSView *sidebar in hosts) DPLayoutSidebarAddress(sidebar);
    if (patch->on == (DPAddressTimer != nil)) return;
    if (!patch->on) {
        [DPAddressTimer invalidate];
        DPAddressTimer = nil;
        return;
    }
    DPAddressTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *timer) {
        for (NSView *sidebar in DPSidebarHosts.allObjects) {
            DPSidebarAddressRow *pill = DPGet(sidebar, &DPPillKey);
            if (pill.window.isVisible && !pill.hiddenOrHasHiddenAncestor) [pill.address refreshAddress];
        }
    }];
    DPAddressTimer.tolerance = 0.1;
}

static void DPInstallSidebarAddress(void) {
    DPSidebarHosts = [NSHashTable weakObjectsHashTable];
    DPHook(DPDiaSidebarController, @selector(viewDidLayout), (IMP)DPSidebarAddress_viewDidLayout);
    DPOnLaunch(^{ if (DPSidebarAddress.on) DPApplySidebarAddress(&DPSidebarAddress); });
}

static NSString *DPVerifySidebarAddress(DPPatch *patch) {
    for (NSView *sidebar in DPFindViews(DPDiaSidebarContainerRoot)) {
        if (sidebar.hiddenOrHasHiddenAncestor) continue;
        DPSidebarAddressRow *pill = DPGet(sidebar, &DPPillKey);
        NSView *body = DPSidebarBody(sidebar);
        NSView *header = DPSubview(sidebar, DPDiaSidebarHeader);
        NSView *footer = DPSubview(sidebar, DPDiaSidebarFooter);
        if (patch->on && !body && header && footer &&
            NSMinY(footer.frame) - NSMaxY(header.frame) > DPReservedHeight)
            return @"could not locate the sidebar tab list";
        NSRect base = DPBodyFrame(body);
        BOOL fits = NSHeight(base) > DPReservedHeight && NSWidth(base) > 2 * DPPillInset;
        if (!patch->on && pill.superview == sidebar) return @"address pill stayed attached";
        if (patch->on && fits && pill.superview != sidebar) return @"address pill is missing";
        if (pill.superview == sidebar && (!body || NSIntersectsRect(pill.frame, body.frame)))
            return @"address pill overlaps the tab list";
    }
    return nil;
}

DP_PATCH(DPSidebarAddress) {
    .key = @"sidebarAddress",
    .order = 76,
    .section = @"Sidebar & Tab Bar",
    .title = @"Sidebar Address Pill",
    .detail = @"Open Dia’s command bar from the current site’s address in the sidebar, or use the Extensions button beside it.",
    .symbol = @"magnifyingglass.circle.fill",
    .tint = @"systemTealColor",
    .classes = DPClasses(DPDiaSidebarController, DPDiaSidebarContainerRoot, DPDiaSidebarHeader, DPDiaSidebarFooter),
    .install = DPInstallSidebarAddress,
    .apply = DPApplySidebarAddress,
    .verify = DPVerifySidebarAddress,
};
