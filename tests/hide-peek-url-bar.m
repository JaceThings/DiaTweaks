#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/HideToolbar.h"
#import "Patches/PeekURLBar/PeekURLBar.h"

NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";
DPPatch DPRevealToolbarOnHover, DPShowToolbarWithSidebar, DPShowToolbarOnNewTab, DPShowToolbarWithTopTabs = { .on = YES };
BOOL DPBesideSidebar(NSView *container) { return YES; }
BOOL DPLittleDiaIsOver(NSWindow *window) { return NO; }
void DPRepaintTabs(NSWindow *window) {}
BOOL DPPeekKnowsHost(void) { return YES; }

@interface _TtC11ContentPane15ContentPaneView : NSView
@end
@implementation _TtC11ContentPane15ContentPaneView
- (BOOL)isFlipped { return YES; }
@end

@interface _TtC13NavigationBar17NavigationBarView : NSView
@end
@implementation _TtC13NavigationBar17NavigationBarView
@end

@interface _TtC11BookmarkBar15BookmarkBarView : NSView
@end
@implementation _TtC11BookmarkBar15BookmarkBarView
@end

// Dia 1.60's names, which DPPeekHostViewName and DPPeekViewControllerName pick when they exist.
@interface _TtC15TabPresentation12PeekHostView : NSView
@end
@implementation _TtC15TabPresentation12PeekHostView
@end

@interface _TtC15TabPresentation18PeekViewController : NSViewController
@end
@implementation _TtC15TabPresentation18PeekViewController
@end

// DPFindViews, which the verifiers use, only looks in visible windows.
@interface Window : NSWindow
@end
@implementation Window
- (BOOL)isVisible { return YES; }
@end

#import "Patches/HideToolbar/HideToolbar.m"
#import "Patches/HideToolbar/Layout.m"
#import "Patches/HideToolbar/Hover.m"
#import "Patches/HideToolbar/Permission.m"
#import "Patches/HideToolbar/KeepBookmarks.m"
#import "Patches/PeekURLBar/PeekURLBar.m"

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

typedef struct { NSView *pane, *bar, *page; } Pane;

static Pane makePane(NSView *parent) {
    Pane p;
    p.pane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:parent.bounds];
    p.bar = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(parent.bounds), 44)];
    p.page = [[NSView alloc] initWithFrame:NSMakeRect(0, 44, NSWidth(parent.bounds), NSHeight(parent.bounds) - 44)];
    [p.pane addSubview:p.bar];
    [p.pane addSubview:p.page];
    [parent addSubview:p.pane];
    return p;
}

static BOOL shows(Pane p) {
    return p.bar.alphaValue == 1 && NSEqualRects(p.page.frame, NSMakeRect(0, 44, NSWidth(p.pane.bounds), NSHeight(p.pane.bounds) - 44))
        && [p.bar hitTest:NSMakePoint(10, 10)] != nil;
}

static BOOL hides(Pane p) {
    return p.bar.alphaValue == 0 && NSMinY(p.page.frame) == 0 && NSHeight(p.page.frame) == NSHeight(p.pane.bounds)
        && [p.bar hitTest:NSMakePoint(NSMidX(p.bar.frame), NSMidY(p.bar.frame))] == nil;
}

// Runs the run loop until the normal pane's in-place easing settles, however loaded the machine is.
static void settle(NSView *pane, CGFloat target) {
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:10];
    do [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    while ([DPToolbarHover forPane:pane].inPlaceProgress != target && limit.timeIntervalSinceNow > 0);
    DPRelayoutPanes();
}

