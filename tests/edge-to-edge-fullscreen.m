#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import "StdPatch/StdPatch.h"
#import "Patches/EdgeToEdge/EdgeToEdge.h"

BOOL DPTesting = YES;
NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";
BOOL DPPaused, DPPausedAtLaunch;
DPPatch DPWindowCorners;
CGFloat DPWindowCornerGrowth(NSWindow *window) { return 0; }
BOOL DPAnimating(void) { return NO; }
BOOL DPSavedOn(DPPatch *patch) { return patch->on; }
void DPSetPatch(DPPatch *patch, BOOL on, BOOL save) { patch->on = patch->progress = on; }

static void (^DPTestFrameConfirmation)(NSModalResponse);
void DPPresentAlert(NSAlert *alert, NSWindow *window, void (^finish)(NSModalResponse)) {
    DPTestFrameConfirmation = finish;
}

@interface _TtC6Window14PlatformWindow : NSWindow
@property CGFloat fakeCornerRadius;
@property NSWindowStyleMask fakeStyleMask;
@property BOOL useFakeStyleMask;
@end
@implementation _TtC6Window14PlatformWindow
- (BOOL)isVisible { return YES; }
- (CGFloat)_cornerRadius { return self.fakeCornerRadius; }
- (void)_setCornerRadius:(CGFloat)radius { self.fakeCornerRadius = radius; }
- (void)_updateWindowCornerMask {}
- (NSWindowStyleMask)styleMask { return self.useFakeStyleMask ? self.fakeStyleMask : [super styleMask]; }
- (void)setStyleMask:(NSWindowStyleMask)mask {
    if (self.useFakeStyleMask) self.fakeStyleMask = mask;
    else [super setStyleMask:mask];
}
@end

@interface _TtC6Window20ContentContainerView : NSView {
@public
    CGFloat cornerRadius;
}
@property BOOL syncsLayerRadiusInLayout;
@property NSUInteger frameWrites;
@end
@implementation _TtC6Window20ContentContainerView
- (void)setFrame:(NSRect)frame {
    _frameWrites++;
    [super setFrame:frame];
}
- (void)layout {
    if (self.syncsLayerRadiusInLayout) DPRoundedContent(self).layer.cornerRadius = self->cornerRadius;
}
- (void)updateLayer {}
@end

@interface DPTestAssistantSidebarViewControllerRootView : NSView
@end
@implementation DPTestAssistantSidebarViewControllerRootView
@end

@interface DPTestFlippedView : NSView
@end
@implementation DPTestFlippedView
- (BOOL)isFlipped { return YES; }
@end

@interface _TtC5ARCUI10ShadowView : NSView
@end
@implementation _TtC5ARCUI10ShadowView
- (void)layout {}
@end

@interface _TtC13NavigationBar17NavigationBarView : NSView
@end
@implementation _TtC13NavigationBar17NavigationBarView
@end

@interface _TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView : NSView
@end
@implementation _TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView
@end

@interface _TtC10TabSidebar17SidebarHeaderView : NSView
@end
@implementation _TtC10TabSidebar17SidebarHeaderView
- (void)layout {}
@end

CGFloat DPRowLift(NSRect row, NSRect toolbar, CGFloat moved);

static int failures;

static void Check(BOOL ok, NSString *what) {
    if (ok) return;
    failures++;
    printf("FAIL: %s\n", what.UTF8String);
}

static void DrainMain(void) {
    __block BOOL done = NO;
    dispatch_async(dispatch_get_main_queue(), ^{ done = YES; });
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:1.0];
    while (!done && until.timeIntervalSinceNow > 0)
        [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
}

static _TtC6Window14PlatformWindow *MakeWindow(NSSize size, BOOL fullScreen) {
    _TtC6Window14PlatformWindow *window = [[_TtC6Window14PlatformWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, size.width, size.height)
                                                                                         styleMask:NSWindowStyleMaskTitled
                                                                                           backing:NSBackingStoreBuffered
                                                                                             defer:NO];
    window.useFakeStyleMask = YES;
    window.fakeStyleMask = NSWindowStyleMaskTitled | (fullScreen ? NSWindowStyleMaskFullScreen : 0);
    window.fakeCornerRadius = 16;
    window.releasedWhenClosed = NO;
    return window;
}

static void SetFullScreen(_TtC6Window14PlatformWindow *window, BOOL fullScreen) {
    window.fakeStyleMask = NSWindowStyleMaskTitled | (fullScreen ? NSWindowStyleMaskFullScreen : 0);
}

typedef struct {
    _TtC6Window20ContentContainerView *container;
    NSView *rounded, *bar, *chatHost;
} Fixture;

