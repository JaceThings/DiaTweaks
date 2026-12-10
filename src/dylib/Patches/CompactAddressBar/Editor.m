#import "CompactAddressBar.h"
#import "Patches/CompactCommandBar/CompactCommandBar.h"

static char DPCABEditorFrameKey, DPCABEditorChildKey, DPCABEditorChildrenKey, DPCABEditorApplyingKey;

// Track only horizontal geometry so suggestion height changes never overwrite Dia's native width or restore stale heights.
static void DPCABSetChildWidth(NSView *box, NSView *view, CGFloat width) {
    NSHashTable *children = DPGet(box, &DPCABEditorChildrenKey);
    if (!children) DPSet(box, &DPCABEditorChildrenKey, children = [NSHashTable weakObjectsHashTable]);
    [children addObject:view];
    NSArray<NSNumber *> *saved = DPGet(view, &DPCABEditorChildKey);
    CGFloat nativeWidth = saved && fabs(NSWidth(view.frame) - saved[1].doubleValue) <= 0.5 ? saved[0].doubleValue : NSWidth(view.frame);
    BOOL resized = fabs(NSWidth(view.frame) - width) > 0.5;
    if (resized) {
        [view setFrameSize:NSMakeSize(width, NSHeight(view.frame))];
        view.needsLayout = YES;
    }
    if (!saved || fabs(saved[0].doubleValue - nativeWidth) > 0.5 || fabs(saved[1].doubleValue - NSWidth(view.frame)) > 0.5)
        DPSet(view, &DPCABEditorChildKey, @[ @(nativeWidth), @(NSWidth(view.frame)) ]);
}

static void DPCABRestoreEditorChildren(NSView *box) {
    NSHashTable *children = DPGet(box, &DPCABEditorChildrenKey);
    if (!children) return;
    for (NSView *view in children) {
        NSArray<NSNumber *> *saved = DPGet(view, &DPCABEditorChildKey);
        if (!saved) continue;
        CGFloat nativeWidth = saved[0].doubleValue;
        if (fabs(NSWidth(view.frame) - nativeWidth) > 0.5 && fabs(NSWidth(view.frame) - saved[1].doubleValue) <= 0.5) {
            [view setFrameSize:NSMakeSize(nativeWidth, NSHeight(view.frame))];
            view.needsLayout = YES;
        }
        DPSet(view, &DPCABEditorChildKey, nil);
    }
    DPSet(box, &DPCABEditorChildrenKey, nil);
}

static NSRect DPCABAdjustedEditorFrame(NSView *box, NSRect candidate, BOOL *hasAdjustment) {
    if (hasAdjustment) *hasAdjustment = NO;
    if (!box.superview || box.alphaValue < 0.99) return candidate;
    NSArray<NSNumber *> *saved = DPGet(box, &DPCABEditorFrameKey);
    BOOL on = DPCompactEnabled(box.window);
    if (!on && !saved) return candidate;
    NSTextView *text = nil;
    if (on) {
        NSView *bar = DPFindView(box, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaCommandBar); });
        NSView *input = DPFindView(bar, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaCommandBarInput); });
        text = (id)DPFindView(input, ^BOOL(NSView *v) { return [v isKindOfClass:NSTextView.class]; });
        on = text && !DPIsFloatingChat(box);
        for (NSView *view = box; view && on; view = view.superview)
            if (DPIsKind(view, DPDiaNewTabPage) || DPIsKind(view, "DPCommandBarOverlay")) on = NO;
        if (!on && !saved) return candidate;
    }
    if (hasAdjustment) *hasAdjustment = YES;
    BOOL sameX = saved && fabs(NSMinX(candidate) - saved[2].doubleValue) <= 0.5 && fabs(NSWidth(candidate) - saved[3].doubleValue) <= 0.5;
    CGFloat nativeX = sameX ? saved[0].doubleValue : NSMinX(candidate);
    CGFloat nativeWidth = sameX ? saved[1].doubleValue : NSWidth(candidate);
    CGFloat width = nativeWidth, originX = nativeX;
    if (on) {
        width = DPCompactWidthForText(text, 108, 360, MIN(780, NSWidth(box.superview.bounds) - 96));
        originX = MAX(NSMinX(box.superview.bounds) + 48, MIN(nativeX + nativeWidth / 2 - width / 2, NSMaxX(box.superview.bounds) - 48 - width));
    }
    NSRect result = NSMakeRect(originX, NSMinY(candidate), width, NSHeight(candidate));
    if (on) {
        if (!saved || !sameX || fabs(saved[0].doubleValue - nativeX) > 0.5 || fabs(saved[1].doubleValue - nativeWidth) > 0.5
            || fabs(saved[2].doubleValue - result.origin.x) > 0.5 || fabs(saved[3].doubleValue - result.size.width) > 0.5)
            DPSet(box, &DPCABEditorFrameKey, @[ @(nativeX), @(nativeWidth), @(result.origin.x), @(result.size.width) ]);
    } else DPSet(box, &DPCABEditorFrameKey, nil);
    return result;
}

