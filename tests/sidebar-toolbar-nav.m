// Toolbar in Sidebar moving Dia's own back, forward and reload/stop into the sidebar header (SidebarToolbarNavNative.m).
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
static BOOL gTabsAtTop, gClosed, gFloating;
BOOL DPTabsAtTop(NSWindow *window) { return gTabsAtTop; }
BOOL DPSidebarClosed(NSView *view) { return gClosed; }
BOOL DPInFloatingSidebar(NSView *view) { return gFloating; }
void DPRelayoutPanes(void) {}
void DPRelayoutCorner(NSView *header) {}
NSStackView *DPHeaderRow(NSView *header) {
    for (NSView *sub in header.subviews) if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

@interface _TtC10TabSidebar17SidebarHeaderView : NSView
@end
@implementation _TtC10TabSidebar17SidebarHeaderView
- (BOOL)isFlipped { return YES; }  // As Dia's is.
@end
@interface _TtC5ARCUI11FlippedView : NSView
@end
@implementation _TtC5ARCUI11FlippedView
@end
@interface _TtC10TabSidebar26SidebarContainerFooterView : NSView
@end
@implementation _TtC10TabSidebar26SidebarContainerFooterView
@end
@interface TabAreaC : _TtC5ARCUI11FlippedView
@end
@implementation TabAreaC
@end
@interface TabAreaA : _TtC5ARCUI11FlippedView
@end
@implementation TabAreaA
@end
@interface TabAreaB : _TtC5ARCUI11FlippedView
@end
@implementation TabAreaB
@end
@interface _TtC13NavigationBar16AssistantBarView : NSView
@end
@implementation _TtC13NavigationBar16AssistantBarView
@end
static int gBarWalks, gIconFrames, gPresses;
@interface _TtC13NavigationBar17NavigationBarView : NSView
@end
@implementation _TtC13NavigationBar17NavigationBarView
- (NSArray *)subviews { gBarWalks++; return super.subviews; }  // Every tree walk reads it.
@end
// Dia's InteractiveIconControl<…>: clicks go to a closure, which accessibilityPerformPress runs.
@interface NavIcon : NSControl
@end
@implementation NavIcon
- (void)setFrame:(NSRect)frame { gIconFrames++; [super setFrame:frame]; }
- (BOOL)accessibilityPerformPress { gPresses++; return YES; }
@end
static BOOL gDiaTakesBack;  // Dia's layout re-adds and re-frames its controls, as it might.
@interface _TtC13NavigationBar27NavigationBarViewController : NSViewController {
@public
    NSControl *$__lazy_storage_$_backButton, *$__lazy_storage_$_forwardButton, *$__lazy_storage_$_reloadOrStopLoadingButton;
}
@end
@implementation _TtC13NavigationBar27NavigationBarViewController
- (void)loadView { self.view = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, 0, 400, 42)]; }
- (void)viewWillLayout {
    if (!gDiaTakesBack) return;
    NSControl *controls[] = {$__lazy_storage_$_backButton, $__lazy_storage_$_forwardButton, $__lazy_storage_$_reloadOrStopLoadingButton};
    for (int i = 0; i < 3; i++) { [self.view addSubview:controls[i]]; controls[i].frame = NSMakeRect(200 + 30 * i, 0, 30, 30); }
}
@end
// A controller Dia renamed: not the class we look for.
@interface RenamedController : NSViewController
@end
@implementation RenamedController
- (void)loadView { self.view = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, 0, 400, 42)]; }
@end
@interface _TtC11ContentPane15ContentPaneView : NSView
@end
@implementation _TtC11ContentPane15ContentPaneView
@end
@interface _TtC15TabPresentation12PeekHostView : NSView
@end
@implementation _TtC15TabPresentation12PeekHostView
@end
@interface _TtC7TabList11TabListView : NSView
@end
@implementation _TtC7TabList11TabListView
@end
@interface _TtC10TabSidebar17SpaceSwitcherView : NSView
@end
@implementation _TtC10TabSidebar17SpaceSwitcherView
@end
@interface _TtC10TabSidebar24FooterOverflowButtonView : NSView
@end
@implementation _TtC10TabSidebar24FooterOverflowButtonView
@end
@interface _TtC10DiaLibrary17LibraryButtonView : NSView
@end
@implementation _TtC10DiaLibrary17LibraryButtonView
@end
@interface _TtC10TabSurface19DownloadsButtonView : NSView
@end
@implementation _TtC10TabSurface19DownloadsButtonView
@end
@interface _TtC10TabSidebar17SidebarCornerView : NSView
@end
@implementation _TtC10TabSidebar17SidebarCornerView
@end

