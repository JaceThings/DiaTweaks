#import "SidebarToolbarPinnedNative.h"
#import <objc/message.h>

static NSCollectionView *DPCollectionOf(NSView *dia) {
    id view = DPDiaObject(dia, "$__lazy_storage_$_collectionView");
    if ([view isKindOfClass:NSCollectionView.class]) return view;
    return (NSCollectionView *)DPFindView(dia, ^BOOL(NSView *each) { return [each isKindOfClass:NSCollectionView.class]; });
}

// What Dia's data source reports, which the cleared cap makes the whole pinned set.
NSInteger DPPinnedNativeCount(NSView *dia, NSCollectionView *collection) {
    return ((NSInteger (*)(id, SEL, id, NSInteger))objc_msgSend)(dia, @selector(collectionView:numberOfItemsInSection:), collection, 0);
}

// Remembers everything detach gives back, then moves the view into our host.
DPPinnedNativeState *DPPinnedNativeTake(NSView *container, NSView *dia) {
    NSCollectionView *collection = DPCollectionOf(dia);
    if (!collection || DPPinnedNativeOf(dia)) return nil;  // No collection view yet, or another container of the window holds it.
    DPInstallSidebarPinnedNative();
    DPPinnedNativeState *state = [DPPinnedNativeState new];
    NSView *superview = dia.superview;
    state.container = container;
    state.superview = superview;
    state.index = superview ? (NSInteger)[superview.subviews indexOfObject:dia] : NSNotFound;
    state.place = [superview isKindOfClass:NSStackView.class] ? DPStackPlaceOf((NSStackView *)superview, dia) : (DPStackPlace){0, NSNotFound};
    state.frame = dia.frame;
    state.mask = dia.autoresizingMask;
    state.translates = dia.translatesAutoresizingMaskIntoConstraints;
    state.hidden = dia.hidden;
    state.alpha = dia.alphaValue;
    state.overrideTag = 1;  // nil until Enforce reads Dia's value.
    NSMutableArray *constraints = [NSMutableArray array], *own = [NSMutableArray array];
    for (NSView *view = superview; view; view = view.superview)  // The chain up, not a tree walk: they go when it leaves its superview.
        for (NSLayoutConstraint *each in view.constraints)
            if ((each.firstItem == dia || each.secondItem == dia) && !DPStackMade(each)) [constraints addObject:each];
    for (NSLayoutConstraint *each in dia.constraints) if (each.firstItem == dia && !each.secondItem && each.active) [own addObject:each];
    state.constraints = constraints;
    state.ownConstraints = own;
    state.collection = collection;
    state.collectionHidden = collection.hidden;
    state.collectionAlpha = collection.alphaValue;
    state.layout = [DPPinnedNativeLayout new];
    __weak NSView *weakContainer = container;
    state.layout.onCount = ^{ NSView *held = weakContainer; if (DPSidebarPinnedNativeHeld(held)) DPSidebarToolbarAttachContainer(held); };
    state.host = [[DPPinnedNativeHost alloc] initWithFrame:NSMakeRect(0, 0, 1, 30)];
    state.host.dia = dia;
    state.inlineItems = @[state.host];
    DPPinnedNativeMark(dia, state);
    [NSLayoutConstraint deactivateConstraints:own];
    DPPinnedNativePlacing(YES);
    DPSidebarOwnMoves(YES);
    if (state.place.index != NSNotFound)
        DPSidebarStackTry("moving the pinned extensions", ^{ [(NSStackView *)superview removeView:dia]; });
    [dia removeFromSuperview];
    dia.translatesAutoresizingMaskIntoConstraints = YES;
    dia.autoresizingMask = NSViewNotSizable;
    [state.host addSubview:dia];
    DPSidebarOwnMoves(NO);
    DPPinnedNativePlacing(NO);
    if ([superview isKindOfClass:NSStackView.class]) DPSidebarLent(dia, (NSStackView *)superview, container);
    DPPinnedNativeEnforce(dia, state);  // Shown, uncapped, on our layout.
    state.layout.count = DPPinnedNativeCount(dia, collection);
    [collection reloadData];
    superview.needsLayout = YES;
    return state;
}

// Back where Dia had it: same superview and index (or stack slot), frame, mask, constraints, visibility, layout object and ivars.
void DPPinnedNativeGiveBack(NSView *dia, DPPinnedNativeState *state) {
    DPPinnedNativeMark(dia, nil);  // Not ours: the hooks let every write through again.
    DPSidebarLent(dia, nil, nil);
    DPPinnedNativeRelease(dia, state);
    NSView *superview = state.superview;
    DPSidebarOwnMoves(YES);
    [dia removeFromSuperview];
    dia.translatesAutoresizingMaskIntoConstraints = state.translates;
    dia.autoresizingMask = state.mask;
    dia.frame = state.frame;
    dia.hidden = state.hidden;
    dia.alphaValue = state.alpha;
    if (superview) {
        NSArray *subviews = superview.subviews;
        if (state.place.index != NSNotFound && [superview isKindOfClass:NSStackView.class]) {
            DPStackPut((NSStackView *)superview, dia, state.place);
        } else if (state.index != NSNotFound && (NSUInteger)state.index < subviews.count) {
            [superview addSubview:dia positioned:NSWindowBelow relativeTo:subviews[state.index]];
        } else {
            [superview addSubview:dia];
        }
        superview.needsLayout = YES;
    }
    DPSidebarOwnMoves(NO);
    // A constraint to a view that has since left the window can't be activated; that one stays off. With the superview gone,
    // those to it hold a deallocated item, and activating one crashes in AppKit rather than throwing: only the view's own go back.
    NSArray<NSLayoutConstraint *> *restore = superview ? [state.constraints arrayByAddingObjectsFromArray:state.ownConstraints]
                                                       : state.ownConstraints;
    for (NSLayoutConstraint *each in restore) {
        @try { each.active = YES; } @catch (NSException *exception) {}
    }
    [state.collection reloadData];  // Under Dia's own cap and layout again.
}
