#import "SidebarToolbar.h"
#import "SidebarToolbarSpace.h"
#import <QuartzCore/QuartzCore.h>

// Dia rebuilds its header and toolbar (a new profile, cleared downloads, a theme change) by asking the stack each view came from to
// remove, replace or re-space it. AppKit throws for a view that is no longer in the stack, so before such a call reaches AppKit we
// give back everything we moved in that window, and Dia's call runs on the stack exactly as Dia left it. What's left moves again
// in the same turn, before Core Animation commits, so the hop never draws.
static char DPLentKey, DPStackKey;  // On a view: its DPLent. On a stack: the views we moved out of it (weak).
static BOOL DPAnyLent;              // Until the first move, every stack call is one load and a branch.
// Around our own stack calls: they skip only the whole-stack give-back (our own index math knows what we moved); a call about a
// view we moved still gives it back first, so our callers let a view go before touching it.
static NSInteger DPOwnMoving;
BOOL DPSidebarLendOff;
static NSHashTable<NSView *> *DPRetakes, *DPToggles;
static CFRunLoopObserverRef DPRetakeObserver;
static const CFIndex DPRetakeOrder = 1000000;  // Before Core Animation's commit observer (2000000), after DPMayAdjust's reset (0).
NSUInteger DPSidebarGiveBacks;

@interface DPLent : NSObject
@property (nonatomic, weak) NSView *container;
@property (nonatomic, weak) NSStackView *stack;
@end
@implementation DPLent
@end

void DPSidebarOwnMoves(BOOL moving) { DPOwnMoving += moving ? 1 : -1; }

// The last resort for our own stack calls: an AppKit assertion gives up this move instead of aborting Dia. Logged once.
BOOL DPSidebarStackTry(const char *what, void (^block)(void)) {
    static BOOL logged;
    DPSidebarOwnMoves(YES);
    BOOL done = YES;
    @try {
        block();
    } @catch (NSException *exception) {
        done = NO;
        if (!logged) NSLog(@"DiaPatches: Toolbar in Sidebar gave up %s: %@", what, exception.reason);
        logged = YES;
    }
    DPSidebarOwnMoves(NO);
    return done;
}

DPStackPlace DPStackPlaceOf(NSStackView *stack, NSView *view) {
    for (NSStackViewGravity gravity = NSStackViewGravityLeading; gravity <= NSStackViewGravityTrailing; gravity++) {
        NSUInteger index = [[stack viewsInGravity:gravity] indexOfObject:view];
        if (index != NSNotFound) return (DPStackPlace){gravity, index};
    }
    return (DPStackPlace){NSStackViewGravityLeading, NSNotFound};
}

// insertArrangedSubview: would put it in whichever gravity the index falls in, so Dia's next setViews:inGravity: misses it.
void DPStackPut(NSStackView *stack, NSView *view, DPStackPlace place) {
    if (!stack || !view || place.index == NSNotFound) return;
    DPSidebarStackTry("giving a view back to its stack", ^{
        [stack insertView:view atIndex:MIN(place.index, [stack viewsInGravity:place.gravity].count) inGravity:place.gravity];
    });
}

void DPSidebarLent(NSView *view, NSStackView *stack, NSView *container) {
    if (!view) return;
    DPLent *lent = DPGet(view, &DPLentKey);
    if (lent.stack && lent.stack != stack) [(NSHashTable *)DPGet(lent.stack, &DPStackKey) removeObject:view];
    if (!stack) return lent ? DPSet(view, &DPLentKey, nil) : (void)0;
    if (!lent) DPSet(view, &DPLentKey, lent = [DPLent new]);
    lent.stack = stack, lent.container = container;
    NSHashTable *table = DPGet(stack, &DPStackKey);
    if (!table) DPSet(stack, &DPStackKey, table = [NSHashTable weakObjectsHashTable]);
    [table addObject:view];
    DPAnyLent = YES;
    DPInstallSidebarLend();
    if (container) DPSidebarToolbarNote(container);  // So the window's give-back finds it.
}

// No implicit animation shows a view leaving or coming back.
static void DPQuietly(void (^block)(void)) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [NSAnimationContext beginGrouping];
    NSAnimationContext.currentContext.duration = 0;
    NSAnimationContext.currentContext.allowsImplicitAnimation = NO;
    block();
    [NSAnimationContext endGrouping];
    [CATransaction commit];
}

// In the reverse order of the attach: the toggle's reorder first, so Downloads goes back at the index it was taken from.
void DPSidebarToolbarGiveBackContainer(NSView *container) {
    if (!container) return;
    DPQuietly(^{
        DPSidebarToggleLead(container, NO);
        DPSidebarNavLend(container);
        DPSidebarDownloadsDetach(container);
        DPSidebarPinnedDetach(container);
        DPSpaceState *space = DPSidebarSpaceStateOf(container);
        if (space) DPSidebarSpaceIndicator(container, space, NO);
    });
}

