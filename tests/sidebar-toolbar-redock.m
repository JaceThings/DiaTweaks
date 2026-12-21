#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

// Coming back to the docked sidebar lays everything out again once, as the option's apply does; the nav group follows the lights' row.
DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
static BOOL gClosed, gFloating;
static int gPanes, gCorners;
BOOL DPTabsAtTop(NSWindow *window) { return NO; }
BOOL DPSidebarClosed(NSView *view) { return gClosed; }
BOOL DPInFloatingSidebar(NSView *view) { return gFloating; }
void DPRelayoutPanes(void) { gPanes++; }
void DPRelayoutCorner(NSView *header) { gCorners++; }
NSStackView *DPHeaderRow(NSView *header) {
    for (NSView *sub in header.subviews) if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

#define FLIPPED(name, super) @interface name : super @end @implementation name - (BOOL)isFlipped { return YES; } @end
FLIPPED(_TtC10TabSidebar17SidebarHeaderView, NSView)
FLIPPED(_TtC5ARCUI11FlippedView, NSView)
FLIPPED(_TtC10TabSidebar26SidebarContainerFooterView, NSView)
FLIPPED(_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView, NSView)
@interface _TtC10TabSidebar17SidebarCornerView : NSView
@end
@implementation _TtC10TabSidebar17SidebarCornerView
@end

#import "sidebar-toolbar-sources.h"
#import "sidebar-toolbar-diabar.h"

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
// One turn: until a block queued now has run, so every block queued before it has too.
static void Turn(void) {
    __block BOOL done = NO;
    dispatch_async(dispatch_get_main_queue(), ^{ done = YES; });
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:1];
    while (!done && limit.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:limit];
}
static void Reset(void) { Turn(); gPanes = gCorners = 0; }
static NSView *NavIn(NSView *header) { return DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; }); }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600)
                                                       styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        [header addSubview:[[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)]];  // Dia's header row.
        [container addSubview:header];
        [container addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 559, 286, 41)]];
        [container addSubview:[[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 509)]];
        [window.contentView addSubview:container];
        // The window corner over the header, its row (the lights and the sidebar button) left 10 low, as after a trip to the hover sidebar.
        NSView *corner = [[_TtC10TabSidebar17SidebarCornerView alloc] initWithFrame:NSMakeRect(0, 550, 128, 50)];
        NSView *cornerHeader = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 128, 50)];
        NSStackView *lights = [[NSStackView alloc] initWithFrame:NSMakeRect(14, 14, 104, 34)];
        [cornerHeader addSubview:lights];
        [corner addSubview:cornerHeader];
        [window.contentView addSubview:corner];
        DPHideToolbar.on = DPToolbarInSidebar.on = YES;
        id bar __attribute__((unused)) = DiaBar(window, 28);  // Kept: the toolbar doesn't keep its controller.

        DPSidebarToolbarSync(window);
        CHECK(DPSidebarField(window) && gPanes == 0, "the relayout waits a turn for Dia to settle");
        Turn();
        CHECK(gPanes == 1 && gCorners == 1, "docking lays the panes and the corner out again once");
        CHECK(NSEqualRects(NavIn(header).frame, NSMakeRect(188, 17, 88, 28)), "the nav centres on the corner's row where Dia left it low");
        lights.frame = NSMakeRect(14, 4, 104, 34);
        DPSidebarToolbarSync(window);
        CHECK(NSEqualRects(NavIn(header).frame, NSMakeRect(188, 7, 88, 28)), "and on the header's row once the corner is back on it");

        Reset();
        for (int i = 0; i < 3; i++) { DPSidebarToolbarSync(window); DPSidebarToolbarSyncAll(); header.needsLayout = YES; [header layoutSubtreeIfNeeded]; }
        Turn();
        CHECK(gPanes == 0 && gCorners == 0, "the steady state lays nothing out again");

        BOOL *flags[] = {&gFloating, &gClosed};
        const char *names[] = {"docked, floating, docked relays out once", "docked, closed, docked relays out once"};
        for (int i = 0; i < 2; i++) {
            Reset();
            *flags[i] = YES;
            DPSidebarToolbarSync(window);
            CHECK(i == 0 ? DPSidebarField(window) != nil : !DPSidebarField(window), i == 0 ? "the floating sidebar keeps the row" : "closing the sidebar detaches");
            Turn();
            CHECK(gPanes == (i == 0 ? 0 : 1), i == 0 ? "the floating sidebar in sight lays nothing out again"
                                                     : "closing the sidebar lays the panes out again once, so Hide Toolbar's reveals come back");
            gPanes = 0;
            *flags[i] = NO;
            DPSidebarToolbarSync(window);
            DPSidebarToolbarSync(window);
            Turn();
            Turn();
            CHECK(DPSidebarField(window) && gPanes == 1 && gCorners == 1, names[i]);
        }

        // Hide Toolbar reads whether the row shows only while a pane lays out: the floating sidebar sliding out of sight and back
        // lays the panes out again, once each way, and keeps the row.
        Reset();
        gFloating = YES;
        DPSidebarToolbarSync(window);
        Turn();
        CHECK(gPanes == 0, "the floating sidebar in sight lays nothing out");
        container.frame = NSMakeRect(-286, 0, 286, 600);
        DPSidebarToolbarSync(window);
        DPSidebarToolbarSync(window);
        CHECK(gPanes == 0, "never inside the pass that changed it");
        Turn();
        CHECK(DPSidebarField(window) && gPanes == 1, "sliding out of sight lays the panes out again once, keeping the row");
        container.frame = NSMakeRect(0, 0, 286, 600);
        DPSidebarToolbarSync(window);
        Turn();
        CHECK(gPanes == 2, "and sliding back in once more");
        gFloating = NO;
        DPSidebarToolbarSync(window);
        Turn();
        Turn();

        Reset();
        container.hidden = YES;  // Full screen hides the docked container while the hover sidebar shows.
        DPSidebarToolbarSync(window);
        container.hidden = NO;
        DPSidebarToolbarSync(window);
        gFloating = YES;
        DPSidebarToolbarSync(window);
        gFloating = NO;
        DPSidebarToolbarSync(window);
        Turn();
        CHECK(gPanes == 1 && gCorners == 1, "several trips in one turn relay out once");
    }
    if (failures) return 1;
    printf("sidebar-toolbar-redock: ok\n");
    return 0;
}