static Fixture MakeFixture(_TtC6Window14PlatformWindow *window, NSRect frame) {
    Fixture f = {0};
    f.container = [[_TtC6Window20ContentContainerView alloc] initWithFrame:frame];
    f.container->cornerRadius = 10;
    f.rounded = [[NSView alloc] initWithFrame:f.container.bounds];
    f.rounded.wantsLayer = YES;
    f.rounded.layer.masksToBounds = YES;
    f.rounded.layer.cornerRadius = 10;
    f.rounded.layer.cornerCurve = kCACornerCurveCircular;
    f.bar = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, NSHeight(f.container.bounds) - 40, NSWidth(f.container.bounds), 40)];
    [f.rounded addSubview:f.bar];
    NSView *chatRoot = [[NSView alloc] initWithFrame:f.rounded.bounds];
    f.chatHost = [[NSView alloc] initWithFrame:NSMakeRect(NSWidth(f.rounded.bounds) - 330, 10, 320, NSHeight(f.rounded.bounds) - 20)];
    f.chatHost.wantsLayer = YES;
    f.chatHost.layer.masksToBounds = YES;
    f.chatHost.layer.cornerRadius = 10;
    f.chatHost.hidden = YES;
    [chatRoot addSubview:f.chatHost];
    [f.rounded addSubview:chatRoot];
    [f.container addSubview:f.rounded];
    [window.contentView addSubview:f.container];
    f.container.frame = frame;
    return f;
}

static void Relayout(DPPatch *patch) {
    Check(patch->relayout != NULL, [NSString stringWithFormat:@"%@ re-applies the frame when it is toggled", patch->title]);
    if (patch->relayout) patch->relayout();
}

static void SetPatches(BOOL edgeToEdge, BOOL fullScreenOnly) {
    DPEdgeToEdge.on = edgeToEdge;
    DPEdgeToEdge.progress = edgeToEdge ? 1 : 0;
    DPFullScreenOnly.on = fullScreenOnly;
    DPFullScreenOnly.progress = fullScreenOnly ? 1 : 0;
    DPSquareSidebarCorners.on = YES;
    DPSquareSidebarCorners.progress = 1;
    DPWindowCorners.on = NO;
}

static void TestPerWindowIsolation(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *full = MakeWindow(NSMakeSize(1440, 900), YES);
    _TtC6Window14PlatformWindow *plain = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture a = MakeFixture(full, NSMakeRect(220, 6, 1214, 888));
    Fixture b = MakeFixture(plain, NSMakeRect(220, 6, 674, 588));

    Check(DPWindowFullScreen(a.container.window) && !DPWindowFullScreen(b.container.window), @"windows report their own full-screen state");
    Check(DPEdgeToEdgeAmount(a.container) == 1, @"full-screen window is edge-to-edge");
    Check(DPEdgeToEdgeAmount(b.container) == 0, @"windowed window keeps Dia's padding");

    a.container.frame = NSMakeRect(220, 6, 1214, 888);
    b.container.frame = NSMakeRect(220, 6, 674, 588);
    Check(NSEqualRects(a.container.frame, NSMakeRect(220, 0, 1220, 900)), @"full-screen container reaches the edges");
    Check(NSEqualRects(b.container.frame, NSMakeRect(220, 6, 674, 588)), @"windowed container stays where Dia put it");

    for (int i = 0; i < 8; i++) b.container.frame = b.container.frame;
    Check(DPMayAdjust(b.container), @"native frame writes leave the resize budget alone");
    NSUInteger otherWrites = a.container.frameWrites;
    SetFullScreen(plain, YES);
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidEnterFullScreenNotification object:plain];
    DrainMain();
    Check(NSEqualRects(b.container.frame, NSMakeRect(220, 0, 680, 600)), @"entering full screen drops the padding");
    Check(a.container.frameWrites == otherWrites, @"a full-screen transition writes no frames in the other window");

    SetFullScreen(plain, NO);
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidExitFullScreenNotification object:plain];
    DrainMain();
    Check(NSEqualRects(b.container.frame, NSMakeRect(220, 6, 674, 588)), @"leaving full screen brings the padding back");
}

static void TestScreenSizedWindowTransition(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(1440, 900), NO);
    Fixture f = MakeFixture(window, NSMakeRect(0, 6, 1440, 888));
    Check(NSEqualRects(f.container.frame, NSMakeRect(0, 6, 1440, 888)), @"windowed screen-sized window keeps its padding");

    SetFullScreen(window, YES);
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidEnterFullScreenNotification object:window];
    DrainMain();
    Check(NSEqualRects(f.container.frame, NSMakeRect(0, 0, 1440, 900)), @"a screen-sized window still goes edge-to-edge in full screen");

    SetFullScreen(window, NO);
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidExitFullScreenNotification object:window];
    DrainMain();
    Check(NSEqualRects(f.container.frame, NSMakeRect(0, 6, 1440, 888)), @"and comes back when it leaves full screen");
}

static void TestLiveToggle(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 6, 674, 588)), @"starts padded with the option on");

    DPFullScreenOnly.on = NO;
    DPFullScreenOnly.progress = 0;
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 0, 680, 600)), @"turning the option off goes edge-to-edge at once");

    DPFullScreenOnly.on = YES;
    DPFullScreenOnly.progress = 1;
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 6, 674, 588)), @"turning it back on restores the padding at once");

    DPFullScreenOnly.progress = 0.5;
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 3, 677, 594)), @"the ease moves the frame by the same amount");
    DPFullScreenOnly.progress = 1;
    Relayout(&DPFullScreenOnly);
}