static void DPCABSyncEditorChildren(NSView *box, BOOL on) {
    if (!on) { DPCABRestoreEditorChildren(box); return; }
    NSView *bar = DPFindView(box, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaCommandBar); });
    if (!bar) return;
    NSMutableArray<NSView *> *path = [NSMutableArray new];
    for (NSView *view = bar; view && view != box; view = view.superview) [path addObject:view];
    for (NSView *view in path.reverseObjectEnumerator)
        DPCABSetChildWidth(box, view, MAX(0, NSWidth(view.superview.bounds) - 2 * NSMinX(view.frame)));
}

// Keep Dia's editor, selection and suggestions. Only its native popover frame aligns cleanly.
void DPCompactEditorLayout(NSView *box) {
    if (!box.superview || DPGet(box, &DPCABEditorApplyingKey)) return;
    BOOL hadState = NO;
    NSRect target = DPCABAdjustedEditorFrame(box, box.frame, &hadState);
    if (!hadState) return;
    BOOL on = DPGet(box, &DPCABEditorFrameKey) != nil;
    DPSet(box, &DPCABEditorApplyingKey, @YES);
    if ((fabs(NSWidth(box.frame) - NSWidth(target)) > 0.5 || fabs(NSMinX(box.frame) - NSMinX(target)) > 0.5) && DPMayAdjust(box)) {
        if (fabs(NSWidth(box.frame) - NSWidth(target)) > 0.5) {
            // Compact Command Bar trims height in setFrameSize:. Supply its untrimmed height.
            [box setFrameSize:NSMakeSize(NSWidth(target), NSHeight(box.frame) + DPTrim(box))];
            box.needsLayout = YES;
        }
        if (fabs(NSMinX(box.frame) - NSMinX(target)) > 0.5) [box setFrameOrigin:target.origin];
    }
    DPCABSyncEditorChildren(box, on);
    DPSet(box, &DPCABEditorApplyingKey, nil);
}

static void DPCABEditor_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    if (DPGet(self, &DPCABEditorApplyingKey)) { DPCallOriginal(DPCABEditor_setFrame, self, frame); return; }
    BOOL hadState = NO;
    NSRect adjusted = DPCABAdjustedEditorFrame(self, frame, &hadState);
    BOOL on = DPGet(self, &DPCABEditorFrameKey) != nil;
    DPSet(self, &DPCABEditorApplyingKey, @YES);
    DPCallOriginal(DPCABEditor_setFrame, self, hadState ? adjusted : frame);
    if (hadState) DPCABSyncEditorChildren(self, on);
    DPSet(self, &DPCABEditorApplyingKey, nil);
}

static void DPCABEditor_setFrameSize(NSView *self, SEL _cmd, NSSize size) {
    if (DPGet(self, &DPCABEditorApplyingKey)) { DPCallOriginal(DPCABEditor_setFrameSize, self, size); return; }
    BOOL hadState = NO;
    NSRect adjusted = DPCABAdjustedEditorFrame(self, NSMakeRect(NSMinX(self.frame), NSMinY(self.frame), size.width, size.height), &hadState);
    BOOL on = DPGet(self, &DPCABEditorFrameKey) != nil;
    DPSet(self, &DPCABEditorApplyingKey, @YES);
    DPCallOriginal(DPCABEditor_setFrameSize, self, hadState ? adjusted.size : size);
    if (hadState && fabs(NSMinX(self.frame) - adjusted.origin.x) > 0.5) [self setFrameOrigin:adjusted.origin];
    if (hadState) DPCABSyncEditorChildren(self, on);
    DPSet(self, &DPCABEditorApplyingKey, nil);
}

static void DPCABEditor_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABEditor_layout, self);
    DPCompactEditorLayout(self);
}

static void DPCABEditorInput_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABEditorInput_layout, self);
    if (!DPCompactAddressBar.on) return;
    for (NSView *view = self.superview; view; view = view.superview)
        if (DPIsKind(view, DPDiaPopover)) {
            if (view.alphaValue >= 0.99 && !view.hiddenOrHasHiddenAncestor) DPCompactEditorLayout(view);
            break;
        }
}

static void DPCABEditor_didMoveToWindow(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABEditor_didMoveToWindow, self);
    DPCompactEditorLayout(self);
}

void DPCompactUpdateEditors(NSWindow *window) {
    for (NSView *box in DPFindAllViews(DPDiaPopover))
        if (!window || box.window == window) DPCompactEditorLayout(box);
}

void DPInstallCompactEditor(void) {
    DPHook(DPDiaPopover, @selector(setFrame:), (IMP)DPCABEditor_setFrame);
    DPHook(DPDiaPopover, @selector(setFrameSize:), (IMP)DPCABEditor_setFrameSize);
    DPHook(DPDiaPopover, @selector(viewDidMoveToWindow), (IMP)DPCABEditor_didMoveToWindow);
    DPHook(DPDiaPopover, @selector(layout), (IMP)DPCABEditor_layout);
    DPHook(DPDiaCommandBarInput, @selector(layout), (IMP)DPCABEditorInput_layout);
}
