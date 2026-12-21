#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/HideToolbar.h"

// Toolbar in Sidebar leaves the sidebar header's row where Dia puts it: Hide Toolbar's lift to the corner is off while the sidebar
// hosts the toolbar, in a window and in full screen, however Dia lays the header out again (the sidebar hidden and shown).
DPPatch DPRevealToolbarOnHover, DPShowToolbarWithSidebar, DPShowToolbarOnNewTab, DPShowToolbarWithTopTabs;
BOOL DPBesideSidebar(NSView *view) { return NO; }
DPPatch DPHidePeekURLBar;
BOOL DPPaneInPeek(NSView *pane) { return NO; }
BOOL DPLittleDiaIsOver(NSWindow *window) { return NO; }
void DPRepaintTabs(NSWindow *window) {}

#define VIEW(name) @interface name : NSView @end @implementation name - (BOOL)isFlipped { return YES; } @end
VIEW(_TtC10TabSidebar17SidebarHeaderView)
VIEW(_TtC10TabSidebar26SidebarContainerFooterView)  // A sidebar footer: the tabs are in the sidebar.
VIEW(_TtC10TabSidebar17SidebarCornerView)
VIEW(_TtC11ContentPane15ContentPaneView)
VIEW(_TtC13NavigationBar17NavigationBarView)
VIEW(_TtC11BookmarkBar15BookmarkBarView)

@interface DPFlippedContent : NSView
@end
@implementation DPFlippedContent
- (BOOL)isFlipped { return YES; }
@end

// A window that says it is in full screen without going there.
@interface DPFullScreenWindow : NSWindow
@property BOOL fullScreen;
@end
@implementation DPFullScreenWindow
- (NSWindowStyleMask)styleMask { return super.styleMask | (self.fullScreen ? NSWindowStyleMaskFullScreen : 0); }
@end

static BOOL gHosted;  // Whether the sidebar shows the toolbar's rows: off while it's hidden.
static BOOL Hosted(NSWindow *window) { return gHosted; }

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static const NSRect DiaRow = {{18, 9}, {262, 34}};  // Where Dia's header layout puts the row, in a window or full screen.

// Dia laying the header out again, as showing the sidebar does: the row goes back to Dia's place, then the header's layout runs.
static CGFloat Relayout(NSView *header, NSStackView *row) {
    row.frame = DiaRow;
    header.needsLayout = YES;
    [header layoutSubtreeIfNeeded];
    return NSMinY(row.frame);
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPHideToolbar.on = YES;
        DPHideToolbar.progress = 1;
        DPHideToolbar.install();
        DPToolbarHostedHook = Hosted;
        DPFullScreenWindow *window = [[DPFullScreenWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600)
                                                                           styleMask:NSWindowStyleMaskBorderless
                                                                             backing:NSBackingStoreBuffered defer:NO];
        window.contentView = [[DPFlippedContent alloc] initWithFrame:NSMakeRect(0, 0, 800, 600)];
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSStackView *row = [[NSStackView alloc] initWithFrame:DiaRow];
        [header addSubview:row];
        [window.contentView addSubview:header];
        [window.contentView addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 559, 286, 41)]];

        gHosted = NO;
        CHECK(Relayout(header, row) == 4, "in a window without the toolbar's rows Hide Toolbar lifts the row");
        gHosted = YES;
        CHECK(Relayout(header, row) == 9, "in a window the row stays Dia's while the sidebar hosts the toolbar");
        window.fullScreen = YES;
        CHECK(Relayout(header, row) == 9, "in full screen, the sidebar hidden and shown, the row stays Dia's");
        gHosted = NO;
        CHECK(Relayout(header, row) == 9, "in full screen without the toolbar's rows the row is Dia's");
        gHosted = YES;
        CHECK(Relayout(header, row) == 9, "and still Dia's once the sidebar shows them");
        window.fullScreen = NO;
        CHECK(Relayout(header, row) == 9, "after exiting full screen the row stays Dia's");
        for (int i = 0; i < 3; i++) {
            window.fullScreen = !window.fullScreen;
            gHosted = NO;
            Relayout(header, row);
            gHosted = YES;
            CHECK(Relayout(header, row) == 9, "any sequence of full screen and sidebar toggles ends at Dia's row");
        }
    }
    if (failures) return 1;
    printf("sidebar-toolbar-fullscreen: ok\n");
    return 0;
}