static void TestSquareCorners(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    DPRestyleContainer(f.container);
    Check(DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"windowed: all four corners stay round");

    SetFullScreen(window, YES);
    f.container.frame = NSMakeRect(220, 6, 674, 588);
    DPRestyleContainer(f.container);
    Check(!DPCornersRound(f.rounded.layer, NO) && !DPCornersRound(f.rounded.layer, YES), @"full screen: corners are square");

    SetFullScreen(window, NO);
    f.container.frame = NSMakeRect(220, 6, 674, 588);
    DPRestyleContainer(f.container);
    Check(DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"back to windowed: corners are round again");

    DPFullScreenOnly.on = NO;
    DPFullScreenOnly.progress = 0;
    f.container.frame = NSMakeRect(220, 6, 674, 588);
    DPRestyleContainer(f.container);
    Check(!DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"option off: sidebar corners are square again");
}

static void TestChatCard(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(1440, 900), YES);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 1214, 888));
    f.chatHost.hidden = NO;
    Check(DPChatCard(f.container) == f.chatHost, @"the side chat is found");
    Check(!DPFullScreen(f.container), @"a chat card container is never treated as full screen");
    f.container.frame = NSMakeRect(220, 6, 1214, 888);
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 6, 1214, 888)), @"the chat card keeps Dia's padding in full screen");
    DPRestyleContainer(f.container);
    Check(DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"the chat card keeps round corners in full screen");

    f.chatHost.hidden = YES;
    f.container.frame = NSMakeRect(220, 6, 1214, 888);
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 0, 1220, 900)), @"closing the chat goes edge-to-edge again");
}

static void TestPopover(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(6, 6, 888, 588));
    _TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView *popover =
        [[_TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView alloc] initWithFrame:NSMakeRect(100, 500, 200, 200)];
    [window.contentView addSubview:popover];

    popover.frame = NSMakeRect(100, 500, 200, 200);
    Check(NSEqualRects(popover.frame, NSMakeRect(100, 500, 200, 200)), @"windowed: the popover stays where Dia put it");

    SetFullScreen(window, YES);
    f.container.frame = NSMakeRect(6, 6, 888, 588);
    popover.frame = NSMakeRect(100, 500, 200, 200);
    Check(NSEqualRects(popover.frame, NSMakeRect(106, 494, 200, 200)), @"full screen: the popover follows the page");

    SetFullScreen(window, NO);
    f.container.frame = NSMakeRect(6, 6, 888, 588);
    popover.frame = NSMakeRect(106, 494, 200, 200);
    Check(NSEqualRects(popover.frame, NSMakeRect(100, 500, 200, 200)), @"back to windowed: the popover returns to Dia's origin");
}

static void TestPauseTweaks(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    SetFullScreen(window, YES);
    f.container.frame = NSMakeRect(220, 6, 674, 588);
    DPRestyleContainer(f.container);
    Check(!DPCornersRound(f.rounded.layer, NO), @"full screen squares the corners before pausing");

    DPPaused = YES;
    DPEdgeToEdge.on = NO;
    DPEdgeToEdge.progress = 0;
    DPFullScreenOnly.on = NO;
    DPFullScreenOnly.progress = 0;
    DPSquareSidebarCorners.on = NO;
    DPSquareSidebarCorners.progress = 0;
    Relayout(&DPEdgeToEdge);
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 6, 674, 588)), @"paused: the frame is Dia's again");
    Check(f.container->cornerRadius == 10, @"paused: the corner radius ivar is Dia's again");
    Check(f.rounded.layer.cornerCurve == kCACornerCurveCircular, @"paused: the corner curve is Dia's again");
    Check(DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"paused: all four corners are round again");
    DPPaused = NO;
}

static void TestVerify(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    Check(DPFullScreenOnly.verify != NULL, @"the option has a check");
    if (!DPFullScreenOnly.verify) return;
    Check(DPFullScreenOnly.verify(&DPFullScreenOnly) == nil, @"windowed page passes the check");

    // Full screen expands the page, then the window leaves full screen before anything re-applies it.
    SetFullScreen(window, YES);
    f.container.frame = NSMakeRect(220, 6, 674, 588);
    SetFullScreen(window, NO);
    Check([DPFullScreenOnly.verify(&DPFullScreenOnly) isEqual:@"a windowed page is still edge-to-edge"],
          @"an inset windowed page fails the check");

    Relayout(&DPFullScreenOnly);
    Check(DPFullScreenOnly.verify(&DPFullScreenOnly) == nil, @"re-applying the frame clears the check");

    DPFullScreenOnly.on = NO;
    f.container.frame = NSMakeRect(220, 0, 680, 600);
    Check(DPFullScreenOnly.verify(&DPFullScreenOnly) == nil, @"the check stays quiet while the option is off");
    DPFullScreenOnly.on = YES;
    DPEdgeToEdge.on = NO;
    Check(DPFullScreenOnly.verify(&DPFullScreenOnly) == nil, @"the check stays quiet while edge-to-edge is off");
    DPEdgeToEdge.on = YES;
}

