#import "CompactAddressBar.h"

static char DPCABLabelKey, DPCABScrollKey;

CGFloat DPCompactWidthForText(NSTextView *text, CGFloat padding, CGFloat minimum, CGFloat maximum) {
    if (!text) return MIN(MAX(0, maximum), minimum);
    NSAttributedString *attributed = text.attributedString;
    CGFloat measured = attributed.length
        ? [attributed size].width
        : [text.string sizeWithAttributes:@{NSFontAttributeName: text.font ?: [NSFont systemFontOfSize:13]}].width;
    return MIN(MAX(0, maximum), MAX(minimum, ceil(measured) + padding));
}

void DPCompactRestoreExtensions(NSView *view) {
    NSScrollView *scroll = DPGet(view, &DPCABScrollKey);
    if (!scroll) return;
    NSView *collection = scroll.documentView;
    [collection removeFromSuperview];
    [view addSubview:collection];
    [scroll removeFromSuperview];
    DPSet(view, &DPCABScrollKey, nil);
}

NSSize DPCompactExtensionsLayout(NSView *owner, NSView *view, CGFloat available) {
    NSCollectionView *collection = (id)DPFindView(view, ^BOOL(NSView *v) { return [v isKindOfClass:NSCollectionView.class]; });
    NSInteger count = 0;
    for (NSInteger section = 0; section < collection.numberOfSections; section++) count += [collection numberOfItemsInSection:section];
    CGFloat natural = collection ? count * 30 : NSWidth(DPCompactOriginalFrame(view));
    CGFloat width = MIN(natural, MAX(0, available)), height = 42;
    if (collection && natural > width) {
        NSScrollView *scroll = DPGet(view, &DPCABScrollKey);
        if (!scroll) {
            scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, width, height)];
            scroll.drawsBackground = NO; scroll.hasHorizontalScroller = YES; scroll.autohidesScrollers = YES;
            scroll.scrollerStyle = NSScrollerStyleOverlay;
            [view addSubview:scroll]; scroll.documentView = collection;
            DPSet(view, &DPCABScrollKey, scroll);
        }
        scroll.frame = NSMakeRect(0, 0, width, height);
        DPCompactSetFrame(owner, collection, NSMakeRect(0, 0, natural, height));
    } else {
        DPCompactRestoreExtensions(view);
        if (collection) DPCompactSetFrame(owner, collection, NSMakeRect(0, 0, width, height));
    }
    return NSMakeSize(width, height);
}

void DPCompactCapsuleLayout(NSView *owner, NSView *view) {
    for (NSView *child in view.subviews)
        if ([child isKindOfClass:NSTextField.class]) {
            if (!DPGet(child, &DPCABLabelKey)) DPSet(child, &DPCABLabelKey, @(child.hidden));
            child.hidden = YES;
        } else if (!child.hidden && NSWidth(child.frame) == 16)
            DPCompactSetFrame(owner, child, NSMakeRect(5, 5, 16, 16));
}

void DPCompactRestoreLabels(NSView *content) {
    DPFindView(content, ^BOOL(NSView *view) {
        NSNumber *hidden = DPGet(view, &DPCABLabelKey);
        if (hidden) { view.hidden = hidden.boolValue; DPSet(view, &DPCABLabelKey, nil); }
        if (DPIsKind(view, DPDiaPinnedExtensions)) DPCompactRestoreExtensions(view);
        return NO;
    });
}

static CGFloat DPCABControlsWidth(NSView *field) {
    NSView *title = DPFindView(field, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaAssistantBarTitle); });
    if (title) DPCompactTitle(title, YES);
    NSScrollView *scroll = (id)DPFindView(title, ^BOOL(NSView *v) { return [v isKindOfClass:NSScrollView.class]; });
    CGFloat innerLeading = scroll ? NSMinX(DPCompactOriginalFrame(scroll)) : 0;
    NSView *copy = DPFindView(field, ^BOOL(NSView *v) { return DPHasLabel(v, @"Copy link"); });
    NSStackView *stack = [copy.superview isKindOfClass:NSStackView.class] ? (id)copy.superview : nil;
    if (!stack) return 24 + innerLeading;
    CGFloat used = innerLeading;
    NSInteger count = 0;
    for (NSView *view in stack.arrangedSubviews) {
        BOOL hoverAction = DPHasLabel(view, @"Copy link") || DPHasLabel(view, @"Bookmark this page")
            || DPHasLabel(view, @"Split tabs") || DPHasLabel(view, @"Site menu");
        if (DPIsKind(view, DPDiaAssistantBarTitleContainer) || (view.hidden && !hoverAction)) continue;
        CGFloat w = NSWidth(DPCompactOriginalFrame(view));
        if (w <= 0.5) w = NSWidth(view.frame);
        if (w > 0.5) { used += w; count++; }
    }
    return 24 + used + MAX(0, count - 1) * stack.spacing + (count ? 10 : 0);
}

