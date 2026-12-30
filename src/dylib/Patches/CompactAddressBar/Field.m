#import "CompactAddressBar.h"

static char DPCABTextKey, DPCABAlignmentKey, DPCABFieldModeKey, DPCABOrderKey, DPCABDetachKey;

void DPCompactTitle(NSView *title, BOOL on) {
    NSTextView *text = (NSTextView *)DPFindView(title, ^BOOL(NSView *view) { return [view isKindOfClass:NSTextView.class]; });
    if (!text || !text.textStorage || text.window.firstResponder == text) return;
    NSArray *saved = DPGet(text, &DPCABTextKey);
    if (!on && !saved) return;
    NSTextAlignment alignment = [DPDiaValue(text, &DPCABAlignmentKey, @(text.alignment)) integerValue];
    NSTextAlignment target = on ? NSTextAlignmentCenter : alignment;
    if (on && saved && text.alignment == target && [text.textStorage isEqualToAttributedString:saved[1]]) return;
    NSAttributedString *current = [text.textStorage copy];
    NSAttributedString *native = DPDiaValue(text, &DPCABTextKey, current);
    NSAttributedString *shown = native;
    if (on) {
        NSRange separator = [native.string rangeOfString:@" / "];
        if (separator.location != NSNotFound) shown = [native attributedSubstringFromRange:NSMakeRange(0, separator.location)];
        NSString *address = shown.string;
        NSURLComponents *url = [NSURLComponents componentsWithString:[address containsString:@"://"] ? address : [@"https://" stringByAppendingString:address]];
        NSString *host = url.host;
        if (host.length && ([host containsString:@"."] || [host isEqual:@"localhost"] || [host containsString:@":"])) {
            NSRange range = [address rangeOfString:host options:NSCaseInsensitiveSearch];
            if (range.location != NSNotFound) shown = [shown attributedSubstringFromRange:range];
        }
    }
    if (![current isEqualToAttributedString:shown]) [text.textStorage setAttributedString:shown];
    if (text.alignment != target) text.alignment = target;
    if (on) {
        DPOverride(text, &DPCABTextKey, native, [text.textStorage copy]);
        DPOverride(text, &DPCABAlignmentKey, @(alignment), @(target));
    } else {
        DPSet(text, &DPCABTextKey, nil);
        DPSet(text, &DPCABAlignmentKey, nil);
    }
}

static void DPCABAdjustInnerStack(NSView *field, NSView *container, NSStackView *inner) {
    NSView *toggle = inner.arrangedSubviews.count > 1 ? inner.arrangedSubviews.firstObject : nil;
    if (!inner || !toggle.hidden) return;
    DPCompactSetFrame(field, inner, NSMakeRect(-8, 0, MAX(0, NSWidth(container.bounds) + 8), NSHeight(container.bounds)));
}