@interface _TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView : NSView
@end
@implementation _TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView
- (BOOL)isFlipped { return YES; }
@end

#import "sidebar-toolbar-sources.h"

// Dia's own ⌘L popover, as the field finds it.
static int gPopoverCancels;
@interface _TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView : NSView
@end
@implementation _TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView
@end
@interface BarText : NSTextView
@end
@implementation BarText
- (void)doCommandBySelector:(SEL)selector {
    if (selector != @selector(cancelOperation:)) return [super doCommandBySelector:selector];
    gPopoverCancels++;
    [self.superview removeFromSuperview];
}
@end


@interface Clicker : NSObject
@end
static int gClicks;
@implementation Clicker
- (void)hit:(id)sender { gClicks++; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Turn(void) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }  // Resets DPMayAdjust's counts.
static DPSidebarNavView *NavIn(NSView *header) {
    return (DPSidebarNavView *)DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
}

typedef _TtC13NavigationBar27NavigationBarViewController Controller;
// Dia's toolbar in a pane: a view before and after the three controls, as the real bar has.
static Controller *MakeBar(NSView *pane, NSControl *__strong out[3]) {
    Controller *vc = [Controller new];
    NSView *bar = vc.view;
    [bar addSubview:[[NSView alloc] initWithFrame:NSMakeRect(0, 0, 4, 4)]];
    for (int i = 0; i < 3; i++) {
        out[i] = [[NavIcon alloc] initWithFrame:NSMakeRect(8 + 34 * i, 6, 30, 30)];
        out[i].autoresizingMask = NSViewMaxXMargin;
        [bar addSubview:out[i]];
    }
    [bar addSubview:[[NSView alloc] initWithFrame:NSMakeRect(300, 0, 40, 42)]];
    vc->$__lazy_storage_$_backButton = out[0], vc->$__lazy_storage_$_forwardButton = out[1], vc->$__lazy_storage_$_reloadOrStopLoadingButton = out[2];
    [pane addSubview:bar];
    return vc;
}

static BOOL Placed(NSControl *__strong c[3], NSView *nav, CGFloat size) {
    for (int i = 0; i < 3; i++) if (c[i].superview != nav || !NSEqualRects(c[i].frame, NSMakeRect(i * (size + 2), 0, size, size))) return NO;
    return YES;
}