void DPSidebarToolbarGiveBack(NSWindow *window) {
    for (NSView *container in DPSidebarToolbarNoted())
        if (container.window == window || !container.window) DPSidebarToolbarGiveBackContainer(container);
}

// Once per turn, however many of Dia's calls gave views back: each container still holding the row takes them again, then the
// floating sidebar's toggle moves (SidebarToolbarToggle.m); both before this turn's commit, so neither hop draws.
// A few passes at most: a Dia layout that our move sets off may give back again, and what's left then waits a turn, not forever.
static void DPBeforeCommit(void) {
    for (int pass = 0; pass < 3 && (DPRetakes.count || DPToggles.count); pass++) {
        NSArray<NSView *> *containers = DPRetakes.allObjects, *toggles = DPToggles.allObjects;
        [DPRetakes removeAllObjects];
        [DPToggles removeAllObjects];
        DPQuietly(^{
            for (NSView *container in containers) {
                if (!DPSidebarToolbarHolds(container)) continue;
                if (DPSidebarToolbarWants(container, NO)) DPSidebarToolbarAttachContainer(container);
                else DPSidebarToolbarDetachContainer(container);
            }
            for (NSView *container in toggles) DPSidebarToggleLeadNow(container);
        });
    }
}

static void DPArm(void) {
    if (DPRetakeObserver) return;
    DPRetakeObserver = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, false, DPRetakeOrder,
                                                          ^(CFRunLoopObserverRef observer, CFRunLoopActivity activity) {
        CFRelease(DPRetakeObserver);  // One-shot: the run loop drops it after this call.
        DPRetakeObserver = NULL;
        DPBeforeCommit();
        if (DPRetakes.count || DPToggles.count) DPArm();
    });
    CFRunLoopAddObserver(CFRunLoopGetMain(), DPRetakeObserver, kCFRunLoopCommonModes);
}

static void DPBeforeCommitSoon(NSHashTable<NSView *> *__strong *queue, NSView *container) {
    if (!container) return;
    if (!*queue) *queue = [NSHashTable weakObjectsHashTable];
    [*queue addObject:container];
    DPArm();
}

void DPSidebarToolbarRetakeSoon(NSView *container) { DPBeforeCommitSoon(&DPRetakes, container); }
void DPSidebarToggleSoon(NSView *container) { DPBeforeCommitSoon(&DPToggles, container); }

static BOOL DPInStack(NSStackView *stack, NSView *view) {
    return [stack.arrangedSubviews containsObject:view] || [stack.views containsObject:view] || [stack.detachedViews containsObject:view];
}
BOOL DPInStackView(NSStackView *stack, NSView *view) { return DPInStack(stack, view); }

// The hooks' one question. view: a call about that view (only one we moved counts); nil: one about the whole stack or an index
// in it (any view we moved out of it counts). YES when something was given back.
static NSHashTable<NSView *> *DPLentFrom(NSStackView *stack, NSView *view) {
    if (!DPAnyLent || DPSidebarLendOff || (DPOwnMoving && !view)) return nil;
    NSHashTable<NSView *> *table = DPGet(stack, &DPStackKey);
    return table.count && (!view || [table containsObject:view]) ? table : nil;
}

static BOOL DPGiveBackFor(NSStackView *stack, NSView *view) {
    NSHashTable<NSView *> *table = DPLentFrom(stack, view);
    if (!table) return NO;
    DPSidebarGiveBacks++;
    NSArray<NSView *> *lent = table.allObjects;
    NSMutableArray<NSView *> *containers = [NSMutableArray array];
    for (NSView *each in lent) {
        NSView *container = ((DPLent *)DPGet(each, &DPLentKey)).container;
        if (container && ![containers containsObject:container]) [containers addObject:container];
    }
    for (NSView *container in containers) {
        DPSidebarToolbarGiveBack(container.window);
        for (NSView *other in DPSidebarToolbarNoted())
            if (other.window == container.window || !other.window) DPSidebarToolbarRetakeSoon(other);
    }
    for (NSView *each in lent) DPSidebarLent(each, nil, nil);  // One that couldn't go back isn't ours to answer for any more.
    return YES;
}

