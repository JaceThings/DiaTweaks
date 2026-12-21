#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
BOOL DPTabsAtTop(NSWindow *window) { return NO; }
BOOL DPSidebarClosed(NSView *view) { return NO; }
BOOL DPInFloatingSidebar(NSView *view) { return NO; }
void DPRelayoutPanes(void) {}
void DPRelayoutCorner(NSView *header) {}
NSStackView *DPHeaderRow(NSView *header) {
    for (NSView *sub in header.subviews) if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

#define FLIPPED(name, super) @interface name : super @end @implementation name - (BOOL)isFlipped { return YES; } @end
FLIPPED(_TtC10TabSidebar17SidebarHeaderView, NSView)
FLIPPED(_TtC5ARCUI11FlippedView, NSView)
FLIPPED(_TtC10TabSidebar26SidebarContainerFooterView, NSView)
FLIPPED(_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView, NSView)

#import "sidebar-toolbar-sources.h"


// A stub of Dia's PinnedExtensionsView, hidden and capped at 0 in a hidden toolbar as Dia keeps it, with the ivars the move uses.
@interface StubCell : NSCollectionViewItem
@end
@implementation StubCell
- (void)loadView { self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 30, 30)]; }
@end
FLIPPED(_TtC13NavigationBar17NavigationBarView, NSView)
@interface _TtC16PinnedExtensions20PinnedExtensionsView : NSView <NSCollectionViewDataSource> {
  @public
    NSCollectionView *$__lazy_storage_$_collectionView;
    struct { NSInteger value; uint8_t tag; } renderedExtensionCountOverride;
    BOOL isContentHidden;
}
@property NSInteger total;
@property int frameWrites, counts;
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
- (BOOL)isFlipped { return YES; }
- (void)setFrameSize:(NSSize)size { self.frameWrites++; [super setFrameSize:size]; }
- (NSInteger)collectionView:(NSCollectionView *)view numberOfItemsInSection:(NSInteger)section {
    self.counts++;
    return renderedExtensionCountOverride.tag == 0 ? renderedExtensionCountOverride.value : self.total;
}
- (NSCollectionViewItem *)collectionView:(NSCollectionView *)view itemForRepresentedObjectAtIndexPath:(NSIndexPath *)path {
    return [view makeItemWithIdentifier:@"cell" forIndexPath:path];
}
- (void)layout { [super layout]; $__lazy_storage_$_collectionView.frame = self.bounds; }
@end
typedef _TtC16PinnedExtensions20PinnedExtensionsView StubPinned;
static int gToolbarWalks;
@interface WalkedToolbar : _TtC13NavigationBar17NavigationBarView
@end
@implementation WalkedToolbar
- (NSArray<NSView *> *)subviews { gToolbarWalks++; return super.subviews; }
@end
// Dia's toolbar controller, whose view is the toolbar in the page's pane: where the pinned view is looked for.
@interface _TtC13NavigationBar27NavigationBarViewController : NSViewController
@end
@implementation _TtC13NavigationBar27NavigationBarViewController
- (void)loadView { self.view = [[WalkedToolbar alloc] initWithFrame:NSMakeRect(0, 0, 800, 42)]; }
@end
FLIPPED(_TtC11ContentPane15ContentPaneView, NSView)
// A Dia that retyped the cap to a plain Int: the next ivar starts right after it, so a tag byte written at +8 would land in it.
@interface RetypedPinned : NSView <NSCollectionViewDataSource> {
  @public
    NSCollectionView *$__lazy_storage_$_collectionView;
    NSInteger renderedExtensionCountOverride;
    uint8_t neighbour;
    BOOL isContentHidden;
}
@end
@implementation RetypedPinned
- (NSInteger)collectionView:(NSCollectionView *)view numberOfItemsInSection:(NSInteger)section { return 3; }
- (NSCollectionViewItem *)collectionView:(NSCollectionView *)view itemForRepresentedObjectAtIndexPath:(NSIndexPath *)path { return nil; }
@end
typedef _TtC13NavigationBar27NavigationBarViewController BarController;

