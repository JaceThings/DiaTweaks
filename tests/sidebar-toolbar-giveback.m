#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

// Dia asking a stack to remove, replace or insert views we moved out of it (a new profile, cleared downloads, a theme change):
// AppKit threw "is not (and has to be) in stack view" and Dia aborted. Each moved kind is given back first, and moved again
// before the turn's commit.

DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
BOOL DPTabsAtTop(NSWindow *window) { return NO; }
BOOL DPSidebarClosed(NSView *view) { return NO; }
BOOL DPInFloatingSidebar(NSView *view) { return YES; }  // So the toggle moves too.
void DPRelayoutPanes(void) {}
void DPRelayoutCorner(NSView *header) {}
NSStackView *DPHeaderRow(NSView *header) {
    for (NSView *sub in header.subviews) if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

#define FLIPPED(name, super) @interface name : super @end @implementation name - (BOOL)isFlipped { return YES; } @end
@interface _TtC10TabSidebar17SidebarHeaderView : NSView {
  @public
    NSView *$__lazy_storage_$_sidebarToggleButton;
}
@end
@implementation _TtC10TabSidebar17SidebarHeaderView
- (BOOL)isFlipped { return YES; }
@end
static int gContainerLayouts;
@interface _TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView : NSView
@end
@implementation _TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView
- (BOOL)isFlipped { return YES; }
- (void)layout { gContainerLayouts++; [super layout]; }
@end
FLIPPED(_TtC5ARCUI11FlippedView, NSView)
FLIPPED(_TtC10TabSidebar26SidebarContainerFooterView, NSView)
FLIPPED(_TtC13NavigationBar17NavigationBarView, NSView)
FLIPPED(_TtC11ContentPane15ContentPaneView, NSView)
FLIPPED(_TtC10TabSurface19DownloadsButtonView, NSView)
FLIPPED(_TtC5ARCUI21WindowStandardButtons, NSView)
FLIPPED(_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView, NSView)

#import "sidebar-toolbar-sources.h"

static NSInteger gPinnedCount = 2;  // Dia's model: what its data source reports now.
@interface StubCell : NSCollectionViewItem
@end
@implementation StubCell
- (void)loadView { self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 30, 30)]; }
@end
// Dia's PinnedExtensionsView, with the ivars the move reads.
@interface _TtC16PinnedExtensions20PinnedExtensionsView : NSView <NSCollectionViewDataSource> {
  @public
    NSCollectionView *$__lazy_storage_$_collectionView;
    struct { NSInteger value; uint8_t tag; } renderedExtensionCountOverride;
    BOOL isContentHidden;
}
@end
@implementation _TtC16PinnedExtensions20PinnedExtensionsView
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    NSCollectionView *collection = [[NSCollectionView alloc] initWithFrame:NSZeroRect];
    collection.collectionViewLayout = [NSCollectionViewFlowLayout new];
    [collection registerClass:StubCell.class forItemWithIdentifier:@"cell"];
    collection.dataSource = self;
    $__lazy_storage_$_collectionView = collection;
    [self addSubview:collection];
    renderedExtensionCountOverride.tag = 1;
    return self;
}
- (NSInteger)collectionView:(NSCollectionView *)view numberOfItemsInSection:(NSInteger)section { return gPinnedCount; }
- (NSCollectionViewItem *)collectionView:(NSCollectionView *)view itemForRepresentedObjectAtIndexPath:(NSIndexPath *)path {
    return [view makeItemWithIdentifier:@"cell" forIndexPath:path];
}
@end
@interface _TtC13NavigationBar27NavigationBarViewController : NSViewController {
  @public
    NSControl *$__lazy_storage_$_backButton, *$__lazy_storage_$_forwardButton, *$__lazy_storage_$_reloadOrStopLoadingButton;
}
@end
@implementation _TtC13NavigationBar27NavigationBarViewController
- (void)loadView { self.view = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, 0, 500, 42)]; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Turn(void) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }

// A window with Dia's sidebar and toolbar, everything moved: Downloads to the footer, the toggle after the lights, the nav
// controls into our group, the pinned view into our host, the profile indicator dropped.
typedef struct {
    NSWindow *window;
    NSView *container, *footer, *header, *downloads, *lights, *toggle, *wrapper, *pinned, *recent;
    NSStackView *row, *bar;  // The header row; the toolbar's stack.
    NSLayoutConstraint *width, *height;  // Dia's fixed size for Downloads.
    NSControl *nav[3];
    _TtC13NavigationBar27NavigationBarViewController *controller;
} Fixture;