static void TestOffLeavesDiaAlone(void) {
    SetPatches(NO, NO);
    DPSquareSidebarCorners.on = NO;
    DPSquareSidebarCorners.progress = 0;
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(1440, 900), YES);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 1214, 888));
    _TtC5ARCUI10ShadowView *shadow = [[_TtC5ARCUI10ShadowView alloc] initWithFrame:f.rounded.bounds];
    [f.rounded addSubview:shadow];
    f.chatHost.hidden = NO;
    f.rounded.layer.maskedCorners = kCALayerMinXMinYCorner;
    [f.container setFrameSize:NSMakeSize(1000, 800)];
    NSRect dia = f.container.frame;
    [f.container layout];
    [f.container updateLayer];
    [shadow layout];
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidEnterFullScreenNotification object:window];
    DrainMain();
    Check(NSEqualRects(f.container.frame, dia), @"off: a frame Dia set outside setFrame: stays put");
    Check(f.rounded.layer.maskedCorners == kCALayerMinXMinYCorner && !f.rounded.layer.mask, @"off: Dia's masked corners are untouched");
    Check(f.rounded.layer.cornerCurve == kCACornerCurveCircular, @"off: Dia's corner curve is untouched");
    Check(f.chatHost.layer.cornerCurve != kCACornerCurveContinuous, @"off: the chat card's corner curve is untouched");
    CALayer *foreign = [CALayer layer];
    foreign.cornerRadius = 10;
    foreign.mask = [CALayer layer];
    [foreign.mask addSublayer:[CALayer layer]];
    Check(!DPCornersRound(foreign, YES) && !DPCornersRound(foreign, NO), @"a mask Dia built without our two halves doesn't crash the check");
    [f.container removeFromSuperview];
}

static void TestWindowClose(void) {
    SetPatches(YES, YES);
    NSUInteger before = DPContainers.allObjects.count;
    __weak NSView *weakContainer = nil;
    @autoreleasepool {
        _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), YES);
        Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
        f.container.frame = NSMakeRect(220, 6, 674, 588);
        weakContainer = f.container;
        Check([DPContainers containsObject:f.container], @"the container is tracked");
        [window close];
        [f.container removeFromSuperview];
    }
    Check(weakContainer == nil, @"a closed window's container is released");
    Check(DPContainers.allObjects.count == before, @"and drops out of the weak table");
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidExitFullScreenNotification object:nil];
    DrainMain();
    Check(DPContainers.allObjects.count == before, @"a late full-screen notification finds nothing to touch");
}

// Every web-content frame set pays this hook, so with nothing on it must not record anything or allocate.
static void TestOffCost(void) {
    SetPatches(NO, NO);
    DPSquareSidebarCorners.on = NO;
    DPSquareSidebarCorners.progress = 0;
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    Check(DPRequestedFrame(f.container) == nil, @"off: a page Dia placed without edge-to-edge records no frame");
    Check(![DPContainers containsObject:f.container], @"off: and isn't tracked");
    CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
    for (NSUInteger i = 0; i < 20000; i++) f.container.frame = NSMakeRect(220, 6, 674 + (i & 1), 588);
    printf("off_frame_us=%.3f\n", (CFAbsoluteTimeGetCurrent() - start) * 1e6 / 20000);
    Check(DPRequestedFrame(f.container) == nil && ![DPContainers containsObject:f.container],
          @"off: setting 20000 frames still records nothing");
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 6, 675, 588)), @"off: Dia's frames are untouched");
    [f.container removeFromSuperview];
}

static CGFloat TopOf(NSView *view, NSWindow *window) {
    return NSHeight(window.contentView.bounds) - NSMidY([view convertRect:view.bounds toView:nil]);
}

