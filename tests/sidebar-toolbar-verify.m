// Toolbar in Sidebar's .verify on the way out (off, tabs at the top), and one attach per layout pass.
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
static BOOL gFloating;
BOOL DPTabsAtTop(NSWindow *window) { return NO; }
BOOL DPSidebarClosed(NSView *view) { return NO; }
BOOL DPInFloatingSidebar(NSView *view) { return gFloating; }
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
FLIPPED(_TtC10TabSurface19DownloadsButtonView, NSView)
FLIPPED(_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView, NSView)
@interface ShownWindow : NSWindow  // Visible to DPFindViews without going on screen.
@end
@implementation ShownWindow
- (BOOL)isVisible { return YES; }
@end

#import "sidebar-toolbar-sources.h"
#import "sidebar-toolbar-diabar.h"

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static NSString *Verify(void) { return DPVerifySidebarToolbar(&DPToolbarInSidebar); }
static void Turn(void) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; }
static void Layout(NSView *view) { view.needsLayout = YES; [view layoutSubtreeIfNeeded]; }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[ShownWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless
                                                            backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSStackView *row = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)];
        NSView *wrapper = [[_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView alloc] initWithFrame:NSMakeRect(0, 0, 40, 34)];
        NSView *downloads = [[_TtC10TabSurface19DownloadsButtonView alloc] initWithFrame:NSMakeRect(0, 0, 34, 34)];
        [row addArrangedSubview:wrapper];
        [row addArrangedSubview:downloads];
        [header addSubview:row];
        NSView *footer = [[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 559, 286, 41)];
        NSView *tabs = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 509)];
        for (NSView *view in @[header, footer, tabs]) [container addSubview:view];
        [window.contentView addSubview:container];
        _TtC13NavigationBar27NavigationBarViewController *bar = DiaBar(window, 28);
        NSControl *back = bar->$__lazy_storage_$_backButton;
        DPHideToolbar.on = YES;
        CHECK(!Verify(), "off, before anything moved: verify passes");
        DPToolbarInSidebar.on = YES;
        CHECK([Verify() containsString:@"address field"], "on with nothing attached: verify fails");
        DPToolbarInSidebar.install();
        Layout(container);
        CHECK(DPSidebarField(window) && [back.superview isKindOfClass:DPSidebarNavView.class] && downloads.superview == footer, "attached: Dia's views moved");
        Layout(container);
        CHECK(!Verify(), "on: verify passes with the row, Dia's controls in the group");

        // One layout pass (the container's, the header's and the row's frame notification) attaches once.
        NSUInteger before = DPSidebarToolbarAttaches;
        Layout(container);
        CHECK(DPSidebarToolbarAttaches - before == 1, "one container layout pass attaches once");
        before = DPSidebarToolbarAttaches;
        Layout(header);
        CHECK(DPSidebarToolbarAttaches == before, "the header's layout with the row unmoved attaches nothing");
        row.frame = NSMakeRect(18, 9, 262, 34);
        CHECK(DPSidebarToolbarAttaches - before == 1 && NSMinY(DPSidebarField(window).frame) == 49,
              "the row really moving attaches once, and the field follows");
        row.frame = NSMakeRect(18, 4, 262, 34);
        Layout(container);

        // Side by side, each pane's toolbar shows with its own controls: verify wants them there, not in the sidebar's group.
        gWindowSplit = YES;
        CHECK([Verify() containsString:@"split pane"], "a split with the controls still in the sidebar fails verify");
        CHECK(DPToolbarPaneHook != NULL && [back.superview isKindOfClass:DPSidebarNavView.class], "the pane hook is installed and nothing has moved yet");
        DPToolbarPaneHook(window);  // As a pane arriving beside another does; two in a row are one check, a turn later.
        DPToolbarPaneHook(window);
        CHECK([back.superview isKindOfClass:DPSidebarNavView.class], "the check waits for a later turn");
        Turn();
        CHECK([back isDescendantOf:bar.view] && !Verify(), "a pane arriving beside another gives the controls back by itself, and a split with them in the panes passes");
        gWindowSplit = NO;
        DPToolbarPaneHook(window);  // As a pane leaving does.
        Turn();
        CHECK([back.superview isKindOfClass:DPSidebarNavView.class] && !Verify(), "the pane leaving borrows them again by itself");
        gWindowSplit = YES;
        DPToolbarPaneHook(window);
        Turn();
        CHECK([back isDescendantOf:bar.view], "and again, a second split gives them back");
        gWindowSplit = NO;
        DPToolbarPaneHook(window);
        Turn();
        CHECK([back.superview isKindOfClass:DPSidebarNavView.class] && !Verify(), "and borrows them once more");

        // Off: everything back, and verify agrees. Then each moved view left out on its own fails it.
        DPToolbarInSidebar.on = NO;
        DPSidebarToolbarSyncAll();
        CHECK(!DPSidebarField(window) && [back isDescendantOf:bar.view] && downloads.superview == row, "off: Dia's views back");
        CHECK(!Verify(), "off: verify passes once everything is back");
        [header addSubview:back];
        CHECK([Verify() containsString:@"back, forward or reload"], "a nav control left out of Dia's toolbar fails verify");
        [bar.view addSubview:back];
        [downloads removeFromSuperview];
        [footer addSubview:downloads];
        CHECK([Verify() containsString:@"Downloads"], "Downloads left in the footer fails verify");
        [downloads removeFromSuperview];
        [row addArrangedSubview:downloads];
        [row setVisibilityPriority:NSStackViewVisibilityPriorityNotVisible forView:wrapper];
        CHECK([Verify() containsString:@"profile indicator"], "the profile indicator left hidden fails verify");
        [row setVisibilityPriority:NSStackViewVisibilityPriorityMustHold forView:wrapper];
        NSRect dia = tabs.frame;
        tabs.frame = NSMakeRect(0, 84, 286, 475);
        CHECK([Verify() containsString:@"tab area"], "the tab area left moved down fails verify");
        tabs.frame = dia;
        NSView *stray = [[DPSidebarFieldView alloc] initWithFrame:NSZeroRect];
        [container addSubview:stray];
        CHECK([Verify() containsString:@"DPSidebarFieldView"], "a field left behind fails verify");
        [stray removeFromSuperview];
        CHECK(!Verify(), "and passes again once it's all back");
        // The site card left open: in Dia's tab hover card (tagged as ours) it fails verify; Dia's own hover card doesn't.
        NSWindow *hover = [[ShownWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 200, 200) styleMask:NSWindowStyleMaskBorderless
                                                           backing:NSBackingStoreBuffered defer:NO];
        hover.releasedWhenClosed = NO;
        [window addChildWindow:hover ordered:NSWindowAbove];
        CHECK(!Verify(), "Dia's own hover card open doesn't fail verify");
        gOwnCards = [NSHashTable weakObjectsHashTable];
        [gOwnCards addObject:hover];
        CHECK([Verify() containsString:@"site card"], "the site card left open in Dia's hover card fails verify");
        [window removeChildWindow:hover];
        gOwnCards = nil;

        // Tabs at the top (no footer): the same exit checks.
        DPToolbarInSidebar.on = YES;
        DPSidebarToolbarSync(window);
        CHECK(DPSidebarField(window) && !Verify(), "on again");
        [footer removeFromSuperview];
        DPSidebarToolbarSync(window);
        CHECK(!DPSidebarField(window) && [back isDescendantOf:bar.view] && !Verify(), "tabs at the top: everything back, verify passes");
        [header addSubview:back];
        CHECK(Verify() != nil, "and fails with a control left out");
        [bar.view addSubview:back];
    }
    if (failures) return 1;
    printf("sidebar-toolbar-verify: ok\n");
    return 0;
}