void DPCompactNativeLayout(NSView *owner, NSView *content, NSView *field) {
    CGFloat width = NSWidth(content.bounds), left = 6, right = width - 6, x = 6;
    NSArray *controls = [content.subviews sortedArrayUsingComparator:^NSComparisonResult(NSView *a, NSView *b) {
        CGFloat ax = NSMinX(DPCompactOriginalFrame(a)), bx = NSMinX(DPCompactOriginalFrame(b));
        return ax < bx ? NSOrderedAscending : ax > bx ? NSOrderedDescending : NSOrderedSame;
    }];
    NSMutableArray<NSView *> *trailing = [NSMutableArray new];
    for (NSView *view in controls) {
        if (view == field || view.hidden) continue;
        NSRect native = DPCompactOriginalFrame(view);
        BOOL extensions = DPIsKind(view, DPDiaPinnedExtensions);
        if (NSIsEmptyRect(native) && !extensions) continue;
        if (DPIsKind(view, DPDiaCapsuleButton)) DPCompactCapsuleLayout(owner, view);
        if (NSMidX(native) > NSMidX(DPCompactOriginalFrame(field))) {
            [trailing addObject:view];
            continue;
        }
        // Dia 1.61 reserves the start of the toolbar for the separate corner header.
        if (x == 6) x = MAX(x, NSMinX(native));
        NSSize size = extensions ? DPCompactExtensionsLayout(owner, view, MAX(30, width - 12)) : NSMakeSize(MIN(NSWidth(native), 26), 26);
        DPCompactSetFrame(owner, view, NSMakeRect(x, extensions ? -4 : 3, size.width, size.height));
        x += size.width + 3;
        left = x + 3;
    }
    for (NSView *view in trailing.reverseObjectEnumerator) {
        BOOL extensions = DPIsKind(view, DPDiaPinnedExtensions);
        // Dia 1.62 lays out the Add button inside a self-sizing group.
        NSSize native = DPCompactOriginalFrame(view).size;
        BOOL paneControls = DPIsKind(view, "PaneControls.TabPaneControlsView");
        NSSize size = NSMakeSize(MIN(native.width, 26), 26);
        if (extensions) size = DPCompactExtensionsLayout(owner, view, MAX(30, right - left - 160));
        else if (paneControls) size.width = native.width * 26 / native.height;
        right -= size.width;
        DPCompactSetFrame(owner, view, NSMakeRect(right, extensions ? -4 : (32 - size.height) / 2, size.width, size.height));
        if (paneControls && !NSEqualSizes(view.bounds.size, native)) view.bounds = (NSRect){NSZeroPoint, native};
        right -= 4;
    }
    NSTextView *text = (id)DPFindView(field, ^BOOL(NSView *v) { return [v isKindOfClass:NSTextView.class]; });
    CGFloat padding = DPCABControlsWidth(field);
    CGFloat preferred = DPCompactWidthForText(text, padding, 100, MIN(760, MAX(480, width * 0.72)));
    CGFloat margin = MAX(left, width - right);
    CGFloat size = MIN(preferred, MAX(0, width - 2 * margin));
    CGFloat center = width / 2;
    if (width - 2 * margin < 100) { size = MIN(preferred, MAX(0, right - left)); center = (left + right) / 2; }
    DPCompactSetFrame(owner, field, NSMakeRect(center - size / 2, 1, size, 30));
    DPCompactFieldLayout(field, YES);
}