// #644: in the sidebar layout the header's row (window buttons, sidebar toggle, profile label) sits level with the toolbar
// beside it, so when Edge-to-Edge lifts the toolbar the row must follow it, and be put back exactly when it's off.
static void TestSidebarHeaderFollowsToolbar(void) {
    Check(DPRowLift(NSMakeRect(0, 557, 10, 34), NSMakeRect(0, 560, 10, 40), 6) == 6, @"row lift: up to the toolbar's centre");
    Check(DPRowLift(NSMakeRect(0, 557, 10, 34), NSMakeRect(0, 559, 10, 40), 6) == 5, @"row lift: measured, not the padding");
    Check(DPRowLift(NSMakeRect(0, 557, 10, 34), NSMakeRect(0, 580, 10, 40), 6) == 0, @"row lift: never past the toolbar's own lift");
    Check(DPRowLift(NSMakeRect(0, 557, 10, 34), NSMakeRect(0, 550, 10, 40), 6) == 0, @"row lift: never down");

    SetPatches(NO, NO);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    f.rounded.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;  // Dia keeps its toolbar at the content's top.
    f.bar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
    _TtC10TabSidebar17SidebarHeaderView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 550, 128, 50)];
    NSRect stock = NSMakeRect(18, 7, 104, 34);
    NSStackView *row = [[NSStackView alloc] initWithFrame:stock];
    [header addSubview:row];
    [window.contentView addSubview:header];
    [header layout];
    Check(NSEqualRects(row.frame, stock), @"header: off leaves Dia's row alone");
    Check(fabs(TopOf(row, window) - TopOf(f.bar, window)) < 0.01, @"header: the fixture starts with the row level with the toolbar");

    SetPatches(YES, NO);
    [header layout];  // Dia lays the header out before it places the page.
    Check(NSEqualRects(row.frame, stock), @"header: nothing to follow until the toolbar is lifted");
    header.needsLayout = NO;
    f.container.frame = NSMakeRect(220, 6, 674, 588);  // Dia places the page with Edge-to-Edge on.
    Check(header.needsLayout, @"header: lifting the toolbar lays the header out again");
    [header layout];
    CGFloat lifted = 26 - TopOf(f.bar, window);
    Check(fabs(lifted - DPWindowPadding) < 0.01, ([NSString stringWithFormat:@"header: Edge-to-Edge lifted the toolbar by its padding (%.1f)", lifted]));
    Check(fabs(TopOf(row, window) - TopOf(f.bar, window)) < 0.01,
          ([NSString stringWithFormat:@"header: the row follows the toolbar up (row %.1f, toolbar %.1f)", TopOf(row, window), TopOf(f.bar, window)]));
    NSRect up = row.frame;
    [header layout];
    Check(NSEqualRects(row.frame, up), @"header: laying out again doesn't lift it twice");
    row.frame = stock;
    [header layout];
    Check(NSEqualRects(row.frame, up), @"header: lifts the row again after Dia puts it back");

    SetPatches(NO, NO);
    header.needsLayout = NO;
    Relayout(&DPEdgeToEdge);
    Check(header.needsLayout, @"header: turning Edge-to-Edge off lays the header out again");
    [header layout];
    Check(NSEqualRects(row.frame, stock), @"header: off puts Dia's exact row frame back");
    [header removeFromSuperview];
    [f.container removeFromSuperview];
}

static void TestSidebarCollapseAndTopTabs(void) {
    for (NSView *c in DPFindViews(DPDiaContentContainer)) [c removeFromSuperview];

    SetPatches(YES, NO);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture f = MakeFixture(window, NSMakeRect(220, 6, 674, 588));
    Check(!DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"sidebar open: left corners square, right round");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil, @"sidebar open: edge-to-edge verify passes");
    Check(DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil, @"sidebar open: square corners verify passes");

    [CATransaction flush];
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.25;
        context.allowsImplicitAnimation = YES;
        f.container->cornerRadius = 10;
        f.container.frame = NSMakeRect(6, 6, 888, 588);
    } completionHandler:nil];
    Check(NSEqualRects(f.container.frame, NSMakeRect(0, 0, 900, 600)), @"sidebar collapse: container expands to full window");
    Check(!DPCornersRound(f.rounded.layer, NO) && DPCornersRound(f.rounded.layer, YES), @"sidebar collapse: left corners stay square, right round");
    Check([f.rounded.layer animationForKey:@"cornerRadii"] == nil, @"sidebar collapse: no mid-slide cornerRadii animation");

    f.container->cornerRadius = 10;
    f.container.syncsLayerRadiusInLayout = YES;
    [f.container layout];
    Check(f.container->cornerRadius == 16 && f.rounded.layer.cornerRadius == 16,
          @"sidebar collapse: layout restores 16pt cornerRadius after Dia resets ivar");
    f.container.syncsLayerRadiusInLayout = NO;
    f.container->cornerRadius = 10;
    f.rounded.layer.cornerRadius = 10;
    [f.container layout];
    Check(f.container->cornerRadius == 16 && f.rounded.layer.cornerRadius == 16,
          @"sidebar collapse: layout restores both ivar and layer cornerRadius without Dia syncing the layer");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil, @"sidebar collapse: edge-to-edge verify passes");
    Check(DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil, @"sidebar collapse: square corners verify passes");

    DrainMain();
    for (int i = 0; i < 6; i++) {
        for (int j = 0; j < (i < 4 ? 3 : 2); j++) [f.container layout];
        f.container->cornerRadius = 10;
        f.rounded.layer.cornerRadius = 10;
        f.container.frame = NSMakeRect(220, 6, 674, 588);
    }
    Check(NSEqualRects(f.container.frame, NSMakeRect(220, 0, 680, 600)) && f.rounded.layer.cornerRadius == 16,
          @"sidebar reopen: repeated layouts interleaved with frame updates do not exhaust DPMayAdjust");
    DrainMain();
    f.container.frame = NSMakeRect(6, 6, 888, 588);

    DPSquareSidebarCorners.on = NO;
    DPSquareSidebarCorners.progress = 0;
    Relayout(&DPSquareSidebarCorners);
    Check(DPCornersRound(f.rounded.layer, NO), @"sidebar collapsed + square corners off: left corners are round");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil && DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil,
          @"sidebar collapsed + square corners off: verifies pass");

    SetFullScreen(window, YES);
    f.container.frame = NSMakeRect(6, 6, 888, 588);
    Check(!DPCornersRound(f.rounded.layer, NO), @"sidebar collapsed + full screen + square corners off: left corners square at monitor edge");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil && DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil,
          @"sidebar collapsed + full screen + square corners off: verifies pass");
    [f.container removeFromSuperview];
    [window close];

    SetPatches(YES, NO);
    _TtC6Window14PlatformWindow *topWindow = MakeWindow(NSMakeSize(900, 600), NO);
    Fixture unflipped = MakeFixture(topWindow, NSMakeRect(6, 6, 888, 552));
    Check(!DPSidebarPage(unflipped.container), @"top tabs (unflipped): not treated as sidebar page");
    Check(DPCornersRound(unflipped.rounded.layer, NO) && DPCornersRound(unflipped.rounded.layer, YES),
          @"top tabs (unflipped): corners below 42pt tab strip stay round");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil && DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil,
          @"top tabs (unflipped): verifies pass");
    [unflipped.container removeFromSuperview];

    DPTestFlippedView *flippedHost = [[DPTestFlippedView alloc] initWithFrame:topWindow.contentView.bounds];
    [topWindow.contentView addSubview:flippedHost];
    Fixture flipped = MakeFixture(topWindow, NSMakeRect(6, 42, 888, 552));
    [flippedHost addSubview:flipped.container];
    flipped.container.frame = NSMakeRect(6, 42, 888, 552);
    Check(!DPSidebarPage(flipped.container), @"top tabs (flipped): not treated as sidebar page");
    Check(DPCornersRound(flipped.rounded.layer, NO) && DPCornersRound(flipped.rounded.layer, YES),
          @"top tabs (flipped): corners below 42pt tab strip stay round");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil && DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil,
          @"top tabs (flipped): verifies pass");
    [flipped.container removeFromSuperview];
    [topWindow close];
}