static Fixture Make(void) {
    Fixture f = {0};
    f.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless
                                             backing:NSBackingStoreBuffered defer:NO];
    f.window.releasedWhenClosed = NO;
    f.container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
    f.header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
    f.row = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)];
    [f.header addSubview:f.row];
    f.lights = [[_TtC5ARCUI21WindowStandardButtons alloc] initWithFrame:NSZeroRect];
    f.wrapper = [[_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView alloc] initWithFrame:NSZeroRect];
    f.downloads = [[_TtC10TabSurface19DownloadsButtonView alloc] initWithFrame:NSZeroRect];
    f.toggle = [[NSButton alloc] initWithFrame:NSZeroRect];
    f.recent = [[NSButton alloc] initWithFrame:NSZeroRect];
    ((_TtC10TabSidebar17SidebarHeaderView *)f.header)->$__lazy_storage_$_sidebarToggleButton = f.toggle;
    for (NSView *v in @[f.lights, f.wrapper, f.toggle, f.recent]) [v.widthAnchor constraintEqualToConstant:v == f.lights ? 60 : 34].active = YES;
    f.width = [f.downloads.widthAnchor constraintEqualToConstant:34];
    f.height = [f.downloads.heightAnchor constraintEqualToConstant:34];
    f.width.active = f.height.active = YES;
    [f.row setViews:@[f.lights, f.wrapper] inGravity:NSStackViewGravityLeading];
    [f.row setViews:@[f.downloads, f.toggle, f.recent] inGravity:NSStackViewGravityTrailing];
    f.footer = [[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 559, 286, 41)];
    [f.container addSubview:f.header];
    [f.container addSubview:f.footer];
    [f.container addSubview:[[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 509)]];
    [f.window.contentView addSubview:f.container];

    f.controller = [_TtC13NavigationBar27NavigationBarViewController new];
    f.bar = [[NSStackView alloc] initWithFrame:NSMakeRect(0, 0, 500, 42)];
    [f.controller.view addSubview:f.bar];
    for (int i = 0; i < 3; i++) {
        f.nav[i] = [[NSControl alloc] initWithFrame:NSMakeRect(0, 0, 28, 28)];
        [f.nav[i].widthAnchor constraintEqualToConstant:28].active = YES;
        [f.bar addView:f.nav[i] inGravity:NSStackViewGravityLeading];
    }
    f.controller->$__lazy_storage_$_backButton = f.nav[0];
    f.controller->$__lazy_storage_$_forwardButton = f.nav[1];
    f.controller->$__lazy_storage_$_reloadOrStopLoadingButton = f.nav[2];
    f.pinned = [[_TtC16PinnedExtensions20PinnedExtensionsView alloc] initWithFrame:NSMakeRect(0, 0, 60, 30)];
    [f.bar addView:f.pinned inGravity:NSStackViewGravityTrailing];
    NSView *pane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(300, 0, 500, 600)];
    [pane addSubview:f.controller.view];
    [f.window.contentView addSubview:pane];
    [DPPanes addObject:pane];
    [f.row layoutSubtreeIfNeeded];
    DPSidebarPinnedGeneration++;
    DPSidebarToolbarAttach(f.window);
    return f;
}

static DPSidebarNavView *NavOf(const Fixture *f) {
    return (DPSidebarNavView *)DPFindView(f->header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
}
static BOOL InStack(NSStackView *stack, NSView *view) {
    return [stack.views containsObject:view] || [stack.arrangedSubviews containsObject:view] || [stack.detachedViews containsObject:view];
}
// Each kind where we keep it; skip: the one Dia just took.
static BOOL DownloadsOurs(const Fixture *f) { return f->downloads.superview == f->footer && !InStack(f->row, f->downloads); }
static BOOL ToggleOurs(const Fixture *f) {
    NSArray *leading = [f->row viewsInGravity:NSStackViewGravityLeading];
    NSUInteger lights = [leading indexOfObject:f->lights];
    return lights != NSNotFound && [leading indexOfObject:f->toggle] == lights + 1;
}
static BOOL NavOurs(const Fixture *f) { return f->nav[0].superview == NavOf(f) && f->nav[2].superview == NavOf(f); }
static BOOL PinnedOurs(const Fixture *f) { return DPSidebarPinnedNativeHeld(f->container) == f->pinned && f->pinned.superview != f->bar; }
static BOOL WrapperOurs(const Fixture *f) {
    return InStack(f->row, f->wrapper) && [f->row visibilityPriorityForView:f->wrapper] == NSStackViewVisibilityPriorityNotVisible;
}
static BOOL AllOurs(const Fixture *f) { return DownloadsOurs(f) && ToggleOurs(f) && NavOurs(f) && PinnedOurs(f) && WrapperOurs(f); }

// Snapshots the state just before Core Animation commits, at this turn's BeforeWaiting.
static BOOL (^gProbe)(void);
static int gProbed = -1, gLayoutsAtProbe;
static void Spin(void) {
    static CFRunLoopObserverRef probe;
    if (!probe) {
        probe = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, true, 1999999, ^(CFRunLoopObserverRef o, CFRunLoopActivity a) {
            if (gProbe && gProbed < 0) { gProbed = gProbe(); gLayoutsAtProbe = gContainerLayouts; }
        });
        CFRunLoopAddObserver(CFRunLoopGetMain(), probe, kCFRunLoopCommonModes);
    }
    gProbed = -1;
    Turn();
}

