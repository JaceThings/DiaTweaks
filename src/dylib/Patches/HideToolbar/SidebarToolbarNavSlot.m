#import "SidebarToolbar.h"

// Where a moved control came from, to give it back exactly.
@interface DPNavSlot : NSObject
@property (nonatomic, strong) NSView *control;
@property (nonatomic, weak) NSView *from;
@property (nonatomic) NSUInteger index;
@property (nonatomic) DPStackPlace place;  // index NSNotFound unless Dia had it in a stack.
@property (nonatomic) NSRect frame;
@property (nonatomic) NSAutoresizingMaskOptions mask;
@property (nonatomic) BOOL translates, hiddenByUs;
@property (nonatomic) CGFloat alpha;
@property (nonatomic, strong) NSMapTable<NSLayoutConstraint *, NSView *> *constraints;  // Each with the view that held it.
@end
@implementation DPNavSlot
@end

static void DPNavInto(NSView *control, NSView *into) {
    DPSidebarOwnMoves(YES);
    [control removeFromSuperview];
    control.translatesAutoresizingMaskIntoConstraints = YES;
    control.autoresizingMask = NSViewNotSizable;
    [into addSubview:control];
    DPSidebarOwnMoves(NO);
}

NSArray *DPNavSlotsTake(NSArray<NSControl *> *controls, NSView *into) {
    NSMutableArray<DPNavSlot *> *slots = [NSMutableArray new];
    for (NSControl *control in controls) {
        NSView *from = control.superview;
        if (!from || from == into) return nil;
        DPNavSlot *slot = [DPNavSlot new];
        slot.control = control, slot.from = from, slot.index = [from.subviews indexOfObject:control], slot.frame = control.frame;
        slot.place = [from isKindOfClass:NSStackView.class] ? DPStackPlaceOf((NSStackView *)from, control) : (DPStackPlace){0, NSNotFound};
        slot.mask = control.autoresizingMask, slot.translates = control.translatesAutoresizingMaskIntoConstraints;
        slot.alpha = control.alphaValue;
        slot.constraints = [NSMapTable strongToWeakObjectsMapTable];
        for (NSView *up = from; up; up = up.superview)
            for (NSLayoutConstraint *constraint in up.constraints)
                if ((constraint.firstItem == control || constraint.secondItem == control) && !DPStackMade(constraint))
                    [slot.constraints setObject:up forKey:constraint];
        [slots addObject:slot];
    }
    NSView *container = into;  // Ours sits in the container's header.
    while (container && !DPIsKind(container, DPDiaSidebarContainerRoot)) container = container.superview;
    for (DPNavSlot *slot in slots) {
        DPNavInto(slot.control, into);
        if (slot.control.alphaValue < 0.01) slot.control.alphaValue = 1;
        if ([slot.from isKindOfClass:NSStackView.class]) DPSidebarLent(slot.control, (NSStackView *)slot.from, container);
    }
    return slots;
}

CGFloat DPNavSlotsSize(NSArray *slots) { return NSHeight(((DPNavSlot *)slots.firstObject).frame); }

void DPNavSlotsKeep(NSArray *slots, NSArray<NSValue *> *frames, NSView *into) {
    [slots enumerateObjectsUsingBlock:^(DPNavSlot *slot, NSUInteger i, BOOL *stop) {
        NSView *control = slot.control;
        if (control.superview != into && DPMayAdjust(control)) DPNavInto(control, into);
        NSRect frame = i < frames.count ? frames[i].rectValue : NSZeroRect;
        BOOL fits = !NSIsEmptyRect(frame);
        if (fits && !NSEqualRects(control.frame, frame) && DPMayAdjust(control)) control.frame = frame;
        if (!fits && !control.hidden) control.hidden = slot.hiddenByUs = YES;
        else if (fits && slot.hiddenByUs) control.hidden = slot.hiddenByUs = NO;
    }];
}

// Each control back where Dia had it: index (or stack place), frame, resizing and constraints. One Dia already took back stays.
void DPNavSlotsGiveBack(NSArray *slots, NSView *into) {
    NSArray *order = [slots sortedArrayUsingComparator:^NSComparisonResult(DPNavSlot *a, DPNavSlot *b) {
        return a.index < b.index ? NSOrderedAscending : a.index > b.index;
    }];
    for (DPNavSlot *slot in order) {
        NSView *control = slot.control, *from = slot.from;
        DPSidebarLent(control, nil, nil);
        if (control.superview != into) continue;
        [control removeFromSuperview];
        control.autoresizingMask = slot.mask, control.translatesAutoresizingMaskIntoConstraints = slot.translates;
        control.alphaValue = slot.alpha;
        if (slot.hiddenByUs) control.hidden = slot.hiddenByUs = NO;
        if (!from) continue;
        DPSidebarOwnMoves(YES);
        NSArray *subviews = from.subviews;
        if (slot.place.index != NSNotFound && [from isKindOfClass:NSStackView.class]) DPStackPut((NSStackView *)from, control, slot.place);
        else if (slot.index < subviews.count) [from addSubview:control positioned:NSWindowBelow relativeTo:subviews[slot.index]];
        else [from addSubview:control];
        for (NSLayoutConstraint *constraint in slot.constraints) {
            NSView *holder = [slot.constraints objectForKey:constraint];
            @try { if (holder && ![holder.constraints containsObject:constraint]) [holder addConstraint:constraint]; } @catch (NSException *e) {}
        }
        control.frame = slot.frame;
        DPSidebarOwnMoves(NO);
        from.needsLayout = YES;
    }
}