static void UseFrameWidth(NSNumber *width) {
    if (width) [DPSettingsDefaults() setObject:width forKey:DPPageFrameWidthKey];
    else [DPSettingsDefaults() removeObjectForKey:DPPageFrameWidthKey];
    [NSNotificationCenter.defaultCenter postNotificationName:DPPatchesDidChangeNotification object:nil];
}

static void TestOnlyWhenSidebarHidden(void) {
    Check(DPEdgeToEdge.defaultOn && DPSidebarHiddenOnly.defaultOn && DPFullScreenOnly.defaultOn,
          @"new profiles start with Edge-to-Edge and both frame conditions enabled");
    for (NSView *container in DPFindViews(DPDiaContentContainer)) [container removeFromSuperview];

    SetPatches(YES, NO);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    _TtC6Window14PlatformWindow *other = MakeWindow(NSMakeSize(900, 600), NO);
    NSRect docked = NSMakeRect(220, 6, 674, 588), hidden = NSMakeRect(6, 6, 888, 588);
    NSRect frameless = NSMakeRect(0, 0, 900, 600);
    Fixture page = MakeFixture(window, docked), otherPage = MakeFixture(other, hidden);

    DPSidebarHiddenOnly.on = YES;
    DPSidebarHiddenOnly.progress = 1;
    UseFrameWidth(nil);
    Relayout(&DPSidebarHiddenOnly);
    Check(NSEqualRects(page.container.frame, docked), @"docked sidebar restores Dia's frame immediately");
    Check(page.container->cornerRadius == 10 && DPCornersRound(page.rounded.layer, NO)
          && DPCornersRound(page.rounded.layer, YES), @"a visible frame keeps the corners rounded");
    UseFrameWidth(@0);
    Check(!DPCornersRound(page.rounded.layer, NO) && DPSquareSidebarCorners.on,
          @"removing the frame restores the saved square corner choice");
    DPSquareSidebarCorners.on = NO;
    DPSquareSidebarCorners.progress = 0;
    Relayout(&DPSquareSidebarCorners);
    Check(DPCornersRound(page.rounded.layer, NO), @"turning off square corners rounds the framed edge");
    UseFrameWidth(@12);
    Check(NSEqualRects(page.container.frame, NSMakeRect(220, 12, 668, 576)), @"the docked sidebar keeps the custom frame");
    UseFrameWidth(nil);
    Check(NSEqualRects(otherPage.container.frame, frameless), @"docked sidebar affects only its own window");

    DrainMain();
    page.container.frame = hidden;
    Check(NSEqualRects(page.container.frame, frameless), @"closing the sidebar removes the frame");
    NSView *overlay = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 214, 600)];
    [window.contentView addSubview:overlay positioned:NSWindowAbove relativeTo:page.container];
    page.container.frame = hidden;
    Check(NSEqualRects(page.container.frame, frameless), @"an overlay that leaves the page in place stays frameless");
    [overlay removeFromSuperview];

    page.container.frame = NSMakeRect(6, 6, 888, 552);
    Check(NSEqualRects(page.container.frame, NSMakeRect(0, 0, 900, 558)),
          @"top tabs keep their strip and remove the page padding on the other sides");

    SetFullScreen(window, YES);
    SetPatches(YES, YES);
    DrainMain();
    page.container.frame = docked;
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(page.container.frame, docked), @"full screen with a docked sidebar still keeps the frame");
    Check(DPEdgeToEdge.verify(&DPEdgeToEdge) == nil && DPSquareSidebarCorners.verify(&DPSquareSidebarCorners) == nil,
          @"the existing checks accept Dia's frame and corners with a docked sidebar");
    page.container.frame = hidden;
    Check(NSEqualRects(page.container.frame, frameless), @"both options allow a full-screen page with its sidebar hidden");
    SetFullScreen(window, NO);
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(page.container.frame, hidden), @"full-screen-only still keeps the frame in a window");

    SetPatches(YES, NO);
    DrainMain();
    other.contentView.boundsOrigin = NSMakePoint(100, 0);
    otherPage.container.frame = NSOffsetRect(hidden, 100, 0);
    Check(NSEqualRects(otherPage.container.frame, other.contentView.bounds),
          @"a shifted parent origin does not look like a docked sidebar");

    UseFrameWidth(@4);
    DPSidebarHiddenOnly.on = NO;
    DPSidebarHiddenOnly.progress = 0;
    Relayout(&DPSidebarHiddenOnly);
    Check(NSEqualRects(page.container.frame, NSMakeRect(4, 4, 892, 592)),
          @"turning sidebar behavior off uses the selected width with the sidebar hidden");

    [page.container removeFromSuperview];
    [otherPage.container removeFromSuperview];
    [window close];
    [other close];
}

