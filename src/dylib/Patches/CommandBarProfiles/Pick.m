#import "CommandBarProfiles.h"

static id DPPickMonitor;

static BOOL DPShows(NSView *cell, NSString *text) {
    return DPFindView(cell, ^BOOL(NSView *view) {
        if (![view isKindOfClass:NSTextField.class]) return NO;
        NSString *shown = ((NSTextField *)view).stringValue;
        return [shown isEqualToString:text] || [shown isEqualToString:[@"— " stringByAppendingString:text]];
    }) != nil;
}

static NSArray<DPProfileRow *> *DPRowsIn(NSView *bar) { return DPGet(bar, &DPCommandBarProfiles); }

static NSView *DPBarWithRows(NSWindow *window) {
    NSView *bar = DPFindView(window.contentView.superview, ^BOOL(NSView *view) {
        return DPIsKind(view, DPDiaCommandBar) && !view.hiddenOrHasHiddenAncestor && DPRowsIn(view).count;
    });
    NSResponder *focused = window.firstResponder;
    return focused == window || ([focused isKindOfClass:NSView.class] && [(NSView *)focused isDescendantOf:bar]) ? bar : nil;
}

static DPProfileRow *DPRowShownBy(NSView *cell, NSView *bar) {
    if (!cell || !DPShows(cell, DPProfileRowNote)) return nil;
    for (DPProfileRow *row in DPRowsIn(bar))
        if (DPShows(cell, row.title)) return row;
    return nil;
}

static NSView *DPPickedCell(NSEvent *event, NSView *bar) {
    if (event.type == NSEventTypeKeyDown) {
        if (event.keyCode != 36 && event.keyCode != 76) return nil;
        if (event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl | NSEventModifierFlagShift)) return nil;
        if (DPProfileBarText(bar).hasMarkedText) return nil;
        NSTableView *table = (NSTableView *)DPFindView(bar, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaSuggestionsTable); });
        if (![table isKindOfClass:NSTableView.class] || table.selectedRow < 0) return nil;
        return [table rowViewAtRow:table.selectedRow makeIfNecessary:NO];
    }
    NSView *frame = event.window.contentView.superview;
    NSView *hit = [frame hitTest:[frame.superview ?: frame convertPoint:event.locationInWindow fromView:nil]];
    while (hit && !DPIsKind(hit, DPDiaSuggestionCell)) hit = hit.superview;
    return [hit isDescendantOf:bar] ? hit : nil;
}

static NSEvent *DPPick(NSEvent *event) {
    NSWindow *window = event.window;
    NSView *bar = window.attachedSheet ? nil : DPBarWithRows(window);
    DPProfileRow *row = bar ? DPRowShownBy(DPPickedCell(event, bar), bar) : nil;
    if (!row) return event;
    if (event.type != NSEventTypeKeyDown || !event.isARepeat) DPRunProfileRow(window, bar, row);
    return nil;
}

BOOL DPWatchingProfilePicks(void) { return DPPickMonitor != nil; }

void DPWatchProfilePicks(BOOL on) {
    DPSyncMonitor(&DPPickMonitor, on, NSEventMaskKeyDown | NSEventMaskLeftMouseDown, ^NSEvent *(NSEvent *event) { return DPPick(event); });
}
