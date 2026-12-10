#import "ArcFolderIcons.h"

static char DPIconKey;    // On Dia's icon container: our icon.
static char DPShownKey;   // On our icon: @[the state it shows, the view model it was drawn for], so a reused row never animates.
static char DPAlphaKey;   // On a view we hid: its alpha before.
static char DPNudgeKey;   // On the title: @[Dia's frame, ours].

// The open icon reaches nearly 20 pt across the sidebar's 21 pt slot, so the title moves right to keep Dia's gap. A top tab's
// slot is 32 pt and its tab is sized to the title, so the title stays.
static const CGFloat DPTitleShift = 3;
// Raised so the open folder's middle meets the title's capitals, then snapped to whole pixels.
static const CGFloat DPIconLift = 1.5;

// Dia's description of the folder, or nil when it has an icon someone picked (other than the 📁 imported Arc folders get).
static NSString *DPDescription(NSView *row) {
    NSString *text = [DPSwiftValue(DPSwiftValue(DPSwiftValue(row, @"viewModel"), @"stateSubject"), @"currentValue") description];
    if ([text containsString:@"Icon.custom("] && ![text containsString:@"emoji(\"📁\")"]) return nil;
    return text;
}

// expansionState is nil when collapsed, else Optional(WindowTabUtilities.TabGroupExpansionState.<case>(...)).
static DPArcFolderState DPStateOf(NSString *text) {
    NSRange key = [text rangeOfString:@"expansionState: "];
    NSString *rest = key.location == NSNotFound ? @"nil" : [text substringFromIndex:NSMaxRange(key)];
    NSRange type = [rest rangeOfString:@"ExpansionState."];
    if ([rest hasPrefix:@"nil"] || type.location == NSNotFound || type.location > 80) return DPArcCollapsed;
    NSString *name = [rest substringFromIndex:NSMaxRange(type)].lowercaseString;
    if ([name hasPrefix:@"peek"]) return DPArcPeeked;
    return [name hasPrefix:@"expanded"] ? DPArcExpanded : DPArcCollapsed;
}

// Hidden with alpha, which Dia leaves alone, rather than isHidden, which it sets as it lays out.
static void DPHide(id object, BOOL hide) {
    if (![object isKindOfClass:NSView.class]) return;
    NSView *view = object;
    NSNumber *was = DPGet(view, &DPAlphaKey);
    if (hide && !was) DPSet(view, &DPAlphaKey, @(view.alphaValue));
    if (hide && view.alphaValue != 0) view.alphaValue = 0;
    if (!hide && was) {
        view.alphaValue = was.doubleValue;
        DPSet(view, &DPAlphaKey, nil);
    }
}

static void DPNudge(id object, BOOL on) {
    if (![object isKindOfClass:NSView.class]) return;
    NSView *view = object;
    NSArray<NSValue *> *saved = DPGet(view, &DPNudgeKey);
    NSRect dia = saved && NSEqualRects(view.frame, saved[1].rectValue) ? saved[0].rectValue : view.frame;  // Dia often lays it out again.
    NSRect ours = on ? NSOffsetRect(dia, DPTitleShift, 0) : dia;
    if (!NSEqualRects(view.frame, ours) && !DPMayAdjust(view)) return;
    if (!NSEqualRects(view.frame, ours)) view.frame = ours;
    DPSet(view, &DPNudgeKey, on ? @[ [NSValue valueWithRect:dia], [NSValue valueWithRect:ours] ] : nil);
}

// Arc's folders have no chevron: the row itself opens and closes the folder.
static void DPDress(NSView *row, NSView *container, BOOL on) {
    for (NSView *view in container.subviews)
        if ([view isKindOfClass:NSImageView.class]) DPHide(view, on);
    BOOL sidebar = DPIsKind(row, DPDiaTabGroupCell);
    for (NSString *key in @[ @"$__lazy_storage_$_titleView", @"titleEditField", @"titlePlaceholderView" ]) DPNudge(DPSwiftValue(row, key), on && sidebar);
    DPHide(DPSwiftValue(row, @"$__lazy_storage_$_chevronIconView"), on);
}

static NSView *DPContainer(NSView *row) {
    NSView *container = DPSwiftValue(row, @"$__lazy_storage_$_iconContainerView");
    return [container isKindOfClass:NSView.class] && container.layer ? container : nil;
}

void DPArcFolderStyle(NSView *row) {
    NSView *container = DPContainer(row);
    NSString *text = DPArcFolderIcons.on && container ? DPDescription(row) : nil;
    CALayer *icon = DPGet(container, &DPIconKey);
    if (!text) {
        [icon removeFromSuperlayer];
        if (!container) return;
        DPSet(container, &DPIconKey, nil);
        DPDress(row, container, NO);
        return;
    }
    if (!icon) DPSet(container, &DPIconKey, icon = DPArcFolderMakeIcon(row.window.backingScaleFactor ?: 2));
    if (container.layer.sublayers.lastObject != icon) [container.layer addSublayer:icon];
    // 16 pt, centred where Dia draws its icon: the sidebar's slot is 16 pt, a top tab's 32.
    NSRect box = NSMakeRect(NSMidX(container.bounds) - 8, NSMidY(container.bounds) - 8, 16, 16);
    NSRect lifted = NSOffsetRect(box, 0, container.isFlipped ? -DPIconLift : DPIconLift);
    CGRect frame = container.window ? [container backingAlignedRect:lifted options:NSAlignAllEdgesNearest] : lifted;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!CGRectEqualToRect(icon.frame, frame)) icon.frame = frame;
    [CATransaction commit];
    DPDress(row, container, YES);
    DPArcFolderPaint(icon, row.window);

    DPArcFolderState state = DPStateOf(text);
    NSValue *model = [NSValue valueWithPointer:(__bridge void *)DPSwiftValue(row, @"viewModel")];
    NSArray *shown = DPGet(icon, &DPShownKey);
    BOOL same = [shown.lastObject isEqual:model];
    if (same && [shown.firstObject intValue] == (int)state) return;
    BOOL animated = same && row.window.isVisible && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    DPSet(icon, &DPShownKey, @[ @(state), model ]);
    DPArcFolderShow(icon, state, animated);
}

NSArray<NSView *> *DPArcFolderRows(void) {
    return [DPFindViews(DPDiaTabGroupCell) arrayByAddingObjectsFromArray:DPFindViews(DPDiaTabGroupView)];
}

NSString *DPArcFolderCheck(NSView *row, BOOL on) {
    NSView *container = DPContainer(row);
    if (!container || !DPDescription(row)) return nil;
    if ((DPGet(container, &DPIconKey) != nil) != on) return on ? @"a folder still has Dia's icon" : @"a folder still has the Arc icon";
    NSView *chevron = DPSwiftValue(row, @"$__lazy_storage_$_chevronIconView");
    if ([chevron isKindOfClass:NSView.class] && (chevron.alphaValue == 0) != on) return on ? @"a chevron still shows" : @"a chevron is still hidden";
    return nil;
}
