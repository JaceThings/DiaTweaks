#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

static char DPRoomKey;
static const CGFloat DPFooterGap = 4;

static BOOL DPFooterShows(NSView *view) { return view && !view.hidden && NSWidth(view.frame) > 0; }

// Each moved item keeps Dia's frame and ours, so Dia's next frame is told from ours and Dia's comes back exactly.
static NSRect DPFooterDiaFrame(NSView *item) {
    NSArray *pair = DPGet(item, &DPRoomKey);
    return pair && NSEqualRects(item.frame, [pair[1] rectValue]) ? [pair[0] rectValue] : item.frame;
}

static void DPFooterSet(NSView *item, NSRect dia, NSRect ours) {
    BOOL moved = !NSEqualRects(dia, ours);
    if (!moved && !DPGet(item, &DPRoomKey)) return;
    DPSet(item, &DPRoomKey, moved ? @[[NSValue valueWithRect:dia], [NSValue valueWithRect:ours]] : nil);
    if (!NSEqualRects(item.frame, ours) && DPMayAdjust(item)) item.frame = ours;
}

// With Downloads showing, the footer is laid out symmetrically: Downloads' icon mirrors the trailing button's (Recent tabs), a
// visible Library button follows Downloads, and the space switcher keeps the same inset from both edges, clear of both clusters, so
// its dots sit in the footer's middle. Without Downloads every item gets Dia's frame back.
void DPSidebarFooterArrange(NSView *footer, NSView *button) {
    if (!footer) return;
    BOOL shows = button && !button.hidden && button.superview == footer;
    CGFloat width = NSWidth(footer.bounds);
    NSView *trailing = nil;
    for (NSView *item in footer.subviews)
        if (DPIsKind(item, DPDiaFooterOverflow) && DPFooterShows(item)) trailing = item;
    if (shows) {
        NSSize size = NSIsEmptyRect(button.frame) ? NSMakeSize(34, 34) : button.frame.size;
        CGFloat x = trailing ? width - NSMidX(trailing.frame) - size.width / 2 : DPSidebarTileGap;  // The field's inset, with no trailing button to mirror.
        // Line up with the space dots' centre (Dia's own row), not the footer's: Dia sits its dots and icons above the middle.
        CGFloat mid = NSHeight(footer.bounds) / 2;
        for (NSView *item in footer.subviews)
            if (DPIsKind(item, DPDiaSpaceSwitcher) && DPFooterShows(item)) mid = NSMidY(DPFooterDiaFrame(item));
        NSRect frame = {{round(x), mid - size.height / 2}, size};
        if (!NSEqualRects(button.frame, frame) && DPMayAdjust(button)) button.frame = frame;
    }
    CGFloat lead = NSMaxX(button.frame);
    for (NSView *item in footer.subviews) {
        if (!DPIsKind(item, DPDiaLibraryButton)) continue;
        NSRect dia = DPFooterDiaFrame(item), ours = dia;
        if (shows && !item.hidden) {
            ours.origin.x = NSMaxX(button.frame) + DPFooterGap;
            lead = MAX(lead, NSMaxX(ours));
        }
        DPFooterSet(item, dia, ours);
    }
    CGFloat inset = MAX(lead, trailing ? width - NSMinX(trailing.frame) : 0) + DPFooterGap;
    for (NSView *item in footer.subviews) {
        if (!DPIsKind(item, DPDiaSpaceSwitcher)) continue;
        NSRect dia = DPFooterDiaFrame(item), ours = dia;
        if (shows && !item.hidden) ours = NSMakeRect(inset, NSMinY(dia), MAX(0, width - 2 * inset), NSHeight(dia));
        DPFooterSet(item, dia, ours);
    }
}

static void DPFooter_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPFooter_layout, self);
    if (DPSidebarDownloadsHeld(self.superview)) DPSidebarDownloadsPlace(self);
}

// Dia hiding or showing Downloads, the Library or Recent tabs lays the footer out again at its next layout.
static void DPFooterItemToggled(NSView *item, BOOL was) {
    NSView *footer = item.superview;
    if (was != item.hidden && DPIsKind(footer, DPDiaSidebarFooter) && DPSidebarDownloadsHeld(footer.superview)) footer.needsLayout = YES;
}
static void DPDownloads_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    BOOL was = self.hidden;
    DPCallOriginal(DPDownloads_setHidden, self, hidden);
    DPFooterItemToggled(self, was);
}
static void DPLibrary_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    BOOL was = self.hidden;
    DPCallOriginal(DPLibrary_setHidden, self, hidden);
    DPFooterItemToggled(self, was);
}
static void DPOverflow_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    BOOL was = self.hidden;
    DPCallOriginal(DPOverflow_setHidden, self, hidden);
    DPFooterItemToggled(self, was);
}

void DPInstallSidebarFooter(void) {
    DPHook(DPDiaSidebarFooter, @selector(layout), (IMP)DPFooter_layout);
    DPHook(DPDiaDownloadsButton, @selector(setHidden:), (IMP)DPDownloads_setHidden);
    DPHook(DPDiaLibraryButton, @selector(setHidden:), (IMP)DPLibrary_setHidden);
    DPHook(DPDiaFooterOverflow, @selector(setHidden:), (IMP)DPOverflow_setHidden);
}