// The page's pane with Dia's toolbar in it, in the window.
static NSView *AddToolbar(NSWindow *window, BarController *__strong *out) {
    BarController *controller = [BarController new];
    NSView *pane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(300, 0, 500, 600)];
    [pane addSubview:controller.view];
    [window.contentView addSubview:pane];
    [DPPanes addObject:pane];
    *out = controller;
    return controller.view;
}

static NSView *Hosts(NSView *container) {
    for (NSView *view in container.subviews) if ([view isKindOfClass:DPPinnedNativeHost.class]) return view;
    return nil;
}
static NSRect CellFrame(NSCollectionView *view, NSInteger i) { return [view.collectionViewLayout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]].frame; }

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Turn(NSTimeInterval seconds) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; }

static NSEvent *Ev(void) { return [NSEvent mouseEventWithType:NSEventTypeMouseMoved location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil eventNumber:0 clickCount:0 pressure:0]; }

// Dia's own PinnedExtensionsView moved out of the hidden toolbar: inline under six, a grid from six, restored on detach.
static void NativePinned(NSWindow *window, NSView *container, NSView *header, NSStackView *stack, NSView *tabs, NSRect diaTabs) {
    DPSidebarToolbarDetach(window);
    tabs.frame = diaTabs;
    BarController *controller;
    NSView *toolbar = AddToolbar(window, &controller);
    NSView *before = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 296, 42)], *after = [[NSView alloc] initWithFrame:NSMakeRect(500, 0, 30, 42)];
    StubPinned *pinned = [[StubPinned alloc] initWithFrame:NSMakeRect(300, 6, 0, 0)];
    for (NSView *view in @[before, pinned, after]) [toolbar addSubview:view];
    NSLayoutConstraint *leading = [pinned.leadingAnchor constraintEqualToAnchor:before.trailingAnchor constant:4];
    NSLayoutConstraint *width = [pinned.widthAnchor constraintEqualToConstant:0];
    leading.active = width.active = YES;
    pinned.hidden = YES;
    pinned->isContentHidden = YES;
    pinned->renderedExtensionCountOverride.value = 0;
    pinned->renderedExtensionCountOverride.tag = 0;  // Dia caps it at nothing while the toolbar is hidden.
    pinned.total = 3;
    NSCollectionView *collection = pinned->$__lazy_storage_$_collectionView;
    NSCollectionViewLayout *diaLayout = collection.collectionViewLayout;
    StubPinned *other = [[StubPinned alloc] initWithFrame:NSMakeRect(0, 0, 10, 10)];  // Another, never ours.
    NSAutoresizingMaskOptions mask = pinned.autoresizingMask;

    DPSidebarPinnedGeneration++;  // As Dia's view arriving in the window does.
    DPSidebarToolbarAttach(window);
    DPSidebarFieldView *field = (DPSidebarFieldView *)DPSidebarField(window);
    NSView *host = field.pinnedTiles.firstObject;
    [container layoutSubtreeIfNeeded];
    CHECK(gToolbarWalks > 0, "the first attach looks in Dia's toolbar");
    CHECK(field.pinnedTiles.count == 1 && [host isKindOfClass:DPPinnedNativeHost.class] && pinned.superview == host, "3 pinned: Dia's view sits in the field");
    CHECK(NSEqualSizes(host.frame.size, NSMakeSize(94, 30)) && NSEqualRects(pinned.frame, host.bounds), "inline: Dia's 30 pt cells, 32 apart");
    CHECK(NSMaxX(host.frame) == NSWidth(field.bounds) - 8 && NSMinY(tabs.frame) == NSMaxY(field.frame) + 6,
          "inline: right-aligned in the field; the tab area under the field");
    CHECK(!pinned.hidden && !pinned->isContentHidden && pinned->renderedExtensionCountOverride.tag == 1, "shown, not content-hidden and uncapped while ours");
    CHECK([collection.collectionViewLayout isKindOfClass:DPPinnedNativeLayout.class] && [collection numberOfItemsInSection:0] == 3,
          "our layout, with all three cells");
    CHECK(NSEqualRects(CellFrame(collection, 2), NSMakeRect(64, 0, 30, 30)), "the third cell is 64 pt in");
    CHECK(![toolbar.constraints containsObject:leading] && !width.active, "Dia's constraints are off while it's ours");
    [field layoutSubtreeIfNeeded];
    CGFloat labelFull = NSWidth(field.label.frame);
    [field mouseEntered:Ev()];
    [field layoutSubtreeIfNeeded];
    CHECK(NSMaxX(host.frame) == NSMinX(field.linkButton.frame) && NSWidth(field.label.frame) == labelFull - 48,
          "with the buttons shown Dia's icons sit before them");
    CHECK(NSMaxX(field.label.frame) <= NSMinX(host.frame), "the host label stops before the icons");
    [field mouseExited:Ev()];
    [field layoutSubtreeIfNeeded];

    // Dia's toolbar hiding, framing, emptying it, or swapping the layout: undone while it's ours, and only for ours.
    pinned.hidden = YES;
    pinned.frame = NSMakeRect(300, 6, 0, 0);
    pinned->isContentHidden = YES;
    pinned->renderedExtensionCountOverride.tag = 0;
    collection.collectionViewLayout = [NSCollectionViewFlowLayout new];
    pinned.needsLayout = YES;
    [pinned layoutSubtreeIfNeeded];
    CHECK(!pinned.hidden && NSEqualRects(pinned.frame, host.bounds) && !pinned->isContentHidden && pinned->renderedExtensionCountOverride.tag == 1,
          "Dia's hide, frame, content-hide and cap don't hold while it's ours");
    CHECK([collection.collectionViewLayout isKindOfClass:DPPinnedNativeLayout.class], "a swapped layout is replaced by ours again");
    other.hidden = YES;
    other.frame = NSMakeRect(1, 2, 3, 4);
    other->isContentHidden = YES;
    other.needsLayout = YES;
    [other layoutSubtreeIfNeeded];
    CHECK(other.hidden && NSEqualRects(other.frame, NSMakeRect(1, 2, 3, 4)) && other->isContentHidden, "a view that isn't ours is left alone");
    [toolbar addSubview:pinned];  // Dia's toolbar taking it back: ours again on a later turn.
    Turn(0.05);
    CHECK(pinned.superview == host && field.pinnedTiles.firstObject == host, "Dia re-adding it to the toolbar: taken back into the field");

    // Six: Dia reloads; the view leaves the field for a six-column grid under it, and the tab area follows.
    pinned.total = 6;
    [collection reloadData];
    [collection layoutSubtreeIfNeeded];
    Turn(0.05);
    [container layoutSubtreeIfNeeded];
    CHECK(field.pinnedTiles.count == 0 && host.superview == container && pinned.superview == host, "6 pinned: out of the field, into the grid");
    CHECK(NSEqualRects(host.frame, NSMakeRect(6, NSMaxY(field.frame) + 6, 274, 34)) && NSMinY(tabs.frame) == NSMaxY(host.frame) + 6,
          "the grid is field-wide under the field; the tab area at grid.maxY + 6");
    [collection layoutSubtreeIfNeeded];
    CGFloat tile = (274 - 30) / 6.0;
    CHECK(NSEqualRects(CellFrame(collection, 0), NSMakeRect(round((tile - 30) / 2), 2, 30, 30)), "the first cell is centred in its 34 pt tile");
    CHECK(fabs(NSMidX(CellFrame(collection, 5)) - (5 * (tile + 6) + tile / 2)) < 1, "the sixth cell is centred in the last column, 6 pt gaps");
    CHECK(DPSidebarRowsBottom(container) == NSMaxY(host.frame), "the rows end at the grid");
    pinned.total = 8;
    [collection reloadData];
    DPSidebarToolbarAttach(window);
    [container layoutSubtreeIfNeeded];
    [collection layoutSubtreeIfNeeded];
    CHECK(NSHeight(host.frame) == 74 && NSMinY(tabs.frame) == NSMaxY(host.frame) + 6, "8 pinned: two rows, and the tab area follows");
    CHECK(NSMinY(CellFrame(collection, 6)) == 42, "the seventh cell starts the second row");
    tabs.frame = diaTabs;
    CHECK(NSMinY(tabs.frame) == NSMaxY(host.frame) + 6, "Dia laying the tab area out again keeps it under the grid");

    // Steady state: no walk of Dia's toolbar, no frame write on Dia's view, nothing moves.
    int walks = gToolbarWalks, writes = pinned.frameWrites;
    NSRect hostFrame = host.frame, tabsFrame = tabs.frame;
    for (int i = 0; i < 5; i++) { container.needsLayout = YES; [container layoutSubtreeIfNeeded]; DPSidebarToolbarAttach(window); }
    CHECK(gToolbarWalks == walks && pinned.frameWrites == writes, "no walks and no frame writes in the steady state");
    CHECK(NSEqualRects(host.frame, hostFrame) && NSEqualRects(tabs.frame, tabsFrame), "and nothing moves");

    // Side by side, the panes show their toolbars whole: Dia's view goes back where it was, with its frame and constraints, and
    // the grid goes. When the split is over the next refresh borrows it again.
    gWindowSplit = YES;
    DPSidebarPinnedRefresh(window);
    CHECK(pinned.superview == toolbar && [toolbar.subviews isEqualToArray:(@[before, pinned, after])] && pinned.hidden && pinned.autoresizingMask == mask &&
              NSEqualRects(pinned.frame, NSMakeRect(300, 6, 0, 0)) && ![collection.collectionViewLayout isKindOfClass:DPPinnedNativeLayout.class],
          "a split gives Dia's pinned view back at its index in its toolbar, with its frame, hidden state, and not our layout");
    CHECK([toolbar.constraints containsObject:leading] && width.active, "and Dia's constraints on it");
    CHECK(!Hosts(container) && field.pinnedTiles.count == 0, "and the sidebar holds no grid and no icons");
    DPSidebarPinnedRefresh(window);
    CHECK(pinned.superview == toolbar && !Hosts(container), "refreshing again during the split borrows nothing");
    gWindowSplit = NO;
    DPSidebarPinnedRefresh(window);
    [container layoutSubtreeIfNeeded];
    CHECK(pinned.superview != toolbar && [pinned.superview isKindOfClass:DPPinnedNativeHost.class] && Hosts(container),
          "when the split is over, Dia's pinned view is borrowed again");

    // Compact Sidebar Header: a shorter header moves the grid and tab area up with the row.
    DPSidebarToolbarDetach(window);
    header.frame = NSMakeRect(0, 0, 286, 40);
    stack.frame = NSMakeRect(18, 0, 262, 34);
    tabs.frame = NSMakeRect(0, 40, 286, 999);
    DPSidebarToolbarAttach(window);
    field = (DPSidebarFieldView *)DPSidebarField(window);
    host = DPSidebarPinnedNativeGrid(container);
    CHECK(NSMinY(field.frame) == 41 && NSMinY(host.frame) == 81 && NSMinY(tabs.frame) == 161,
          "a shorter header: field at 41, grid (two rows) at 81, tab area at 161");
    DPSidebarToolbarDetach(window);
    CHECK(NSEqualRects(tabs.frame, NSMakeRect(0, 40, 286, 999)) && !Hosts(container), "detach restores the tab area and removes the grid");
    header.frame = NSMakeRect(0, 0, 286, 50);
    stack.frame = NSMakeRect(18, 4, 262, 34);
    tabs.frame = diaTabs;
    DPSidebarToolbarAttach(window);
    host = DPSidebarPinnedNativeGrid(container);
    field = (DPSidebarFieldView *)DPSidebarField(window);

    // Dia taking it back again and again: it stays Dia's, and nothing shows instead.
    Turn(2.1);  // Past the earlier re-add.
    for (int i = 0; i < 3; i++) { [toolbar addSubview:pinned]; Turn(0.02); }
    CHECK(pinned.superview == host, "a few re-adds are taken back");
    [toolbar addSubview:pinned];
    Turn(0.05);
    CHECK(pinned.superview == toolbar && [toolbar.subviews indexOfObject:pinned] == 1 && !field.pinnedTiles.count && !Hosts(container),
          "a fourth within two seconds: given back, and no stand-in");
    DPSidebarToolbarDetach(window);
    DPSidebarToolbarAttach(window);
    field = (DPSidebarFieldView *)DPSidebarField(window);
    host = DPSidebarPinnedNativeGrid(container);
    [container layoutSubtreeIfNeeded];
    CHECK(host && pinned.superview == host, "a fresh attach takes it again");

    // Detach: back exactly as Dia had it, with Dia's last values.
    DPSidebarToolbarDetach(window);
    CHECK(pinned.superview == toolbar && [toolbar.subviews indexOfObject:pinned] == 1 && !host.superview, "detach: back in the toolbar at its index");
    CHECK(NSEqualRects(pinned.frame, NSMakeRect(300, 6, 0, 0)) && pinned.hidden && pinned.autoresizingMask == mask && pinned.translatesAutoresizingMaskIntoConstraints,
          "its frame, hidden state and mask");
    CHECK([toolbar.constraints containsObject:leading] && leading.active && width.active, "its constraints");
    CHECK(collection.collectionViewLayout != diaLayout && ![collection.collectionViewLayout isKindOfClass:DPPinnedNativeLayout.class],
          "the layout Dia set last");
    CHECK(pinned->isContentHidden && pinned->renderedExtensionCountOverride.tag == 0 && pinned->renderedExtensionCountOverride.value == 0,
          "Dia's content-hidden and cap");
    CHECK(NSEqualRects(tabs.frame, diaTabs) && !Hosts(container), "the tab area is Dia's again");
    pinned.hidden = NO;
    pinned.frame = NSMakeRect(300, 6, 10, 10);
    CHECK(!pinned.hidden && NSEqualRects(pinned.frame, NSMakeRect(300, 6, 10, 10)), "Dia's writes go through once it's back");
    pinned.hidden = YES;
    pinned.frame = NSMakeRect(300, 6, 0, 0);

    // The class missing (another Dia): nothing shows, and Dia's view stays put.
    const char *name = DPPinnedNativeClass;
    DPPinnedNativeClass = "_TtC16PinnedExtensions99Missing";
    DPSidebarToolbarAttach(window);
    field = (DPSidebarFieldView *)DPSidebarField(window);
    CHECK(!field.pinnedTiles.count && !Hosts(container) && pinned.superview == toolbar, "no class: nothing in the field, and Dia's view stays put");
    DPSidebarToolbarDetach(window);

    // The cap retyped to an Int (the next ivar right after it): the layout check fails, nothing is written, nothing is taken.
    RetypedPinned *retyped = [[RetypedPinned alloc] initWithFrame:NSMakeRect(0, 0, 10, 10)];
    retyped->$__lazy_storage_$_collectionView = [[NSCollectionView alloc] initWithFrame:NSZeroRect];
    retyped->renderedExtensionCountOverride = 0;
    retyped->neighbour = 42;
    [toolbar addSubview:retyped];
    DPPinnedNativeClass = "RetypedPinned";
    DPSidebarToolbarAttach(window);
    field = (DPSidebarFieldView *)DPSidebarField(window);
    CHECK(!DPPinnedNativeHasIvars(retyped) && !DPDiaIvar(retyped, "renderedExtensionCountOverride", 9), "a retyped cap fails the layout check");
    CHECK(retyped.superview == toolbar && retyped->neighbour == 42 && !field.pinnedTiles.count, "and isn't taken: its neighbour untouched, nothing shows");
    DPSidebarToolbarDetach(window);
    [retyped removeFromSuperview];
    DPPinnedNativeClass = name;
    DPSidebarToolbarAttach(window);
    field = (DPSidebarFieldView *)DPSidebarField(window);
    CHECK(pinned.superview == DPSidebarPinnedNativeGrid(container) || pinned.superview.superview == field, "with it back, Dia's view again");
    DPSidebarToolbarDetach(window);
    [toolbar.superview removeFromSuperview];
}