static void TestFrameWidthControls(void) {
    Check(DPEdgeToEdge.rows != NULL, @"Edge-to-Edge exposes frame width controls");
    if (!DPEdgeToEdge.rows) return;
    for (NSView *container in DPFindViews(DPDiaContentContainer)) [container removeFromSuperview];

    SetPatches(YES, NO);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), NO);
    NSRect dia = NSMakeRect(4, 4, 892, 592);
    Fixture page = MakeFixture(window, dia);
    NSView *row = DPEdgeToEdge.rows().firstObject;
    NSSlider *slider = (NSSlider *)DPFindView(row, ^BOOL(NSView *view) { return [view isKindOfClass:NSSlider.class]; });
    NSButton *reset = (NSButton *)DPFindView(row, ^BOOL(NSView *view) { return [view isKindOfClass:NSButton.class]; });
    Check(slider && reset, @"frame controls include a slider and reset button");
    if (!slider || !reset) return;

    [DPSettingsDefaults() setDouble:7 forKey:DPPageFrameWidthKey];
    [(id)row setEnabled:YES];
    Check(slider.doubleValue == 7, @"the slider reads saved settings even before layout refreshes");
    UseFrameWidth(nil);
    [(id)row setEnabled:YES];
    Check(slider.minValue == 0 && slider.maxValue == 12 && slider.doubleValue == 4,
          @"the slider defaults to Dia's actual frame width");
    Check(NSEqualRects(page.container.frame, dia), @"reset restores Dia's frame");

    slider.doubleValue = 12;
    [slider sendAction:slider.action to:slider.target];
    Check(NSEqualRects(page.container.frame, NSMakeRect(12, 12, 876, 576)), @"12 pt thickens Dia's frame");
    Check(page.container->cornerRadius == 10, @"increasing frame width keeps Dia's corner radius");
    Check(!DPBesideSidebar(page.container), @"a wide frame does not look like a docked sidebar");
    DPFullScreenOnly.on = YES;
    DPFullScreenOnly.progress = 1;
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(page.container.frame, dia), @"full-screen-only leaves the windowed frame at Dia's width");
    SetFullScreen(window, YES);
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(page.container.frame, NSMakeRect(12, 12, 876, 576)), @"full-screen-only applies the selected width in full screen");
    DPFullScreenOnly.on = NO;
    DPFullScreenOnly.progress = 0;
    SetFullScreen(window, NO);
    slider.doubleValue = 0;
    [slider sendAction:slider.action to:slider.target];
    Check(NSEqualRects(page.container.frame, NSMakeRect(0, 0, 900, 600)), @"zero removes Dia's frame");
    SetPatches(YES, YES);
    slider.doubleValue = 5;
    [slider sendAction:slider.action to:slider.target];
    Check(DPTestFrameConfirmation != nil && slider.doubleValue == 0 && DPSquareSidebarCorners.on,
          @"requesting a frame leaves square corners on until confirmed");
    if (DPTestFrameConfirmation) DPTestFrameConfirmation(NSAlertSecondButtonReturn);
    DPTestFrameConfirmation = nil;
    Check(DPPageFrameWidth() == 0 && DPSquareSidebarCorners.on, @"cancelling preserves both settings");
    slider.doubleValue = 5;
    [slider sendAction:slider.action to:slider.target];
    if (DPTestFrameConfirmation) DPTestFrameConfirmation(NSAlertFirstButtonReturn);
    DPTestFrameConfirmation = nil;
    Check(DPPageFrameWidth() == 5 && !DPSquareSidebarCorners.on, @"confirming stores the frame and turns square corners off");
    UseFrameWidth(@0);
    SetPatches(YES, YES);
    [reset performClick:nil];
    Check(DPTestFrameConfirmation != nil && slider.doubleValue == 0, @"reset asks before turning square corners off");
    if (DPTestFrameConfirmation) DPTestFrameConfirmation(NSAlertFirstButtonReturn);
    DPTestFrameConfirmation = nil;
    Check(DPPageFrameWidth() < 0 && !DPSquareSidebarCorners.on, @"confirming reset restores Dia's frame");

    [page.container removeFromSuperview];
    [window close];
}