static BOOL Throws(void (^block)(void)) {
    @try { block(); } @catch (NSException *exception) { return YES; }
    return NO;
}

typedef enum { RemoveView, RemoveArranged, SetViews } Op;
static const char *OpName[] = {"removeView:", "removeArrangedSubview:", "setViews:inGravity:"};

// Dia's own call on the stack a kind came from, as it rebuilds that stack without the view.
static BOOL DiaDrops(NSStackView *stack, NSView *view, NSArray<NSView *> *diaViews, NSStackViewGravity gravity, Op op) {
    return Throws(^{
        if (op == RemoveView) [stack removeView:view];
        else if (op == RemoveArranged) [stack removeArrangedSubview:view];
        else [stack setViews:[diaViews filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id v, id _) { return v != view; }]] inGravity:gravity];
    });
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPPanes = [NSHashTable weakObjectsHashTable];
        DPHideToolbar.on = DPToolbarInSidebar.on = YES;
        char msg[256];

        Fixture f = Make();
        CHECK(!ToggleOurs(&f) && DownloadsOurs(&f), "attach moves Downloads at once, and never the toggle inside Dia's layout");
        Turn();
        CHECK(AllOurs(&f), "attach moves every kind: Downloads, the toggle, the nav controls, the pinned view, the profile indicator");

        // The crash, as Dia hit it: with the hooks letting everything through, Dia's remove throws for a view we moved out.
        DPSidebarLendOff = YES;
        CHECK(Throws(^{ [f.row removeView:f.downloads]; }), "without the give-back, Dia's removeView: of the moved Downloads throws");
        CHECK(Throws(^{ [f.row removeArrangedSubview:f.downloads]; }), "and so does removeArrangedSubview:");
        CHECK(Throws(^{ [f.bar removeView:f.pinned]; }), "and removeView: of the moved pinned view");
        CHECK(Throws(^{ [f.bar insertArrangedSubview:[NSView new] atIndex:f.bar.arrangedSubviews.count + 1]; }),
              "and an insert at Dia's index, which still counts the views we moved");
        DPSidebarLendOff = NO;
        Turn();

        // Each kind, each of Dia's calls, on the stack it came from: no throw, the view where Dia asked, nothing of ours left on it.
        for (int kind = 0; kind < 5; kind++) {
            for (Op op = RemoveView; op <= SetViews; op++) {
                Turn();
                [f.window orderOut:nil];
                f = Make();
                Turn();
                if (!AllOurs(&f)) { CHECK(NO, "a fresh window moves every kind"); continue; }
                NSView *view = (NSView *[]){f.downloads, f.toggle, f.nav[0], f.pinned, f.wrapper}[kind];
                NSStackView *stack = kind == 2 || kind == 3 ? f.bar : f.row;
                // Dia's own list for the gravity, as Dia keeps it (the toggle trailing, the wrapper leading).
                NSStackViewGravity gravity = (NSStackViewGravity[]){NSStackViewGravityTrailing, NSStackViewGravityTrailing,
                                                                    NSStackViewGravityLeading, NSStackViewGravityTrailing, NSStackViewGravityLeading}[kind];
                NSArray *diaViews = (NSArray *[]){@[f.downloads, f.toggle, f.recent], @[f.downloads, f.toggle, f.recent],
                                                  @[f.nav[0], f.nav[1], f.nav[2]], @[f.pinned], @[f.lights, f.wrapper]}[kind];
                NSUInteger before = DPSidebarGiveBacks;
                const char *name = (const char *[]){"Downloads", "the toggle", "a nav control", "the pinned view", "the profile indicator"}[kind];
                snprintf(msg, sizeof msg, "%s: Dia's %s on its stack doesn't throw", name, OpName[op]);
                CHECK(!DiaDrops(stack, view, diaViews, gravity, op), msg);
                snprintf(msg, sizeof msg, "%s: after Dia's %s it's out of the stack, where Dia asked", name, OpName[op]);
                CHECK(![stack.arrangedSubviews containsObject:view] && (op == RemoveArranged ? view.superview == stack : !InStack(stack, view)), msg);
                snprintf(msg, sizeof msg, "%s: Dia's %s gave back what we moved, once", name, OpName[op]);
                CHECK(DPSidebarGiveBacks == before + 1, msg);
                snprintf(msg, sizeof msg, "%s: after Dia's %s no state of ours points at it", name, OpName[op]);
                CHECK(kind != 0 || (!DPSidebarDownloadsHeld(f.container) && f.downloads.superview != f.footer), msg);
                CHECK(kind != 3 || (!DPSidebarPinnedNativeHeld(f.container) && !DPPinnedNativeOf(f.pinned)), msg);
                CHECK(kind != 2 || !NavOf(&f).nativeControls.count, msg);

                // The rest move back before the commit, with no layout pass needed: one run-loop turn.
                int layouts = gContainerLayouts;
                gProbe = ^BOOL {
                    return (kind == 0 || DownloadsOurs(&f)) && (kind == 1 || ToggleOurs(&f)) && (kind == 3 || PinnedOurs(&f)) &&
                           (kind == 4 || WrapperOurs(&f)) && (kind == 2 || op == RemoveArranged || NavOurs(&f));
                };
                Spin();
                snprintf(msg, sizeof msg, "%s: after Dia's %s every other kind is ours again before the turn's commit", name, OpName[op]);
                CHECK(gProbed == 1 && gLayoutsAtProbe == layouts, msg);
                // Out of the hierarchy it stays Dia's; removeArrangedSubview: leaves it in Dia's toolbar, where we may take it again.
                snprintf(msg, sizeof msg, "%s: after Dia's %s the one Dia dropped stays dropped", name, OpName[op]);
                CHECK(![stack.arrangedSubviews containsObject:view] && (kind != 0 || f.downloads.superview != f.footer) &&
                      (kind != 3 || op == RemoveArranged || !PinnedOurs(&f)), msg);
                gProbe = nil;
            }
        }

        // A view that survives Dia's rebuild is moved again: Dia takes Downloads out and puts it back.
        Turn();
        [f.window orderOut:nil];
        f = Make();
        Turn();
        CHECK(!Throws(^{ [f.row removeView:f.downloads]; [f.row insertView:f.downloads atIndex:0 inGravity:NSStackViewGravityTrailing]; }),
              "Dia removing and re-adding Downloads doesn't throw");
        CHECK(InStack(f.row, f.downloads), "it's Dia's until the turn ends");
        gProbe = ^BOOL { return AllOurs(&f); };
        Spin();
        CHECK(gProbed == 1, "and every kind is ours again before the commit");
        gProbe = nil;
        CHECK(!Throws(^{ [f.row setViews:@[f.downloads, f.toggle, f.recent] inGravity:NSStackViewGravityTrailing]; }), "Dia setting the same views again doesn't throw");
        DPSidebarToolbarSync(f.window);
        Turn();
        CHECK(AllOurs(&f), "and a later sync moves them all again");

        // Several of Dia's calls in one turn take one give-back each but move again once.
        Turn();
        NSUInteger attaches = DPSidebarToolbarAttaches;
        CHECK(!Throws(^{
            [f.row setVisibilityPriority:NSStackViewVisibilityPriorityMustHold forView:f.downloads];
            [f.row setCustomSpacing:2 afterView:f.downloads];
            (void)[f.row visibilityPriorityForView:f.downloads];
            [f.bar removeView:f.nav[1]];
        }), "Dia's priority and spacing calls on a moved view don't throw");
        Spin();
        CHECK(DPSidebarToolbarAttaches == attaches + 1, "the moves again come in one pass for the turn");
        CHECK(DownloadsOurs(&f) && PinnedOurs(&f) && !NavOf(&f).nativeControls.count, "Downloads moves again; with forward gone, the nav controls stay Dia's");

        // Dia's header sort (ARCUI): for each place, removeView: if the stack has the view, then insertArrangedSubview:atIndex:.
        // A space or profile switch removes Downloads with removeFromSuperview and installs a new one, sized, then sorts.
        Turn();
        [f.window orderOut:nil];
        f = Make();
        Turn();
        CHECK(![f.row.views containsObject:f.downloads] && ![f.row.arrangedSubviews containsObject:f.downloads],
              "Downloads is out of the row's gravity views as well as its arranged ones");
        CHECK(!f.width.active && !f.height.active && NSEqualSizes(f.downloads.frame.size, NSMakeSize(34, 34)),
              "Dia's fixed width and height are off while we frame it, at Dia's size");
        void (^sort)(NSArray *) = ^(NSArray *order) {
            for (NSUInteger i = 0; i < order.count; i++) {
                NSView *view = order[i];
                if (i < f.row.arrangedSubviews.count && f.row.arrangedSubviews[i] == view) continue;
                CGFloat spacing = [f.row customSpacingAfterView:view];
                if ([f.row.views containsObject:view]) [f.row removeView:view];
                [f.row insertArrangedSubview:view atIndex:i];
                [f.row setCustomSpacing:spacing afterView:view];
            }
        };
        NSView *old = f.downloads;
        __block NSView *fresh;
        CHECK(!Throws(^{
            [old removeFromSuperview];
            fresh = [[_TtC10TabSurface19DownloadsButtonView alloc] initWithFrame:NSZeroRect];
            [f.row addArrangedSubview:fresh];
            [fresh.widthAnchor constraintEqualToConstant:34].active = YES;
            [fresh.heightAnchor constraintEqualToConstant:34].active = YES;
            sort(@[f.lights, f.wrapper, fresh, f.toggle, f.recent]);
        }), "Dia's Downloads reinstall and header sort don't throw");
        CHECK(!Throws(^{ sort(@[f.wrapper, f.lights, f.recent, f.toggle]); }), "nor does a sort that moves every item");
        f.downloads = fresh;
        Spin();
        CHECK(DownloadsOurs(&f) && old.superview == nil && WrapperOurs(&f) && NavOurs(&f) && PinnedOurs(&f), "the new Downloads moves to the footer, the old one stays gone");
        Turn();
        CHECK(ToggleOurs(&f), "and the toggle follows the lights again on the turn after Dia's sort");

        // Our own calls on the row while Downloads is out: the toggle and the indicator going back and moving again.
        CHECK(!Throws(^{
            DPSidebarToggleLead(f.container, NO);
            DPSidebarSpaceIndicator(f.container, DPSidebarSpaceStateOf(f.container), NO);
            DPSidebarSpaceAttach(f.container);
        }), "our own toggle and indicator calls with Downloads moved out don't throw");
        DPSidebarToolbarSync(f.window);
        Turn();
        CHECK(AllOurs(&f), "and everything is ours again");
        NSStackView *lone = [NSStackView new];
        CHECK(!DPSidebarStackTry("a test", ^{ [lone removeView:[NSView new]]; }), "an AppKit assertion in our own stack call is caught, not thrown");

        // Pinned drag-reorder: the drop gap never passes what Dia's model has now, though our cells are from before an unpin.
        {
            NSCollectionView *collection = ((_TtC16PinnedExtensions20PinnedExtensionsView *)f.pinned)->$__lazy_storage_$_collectionView;
            NSCollectionViewFlowLayout *layout = (NSCollectionViewFlowLayout *)collection.collectionViewLayout;
            CHECK([layout isKindOfClass:DPPinnedNativeLayout.class] && NSEqualSizes(layout.itemSize, NSMakeSize(30, 30)), "our layout has Dia's 30 pt cells");
            [layout prepareLayout];
            NSIndexPath *end = [layout layoutAttributesForDropTargetAtPoint:NSMakePoint(1000, 15)].indexPath;
            CHECK(end.item == 2, "past the last cell, the gap is after it");
            gPinnedCount = 1;
            end = [layout layoutAttributesForDropTargetAtPoint:NSMakePoint(1000, 15)].indexPath;
            NSIndexPath *gap = [layout layoutAttributesForInterItemGapBeforeIndexPath:[NSIndexPath indexPathForItem:5 inSection:0]].indexPath;
            CHECK(end.item == 1 && gap.item == 1, "after Dia's model shrinks, the gap is clamped to its count");
            gPinnedCount = 2;
        }

        // A split pane or Peek closing takes its toolbar out of the window: its controls go back to it, and the group looks again.
        {
            NSView *pane = f.controller.view.superview;
            CHECK(NavOurs(&f), "the nav controls are ours before the pane closes");
            [pane removeFromSuperview];
            Turn();
            CHECK(InStack(f.bar, f.nav[0]) && InStack(f.bar, f.nav[2]) && !NavOf(&f).nativeControls.count,
                  "its controls go back to its toolbar, and the group holds none");
            [f.window.contentView addSubview:pane];
            DPSidebarNavRefresh(f.window);
            Turn();
            CHECK(NavOurs(&f), "the pane back in the window gives them to the group again");
        }

        // A space or profile switch as above, but Dia lets the old Downloads go: it deallocates while we still keep its fixed
        // size, whose firstItem is unretained, so the next attach must neither read nor activate those constraints.
        {
            Fixture g;
            @autoreleasepool { g = Make(); Turn(); }
            CHECK(DownloadsOurs(&g), "a second window's Downloads is in its footer");
            __weak NSView *gone = g.downloads;
            @autoreleasepool {
                [g.downloads removeFromSuperview];
                g.downloads = nil, g.width = g.height = nil;
            }
            CHECK(gone == nil, "Dia's old Downloads deallocated");
            @autoreleasepool {
                NSView *fresh = [[_TtC10TabSurface19DownloadsButtonView alloc] initWithFrame:NSZeroRect];
                [g.row addArrangedSubview:fresh];
                g.downloads = fresh;
                DPSidebarToolbarAttach(g.window);  // The header's next layout.
            }
            CHECK(DownloadsOurs(&g), "the new one moves to the footer");
            [g.window orderOut:nil];
        }

        // Dia's toolbar stack deallocates while we hold its pinned extensions: Dia's constraints between the two now have a
        // dangling item, and activating one crashes in AppKit, so giving the view back must leave them off.
        {
            Fixture g;
            @autoreleasepool { g = Make(); Turn(); }
            CHECK(PinnedOurs(&g), "a second window's pinned extensions are ours");
            __weak NSView *gone = g.bar;
            @autoreleasepool {
                DPSidebarPinnedDetach(g.container);
                [g.pinned.leadingAnchor constraintEqualToAnchor:g.bar.leadingAnchor].active = YES;  // Dia's, kept to give back.
                DPSidebarPinnedRefresh(g.window);
                CHECK(PinnedOurs(&g), "taken again with Dia's constraint to its stack");
                [g.bar removeFromSuperview];
                g.bar = nil;
            }
            CHECK(gone == nil, "Dia's toolbar stack deallocated");
            CHECK(!Throws(^{ DPSidebarToolbarGiveBackContainer(g.container); }) && g.pinned.superview == nil,
                  "the pinned view comes back with no stack to go to, and nothing activates against the gone one");
            [g.window orderOut:nil];
        }

        // Stacks we moved nothing out of, and Dia's calls about views we didn't move, are untouched.
        NSUInteger before = DPSidebarGiveBacks;
        NSStackView *other = [NSStackView new];
        NSView *a = [NSView new], *b = [NSView new];
        [other addArrangedSubview:a];
        CHECK(Throws(^{ [other removeView:b]; }), "an unrelated stack still throws for a view it doesn't have, as AppKit does");
        [other insertArrangedSubview:b atIndex:0];
        [other removeView:a];
        CHECK([other.arrangedSubviews isEqual:@[b]], "and works as always");
        [f.row removeView:f.recent];
        CHECK(DPSidebarGiveBacks == before && DownloadsOurs(&f) && !InStack(f.row, f.recent), "Dia removing a view we didn't move from our stack gives nothing back");

        // Detach gives back through the same entry point and leaves nothing marked.
        DPSidebarToolbarDetach(f.window);
        CHECK(InStack(f.row, f.downloads) && f.pinned.superview == f.bar && !Throws(^{ [f.row removeView:f.downloads]; [f.bar removeView:f.pinned]; }),
              "detach puts every kind back, so Dia's calls work as without us");
        CHECK(f.width.active && f.height.active, "and Dia's fixed width and height are on again");
        CHECK(DPSidebarGiveBacks == before, "with nothing of ours left to give back");
        [f.window orderOut:nil];

        printf(failures ? "sidebar-toolbar-giveback: %d failures\n" : "sidebar-toolbar-giveback: ok\n", failures);
    }
    return failures ? 1 : 0;
}