// Runs the run loop until a pane's reveal easing reaches the target, however loaded the machine is.
static void waitForProgress(DPToolbarHover *hover, CGFloat target) {
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:10];
    while (hover.progress != target && limit.timeIntervalSinceNow > 0) [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

static BOOL hostedInSidebar(NSWindow *window) { return YES; }
static BOOL gStandsIn;
static BOOL standsIn(NSWindow *window) { return gStandsIn; }

static void set(DPPatch *patch, BOOL on) {
    patch->on = on;
    patch->progress = on;
    if (patch->apply) patch->apply(patch);
    else DPRelayoutPanes();
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPHideToolbar.install();
        DPHidePeekURLBar.install();
        CHECK(!DPHidePeekURLBar.unavailable, "a Dia with a Peek host knows its Peek");

        NSWindow *window = [[Window alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless
                                                         backing:NSBackingStoreBuffered defer:NO];
        NSView *main = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 800, 600)];
        NSView *host = [[_TtC15TabPresentation12PeekHostView alloc] initWithFrame:NSMakeRect(0, 0, 800, 600)];
        NSView *card = [[NSView alloc] initWithFrame:NSMakeRect(100, 50, 600, 500)];
        [host addSubview:card];
        [window.contentView addSubview:main];
        [window.contentView addSubview:host];
        Pane normal = makePane(main), peek = makePane(card);
        [normal.pane layout];
        [peek.pane layout];

        CHECK(DPPaneInPeek(peek.pane) && !DPPaneInPeek(normal.pane), "only the pane under the Peek host is in a Peek");
        CHECK(shows(normal) && shows(peek), "with both tweaks off both bars show");
        CHECK(DPVerifyHideToolbar(&DPHideToolbar) == nil && DPVerifyHidePeekURLBar(&DPHidePeekURLBar) == nil, "both tweaks verify off");
        DPHidePeekURLBar.on = YES;
        CHECK([DPVerifyHidePeekURLBar(&DPHidePeekURLBar) isEqual:@"toolbar still shows in Peek"], "the verifier notices a Peek bar that still shows");
        DPHidePeekURLBar.on = NO;
        CHECK([DPToolbarHover forPane:peek.pane] == nil && DPGet(peek.bar, &DPFrameKey) == nil && DPGet(peek.page, &DPFrameKey) == nil,
              "with both tweaks off nothing is written to the Peek pane");

        CHECK(DPHidePeekURLBar.relayout == DPRelayoutPanes && !DPHidePeekURLBar.apply, "Hide URL Bar in Peek fades through Hide Toolbar's relayout");

        // Halfway through its fade in, only the Peek bar is half hidden and its page half way up.
        DPHidePeekURLBar.on = YES;
        DPHidePeekURLBar.progress = 0.5;
        DPRelayoutPanes();
        CHECK(fabs(peek.bar.alphaValue - 0.5) < 0.01 && fabs(NSMinY(peek.page.frame) - 22) < 0.5, "fading in, the Peek bar is half hidden and its page half way up");
        CHECK(shows(normal), "fading in leaves the normal pane alone");

        set(&DPHidePeekURLBar, YES);
        CHECK(hides(peek), "Hide URL Bar in Peek hides the Peek pane's bar and moves its page up");
        CHECK(shows(normal), "Hide URL Bar in Peek leaves the normal pane's bar alone");
        CHECK(DPVerifyHidePeekURLBar(&DPHidePeekURLBar) == nil, "Hide URL Bar in Peek verifies on");
        CHECK(DPVerifyHideToolbar(&DPHideToolbar) == nil, "Hide Toolbar still verifies off with only the Peek bar hidden");

        // Show Toolbar with Top Tabs keeps Hide Toolbar's bars in place, but not the bar Hide URL Bar in Peek hides.
        set(&DPHideToolbar, YES);
        settle(normal.pane, 1);
        CHECK(hides(peek), "a keep-in-place option doesn't bring back the bar Hide URL Bar in Peek hides");
        CHECK(shows(normal), "a keep-in-place option still keeps the normal pane's bar with Hide Toolbar on");
        CHECK(DPVerifyKeptInPlace(&DPShowToolbarWithTopTabs) == nil, "the kept-in-place check skips the hidden Peek bar");

        DPShowToolbarWithTopTabs.on = NO;
        DPRelayoutPanes();
        settle(normal.pane, 0);
        CHECK(hides(normal) && hides(peek), "with Hide Toolbar on both bars hide");
        CHECK(DPVerifyHideToolbar(&DPHideToolbar) == nil && DPVerifyHidePeekURLBar(&DPHidePeekURLBar) == nil, "both tweaks verify on");

        set(&DPHidePeekURLBar, NO);
        CHECK(hides(normal) && hides(peek), "Hide Toolbar alone still hides the Peek bar as before");
        CHECK(DPVerifyHidePeekURLBar(&DPHidePeekURLBar) == nil, "Hide URL Bar in Peek verifies off while Hide Toolbar hides the Peek bar");

        set(&DPHideToolbar, NO);
        CHECK(shows(normal) && shows(peek), "with both tweaks off again both bars show and the pages are back");
        CHECK(NSEqualRects(peek.bar.frame, NSMakeRect(0, 0, 600, 44)) && [DPToolbarHover forPane:peek.pane] == nil
                  && DPGet(peek.bar, &DPFrameKey) == nil && DPGet(peek.page, &DPFrameKey) == nil,
              "turning off restores the Peek bar's frame and forgets the pane");

        set(&DPHidePeekURLBar, YES);
        // Fading out, the bar comes back gradually and stops taking no clicks only once it's turned off.
        DPHidePeekURLBar.on = NO;
        DPHidePeekURLBar.progress = 0.5;
        DPRelayoutPanes();
        CHECK(fabs(peek.bar.alphaValue - 0.5) < 0.01 && fabs(NSMinY(peek.page.frame) - 22) < 0.5, "fading out, the Peek bar is half back and its page half way down");
        CHECK([peek.bar hitTest:NSMakePoint(10, 10)] != nil, "fading out, the Peek bar takes clicks again");
        set(&DPHidePeekURLBar, NO);
        CHECK(shows(peek) && [DPToolbarHover forPane:peek.pane] == nil, "Hide URL Bar in Peek on then off restores alpha 1 and the page");
        CHECK(DPVerifyHidePeekURLBar(&DPHidePeekURLBar) == nil, "Hide URL Bar in Peek verifies off");

        // Expanding a Peek into a tab moves its pane out of the host, so the bar comes back.
        set(&DPHidePeekURLBar, YES);
        CHECK(hides(peek), "the Peek bar hides again");
        [peek.pane removeFromSuperview];
        [main addSubview:peek.pane];
        [peek.pane layout];
        CHECK(shows(peek), "a pane that leaves the Peek host gets its bar back");
        set(&DPHidePeekURLBar, NO);

        // Toolbar in Sidebar hosts the toolbar for the window's pages, but a Peek card has no sidebar row: it keeps its own bar,
        // unless Hide URL Bar in Peek hides it.
        [peek.pane removeFromSuperview];
        [card addSubview:peek.pane];
        CHECK(DPPaneInPeek(peek.pane), "the pane is back in the Peek host");
        DPShowToolbarWithTopTabs.on = NO;
        set(&DPHideToolbar, YES);
        settle(normal.pane, 0);
        CHECK(hides(normal) && hides(peek), "Hide Toolbar hides both bars before the toolbar is hosted in the sidebar");
        DPToolbarHostedHook = hostedInSidebar;
        DPToolbarStandInHook = standsIn;
        gStandsIn = YES;
        CHECK(DPToolbarHostedInSidebar(window), "the fixture window counts as hosting the toolbar in the sidebar");
        CHECK(!DPKeptInPlace(normal.pane) && DPKeptInPlace(peek.pane), "hosted in the sidebar, a main pane isn't kept in place but a Peek pane is");
        DPRelayoutPanes();
        settle(peek.pane, 1);
        CHECK(hides(normal), "hosted in the sidebar, the main pane's bar stays hidden");
        CHECK(shows(peek), "hosted in the sidebar, the Peek pane keeps its bar so its actions stay reachable");
        set(&DPHidePeekURLBar, YES);
        CHECK(hides(peek) && hides(normal), "Hide URL Bar in Peek still hides the Peek bar when the toolbar is hosted in the sidebar");
        // With Hide URL Bar in Peek on, the hosted window's Peek bar is hidden like Dia's, and Show Toolbar on Hover reveals it.
        CHECK(!DPKeptInPlace(peek.pane), "hosted in the sidebar with Hide URL Bar in Peek on, the Peek pane isn't kept in place");
        settle(peek.pane, 0);
        CHECK(hides(peek), "the Peek bar is still hidden until revealed");
        DPRevealToolbarOnHover.on = YES;
        DPRelayoutPanes();
        DPToolbarHover *peekHover = [DPToolbarHover forPane:peek.pane], *mainHover = [DPToolbarHover forPane:normal.pane];
        CHECK(peekHover.tracking != nil, "hosted in the sidebar, the hidden Peek bar watches the pointer for Show Toolbar on Hover");
        CHECK(mainHover.tracking == nil, "hosted in the sidebar, the main pane doesn't watch the pointer");
        peekHover.revealed = YES;
        waitForProgress(peekHover, 1);
        CHECK(peekHover.progress == 1 && peek.bar.alphaValue == 1 && [peek.bar hitTest:NSMakePoint(10, 10)] != nil,
              "revealing the hosted window's Peek bar shows it and it takes clicks");
        peekHover.revealed = NO;
        waitForProgress(peekHover, 0);
        CHECK(peekHover.progress == 0 && hides(peek), "unrevealing hides the hosted window's Peek bar again");
        CHECK(hides(normal), "the main pane's bar stayed hidden throughout");
        DPRevealToolbarOnHover.on = NO;
        DPRelayoutPanes();
        CHECK([DPToolbarHover forPane:peek.pane].tracking == nil, "with Show Toolbar on Hover off, the Peek pane doesn't watch the pointer");
        set(&DPHidePeekURLBar, NO);
        settle(peek.pane, 1);
        CHECK(shows(peek) && hides(normal), "turning Hide URL Bar in Peek off brings the hosted-window Peek bar back");
        // With Toolbar in Sidebar standing in, Peek's toolbar and a split's panes' toolbars always show, whether the sidebar is open
        // (hosted) or closed: the sidebar's one row can't stand for them and nothing hints at a hidden toolbar there.
        BOOL (*hooks[2])(NSWindow *) = {NULL, hostedInSidebar};
        for (int hosted = 0; hosted < 2; hosted++) {
            DPToolbarHostedHook = hooks[hosted];
            DPRelayoutPanes();
            settle(peek.pane, 1);
            CHECK(shows(peek) && DPKeptInPlace(peek.pane), hosted ? "stand-in on and hosted: the Peek bar shows" : "stand-in on, sidebar closed: the Peek bar shows");
            CHECK(hides(normal) && !DPKeptInPlace(normal.pane), "and the single main pane stays hidden");
            set(&DPHidePeekURLBar, YES);
            CHECK(hides(peek), "Hide URL Bar in Peek still hides the Peek bar with the stand-in on");
            set(&DPHidePeekURLBar, NO);
            settle(peek.pane, 1);
        }
        gStandsIn = NO;
        DPToolbarHostedHook = NULL;
        DPRelayoutPanes();
        settle(peek.pane, 0);
        CHECK(hides(peek) && hides(normal), "with the stand-in off the Peek bar follows plain Hide Toolbar");
        gStandsIn = YES;

        // Two main panes side by side show both toolbars. The full-window pane steps aside; a pane of its own size over another is
        // one tab giving way to the next, not a split.
        normal.pane.hidden = YES;
        NSView *left = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 400, 600)], *right = [[NSView alloc] initWithFrame:NSMakeRect(400, 0, 400, 600)];
        [main addSubview:left];
        [main addSubview:right];
        Pane L = makePane(left), R = makePane(right);
        [L.pane layout];
        [R.pane layout];
        CHECK(DPWindowSplit(window), "two main panes side by side are a split");
        for (int hosted = 0; hosted < 2; hosted++) {
            DPToolbarHostedHook = hooks[hosted];
            DPRelayoutPanes();
            settle(L.pane, 1);
            settle(R.pane, 1);
            CHECK(shows(L) && shows(R), hosted ? "a split, hosted: both bars show and take clicks" : "a split, sidebar closed: both bars show and take clicks");
        }
        CHECK(DPVerifyKeptInPlace(&DPShowToolbarWithTopTabs) == nil, "the kept-in-place check agrees with a split's bars showing");
        R.pane.hidden = YES;
        DPRelayoutPanes();
        settle(L.pane, 0);
        CHECK(!DPWindowSplit(window) && hides(L), "hiding one pane ends the split, and the other hides again after a relayout");
        R.pane.hidden = NO;
        DPRelayoutPanes();
        settle(L.pane, 1);
        CHECK(DPWindowSplit(window) && shows(L) && shows(R), "showing it again brings the split back");
        [R.pane removeFromSuperview];
        DPRelayoutPanes();
        settle(L.pane, 0);
        CHECK(!DPWindowSplit(window) && hides(L), "removing one pane ends the split too");
        Pane over = makePane(left);  // A second page over the first, the same size: one tab giving way to the next.
        [over.pane layout];
        DPRelayoutPanes();
        settle(over.pane, 0);
        CHECK(!DPWindowSplit(window) && hides(L) && hides(over), "two overlapping panes aren't a split: both stay hidden");
        [over.pane removeFromSuperview];
        [right addSubview:R.pane];
        DPRelayoutPanes();
        settle(L.pane, 1);
        CHECK(shows(L) && shows(R), "a pane arriving beside the other makes it a split again");
        gStandsIn = NO;
        DPRelayoutPanes();
        settle(L.pane, 0);
        settle(R.pane, 0);
        CHECK(hides(L) && hides(R), "with the stand-in off split panes follow plain Hide Toolbar");
        gStandsIn = YES;
        [left removeFromSuperview];
        [right removeFromSuperview];
        normal.pane.hidden = NO;
        DPToolbarStandInHook = NULL;
        gStandsIn = NO;

        DPToolbarHostedHook = NULL;
        set(&DPHideToolbar, NO);
        settle(normal.pane, 0);

        printf(failures ? "%d FAILED\n" : "hide-peek-url-bar: all passed\n", failures);
        return failures != 0;
    }
}
