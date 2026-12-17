#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

// Hiding the docked sidebar and showing it again brings the row back, whichever signal Dia gives last, and the attached steady
// state never runs the closed check.
DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
static BOOL gClosed;
static int gChecks;
BOOL DPTabsAtTop(NSWindow *window) { return NO; }
BOOL DPSidebarClosed(NSView *view) { gChecks++; return gClosed; }
BOOL DPInFloatingSidebar(NSView *view) {
    for (NSView *v = view.superview; v; v = v.superview)
        if (DPIsKind(v, DPDiaFloatingSidebar)) return YES;
    return NO;
}
void DPRelayoutPanes(void) {}
void DPRelayoutCorner(NSView *header) {}
NSStackView *DPHeaderRow(NSView *header) {
    for (NSView *sub in header.subviews) if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

#define FLIPPED(name, super) @interface name : super @end @implementation name - (BOOL)isFlipped { return YES; } @end
@interface _TtC10TabSidebar17SidebarHeaderView : NSView {
@public
    NSView *$__lazy_storage_$_sidebarToggleButton;  // Dia finds its toggle here, whatever its label says.
}
@end
@implementation _TtC10TabSidebar17SidebarHeaderView
- (BOOL)isFlipped { return YES; }
@end
FLIPPED(_TtC5ARCUI11FlippedView, NSView)
FLIPPED(_TtC10TabSidebar26SidebarContainerFooterView, NSView)
FLIPPED(_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView, NSView)
FLIPPED(_TtC6Window20ContentContainerView, NSView)
FLIPPED(_TtC6Window28FloatingSidebarContainerView, NSView)
@interface _TtC5ARCUI21WindowStandardButtons : NSView
@end
@implementation _TtC5ARCUI21WindowStandardButtons
@end

#import "sidebar-toolbar-sources.h"
#import "sidebar-toolbar-diabar.h"

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Wait(NSTimeInterval seconds) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; }
static void Settle(void) { Wait(3 * DPSidebarRecheckGap); }  // Past every trailing check.
static void Layout(NSView *view) { view.needsLayout = YES; [view layoutSubtreeIfNeeded]; }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600)
                                                       styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSStackView *row = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)];
        [header addSubview:row];
        // Dia's row: the lights leading; the sidebar toggle and Recent tabs trailing, hidden while docked (the corner shows the toggle).
        NSView *lights = [[_TtC5ARCUI21WindowStandardButtons alloc] initWithFrame:NSZeroRect];
        [lights addSubview:[[NSButton alloc] initWithFrame:NSMakeRect(0, 10, 14, 14)]];
        NSButton *toggle = [[NSButton alloc] initWithFrame:NSZeroRect], *recent = [[NSButton alloc] initWithFrame:NSZeroRect];
        ((_TtC10TabSidebar17SidebarHeaderView *)header)->$__lazy_storage_$_sidebarToggleButton = toggle;
        recent.accessibilityLabel = @"Recent tabs";
        for (NSView *v in @[lights, toggle, recent]) {
            [v.widthAnchor constraintEqualToConstant:v == lights ? 60 : 34].active = YES;
            [v.heightAnchor constraintEqualToConstant:34].active = YES;
        }
        [row setViews:@[lights] inGravity:NSStackViewGravityLeading];
        [row setViews:@[toggle, recent] inGravity:NSStackViewGravityTrailing];
        toggle.hidden = recent.hidden = YES;
        [container addSubview:header];
        [container addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 559, 286, 41)]];
        [container addSubview:[[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 509)]];
        NSView *page = [[_TtC6Window20ContentContainerView alloc] initWithFrame:NSMakeRect(286, 0, 514, 600)];
        [window.contentView addSubview:page];
        [window.contentView addSubview:container];
        DPHideToolbar.on = DPToolbarInSidebar.on = YES;
        _TtC13NavigationBar27NavigationBarViewController *bar = DiaBar(window, 28);
        DPToolbarInSidebar.install();
        Layout(container);
        Settle();
        CHECK(DPSidebarField(window), "the container's first layout attaches");

        // Hidden and shown again with the shortcut: the page slides over the sidebar and back, and the container never moves.
        gClosed = YES;
        page.frame = NSMakeRect(0, 0, 800, 600);
        Settle();
        CHECK(!DPSidebarField(window), "the page covering the sidebar detaches, with the container's frame unchanged");
        gClosed = NO;
        page.frame = NSMakeRect(286, 0, 514, 600);
        Settle();
        CHECK(DPSidebarField(window), "the page moving aside again attaches, with the container's frame unchanged");

        // Mid-animation: the container's last layout sees the sidebar still closed, and no signal follows the page landing.
        gClosed = YES;
        DPSidebarToolbarDetachContainer(container);
        Settle();
        gChecks = 0;
        for (int i = 0; i < 5; i++) Layout(container);
        CHECK(gChecks == 1 && !DPSidebarField(window), "layouts in one burst run the closed check once");
        Settle();
        CHECK(gChecks == 2 && !DPSidebarField(window), "and once more after the gap, then stop while it stays closed");
        Settle();
        gChecks = 0;
        Layout(container);
        CHECK(gChecks == 1 && !DPSidebarField(window), "a single layout mid-animation runs the closed check at once and finds it closed");
        gClosed = NO;
        Wait(DPSidebarRecheckGap / 4);
        CHECK(!DPSidebarField(window), "the trailing check waits out the gap");
        Settle();
        CHECK(DPSidebarField(window) && gChecks == 2, "the trailing check, with no signal after the layout, finds it open and attaches");

        // The floating (hover) sidebar: Dia moves the container into it, with the page over the docked spot, and back to dock it,
        // with no layout of its own. Both get the same rows in the same place, however often it goes back and forth.
        NSArray *(^frames)(void) = ^NSArray *{
            NSView *nav = DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
            NSView *field = DPSidebarField(window), *tabs = DPSidebarTabArea(container);
            return field && nav ? @[[NSValue valueWithRect:field.frame], [NSValue valueWithRect:nav.frame], [NSValue valueWithRect:tabs.frame]] : @[];
        };
        NSArray *docked = frames();
        CHECK(docked.count == 3, "docked: the field, the nav and the shifted tab area");
        NSView *floating = [[_TtC6Window28FloatingSidebarContainerView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        [window.contentView addSubview:floating];
        // Dia shows the header's toggle in the floating sidebar, at the row's trailing end; it moves to right after the lights, as the
        // docked corner shows it (lights 0–60, toggle at 70), and goes back on docking.
        BOOL (^trailingToggle)(void) = ^BOOL { return [[row viewsInGravity:NSStackViewGravityTrailing] isEqual:(@[toggle, recent])] && [row viewsInGravity:NSStackViewGravityLeading].count == 1; };
        CGFloat diaSpacing = [row customSpacingAfterView:lights];
        CHECK(trailingToggle(), "docked: the header's toggle stays where Dia put it");
        for (int round = 0; round < 2; round++) {
            gClosed = YES;
            toggle.hidden = NO;
            [floating addSubview:container];
            Settle();
            CHECK([frames() isEqual:docked], round ? "floating again: the same frames, no drift" : "floating: the same rows, in the same frames as docked");
            NSView *nav = DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
            NSRect toggleRect = [header convertRect:toggle.bounds fromView:toggle];
            CHECK([[row viewsInGravity:NSStackViewGravityLeading] isEqual:(@[lights, toggle])] && NSEqualRects(toggle.frame, NSMakeRect(70, 0, 34, 34)),
                  "floating: the toggle sits right after the lights, as in the docked corner");
            CHECK(NSMinX(nav.frame) >= NSMaxX(toggleRect) + 8 && NSMaxX(nav.frame) == 276, "and the nav group stays right-aligned, clear of it");
            Layout(header);
            Layout(container);
            CHECK(NSEqualRects(toggle.frame, NSMakeRect(70, 0, 34, 34)) && [frames() isEqual:docked], "Dia laying the row out again keeps it there");
            gClosed = NO;
            [window.contentView addSubview:container];
            toggle.hidden = YES;
            Settle();
            CHECK([frames() isEqual:docked], round ? "docked again: the same frames, no drift" : "docked after floating: the same frames");
            CHECK(trailingToggle() && [row customSpacingAfterView:lights] == diaSpacing, "docked: the toggle and the lights' spacing are Dia's again");
        }
        // The floating sidebar sliding out of the window is the sidebar fully hidden, but it keeps the rows, so the next reveal
        // moves nothing: Dia's controls, the field and the toggle stay put. It just stops counting as showing, so Hide Toolbar's
        // reveals work while it's out.
        gClosed = YES;
        [floating addSubview:container];
        Settle();
        NSView *heldField = DPSidebarField(window);
        NSControl *back = bar->$__lazy_storage_$_backButton;
        NSView *heldNav = back.superview;
        CHECK([heldNav isKindOfClass:DPSidebarNavView.class] && DPSidebarToolbarShowing(window), "floating and in sight: Dia's controls in the group, showing");
        gStubPanelUp = YES;  // The ⚙︎ card is open as it slides out.
        int closes = gPanelCloses;
        floating.frame = NSMakeRect(-300, 0, 286, 600);
        CHECK(gPanelCloses == closes + 1 && !gStubPanelUp, "sliding out closes the site card it opened, so it isn't left over the page");
        Settle();
        CHECK(DPSidebarField(window) == heldField && back.superview == heldNav && !trailingToggle(),
              "the floating sidebar slid out keeps the rows where they are");
        CHECK(!DPSidebarToolbarShowing(window), "but doesn't count as showing, so Hide Toolbar can reveal its toolbar");
        NSUInteger attaches = DPSidebarToolbarAttaches;
        floating.frame = NSMakeRect(0, 0, 286, 600);
        Settle();
        CHECK(DPSidebarField(window) == heldField && back.superview == heldNav && DPSidebarToolbarShowing(window), "sliding back in shows the same rows");
        CHECK(DPSidebarToolbarAttaches - attaches <= 2, "with no more than the checks' own attaches");
        CHECK([frames() isEqual:docked], "sliding back in attaches, in the same frames");
        gClosed = NO;
        [window.contentView addSubview:container];
        Settle();
        // Closed, then the hover sidebar shows: the container moves into it, and nothing but the move tells.
        gClosed = YES;
        page.frame = NSMakeRect(0, 0, 800, 600);
        Settle();
        CHECK(!DPSidebarField(window), "closed: no row");
        [floating addSubview:container];
        Settle();
        CHECK([frames() isEqual:docked], "the container moved into the floating sidebar attaches once it lands");
        gClosed = NO;
        page.frame = NSMakeRect(286, 0, 514, 600);
        [window.contentView addSubview:container];
        [floating removeFromSuperview];
        Settle();
        CHECK([frames() isEqual:docked], "and docking it keeps the same frames");

        // Attached: layouts, the header's and the footer's, and a window resize run no closed check and queue nothing.
        Settle();
        gChecks = 0;
        for (int i = 0; i < 5; i++) { Layout(container); Layout(header); }
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResizeNotification object:window];
        Settle();
        CHECK(gChecks == 0 && DPSidebarField(window), "the attached steady state runs no closed check");

        // Full screen hides the docked container; coming back shows it, and the row returns.
        container.hidden = YES;
        Settle();
        CHECK(!DPSidebarField(window), "hiding the container detaches");
        container.hidden = NO;
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidExitFullScreenNotification object:window];
        Settle();
        CHECK(DPSidebarField(window), "showing it again attaches");
    }
    if (failures) return 1;
    printf("sidebar-toolbar-reshow: ok\n");
    return 0;
}