static void TestFullScreenPageFillsExpandedFrame(void) {
    SetPatches(YES, YES);
    _TtC6Window14PlatformWindow *window = MakeWindow(NSMakeSize(900, 600), YES);
    NSRect stock = NSMakeRect(6, 6, 888, 588);
    Fixture page = MakeFixture(window, stock);
    NSView *assistantRoot = [[DPTestAssistantSidebarViewControllerRootView alloc] initWithFrame:page.rounded.bounds];
    [page.rounded addSubview:assistantRoot];
    NSView *shadow = [[_TtC5ARCUI10ShadowView alloc] initWithFrame:page.container.bounds];
    [page.container addSubview:shadow positioned:NSWindowBelow relativeTo:page.rounded];

    for (int width = 5; width >= 0; width--) {
        UseFrameWidth(@(width));
        DrainMain();
        Check(NSEqualRects(page.rounded.frame, page.container.bounds), @"full-screen clipping matches the selected frame");
        Check(NSEqualRects(assistantRoot.frame, page.rounded.bounds), @"full-screen web content covers the resized frame");
        Check(NSEqualRects(shadow.frame, page.container.bounds), @"the full-screen shadow follows the resized frame");
    }
    // Exhaust the child’s adjustment budget before leaving full screen.
    while (DPMayAdjust(assistantRoot)) {}
    SetFullScreen(window, NO);
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(assistantRoot.frame, NSMakeRect(0, 0, 888, 588)),
          @"exiting full screen restores the original content even after the resize limit");
    DrainMain();

    NSRect docked = NSMakeRect(190, 6, 704, 588);
    page.rounded.frame = (NSRect){NSZeroPoint, docked.size};
    assistantRoot.frame = page.rounded.bounds;
    shadow.frame = page.rounded.frame;
    page.container.frame = docked;
    SetFullScreen(window, YES);
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(assistantRoot.frame, NSMakeRect(0, 0, 710, 600)), @"redocking and re-entering full screen fills the page to the right of the sidebar");
    page.container.frame = stock;
    [page.container layout];
    Check(NSEqualRects(assistantRoot.frame, NSMakeRect(0, 0, 900, 600)), @"hiding the sidebar in full screen fills the whole window");
    page.container.frame = docked;
    [page.container layout];
    Check(NSEqualRects(assistantRoot.frame, NSMakeRect(0, 0, 710, 600)), @"showing the sidebar again fills the page beside it");

    DPSidebarHiddenOnly.on = DPSidebarHiddenOnly.progress = 1;
    UseFrameWidth(nil);
    DrainMain();
    page.rounded.frame = (NSRect){NSZeroPoint, stock.size};
    assistantRoot.frame = page.rounded.bounds;
    shadow.frame = page.rounded.frame;
    page.container.frame = stock;
    [page.container layout];
    Check(NSEqualRects(assistantRoot.frame, NSMakeRect(0, 0, 900, 600)),
          @"automatic frame removal fills the page with the sidebar hidden");
    page.container.frame = docked;
    [page.container layout];
    NSRect native = {NSZeroPoint, docked.size};
    Check(NSEqualRects(assistantRoot.frame, native) && NSEqualRects(page.rounded.frame, native) && NSEqualRects(shadow.frame, native),
          @"redocking in automatic mode restores the native frame for all three views");

    UseFrameWidth(@0);
    NSRect insetContent = NSMakeRect(8, 8, 672, 572);
    page.rounded.frame = insetContent;
    Relayout(&DPFullScreenOnly);
    Check(NSEqualRects(page.rounded.frame, insetContent), @"full-screen resizing leaves independently inset content alone");
    [page.container removeFromSuperview];
    [window close];
}

int main(void) {
    @autoreleasepool {
        NSString *domain = [NSString stringWithFormat:@"com.diapatches.edge-to-edge-test.%d", getpid()];
        setenv("DIATWEAKS_DOMAIN", domain.UTF8String, 1);
        [NSApplication sharedApplication];
        UseFrameWidth(@0);
        DPEdgeToEdge.install();
        TestPerWindowIsolation();
        TestScreenSizedWindowTransition();
        TestLiveToggle();
        TestSquareCorners();
        TestChatCard();
        TestPopover();
        TestPauseTweaks();
        TestVerify();
        TestOffLeavesDiaAlone();
        TestWindowClose();
        TestOffCost();
        TestSidebarHeaderFollowsToolbar();
        TestSidebarCollapseAndTopTabs();
        TestOnlyWhenSidebarHidden();
        TestFrameWidthControls();
        TestFullScreenPageFillsExpandedFrame();
        [DPSettingsDefaults() removePersistentDomainForName:domain];
    }
    if (failures) return 1;
    puts("PASS: per-window edge-to-edge, sidebar and full-screen transitions, corners, chat card, popover, pause, and off");
    return 0;
}