static BOOL Home(NSControl *__strong c[3], NSView *bar, NSArray *subviews) {
    if (![bar.subviews isEqualToArray:subviews]) return NO;
    for (int i = 0; i < 3; i++)
        if (!NSEqualRects(c[i].frame, NSMakeRect(8 + 34 * i, 6, 30, 30)) || c[i].autoresizingMask != NSViewMaxXMargin || c[i].hidden || c[i].alphaValue != 1)
            return NO;
    return YES;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600)
                                                       styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        [window.contentView addSubview:container];
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSStackView *stack = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)];
        [header addSubview:stack];
        [container addSubview:header];
        [container addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 1039, 286, 41)]];
        [container addSubview:[[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 989)]];
        DPHideToolbar.on = YES;
        DPToolbarInSidebar.on = YES;

        NSView *pane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(286, 0, 514, 600)];
        [window.contentView addSubview:pane];
        NSControl *a[3];
        Controller *vc = MakeBar(pane, a);
        NSView *bar = vc.view;
        NSArray *home = bar.subviews.copy;
        NSLayoutConstraint *pin = [a[0].centerYAnchor constraintEqualToAnchor:bar.centerYAnchor];
        pin.priority = 1;
        pin.active = YES;

        DPSidebarToolbarAttach(window);
        DPSidebarNavView *nav = NavIn(header);
        CHECK((nav && [nav.nativeControls isEqualToArray:(@[a[0], a[1], a[2]])] && Placed(a, nav, 30)),
              "attach moves Dia's back, forward and reload into the nav group, 2 apart");
        CHECK(NSEqualRects(nav.frame, NSMakeRect(182, 6, 94, 30)), "the group is right-aligned 10 in and centred on the header row, at Dia's own 30 pt");
        CHECK([DPSidebarNavButtons(window) isEqualToArray:nav.nativeControls], "the visible buttons are Dia's");
        CHECK(![bar.constraints containsObject:pin] && a[0].translatesAutoresizingMaskIntoConstraints, "the toolbar's constraints on them go with the move");

        gDiaTakesBack = YES;
        [vc viewWillLayout];
        gDiaTakesBack = NO;
        CHECK(Placed(a, nav, 30), "Dia's layout re-adding and re-framing them is undone after it");
        Turn();

        gBarWalks = gIconFrames = 0;
        for (int i = 0; i < 3; i++) { DPSidebarToolbarAttachContainer(container); [vc viewWillLayout]; }
        CHECK(gBarWalks == 0 && gIconFrames == 0, "with nothing changed, layouts walk no tree and write no frame");

        struct { CGFloat width; NSUInteger shown; } widths[] = {{120, 3}, {80, 2}, {48, 1}, {30, 0}, {286, 3}};
        for (size_t i = 0; i < sizeof widths / sizeof *widths; i++) {
            Turn();
            header.frame = NSMakeRect(0, 0, widths[i].width, 50);
            DPSidebarToolbarAttachContainer(container);
            BOOL ok = DPSidebarNavButtons(window).count == widths[i].shown && nav.hidden == !widths[i].shown;
            for (NSUInteger k = 0; k < 3 && widths[i].shown; k++) ok = ok && a[k].hidden == (k >= widths[i].shown);
            CHECK(ok && nav.room == (widths[i].shown > 0), "a narrow header drops reload, then forward, then back");
        }
        CHECK(NSEqualRects(nav.frame, NSMakeRect(182, 6, 94, 30)) && Placed(a, nav, 30), "all three come back at full width");
        a[1].hidden = YES;  // Dia hiding one itself.
        Turn();
        header.frame = NSMakeRect(0, 0, 80, 50);
        DPSidebarToolbarAttachContainer(container);
        Turn();
        header.frame = NSMakeRect(0, 0, 286, 50);
        DPSidebarToolbarAttachContainer(container);
        CHECK(a[1].hidden && !a[2].hidden, "only what we hid is shown again; Dia's own hidden state stays");
        a[1].hidden = NO;

        Turn();
        header.frame = NSMakeRect(0, 0, 80, 50);  // Reload hidden by us as it goes back.
        DPSidebarToolbarAttachContainer(container);
        DPSidebarToolbarDetach(window);
        header.frame = NSMakeRect(0, 0, 286, 50);
        CHECK(!NavIn(header) && Home(a, bar, home), "detach gives them back at their place in Dia's toolbar, with their frames, resizing and shown");
        CHECK([bar.constraints containsObject:pin], "and with the toolbar's constraints on them");

        // Controls Dia has made but that can't be moved (none in a view): no group, and Dia keeps them.
        for (int i = 0; i < 3; i++) [a[i] removeFromSuperview];
        DPSidebarToolbarAttach(window);
        nav = NavIn(header);
        CHECK(nav && !nav.nativeControls && nav.hidden && !DPSidebarNavButtons(window).count, "controls that can't be moved: the group stays empty");
        DPSidebarToolbarDetach(window);
        for (int i = 0; i < 3; i++) [bar addSubview:a[i] positioned:NSWindowBelow relativeTo:home[4]];

        // Dia's controller renamed: the ivars can't be found, so there's no group, not a stand-in.
        [bar removeFromSuperview];
        RenamedController *renamed = [RenamedController new];
        [pane addSubview:renamed.view];
        DPSidebarToolbarAttach(window);
        nav = NavIn(header);
        CHECK(nav && !nav.nativeControls && nav.hidden, "with the ivars missing nothing shows");
        DPSidebarToolbarDetach(window);
        [renamed.view removeFromSuperview];

        // A controller whose back button ivar was retyped (an Int now): read as nothing, never messaged.
        Controller *retyped = [Controller new];
        void **slot = DPIvar(retyped, DPDiaToolbarBackIvar);
        *slot = (void *)0x10;  // Not a heap object; written raw, as Swift would store an Int.
        CHECK(!DPNavControlOf(retyped, 0), "a slot that doesn't hold a heap object reads as nothing");
        *slot = NULL;

        // Split view: one toolbar per pane; the focused pane's controls are the ones moved in.
        NSView *paneA = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(0, 0, 257, 600)];
        NSView *paneB = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(257, 0, 257, 600)];
        [pane addSubview:paneA];
        [pane addSubview:paneB];
        NSControl *b[3];
        Controller *vcA = MakeBar(paneA, a), *vcB = MakeBar(paneB, b);
        NSArray *homeA = vcA.view.subviews.copy, *homeB = vcB.view.subviews.copy;
        NSTextView *textA = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 100, 100, 20)], *textB = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 100, 100, 20)];
        [paneA addSubview:textA];
        [paneB addSubview:textB];
        [window makeFirstResponder:textA];
        DPSidebarToolbarAttach(window);
        nav = NavIn(header);
        CHECK(Placed(a, nav, 30) && Home(b, vcB.view, homeB), "with a split, the focused pane's controls move in");
        [window makeFirstResponder:textB];
        DPSidebarNavRefresh(window);
        CHECK(Placed(b, nav, 30) && Home(a, vcA.view, homeA), "focus moving to the other pane swaps them: the first pane's go home");
        [window makeFirstResponder:nil];
        [nav refresh];
        CHECK(Placed(b, nav, 30), "focus outside both panes keeps the pane in use");
        DPSidebarToolbarDetach(window);
        CHECK(Home(b, vcB.view, homeB) && Home(a, vcA.view, homeA), "detach gives the second pane's back");
        DPSidebarToolbarAttach(window);
        nav = NavIn(header);
        CHECK(Placed(a, nav, 30) && Home(b, vcB.view, homeB), "a split with no pane focused starts with the leftmost pane's");
        [window makeFirstResponder:textB];
        [nav refresh];
        CHECK(Placed(b, nav, 30), "and moves the focused pane's in once a pane has focus");

        // Side by side, the panes show their toolbars whole: the three controls go back at their index and frame, and the sidebar's
        // group hides. When the split ends the next refresh borrows the focused pane's again.
        gWindowSplit = YES;
        DPSidebarNavRefresh(window);
        CHECK(Home(a, vcA.view, homeA) && Home(b, vcB.view, homeB), "a split gives the controls back to both panes, at their index and frame");
        CHECK(nav.hidden && !nav.nativeControls && !DPSidebarNavButtons(window).count, "and the sidebar's group is hidden and empty");
        [nav refresh];
        CHECK(Home(a, vcA.view, homeA) && Home(b, vcB.view, homeB) && nav.hidden, "refreshing again during the split borrows nothing");
        gWindowSplit = NO;
        DPSidebarNavRefresh(window);
        CHECK(Placed(b, nav, 30) && Home(a, vcA.view, homeA) && !nav.hidden, "when the split is over, the focused pane's controls are borrowed again");

        // Peek over the page: its own pane and toolbar, focused. The main pane's controls stay in the sidebar, Peek keeps its own,
        // and copy-link and pinned lookups see the main toolbar too.
        NSView *peek = [[_TtC15TabPresentation12PeekHostView alloc] initWithFrame:NSMakeRect(40, 40, 400, 500)];
        NSView *peekPane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:peek.bounds];
        [peek addSubview:peekPane];
        [pane addSubview:peek];
        NSControl *p[3];
        Controller *vcPeek = MakeBar(peekPane, p);
        NSArray *homePeek = vcPeek.view.subviews.copy;
        NSTextView *textPeek = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 100, 100, 20)];
        [peekPane addSubview:textPeek];
        [DPPanes addObject:peekPane];  // Hide Toolbar has seen it lay out.
        [window makeFirstResponder:textPeek];
        DPSidebarNavRefresh(window);
        CHECK(Placed(b, nav, 30) && Home(p, vcPeek.view, homePeek), "focus in Peek keeps the main pane's controls; Peek's stay in Peek");
        CHECK(DPSidebarToolbarController(window, nil) != vcPeek, "Peek's toolbar is never the one looked up");
        CHECK(!DPVerifySidebarToolbar(&DPToolbarInSidebar), "verify passes with Peek open");
        DPSidebarToolbarDetach(window);
        [window makeFirstResponder:textPeek];
        DPSidebarToolbarAttach(window);
        nav = NavIn(header);
        CHECK(!Placed(p, nav, 30) && Home(p, vcPeek.view, homePeek), "attaching with Peek focused takes a main pane's, not Peek's");
        DPSidebarToolbarDetach(window);
        [peek removeFromSuperview];

        // Little Dia: a window of its own, key, with its own toolbar. The main window's lookups never see it.
        NSWindow *little = [[NSWindow alloc] initWithContentRect:NSMakeRect(-29000, -30000, 400, 400) styleMask:NSWindowStyleMaskBorderless
                                                         backing:NSBackingStoreBuffered defer:NO];
        NSView *littlePane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:little.contentView.bounds];
        [little.contentView addSubview:littlePane];
        NSControl *l[3];
        Controller *vcLittle = MakeBar(littlePane, l);
        [DPPanes addObject:littlePane];
        [window makeFirstResponder:textA];
        DPSidebarToolbarAttach(window);
        nav = NavIn(header);
        CHECK(Placed(a, nav, 30) && l[0].superview == vcLittle.view, "Little Dia's toolbar is never moved into the main window's sidebar");
        CHECK(DPSidebarToolbarController(window, nil) == vcA && DPSidebarToolbarController(little, nil) == vcLittle, "each window looks only at its own panes");
        DPSidebarToolbarDetach(window);
        CHECK(Home(a, vcA.view, homeA) && Home(b, vcB.view, homeB), "detach leaves both toolbars as Dia had them");

        if (failures) return 1;
        puts("PASS: Toolbar in Sidebar moves Dia's own back, forward and reload");
    }
    return 0;
}