static void DPStack_removeView(NSStackView *self, SEL _cmd, NSView *view) {
    if (DPGiveBackFor(self, view) && !DPInStack(self, view)) return;  // Dia already let it go: nothing to remove.
    DPCallOriginal(DPStack_removeView, self, view);
}
static void DPStack_removeArranged(NSStackView *self, SEL _cmd, NSView *view) {
    if (DPGiveBackFor(self, view) && !DPInStack(self, view)) return;
    DPCallOriginal(DPStack_removeArranged, self, view);
}
static void DPStack_removeViewPrivate(NSStackView *self, SEL _cmd, NSView *view, BOOL animated, BOOL fromHierarchy) {
    if (DPGiveBackFor(self, view) && !DPInStack(self, view)) return;
    DPCallOriginal(DPStack_removeViewPrivate, self, view, animated, fromHierarchy);
}
static void DPStack_setViews(NSStackView *self, SEL _cmd, NSArray *views, NSStackViewGravity gravity) {
    DPGiveBackFor(self, nil);
    DPCallOriginal(DPStack_setViews, self, views, gravity);
}
static void DPStack_setArranged(NSStackView *self, SEL _cmd, NSArray *views) {
    DPGiveBackFor(self, nil);
    DPCallOriginal(DPStack_setArranged, self, views);
}
static void DPStack_insertView(NSStackView *self, SEL _cmd, NSView *view, NSUInteger index, NSStackViewGravity gravity) {
    DPGiveBackFor(self, nil);  // Dia's index counts the views we moved out.
    DPCallOriginal(DPStack_insertView, self, view, index, gravity);
}
static void DPStack_insertArranged(NSStackView *self, SEL _cmd, NSView *view, NSInteger index) {
    DPGiveBackFor(self, nil);
    DPCallOriginal(DPStack_insertArranged, self, view, index);
}
static void DPStack_addView(NSStackView *self, SEL _cmd, NSView *view, NSStackViewGravity gravity) {
    DPGiveBackFor(self, view);  // Re-adding one of ours.
    DPCallOriginal(DPStack_addView, self, view, gravity);
}
static void DPStack_addArranged(NSStackView *self, SEL _cmd, NSView *view) {
    DPGiveBackFor(self, view);
    DPCallOriginal(DPStack_addArranged, self, view);
}
static void DPStack_setPriority(NSStackView *self, SEL _cmd, NSStackViewVisibilityPriority priority, NSView *view) {
    DPGiveBackFor(self, view);
    DPCallOriginal(DPStack_setPriority, self, priority, view);
}
static void DPStack_setSpacing(NSStackView *self, SEL _cmd, CGFloat spacing, NSView *view) {
    DPGiveBackFor(self, view);
    DPCallOriginal(DPStack_setSpacing, self, spacing, view);
}
// Reads give back only a view that's really out of the stack, where AppKit would throw.
static NSStackViewVisibilityPriority DPStack_priority(NSStackView *self, SEL _cmd, NSView *view) {
    if (DPLentFrom(self, view) && !DPInStack(self, view)) DPGiveBackFor(self, view);
    return DPCallOriginal(DPStack_priority, self, view);
}
static CGFloat DPStack_spacing(NSStackView *self, SEL _cmd, NSView *view) {
    if (DPLentFrom(self, view) && !DPInStack(self, view)) DPGiveBackFor(self, view);
    return DPCallOriginal(DPStack_spacing, self, view);
}

void DPInstallSidebarLend(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class stack = NSStackView.class;
        DPHookClass(stack, @selector(removeView:), (IMP)DPStack_removeView);
        DPHookClass(stack, @selector(removeArrangedSubview:), (IMP)DPStack_removeArranged);
        SEL private = NSSelectorFromString(@"_removeView:animated:removeFromViewHierarchy:");  // Where Dia's removes end up.
        if ([stack instancesRespondToSelector:private]) DPHookClass(stack, private, (IMP)DPStack_removeViewPrivate);
        DPHookClass(stack, @selector(setViews:inGravity:), (IMP)DPStack_setViews);
        if ([stack instancesRespondToSelector:@selector(setArrangedSubviews:)])
            DPHookClass(stack, @selector(setArrangedSubviews:), (IMP)DPStack_setArranged);
        DPHookClass(stack, @selector(insertView:atIndex:inGravity:), (IMP)DPStack_insertView);
        DPHookClass(stack, @selector(insertArrangedSubview:atIndex:), (IMP)DPStack_insertArranged);
        DPHookClass(stack, @selector(addView:inGravity:), (IMP)DPStack_addView);
        DPHookClass(stack, @selector(addArrangedSubview:), (IMP)DPStack_addArranged);
        DPHookClass(stack, @selector(setVisibilityPriority:forView:), (IMP)DPStack_setPriority);
        DPHookClass(stack, @selector(setCustomSpacing:afterView:), (IMP)DPStack_setSpacing);
        DPHookClass(stack, @selector(visibilityPriorityForView:), (IMP)DPStack_priority);
        DPHookClass(stack, @selector(customSpacingAfterView:), (IMP)DPStack_spacing);
    });
}