// A window closed while the sidebar holds Dia's view: once the container goes (modelled as its dealloc does it, taking its
// associated objects and subviews with it, since AppKit's own teardown timing isn't the test's), nothing of ours keeps the view.
static void ClosedWindowLeaks(void) {
    __weak NSView *weakPinned;
    __weak DPPinnedNativeHost *weakHost;
    @autoreleasepool {
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        window.releasedWhenClosed = NO;
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        [container addSubview:[[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)]];
        [container addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 560, 286, 40)]];
        [container addSubview:[[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 510)]];
        [window.contentView addSubview:container];
        BarController *controller;
        NSView *toolbar = AddToolbar(window, &controller);
        StubPinned *pinned = [[StubPinned alloc] initWithFrame:NSMakeRect(300, 6, 0, 0)];
        pinned.total = 2;
        [toolbar addSubview:pinned];
        DPSidebarPinnedGeneration++;
        DPSidebarToolbarAttach(window);
        CHECK([pinned.superview isKindOfClass:DPPinnedNativeHost.class], "the leak check's window holds Dia's view");
        weakPinned = pinned, weakHost = (DPPinnedNativeHost *)pinned.superview;
        [window close];
        for (NSView *sub in container.subviews.copy) [sub removeFromSuperview];
        objc_removeAssociatedObjects(container);
    }
    Turn(0.1);
    CHECK(!weakHost && !weakPinned, "with the window closed, Dia's pinned view and our host are freed: no cycle through our state");
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPPanes = [NSHashTable weakObjectsHashTable];
        DPHideToolbar.on = YES;
        DPToolbarInSidebar.on = YES;
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        [window.contentView addSubview:container];
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSStackView *stack = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)];
        [header addSubview:stack];
        NSView *tabs = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 989)];
        [container addSubview:header];
        [container addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 1039, 286, 41)]];
        [container addSubview:tabs];
        NSRect dia = tabs.frame;
        DPInstallSidebarPinned();

        // No Dia view to move: nothing in the field, and the tab area starts one gap under it.
        DPSidebarToolbarAttach(window);
        DPSidebarFieldView *field = (DPSidebarFieldView *)DPSidebarField(window);
        CHECK(field && NSEqualRects(field.frame, NSMakeRect(6, 45, 274, 34)), "the field is where it was");
        CHECK(field.pinnedTiles.count == 0 && !Hosts(container), "no Dia view: no icons and no grid");
        CHECK(NSMinY(tabs.frame) == NSMaxY(field.frame) + 6, "the tab area starts at field.maxY + 6");

        // Hover: the buttons are hidden until the pointer is over the field, fade over 0.12 s, and stay while the panel is up.
        CHECK(field.linkButton.alphaValue == 0 && field.siteButton.alphaValue == 0 && !field.buttonsShown, "the buttons start hidden");
        [field mouseEntered:Ev()];
        Turn(0.4);
        CHECK(field.linkButton.alphaValue == 1 && field.siteButton.alphaValue == 1 && field.buttonsShown, "the pointer over the field shows the buttons");
        [field mouseExited:Ev()];
        Turn(0.4);
        CHECK(field.linkButton.alphaValue == 0 && field.siteButton.alphaValue == 0 && !field.buttonsShown, "the pointer leaving hides them");
        [field mouseEntered:Ev()];
        gStubPanelUp = YES;
        [field mouseExited:Ev()];
        Turn(0.4);
        CHECK(field.linkButton.alphaValue == 1 && field.buttonsShown, "the buttons stay while the site panel is open");
        gStubPanelUp = NO;
        [NSNotificationCenter.defaultCenter postNotificationName:DPSitePanelDidChangeNotification object:NSWindow.new];
        Turn(0.4);
        CHECK(field.linkButton.alphaValue == 1 && field.buttonsShown, "another window's panel closing leaves them");
        [NSNotificationCenter.defaultCenter postNotificationName:DPSitePanelDidChangeNotification object:field.window];
        Turn(0.4);
        CHECK(field.linkButton.alphaValue == 0 && !field.buttonsShown, "and fade when it closes with the pointer gone");

        NativePinned(window, container, header, stack, tabs, dia);
        ClosedWindowLeaks();

        if (failures) return 1;
        puts("PASS: Toolbar in Sidebar pinned extensions and hover buttons");
    }
    return 0;
}