void DPCompactFieldLayout(NSView *field, BOOL on) {
    if (!field) return;
    DPSet(field, &DPCABFieldModeKey, on ? @YES : nil);
    NSView *title = DPFindView(field, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaAssistantBarTitle); });
    NSView *copy = DPFindView(field, ^BOOL(NSView *v) { return DPHasLabel(v, @"Copy link"); });
    NSStackView *stack = [copy.superview isKindOfClass:NSStackView.class] ? (id)copy.superview : nil;
    NSArray<NSView *> *order = DPGet(stack, &DPCABOrderKey);
    if (on && stack) {
        NSUInteger copyIndex = [stack.arrangedSubviews indexOfObject:copy];
        if (copyIndex != NSNotFound && copyIndex != 0) {
            if (!order) DPSet(stack, &DPCABOrderKey, stack.arrangedSubviews.copy);
            [stack removeArrangedSubview:copy];
            [stack insertArrangedSubview:copy atIndex:0];
        }
        NSView *bookmark = DPFindView(stack, ^BOOL(NSView *v) { return DPHasLabel(v, @"Bookmark this page"); });
        NSUInteger bookmarkIndex = bookmark ? [stack.arrangedSubviews indexOfObject:bookmark] : NSNotFound;
        if (bookmarkIndex != NSNotFound && bookmarkIndex != 1) {
            if (!DPGet(stack, &DPCABOrderKey)) DPSet(stack, &DPCABOrderKey, stack.arrangedSubviews.copy);
            [stack removeArrangedSubview:bookmark];
            [stack insertArrangedSubview:bookmark atIndex:MIN((NSUInteger)1, stack.arrangedSubviews.count)];
        }
    } else if (order) {
        NSArray<NSView *> *arranged = stack.arrangedSubviews;
        NSMutableArray<NSView *> *restored = [NSMutableArray new];
        for (NSView *v in order) if ([arranged containsObject:v]) [restored addObject:v];
        for (NSView *v in restored) [stack removeArrangedSubview:v];
        for (NSUInteger i = 0; i < restored.count; i++) [stack insertArrangedSubview:restored[i] atIndex:i];
        DPSet(stack, &DPCABOrderKey, nil);
    }
    NSView *container = DPFindView(field, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaAssistantBarTitleContainer); });
    NSStackView *inner = [container.subviews.firstObject isKindOfClass:NSStackView.class] ? (id)container.subviews.firstObject : nil;
    if (!on) {
        if (inner && DPGet(inner, &DPCABDetachKey)) {
            inner.detachesHiddenViews = [DPGet(inner, &DPCABDetachKey) boolValue];
            DPSet(inner, &DPCABDetachKey, nil);
        }
        DPCompactTitle(title, NO);
        DPCompactRestorePane(field);
        return;
    }
    if (inner) {
        if (!DPGet(inner, &DPCABDetachKey)) DPSet(inner, &DPCABDetachKey, @(inner.detachesHiddenViews));
        inner.detachesHiddenViews = YES;
    }
    if (container) {
        NSRect native = DPCompactOriginalFrame(container), frame = native;
        CGFloat parentWidth = NSWidth(container.superview.bounds);
        CGFloat side = MAX(NSMinX(native), parentWidth - NSMaxX(native));
        frame.origin.x = side;
        frame.size.width = MAX(0, parentWidth - 2 * side);
        DPCompactSetFrame(field, container, frame);
    }
    if (title && inner) DPCABAdjustInnerStack(field, container, inner);
    DPCompactTitle(title, YES);
}

static NSView *DPCABEnclosingField(NSView *view) {
    for (; view; view = view.superview)
        if (DPIsKind(view, DPDiaAddressField)) return DPGet(view, &DPCABFieldModeKey) ? view : nil;
    return nil;
}

static void DPCABField_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABField_layout, self);
    if (DPGet(self, &DPCABFieldModeKey)) DPCompactFieldLayout(self, YES);
}

static void DPCABTitle_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABTitle_layout, self);
    NSView *field = DPCABEnclosingField(self.superview);
    if (!field) return;
    NSTextView *text = (NSTextView *)DPFindView(self, ^BOOL(NSView *v) { return [v isKindOfClass:NSTextView.class]; });
    id prev = DPGet(text, &DPCABTextKey);
    DPCompactTitle(self, YES);
    if (DPGet(text, &DPCABTextKey) != prev) field.superview.superview.needsLayout = YES;
}

static void DPCABTitleContainer_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPCABTitleContainer_layout, self);
    NSView *field = DPCABEnclosingField(self.superview);
    if (!field) return;
    NSStackView *inner = [self.subviews.firstObject isKindOfClass:NSStackView.class] ? (id)self.subviews.firstObject : nil;
    DPCABAdjustInnerStack(field, self, inner);
}

void DPInstallCompactField(void) {
    DPHook(DPDiaAddressField, @selector(layout), (IMP)DPCABField_layout);
    DPHook(DPDiaAssistantBarTitleContainer, @selector(layout), (IMP)DPCABTitleContainer_layout);
    DPHook(DPDiaAssistantBarTitle, @selector(layout), (IMP)DPCABTitle_layout);
}
