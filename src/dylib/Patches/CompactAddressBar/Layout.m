#import "CompactAddressBar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

static char DPCompactFramesKey, DPCompactControlKey;
char DPCABToolbarKey;

NSRect DPCompactOriginalFrame(NSView *view) {
    NSRect frame = view.frame;
    NSArray *saved = DPGet(view, &DPCompactFrameKey);
    if (!saved) return frame;
    NSRect native = [saved[0] rectValue], ours = [saved[1] rectValue];
    if (frame.origin.x == ours.origin.x) frame.origin.x = native.origin.x;
    if (DPGet(view, &DPCompactControlKey) || frame.origin.y == ours.origin.y) frame.origin.y = native.origin.y;
    if (frame.size.width == ours.size.width) frame.size.width = native.size.width;
    if (DPGet(view, &DPCompactControlKey) || frame.size.height == ours.size.height) frame.size.height = native.size.height;
    return frame;
}

static void DPCABFrame(NSView *pane, NSView *view, NSRect native, NSRect frame) {
    NSHashTable *views = DPGet(pane, &DPCompactFramesKey);
    if (!views) DPSet(pane, &DPCompactFramesKey, views = [NSHashTable weakObjectsHashTable]);
    [views addObject:view];
    DPOverride(view, &DPCompactFrameKey, @(native), @(frame));
    if (!NSEqualRects(view.frame, frame)) view.frame = frame;
}

void DPCompactSetFrame(NSView *owner, NSView *view, NSRect frame) {
    if (!owner || !view) return;
    DPCABFrame(owner, view, DPCompactOriginalFrame(view), frame);
}

void DPCompactCaptureControls(NSView *owner, NSView *content) {
    // Native passes at the compact height produce compact padding themselves.
    // Capture vertical geometry before the first resize; it is not a new native
    // baseline when those later passes shrink the field or move the buttons.
    for (NSView *view in content.subviews) {
        if (view.hidden || NSIsEmptyRect(view.frame) || DPGet(view, &DPCompactControlKey)) continue;
        DPCompactSetFrame(owner, view, DPCompactOriginalFrame(view));
        DPSet(view, &DPCompactControlKey, @YES);
    }
}

void DPCompactRestorePane(NSView *pane) {
    if (!pane) return;
    for (NSView *view in (NSHashTable *)DPGet(pane, &DPCompactFramesKey)) {
        NSRect frame = DPCompactOriginalFrame(view);
        // Dia can attach navigation buttons at y=0 before its first centering pass.
        if (DPGet(view, &DPCompactControlKey) && NSMinY(frame) == 0 && !DPIsKind(view, DPDiaPinnedExtensions)) {
            CGFloat height = NSHeight(DPCompactOriginalFrame(view.superview));
            if (height > NSHeight(frame)) frame.origin.y = (height - NSHeight(frame)) / 2;
        }
        DPSet(view, &DPCompactFrameKey, nil);
        DPSet(view, &DPCompactControlKey, nil);
        if (!NSEqualRects(view.frame, frame)) view.frame = frame;
        if (DPIsKind(view, "PaneControls.TabPaneControlsView")) view.bounds = (NSRect){NSZeroPoint, frame.size};
    }
    DPSet(pane, &DPCompactFramesKey, nil);
}

void DPCompactPane(NSView *pane, NSView *bar, CGFloat height) {
    if (!pane || !bar) return;
    NSRect nativeBar = DPCompactOriginalFrame(bar), compact = nativeBar;
    CGFloat trim = MAX(0, NSHeight(nativeBar) - height);
    compact.size.height -= trim;
    if (!pane.isFlipped) compact.origin.y += trim;
    // Dia lays these backgrounds out at the compact height. Track them before
    // shrinking the bar so horizontal restoration also restores its chrome.
    for (NSView *child in bar.subviews) {
        NSRect old = DPCompactOriginalFrame(child), fitted = old;
        if (NSEqualRects(old, (NSRect){NSZeroPoint, nativeBar.size})) fitted.size = compact.size;
        else if (NSWidth(old) == NSWidth(nativeBar) && NSHeight(old) <= 1 && fabs(NSMaxY(old) - NSHeight(nativeBar)) < 0.5)
            fitted.origin.y = NSHeight(compact) - NSHeight(old);
        else continue;
        DPCABFrame(pane, child, old, fitted);
    }
    DPCABFrame(pane, bar, nativeBar, compact);
    CGFloat edge = pane.isFlipped ? NSMaxY(nativeBar) : NSHeight(pane.bounds) - NSMinY(nativeBar);
    NSArray *stack = [pane.subviews sortedArrayUsingComparator:^NSComparisonResult(NSView *a, NSView *b) {
        NSRect af = DPCompactOriginalFrame(a), bf = DPCompactOriginalFrame(b);
        CGFloat ay = pane.isFlipped ? NSMinY(af) : -NSMaxY(af), by = pane.isFlipped ? NSMinY(bf) : -NSMaxY(bf);
        return ay < by ? NSOrderedAscending : ay > by ? NSOrderedDescending : NSOrderedSame;
    }];
    for (NSView *view in stack) {
        if (view == bar || view.hidden) continue;
        NSRect native = DPCompactOriginalFrame(view);
        CGFloat top = pane.isFlipped ? NSMinY(native) : NSHeight(pane.bounds) - NSMaxY(native);
        if (fabs(top - edge) > 0.5) continue;
        CGFloat bottom = pane.isFlipped ? NSMaxY(native) : NSHeight(pane.bounds) - NSMinY(native);
        BOOL fills = fabs(bottom - NSHeight(pane.bounds)) < 0.5;
        NSRect frame = native;
        if (fills) frame.size.height += trim;
        if (pane.isFlipped) frame.origin.y -= trim;
        else if (!fills) frame.origin.y += trim;
        DPCABFrame(pane, view, native, frame);
        for (NSView *child in view.subviews) {
            NSRect old = DPCompactOriginalFrame(child);
            if (NSEqualRects(old, (NSRect){NSZeroPoint, native.size}))
                DPCABFrame(pane, child, old, view.bounds);
        }
        edge = bottom;
    }
}
