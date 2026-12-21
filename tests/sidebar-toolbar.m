#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
static int gToasts;
void DPShowCopyToast(NSView *pane, NSString *message) { gToasts++; }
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
@interface _TtC10TabSidebar15SidebarRootView : NSView
@end
@implementation _TtC10TabSidebar15SidebarRootView
- (BOOL)isFlipped { return YES; }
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
@implementation _TtC13NavigationBar16AssistantBarView {
@public
    NSControl *$__lazy_storage_$_copyLinkButton;
}
@end
// Dia's copy-link control, a pinned tile and a page, as the field reads them.
static int gCopyPresses;
@interface CopyLinkControl : NSControl
@end
@implementation CopyLinkControl
- (BOOL)accessibilityPerformPress { gCopyPresses++; return YES; }
@end
@interface _TtC5TabUI15TabDockItemView : NSView {
@public
    double itemCornerRadius;
    CALayer *$__lazy_storage_$_backgroundLayer;
    NSView *$__lazy_storage_$_selectionOutlineView;
}
@end
@implementation _TtC5TabUI15TabDockItemView
- (BOOL)wantsUpdateLayer { return YES; }
- (void)updateLayer {}
@end
@interface _TtC11ContentPane15ContentPaneView : NSView
@end
@implementation _TtC11ContentPane15ContentPaneView
@end
// Dia's named colours, from a stub bundle: the loader stands in for its asset catalog.
static NSDictionary<NSString *, NSColor *> *gCatalog;
static NSColor *StubColor(NSBundle *bundle, NSString *name) {
    return [bundle.bundlePath.lastPathComponent isEqual:@"BoostBrowser_TabUI.bundle"] ? gCatalog[name] : nil;
}
static NSString *StubBundles(NSString *names) {
    NSString *root = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    for (NSString *name in [names componentsSeparatedByString:@","]) {
        NSString *contents = [root stringByAppendingFormat:@"/%@.bundle/Contents", name];
        [NSFileManager.defaultManager createDirectoryAtPath:contents withIntermediateDirectories:YES attributes:nil error:NULL];
        [@{@"CFBundleIdentifier": [@"stub." stringByAppendingString:name]} writeToFile:[contents stringByAppendingPathComponent:@"Info.plist"] atomically:YES];
    }
    return root;
}
static BOOL ReduceMotionOn(void) { return YES; }
static BOOL ReduceMotionOff(void) { return NO; }
static BOOL SameColor(CGColorRef a, NSColor *b) { return a && b && CGColorEqualToColor(a, b.CGColor); }
@interface _TtC13NavigationBar17NavigationBarView : NSView
@end
@implementation _TtC13NavigationBar17NavigationBarView
@end
@interface _TtC13NavigationBar27NavigationBarViewController : NSViewController {
@public
    NSControl *$__lazy_storage_$_backButton, *$__lazy_storage_$_forwardButton, *$__lazy_storage_$_reloadOrStopLoadingButton;
}
@end
@implementation _TtC13NavigationBar27NavigationBarViewController
- (void)loadView { self.view = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, 0, 400, 42)]; }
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
static int gClicks;
static int gDowns;
@interface DiaButton : NSButton
@end
@implementation DiaButton
- (BOOL)accessibilityPerformPress { gDowns++; return YES; }
@end
@interface Clicker : NSObject
- (void)hit:(id)sender;
@end
@implementation Clicker
- (void)hit:(id)sender { gClicks++; }
@end

@interface _TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView : NSView
@end
@implementation _TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView
- (BOOL)isFlipped { return YES; }
@end

// A Dia tab row: its favicon, its title (a feathered label) and, while selected or hovered, its close button.
@interface _TtC5TabUI14TabContentView : NSView
@end
@implementation _TtC5TabUI14TabContentView
- (BOOL)isFlipped { return NO; }
@end
@interface _TtC5ARCUI24FeatheredTruncatingLabel : NSTextField
@end
@implementation _TtC5ARCUI24FeatheredTruncatingLabel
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


static NSString *gStubURL;
static NSString *StubURL(NSWindow *window) { return gStubURL; }

static int failures;
static int gFrameSets;
static void Count_setFrame(NSView *self, SEL _cmd, NSRect frame) { gFrameSets++; DPCallOriginal(Count_setFrame, self, frame); }
static void Turn(void) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }  // Resets DPMayAdjust's counts.

// Compact Sidebar Header's trim as it hooks the tab area: only a frame at the header's bottom moves up 10.
static void CompactStub_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    if (fabs(NSMinY(frame) - 50) < 0.5) { frame.origin.y -= 10; frame.size.height += 10; }
    DPCallOriginal(CompactStub_setFrame, self, frame);
}
// Where a label's first glyph's ink starts, in to's coordinates: measured apart from the tweak, from the glyph's bounding box in
// the label's font (CTFontGetBoundingRectsForGlyphs), after the cell's text inset. And the tolerance that ink has once the label
// is rounded to the backing pixel (a quarter point at 2x).
static CGFloat InkX(NSTextField *label, NSView *to) {
    CTFontRef font = (__bridge CTFontRef)label.font;
    unichar first = [label.stringValue characterAtIndex:0];
    CGGlyph glyph = 0;
    CTFontGetGlyphsForCharacters(font, &first, &glyph, 1);
    CGRect box = CTFontGetBoundingRectsForGlyphs(font, kCTFontOrientationHorizontal, &glyph, NULL, 1);
    return [to convertPoint:label.frame.origin fromView:label.superview].x + DPSidebarTextInset(label) + CGRectGetMinX(box);
}
static CGFloat InkTolerance(NSWindow *window) { return 0.5 / (window.backingScaleFactor > 0 ? window.backingScaleFactor : 2) + 0.001; }
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static void Host(NSString *url, NSString *expected) {
    NSString *host = DPSidebarToolbarHost(url);
    if (host != expected && ![host isEqualToString:expected]) {
        printf("FAIL: host of %s is %s, not %s\n", url.UTF8String, host.UTF8String ?: "nil", expected.UTF8String ?: "nil");
        failures++;
    }
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        Host(@"https://www.github.com/a/b", @"github.com");
        Host(@"https://github.com", @"github.com");
        Host(@"http://127.0.0.1:5369/?station=635", @"127.0.0.1:5369");
        Host(@"http://localhost:3000/", @"localhost:3000");
        Host(@"https://xn--mnchen-3ya.de/", @"münchen.de");
        Host(@"file:///Users/x/a.html", @"a.html");
        Host(@"", nil);
        Host(nil, nil);
        Host(@"dia://extensions", @"extensions");
        Host(@"about:blank", nil);
        Host(@"https://www.example.co.uk", @"example.co.uk");

        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600)
                                                       styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 600)];
        [window.contentView addSubview:container];

        // One rule for whether a container wants the row (DPSidebarToolbarWants); "showing" is only a container holding it.
        NSView *earlyFooter = [[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 560, 286, 40)];
        [container addSubview:earlyFooter];
        DPHideToolbar.on = YES;
        DPToolbarInSidebar.on = NO;
        CHECK(!DPSidebarToolbarWants(container, YES), "not wanted while the patch is off");
        DPToolbarInSidebar.on = YES;
        DPHideToolbar.on = NO;
        CHECK(!DPSidebarToolbarWants(container, YES), "not wanted while Hide Toolbar is off");
        DPHideToolbar.on = YES;
        DPHideToolbar.unavailable = YES;
        CHECK(!DPSidebarToolbarWants(container, YES), "not wanted while Hide Toolbar is unavailable");
        DPHideToolbar.unavailable = NO;
        CHECK(DPSidebarToolbarWants(container, YES) && DPSidebarContainer(window) == container,
              "wanted with the patch on, tabs in the sidebar and the sidebar open");
        CHECK(!DPSidebarToolbarShowing(window), "but not showing until a container holds the row");
        [earlyFooter removeFromSuperview];
        CHECK(!DPSidebarToolbarWants(container, YES) && !DPSidebarContainer(window), "not wanted with tabs at the top: no footer");
        [container addSubview:earlyFooter];
        gClosed = YES;
        CHECK(!DPSidebarToolbarWants(container, YES), "not wanted while the docked sidebar is closed");
        CHECK(DPSidebarToolbarWants(container, NO), "the closed check is the walk, asked for only when wanted");
        gFloating = YES;
        CHECK(DPSidebarContainer(window) == container, "the floating sidebar's container counts, with the page under it");
        gFloating = gClosed = NO;
        container.hidden = YES;
        CHECK(DPSidebarContainer(window) == nil, "a hidden container doesn't count");
        container.hidden = NO;
        [earlyFooter removeFromSuperview];
        CHECK(!DPSidebarToolbarShowing(nil), "no window is not docked");

        CHECK([DPSidebarFieldHostForText(@"https://www.github.com/a") isEqual:@"github.com"], "field host of a URL");
        CHECK([DPSidebarFieldHostForText(@"github.com/a") isEqual:@"github.com"], "field host of a scheme-less URL");
        CHECK([DPSidebarFieldHostForText(@"localhost:3000") isEqual:@"localhost:3000"], "field host keeps the port");
        CHECK([DPSidebarFieldHostForText(@"Hello World") isEqual:@"Hello World"], "field shows text that is not a URL as is");
        CHECK(!DPSidebarFieldHostForText(@"") && !DPSidebarFieldHostForText(@"  ") && !DPSidebarFieldHostForText(@"about:blank"), "no host for nothing");

        struct { CGFloat width; NSUInteger count; } fits[] = {{200, 3}, {92, 3}, {91, 2}, {60, 2}, {59, 1}, {28, 1}, {27, 0}, {-5, 0}};
        for (size_t i = 0; i < sizeof fits / sizeof *fits; i++) {
            NSArray *got = DPSidebarNavFittingSized(fits[i].width, 28, 4);
            NSArray *want = [@[@"back", @"forward", @"reload"] subarrayWithRange:NSMakeRange(0, fits[i].count)];
            CHECK([got isEqual:want], "nav fitting drops reload, then forward, then back");
        }

        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSView *tabs = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 989)];
        NSStackView *stack = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 4, 262, 34)];  // Dia's header row.
        stack.spacing = 0;
        [header addSubview:stack];
        [container addSubview:header];
        [container addSubview:[[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 1039, 286, 41)]];
        [container addSubview:tabs];
        NSRect dia = NSMakeRect(0, 50, 286, 989), shifted = NSMakeRect(0, 85, 286, 954);

        DPSidebarToolbarAttach(window);
        CHECK(NSEqualRects(tabs.frame, shifted), "attach moves the tab area down 35");
        CHECK(NSEqualRects(header.frame, NSMakeRect(0, 0, 286, 50)), "attach leaves the header alone");
        NSView *field = DPSidebarField(window);
        CHECK(field && [field isKindOfClass:DPSidebarFieldView.class] && [field.accessibilityLabel isEqual:@"Address"], "attach adds the address field");
        CHECK(NSEqualRects(field.frame, NSMakeRect(6, 45, 274, 34)), "the field is 34 tall, inset 6, the field top gap (7) under the header row, which ends at 38");
        DPSidebarFieldView *view = (DPSidebarFieldView *)field;
        CHECK([view.label.stringValue isEqual:@"Search or Enter URL"] && !view.linkButton.enabled,
              "no address text shows the placeholder and disables the link");
        DPSidebarToolbarAttach(window);
        CHECK(NSEqualRects(tabs.frame, shifted) && DPSidebarField(window) == field && container.subviews.count == 4, "attach twice changes nothing");
        tabs.frame = dia;
        CHECK(NSEqualRects(tabs.frame, shifted), "Dia laying the tab area out again keeps it shifted");

        DPSidebarNavView *nav = (DPSidebarNavView *)DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
        CHECK(nav && nav.superview == header && nav.hidden && !DPSidebarNavButtons(window).count,
              "with no Dia toolbar the nav group is there, empty and hidden");
        // Dia's toolbar in the page's pane: its own back, forward and reload (28 pt here) move into the group.
        _TtC11ContentPane15ContentPaneView *mainPane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(300, 0, 500, 600)];
        _TtC13NavigationBar27NavigationBarViewController *barController = [_TtC13NavigationBar27NavigationBarViewController new];
        NSView *toolbar = barController.view;
        NSControl *diaControls[3];
        for (int i = 0; i < 3; i++) [toolbar addSubview:diaControls[i] = [[NSControl alloc] initWithFrame:NSMakeRect(8 + 30 * i, 7, 28, 28)]];
        barController->$__lazy_storage_$_backButton = diaControls[0];
        barController->$__lazy_storage_$_forwardButton = diaControls[1];
        barController->$__lazy_storage_$_reloadOrStopLoadingButton = diaControls[2];
        [mainPane addSubview:toolbar];
        [window.contentView addSubview:mainPane];
        [nav refresh];
        CHECK(NSEqualRects(nav.frame, NSMakeRect(188, 7, 88, 28)) && DPSidebarNavButtons(window).count == 3 && diaControls[0].superview == nav,
              "attach moves Dia's controls into the group, right-aligned with a 10 inset");
        NSView *corner = [[_TtC10TabSidebar17SidebarCornerView alloc] initWithFrame:NSMakeRect(0, 550, 200, 50)];
        [window.contentView addSubview:corner];
        [nav refresh];
        DPSidebarToolbarAttach(window);
        CHECK(DPSidebarNavButtons(window).count == 2 && NSMaxX(nav.frame) == 276 && NSMinX(nav.frame) >= 208,
              "a corner over the header leaves the nav group less room, so reload drops");
        [corner removeFromSuperview];
        [nav refresh];
        DPSidebarToolbarAttach(window);
        CHECK(DPSidebarNavButtons(window).count == 3, "the buttons come back when the corner goes");

        // The field reads the active tab URL (SidebarToolbarURL.m); its stub-source checks live further down.

        // Dia's real header: a wide profile wrapper around a narrow visible button, and a hidden trailing button.
        NSView *lead = [[NSView alloc] initWithFrame:NSZeroRect], *wrapper = [[NSView alloc] initWithFrame:NSZeroRect];
        NSButton *profile = [NSButton buttonWithTitle:@"" target:nil action:nil], *recent = [NSButton buttonWithTitle:@"" target:nil action:nil];
        profile.frame = NSMakeRect(0, 0, 43, 34);
        [wrapper addSubview:profile];
        [wrapper addSubview:[[NSView alloc] initWithFrame:NSMakeRect(43, 0, 113, 34)]];  // The rest of the wrapper: no control in it.
        recent.hidden = YES;
        for (NSView *item in @[lead, wrapper, recent]) { [stack addArrangedSubview:item]; }
        [lead.widthAnchor constraintEqualToConstant:88].active = YES;
        [wrapper.widthAnchor constraintEqualToConstant:156].active = YES;
        [stack layoutSubtreeIfNeeded];
        [nav removeFromSuperview];
        DPSidebarToolbarDetach(window);
        DPSidebarToolbarAttach(window);
        nav = (DPSidebarNavView *)DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
        CHECK(DPSidebarNavButtons(window).count == 3 && NSEqualRects(nav.frame, NSMakeRect(188, 7, 88, 28)),
              "a wide wrapper around a narrow visible button doesn't push the nav group out: all three fit, centred on the stack row");
        for (NSView *item in @[lead, wrapper, recent]) { [stack removeArrangedSubview:item]; [item removeFromSuperview]; }
        // Visible trailing items (the downloads button) leave the nav group the room between them and the leading ones.
        NSView *lights = [[NSView alloc] initWithFrame:NSZeroRect], *filler = [[NSView alloc] initWithFrame:NSZeroRect];
        NSButton *lightsButton = [NSButton buttonWithTitle:@"" target:nil action:nil], *downloads = [NSButton buttonWithTitle:@"" target:nil action:nil];
        lightsButton.frame = NSMakeRect(0, 0, 100, 34);
        [lights addSubview:lightsButton];
        for (NSView *item in @[lights, filler, downloads]) [stack addArrangedSubview:item];
        [lights.widthAnchor constraintEqualToConstant:100].active = YES;
        [filler.widthAnchor constraintEqualToConstant:60].active = YES;
        [downloads.widthAnchor constraintEqualToConstant:34].active = YES;
        [stack layoutSubtreeIfNeeded];
        Turn();
        DPSidebarToolbarDetach(window);
        DPSidebarToolbarAttach(window);
        nav = (DPSidebarNavView *)DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
        CHECK(DPSidebarNavButtons(window).count == 1 && NSEqualRects(nav.frame, NSMakeRect(142, 7, 28, 28)),
              "a visible trailing button leaves the nav group only the room left of it");
        for (NSView *item in @[lights, filler, downloads]) { [stack removeArrangedSubview:item]; [item removeFromSuperview]; }
        DPSidebarToolbarDetach(window);
        DPSidebarToolbarAttach(window);
        DPSidebarToolbarDetach(window);
        CHECK(NSEqualRects(tabs.frame, dia), "detach restores Dia's tab area frame");
        CHECK(DPSidebarField(window) == nil && container.subviews.count == 3, "detach removes the field");
        CHECK(!DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; }), "detach removes the nav group");
        NSView *footerView = DPSubview(container, DPDiaSidebarFooter);
        [footerView removeFromSuperview];  // Tabs at the top: the container has no footer.
        DPSidebarToolbarAttach(window);
        CHECK(NSEqualRects(tabs.frame, dia) && !DPSidebarField(window), "attach does nothing with tabs at the top");
        [container addSubview:footerView];
        DPSidebarToolbarSync(window);
        CHECK(NSEqualRects(tabs.frame, shifted) && DPSidebarField(window), "sync attaches while docked");
        Turn();
        DPHideToolbar.on = NO;
        DPSidebarToolbarSyncAll();
        CHECK(NSEqualRects(tabs.frame, dia) && !DPSidebarField(window), "sync detaches when Hide Toolbar goes off");
        DPHideToolbar.on = YES;

        // A shorter header (Compact Sidebar Header): the field and tab area follow its row.
        Turn();
        DPSidebarToolbarDetach(window);
        header.frame = NSMakeRect(0, 0, 286, 40);
        stack.frame = NSMakeRect(18, 0, 262, 34);
        tabs.frame = NSMakeRect(0, 40, 286, 999);
        DPSidebarToolbarAttach(window);
        CHECK(NSEqualRects(DPSidebarField(window).frame, NSMakeRect(6, 41, 274, 34)) && NSEqualRects(tabs.frame, NSMakeRect(0, 81, 286, 958)),
              "a shorter header moves the field and tab area up with its row");
        Turn();
        DPSidebarToolbarDetach(window);
        header.frame = NSMakeRect(0, 0, 286, 50);
        stack.frame = NSMakeRect(18, 4, 262, 34);
        tabs.frame = dia;
        Turn();

        // With Compact Sidebar Header's hook either inside ours or outside it, the tab area ends one row below where Compact leaves it.
        for (int order = 0; order < 2; order++) {
            Turn();
            DPSidebarToolbarDetach(window);
            [tabs removeFromSuperview];
            Class cls = order ? TabAreaB.class : TabAreaA.class;
            tabs = [[cls alloc] initWithFrame:dia];
            [container addSubview:tabs];
            if (order == 0) DPHookClass(cls, @selector(setFrame:), (IMP)CompactStub_setFrame);  // Compact first, so ours wraps it.
            DPSidebarToolbarAttach(window);
            if (order == 1) DPHookClass(cls, @selector(setFrame:), (IMP)CompactStub_setFrame);  // Compact last, so it wraps ours.
            Turn();
            tabs.frame = dia;
            CHECK(NSEqualRects(tabs.frame, NSMakeRect(0, 85, 286, 954)), order ? "Compact outside ours: tab area is Compact's frame plus the field" : "Compact inside ours: tab area is Compact's frame plus the field");
            Turn();
            tabs.frame = dia;
            CHECK(NSEqualRects(tabs.frame, NSMakeRect(0, 85, 286, 954)), "and again after the next layout");
            DPSidebarToolbarDetach(window);
            CHECK(NSEqualRects(tabs.frame, NSMakeRect(0, 40, 286, 999)), "detach leaves Compact's own frame");
        }
        Turn();
        [tabs removeFromSuperview];
        tabs = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:dia];
        [container addSubview:tabs];

        // A full-height FlippedView sibling, and one overlapping the header, are not the tab area, however tall.
        NSView *fullHeight = [[TabAreaC alloc] initWithFrame:NSMakeRect(0, 0, 286, 1080)];
        NSView *overHeader = [[TabAreaB alloc] initWithFrame:NSMakeRect(0, 20, 286, 1019)];
        [container addSubview:fullHeight positioned:NSWindowBelow relativeTo:tabs];
        [container addSubview:overHeader positioned:NSWindowBelow relativeTo:tabs];
        NSView *strip = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(278, 40, 8, 1080)];  // The resize region: tall and narrow.
        [container addSubview:strip positioned:NSWindowBelow relativeTo:tabs];
        Turn();
        DPSidebarToolbarAttach(window);
        CHECK(NSEqualRects(tabs.frame, shifted) && NSEqualRects(fullHeight.frame, NSMakeRect(0, 0, 286, 1080)) && NSEqualRects(overHeader.frame, NSMakeRect(0, 20, 286, 1019)) && NSEqualRects(strip.frame, NSMakeRect(278, 40, 8, 1080)),
              "a full-height sibling doesn't win the tab area");
        CHECK(DPSidebarTabArea(container) == tabs, "the tab area is the one between header and footer");
        DPSidebarToolbarDetach(window);
        [fullHeight removeFromSuperview];
        [overHeader removeFromSuperview];
        [strip removeFromSuperview];
        Turn();

        // A window with no spaces (incognito): a footer with no space switcher, and the tab list's SidebarRootView is the tab area itself.
        [tabs removeFromSuperview];
        NSView *rootTabs = [[_TtC10TabSidebar15SidebarRootView alloc] initWithFrame:dia];
        [container addSubview:rootTabs];
        CHECK(DPSidebarTabArea(container) == rootTabs, "with no spaces the SidebarRootView is the tab area");
        DPSidebarToolbarAttach(window);
        CHECK(DPSidebarToolbarHolds(container) && [DPSidebarField(window) isKindOfClass:DPSidebarFieldView.class] && NSEqualRects(rootTabs.frame, shifted),
              "a container with a footer and no space switcher still gets the field and the tab area moved down");
        CHECK(DPSidebarToolbarShowing(window), "and counts as showing");
        CHECK(!DPSidebarSpaceStateOf(container).wrapper || DPSidebarSpaceStateOf(container).diaPriority == nil, "and Dia's profile indicator is left in the header");
        DPSidebarToolbarDetach(window);
        CHECK(NSEqualRects(rootTabs.frame, dia) && !DPSidebarField(window), "detach gives it back");
        [rootTabs removeFromSuperview];
        [container addSubview:tabs];
        Turn();

        DPToolbarInSidebar.install();
        CHECK(DPToolbarHostedHook == DPSidebarToolbarShowing, "install lets Hide Toolbar ask whether the sidebar holds the toolbar");
        CHECK(DPCardFieldRect == DPSidebarFieldWindowRect, "and gives Command Bar the field's rect for its card, by pointer, not by name");
        CHECK(DPCardURL == DPSidebarToolbarURL && DPCardFavicon == DPSidebarFieldFavicon && DPCardSearchTemplate == DPEngineURLForWindow,
              "and the tab's whole address, its favicon and the search engine for what the card shows");

        CHECK(DPToolbarSidebarSyncHook == DPSidebarToolbarSyncAll, "install lets Hide Toolbar's relayout re-check the sidebar");
        container.needsLayout = YES;
        [container layoutSubtreeIfNeeded];
        CHECK(DPSidebarField(window) && NSEqualRects(tabs.frame, shifted), "the container's layout attaches the row");
        CHECK(DPCardTextFont && DPCardTextFont(window) == ((DPSidebarFieldView *)DPSidebarField(window)).label.font && !DPCardTextFont(nil),
              "and the card's text takes the field's own font size");
        Turn();
        // Dia lays the header's stack out after the container: the rows follow it.
        stack.frame = NSMakeRect(18, 9, 262, 34);
        header.needsLayout = YES;
        [header layoutSubtreeIfNeeded];
        CHECK(NSMinY(DPSidebarField(window).frame) == 50, "a header relayout moves the field with the stack row");
        Turn();
        stack.frame = NSMakeRect(18, 4, 262, 34);
        header.needsLayout = YES;
        [header layoutSubtreeIfNeeded];
        CHECK(NSMinY(DPSidebarField(window).frame) == 45 && NSEqualRects(tabs.frame, shifted), "and back");
        Turn();
        // Hide Toolbar lifts the row to the window's corner after Dia's header layout, outside any hook of ours: the field follows the
        // row's own frame, one gap under the bottom of the row (38), whatever the window's height.
        for (int i = 0; i < 2; i++) {
            CGFloat height = i ? 1084 : 1080;
            [window setContentSize:NSMakeSize(800, height)];
            container.frame = NSMakeRect(0, 0, 286, height);
            [container layoutSubtreeIfNeeded];
            Turn();
            stack.frame = NSMakeRect(18, 9, 262, 34);  // Where Dia puts it.
            CHECK(NSMinY(DPSidebarField(window).frame) == 50, "the field follows the row where Dia puts it");
            Turn();
            stack.frame = NSMakeRect(18, 4, 262, 34);  // Lifted.
            CHECK(DPSidebarFieldTop(container) == 45 && NSMinY(DPSidebarField(window).frame) == 45 && NSEqualRects(tabs.frame, shifted),
                  i ? "a 1084 tall window: the field is at 45 once the row is lifted" : "a 1080 tall window: the field is at 45 once the row is lifted");
            Turn();
        }
        [window setContentSize:NSMakeSize(800, 600)];
        container.frame = NSMakeRect(0, 0, 286, 600);
        [container layoutSubtreeIfNeeded];
        Turn();
        // Closed but not hidden: a layout with the same frame doesn't ask, one with a new frame does.
        gClosed = YES;
        container.needsLayout = YES;
        [container layoutSubtreeIfNeeded];
        CHECK(DPSidebarField(window), "a layout where the container hasn't moved doesn't run the closed check");
        container.frame = NSMakeRect(-286, 0, 286, 600);
        container.needsLayout = YES;
        [container layoutSubtreeIfNeeded];
        CHECK(!DPSidebarField(window) && NSEqualRects(tabs.frame, dia), "a layout where the container moved finds the sidebar closed and detaches");
        gClosed = NO;
        container.frame = NSMakeRect(0, 0, 286, 600);
        container.needsLayout = YES;
        [container layoutSubtreeIfNeeded];
        CHECK(DPSidebarField(window) && NSEqualRects(tabs.frame, shifted), "and finds it open again");
        Turn();
        gClosed = YES;
        DPSidebarToolbarSync(window);
        CHECK(!DPSidebarField(window) && NSEqualRects(tabs.frame, dia), "closing the sidebar detaches it");
        gClosed = NO;
        DPSidebarToolbarSync(window);
        Turn();
        DPToolbarInSidebar.on = NO;
        DPSidebarToolbarSyncAll();
        CHECK(!DPSidebarField(window) && NSEqualRects(tabs.frame, dia), "turning the option off detaches without a window walk");
        DPToolbarInSidebar.on = YES;

        // Dia's Downloads button moves to the footer's bottom-left corner, mirroring Recent tabs; while it shows the Library button
        // follows it and the space switcher is centred in the footer, clear of both ends.
        {
            Turn();
            NSView *footer = DPSubview(container, DPDiaSidebarFooter);
            NSView *switcher = [[_TtC10TabSidebar17SpaceSwitcherView alloc] initWithFrame:NSMakeRect(31, 5, 224, 28)];
            NSView *overflow = [[_TtC10TabSidebar24FooterOverflowButtonView alloc] initWithFrame:NSMakeRect(255, 0, 16, 41)];
            NSView *downloads = [[_TtC10TabSurface19DownloadsButtonView alloc] initWithFrame:NSMakeRect(194, 0, 34, 34)];
            NSView *library = [[_TtC10DiaLibrary17LibraryButtonView alloc] initWithFrame:NSMakeRect(15, 0, 16, 38)];
            NSRect libraryDia = library.frame, libraryOurs = NSMakeRect(44, 0, 16, 38), switcherDia = switcher.frame;
            NSRect centred = NSMakeRect(64, 5, 158, 28), wide = NSMakeRect(44, 5, 198, 28);  // Clear of Downloads and the Library, or of Downloads alone.
            BOOL (^balanced)(void) = ^BOOL {
                CGFloat middle = NSWidth(footer.bounds) / 2;
                return fabs(NSMidX(switcher.frame) - middle) <= 0.5 && fabs((NSMidX(downloads.frame) - middle) + (NSMidX(overflow.frame) - middle)) <= 0.5;
            };
            downloads.accessibilityLabel = @"Downloads";
            NSView *lights = [[NSView alloc] initWithFrame:NSZeroRect], *toggle = [[NSView alloc] initWithFrame:NSZeroRect];  // No controls in them.
            [footer addSubview:library];
            [footer addSubview:switcher];
            [footer addSubview:overflow];
            for (NSView *item in @[lights, downloads, toggle]) [stack addArrangedSubview:item];
            [lights.widthAnchor constraintEqualToConstant:60].active = YES;
            [toggle.widthAnchor constraintEqualToConstant:34].active = YES;
            [downloads.widthAnchor constraintEqualToConstant:34].active = YES;
            [stack layoutSubtreeIfNeeded];
            NSUInteger index = [stack.arrangedSubviews indexOfObject:downloads];
            DPSidebarToolbarSync(window);
            CHECK(downloads.superview == footer && ![stack.arrangedSubviews containsObject:downloads],
                  "the Downloads button moves out of the header stack into the footer");
            CHECK(NSEqualRects(downloads.frame, NSMakeRect(6, 2, 34, 34)),
                  "its icon mirrors Recent tabs' (x 6 for a 16 pt button 15 in), level with the space dots (y 2: its middle is the switcher's, 19)");
            CHECK(NSEqualRects(switcher.frame, centred) && balanced(), "the switcher's middle is the footer's, and Downloads mirrors Recent tabs");
            CHECK(NSEqualRects(library.frame, libraryOurs), "a visible Library button follows Downloads, 4 pt after it, keeping its size");
            CHECK(NSEqualRects(overflow.frame, NSMakeRect(255, 0, 16, 41)), "Recent tabs stays where Dia put it");
            DPSidebarNavView *moved = (DPSidebarNavView *)DPFindView(header, ^BOOL(NSView *v) { return [v isKindOfClass:DPSidebarNavView.class]; });
            CHECK(DPSidebarNavButtons(window).count == 3 && NSEqualRects(moved.frame, NSMakeRect(188, 7, 88, 28)),
                  "with it gone the nav group is right-aligned, 10 in, centred on the row");
            NSUInteger subviews = footer.subviews.count;
            Turn();
            DPSidebarToolbarSync(window);
            for (int i = 0; i < 5; i++) { footer.needsLayout = YES; [footer layoutSubtreeIfNeeded]; Turn(); }
            CHECK(footer.subviews.count == subviews && NSEqualRects(downloads.frame, NSMakeRect(6, 2, 34, 34)) && NSEqualRects(switcher.frame, centred) && NSEqualRects(library.frame, libraryOurs),
                  "attaching and laying out again changes nothing, with no drift");
            Turn();
            downloads.hidden = YES;
            [footer layoutSubtreeIfNeeded];
            CHECK(downloads.hidden && NSEqualRects(switcher.frame, switcherDia) && NSEqualRects(library.frame, libraryDia),
                  "when Dia hides the button it stays hidden and the items get Dia's exact frames back");
            Turn();
            downloads.hidden = NO;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSEqualRects(switcher.frame, centred) && NSEqualRects(library.frame, libraryOurs) && balanced(), "and move again when Dia shows the button");
            Turn();
            library.hidden = YES;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSEqualRects(library.frame, libraryDia) && NSEqualRects(switcher.frame, wide) && balanced(),
                  "a hidden Library button gets Dia's frame back and the switcher widens, still centred");
            Turn();
            library.hidden = NO;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSEqualRects(library.frame, libraryOurs) && NSEqualRects(switcher.frame, centred), "and moves again when Dia shows it");
            Turn();
            overflow.frame = NSMakeRect(250, 0, 16, 41);  // Recent tabs further in: Downloads follows its icon, the switcher stays clear of it.
            footer.needsLayout = YES;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSEqualRects(downloads.frame, NSMakeRect(11, 2, 34, 34)) && NSEqualRects(library.frame, NSMakeRect(49, 0, 16, 38)) && NSEqualRects(switcher.frame, NSMakeRect(69, 5, 148, 28)) && balanced(),
                  "Downloads' icon follows Recent tabs' from its live frame");
            Turn();
            overflow.hidden = YES;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSEqualRects(downloads.frame, NSMakeRect(6, 2, 34, 34)) && NSEqualRects(switcher.frame, centred),
                  "with Recent tabs hidden, Downloads sits at the inset and the switcher stays centred");
            Turn();
            overflow.hidden = NO;
            overflow.frame = NSMakeRect(255, 0, 16, 41);
            switcher.frame = NSMakeRect(31, 5, 200, 28);  // Dia lays the footer out for a new width.
            footer.needsLayout = YES;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSEqualRects(switcher.frame, centred) && balanced(), "a new frame from Dia is centred the same");
            CHECK(NSMidY(downloads.frame) == NSMidY(switcher.frame), "Downloads' middle is the space dots' middle");
            Turn();
            switcher.frame = NSMakeRect(31, 9, 200, 28);  // Dia's dots lower in a taller row.
            footer.needsLayout = YES;
            [footer layoutSubtreeIfNeeded];
            CHECK(NSMidY(downloads.frame) == NSMidY(switcher.frame) && NSMinY(downloads.frame) == 6, "and follows them when Dia moves them");
            Turn();
            switcher.frame = NSMakeRect(31, 5, 200, 28);
            footer.needsLayout = YES;
            [footer layoutSubtreeIfNeeded];
            Turn();
            [stack insertArrangedSubview:downloads atIndex:0];  // Dia puts it back when it updates the header.
            CHECK(downloads.superview == stack, "Dia can take it back");
            [header layoutSubtreeIfNeeded];
            CHECK(downloads.superview == footer && NSEqualRects(switcher.frame, centred), "the header's next layout moves it out again, with no sync");
            Turn();
            DPSidebarToolbarDetach(window);
            CHECK(downloads.superview == stack && [stack.arrangedSubviews indexOfObject:downloads] == index && !downloads.translatesAutoresizingMaskIntoConstraints,
                  "detach puts the button back in the header stack at its index");
            CHECK(NSEqualRects(switcher.frame, NSMakeRect(31, 5, 200, 28)) && NSEqualRects(library.frame, libraryDia), "and gives the items Dia's frames back");
            [header layoutSubtreeIfNeeded];
            CHECK(downloads.superview == stack, "once detached the header keeps it");
            DPSidebarToolbarSync(window);
            CHECK(downloads.superview == footer && NSEqualRects(switcher.frame, centred), "attaching again moves it again");
            Turn();
            NSView *fresh = [[_TtC10TabSurface19DownloadsButtonView alloc] initWithFrame:NSMakeRect(0, 0, 34, 34)];
            [stack addArrangedSubview:fresh];  // Dia makes a new one.
            [header layoutSubtreeIfNeeded];
            CHECK(fresh.superview == footer && downloads.superview == nil && NSEqualRects(switcher.frame, centred),
                  "a new button from Dia replaces the old one in the footer");
            Turn();
            DPSidebarToolbarDetach(window);
            CHECK(fresh.superview == stack && NSWidth(switcher.frame) == 200, "and goes back on detach");
            [switcher removeFromSuperview];
            [overflow removeFromSuperview];
            [library removeFromSuperview];
            for (NSView *v in [stack.arrangedSubviews copy]) { [stack removeArrangedSubview:v]; [v removeFromSuperview]; }
            Turn();
            DPSidebarToolbarSync(window);
        }

        // Steady state: layouts with nothing changed write no frame.
        Turn();
        [tabs removeFromSuperview];
        tabs = [[TabAreaC alloc] initWithFrame:dia];
        [container addSubview:tabs];
        DPHookClass(TabAreaC.class, @selector(setFrame:), (IMP)Count_setFrame);
        container.needsLayout = YES;
        [container layoutSubtreeIfNeeded];
        Turn();
        int before = gFrameSets;
        for (int i = 0; i < 5; i++) { container.needsLayout = YES; [container layoutSubtreeIfNeeded]; }
        CHECK(gFrameSets == before && NSEqualRects(tabs.frame, shifted), "layouts with nothing changed write no frame");

        // The field's text is the active tab's URL, from a stubbed source and the change signal.
        DPSidebarToolbarURLSource = StubURL;
        DPSidebarToolbarAttach(window);
        DPSidebarFieldView *urlField = (DPSidebarFieldView *)DPSidebarField(window);
        gStubURL = @"https://www.github.com/x";
        [urlField refresh];
        CHECK([urlField.label.stringValue isEqual:@"github.com"] && urlField.linkButton.enabled, "the field shows the host of the active tab's URL");
        gStubURL = @"https://example.org/y";
        CHECK([urlField.label.stringValue isEqual:@"github.com"], "the field doesn't read the URL until told");
        DPSidebarToolbarURLChanged();
        CHECK([urlField.label.stringValue isEqual:@"example.org"], "the field updates when the change signal fires");
        gStubURL = @"about:blank";
        DPSidebarToolbarURLChanged();
        CHECK([urlField.label.stringValue isEqual:@"Search or Enter URL"] && !urlField.linkButton.enabled, "about:blank shows the placeholder");
        gStubURL = @"https://github.com";
        DPSidebarToolbarURLChanged();
        gStubURL = nil;
        DPSidebarToolbarURLChanged();
        CHECK([urlField.label.stringValue isEqual:@"Search or Enter URL"] && !urlField.linkButton.enabled,
              "no URL shows the placeholder and disables the link");
        DPSidebarToolbarURLSource = NULL;
        CHECK(DPSidebarToolbarURL(window) == nil && DPSidebarToolbarURL(nil) == nil, "the real source fails safe with no Dia page or script window");

        // The field's colours are Dia's named ones from BoostBrowser_TabUI, with our own when the bundle or a name is missing.
        NSColor *rest = NSColor.systemRedColor, *hover = NSColor.systemGreenColor, *press = NSColor.systemBlueColor, *title = NSColor.systemPinkColor;
        gCatalog = @{@"TabDockItemRestingBackground": rest, @"TabBackgroundHovered": hover, @"TabBackgroundPressed": press, @"TabTitleUnselected": title};
        DPDiaColorLoader = StubColor;
        DPDiaResourcesPath = StubBundles(@"BoostBrowser_TabUI");
        CHECK(DPDiaColor(@"BoostBrowser_TabUI", @"TabBackgroundHovered", nil) == hover && DPDiaColor(@"BoostBrowser_TabUI", @"Nope", title) == title,
              "a named colour loads from its bundle, a missing name falls back");
        CHECK(DPDiaColor(@"BoostBrowser_TabSurface", @"TabBackgroundHovered", rest) == rest, "a missing bundle falls back");
        CHECK(DPSidebarTileColor(nil, NO, NO) == rest && DPSidebarTileColor(nil, YES, NO) == hover && DPSidebarTileColor(nil, YES, YES) == press,
              "rest, hover and press use Dia's tile and sidebar colours");
        [urlField updateLayer];
        CHECK(SameColor(urlField.layer.backgroundColor, rest), "the field rests in TabDockItemRestingBackground");
        [urlField refresh];
        CHECK(urlField.label.textColor == title, "the placeholder is in TabTitleUnselected");
        DPDiaColorLoader = NULL;
        DPDiaResourcesPath = StubBundles(@"Other");
        CHECK([DPSidebarTileColor(nil, NO, NO) isEqual:[NSColor.labelColor colorWithAlphaComponent:0.06]], "without Dia's bundle the field keeps its own fill");
        [urlField refresh];
        CHECK([urlField.label.textColor isEqual:NSColor.secondaryLabelColor], "and its own placeholder colour");

        // In a themed window the field matches a live pinned tile: its fill and radius, read when Dia redraws it.
        // Whatever this Mac shows: light, until switched below, for the app and for colours this thread resolves outside a view.
        NSApp.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        NSAppearance *threadAppearance = NSAppearance.currentAppearance;
        NSAppearance.currentAppearance = NSApp.appearance;
#pragma clang diagnostic pop
        _TtC5TabUI15TabDockItemView *tile = [[_TtC5TabUI15TabDockItemView alloc] initWithFrame:NSMakeRect(0, 0, 76, 41)];
        NSColor *themed = [NSColor colorWithSRGBRed:0.4 green:0.2 blue:0.6 alpha:0.3];
        tile->itemCornerRadius = 12;
        tile->$__lazy_storage_$_backgroundLayer = [CALayer layer];
        tile->$__lazy_storage_$_backgroundLayer.backgroundColor = themed.CGColor;
        tile->$__lazy_storage_$_selectionOutlineView = [[NSView alloc] initWithFrame:NSZeroRect];  // Selected: not the resting look.
        [container addSubview:tile];
        [tile updateLayer];
        CHECK(!DPSidebarThemeFor(window).tileFill, "a selected tile isn't sampled");
        tile->$__lazy_storage_$_selectionOutlineView.hidden = YES;
        __block int themeNotes = 0;
        id note = [NSNotificationCenter.defaultCenter addObserverForName:DPSidebarThemeDidChange object:window queue:nil usingBlock:^(NSNotification *n) { themeNotes++; }];
        [tile updateLayer];
        [tile updateLayer];
        Turn();
        DPSidebarTheme *theme = DPSidebarThemeFor(window);
        CHECK(SameColor(themed.CGColor, theme.tileFill) && theme.tileRadius == 12 && theme.tile == tile,
              "a resting tile's layer colour and radius are read when it redraws");
        CHECK(themeNotes == 1, "one theme change is posted, on a later turn");
        [urlField updateLayer];
        CHECK(SameColor(urlField.layer.backgroundColor, themed) && urlField.layer.cornerRadius == 12, "the field takes the tile's fill and radius");
        [tile updateLayer];
        Turn();
        CHECK(themeNotes == 1, "a redraw with nothing new posts nothing");
        tile->$__lazy_storage_$_backgroundLayer.backgroundColor = rest.CGColor;
        DPSidebarThemeRefresh(window);
        Turn();
        CHECK(SameColor(rest.CGColor, theme.tileFill) && themeNotes == 2, "our appearance change re-reads the last tile without a walk");
        [tile removeFromSuperview];
        // Switching to dark with no tile to read again (Dia's may be gone, or not redrawn yet): the field asks to redraw and shows the
        // dark fill, not the light one it read; back in light it shows that again.
        [urlField updateLayer];
        CHECK(SameColor(urlField.layer.backgroundColor, rest), "light: the tile's fill");
        window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
        Turn();
        Turn();
        CHECK(themeNotes == 3, "the switch alone tells our views to redraw, a turn later");
        [urlField displayIfNeeded];
        __block NSColor *darkRest = nil;
        [window.appearance performAsCurrentDrawingAppearance:^{ darkRest = [DPSidebarTileColor(nil, NO, NO) colorUsingColorSpace:NSColorSpace.sRGBColorSpace]; }];
        CHECK(urlField.layer.backgroundColor && !SameColor(urlField.layer.backgroundColor, rest) && SameColor(urlField.layer.backgroundColor, darkRest),
              "dark: Dia's resting colour for dark, not the light fill");
        [container addSubview:tile];  // Dia redraws a tile in dark: that fill is kept for dark.
        NSColor *darkThemed = [NSColor colorWithSRGBRed:0.8 green:0.7 blue:0.9 alpha:0.2];
        tile->$__lazy_storage_$_backgroundLayer.backgroundColor = darkThemed.CGColor;
        [tile updateLayer];
        Turn();
        Turn();
        [urlField displayIfNeeded];
        CHECK(SameColor(urlField.layer.backgroundColor, darkThemed), "dark: the tile's dark fill once Dia draws it");
        [tile removeFromSuperview];
        window.appearance = nil;
        Turn();
        Turn();
        [urlField displayIfNeeded];
        CHECK(SameColor(urlField.layer.backgroundColor, rest), "back in light, the light fill again, with no tile to read");

        // Hovered, the field lightens as Dia's tabs do, in light and in dark (Dia's TabBackgroundHovered and resting tile colours,
        // as its catalog has them), and eases there over DPHoverFade; at once under Reduce Motion.
        NSColor *(^tone)(CGFloat, CGFloat, CGFloat, CGFloat) = ^NSColor *(CGFloat lightWhite, CGFloat lightAlpha, CGFloat darkWhite, CGFloat darkAlpha) {
            return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
                BOOL dark = [[appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua];
                return dark ? [NSColor colorWithSRGBRed:darkWhite green:darkWhite blue:darkWhite alpha:darkAlpha]
                            : [NSColor colorWithSRGBRed:lightWhite green:lightWhite blue:lightWhite alpha:lightAlpha];
            }];
        };
        gCatalog = @{@"TabDockItemRestingBackground": tone(0, 0.05, 1, 0.1), @"TabBackgroundHovered": tone(1, 0.55, 1, 0.16),
                     @"TabBackgroundPressed": tone(1, 0.7, 1, 0.31), @"TabTitleUnselected": title};
        DPDiaColorLoader = StubColor;
        DPDiaResourcesPath = StubBundles(@"BoostBrowser_TabUI");
        NSColor *themedRest = theme.tileFill;
        theme.tileFill = nil;  // Dia's own resting colour, not the test tile's.
        CGFloat (^over)(CGColorRef, CGFloat) = ^CGFloat(CGColorRef fill, CGFloat sidebar) {  // Luminance over a grey sidebar.
            NSColor *color = [[NSColor colorWithCGColor:fill] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
            CGFloat a = color.alphaComponent;
            CGFloat r = color.redComponent * a + sidebar * (1 - a), g = color.greenComponent * a + sidebar * (1 - a), b = color.blueComponent * a + sidebar * (1 - a);
            return 0.2126 * r + 0.7152 * g + 0.0722 * b;
        };
        BOOL (*savedMotion)(void) = DPSidebarReduceMotion;
        NSEvent *pointer = [NSEvent enterExitEventWithType:NSEventTypeMouseEntered location:NSZeroPoint modifierFlags:0 timestamp:0
                                              windowNumber:window.windowNumber context:nil eventNumber:0 trackingNumber:0 userData:NULL];
        for (NSAppearanceName name in @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]) {
            BOOL dark = [name isEqual:NSAppearanceNameDarkAqua];
            CGFloat sidebar = dark ? 0.2 : 0.8;
            window.appearance = [NSAppearance appearanceNamed:name];
            DPSidebarReduceMotion = ReduceMotionOn;
            [urlField mouseExited:pointer];
            [urlField updateLayer];
            CGFloat restLuma = over(urlField.layer.backgroundColor, sidebar);
            DPSidebarReduceMotion = ReduceMotionOff;
            [urlField.layer removeAllAnimations];
            [urlField mouseEntered:pointer];
            [urlField updateLayer];
            CABasicAnimation *fade = (CABasicAnimation *)[urlField.layer animationForKey:@"hover_fade"];
            CGFloat hoverLuma = over(urlField.layer.backgroundColor, sidebar);
            __block NSColor *diaHover = nil;
            [window.appearance performAsCurrentDrawingAppearance:^{ diaHover = DPSidebarTileColor(nil, YES, NO); }];
            CHECK(hoverLuma > restLuma,
                  dark ? "dark: hovering lightens the field, by Dia's hovered tab fill" : "light: hovering lightens the field too, by Dia's hovered tab fill");
            __block CGColorRef diaHoverCG = NULL;
            [window.appearance performAsCurrentDrawingAppearance:^{ diaHoverCG = CGColorRetain(diaHover.CGColor); }];
            CHECK(CGColorEqualToColor(urlField.layer.backgroundColor, diaHoverCG), "the hover fill is Dia's, resolved for this appearance");
            CGColorRelease(diaHoverCG);
            CHECK([fade isKindOfClass:CABasicAnimation.class] && fade.duration == DPHoverFade && [fade.keyPath isEqual:@"backgroundColor"] &&
                  [fade.timingFunction isEqual:[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]],
                  "rest to hover eases over DPHoverFade, as 🔗 and ⚙︎ fade");
            [urlField.layer removeAllAnimations];
            DPSidebarReduceMotion = ReduceMotionOn;
            [urlField mouseExited:pointer];
            [urlField updateLayer];
            CHECK(![urlField.layer animationForKey:@"hover_fade"] && over(urlField.layer.backgroundColor, sidebar) == restLuma,
                  "and back at once under Reduce Motion");
        }
        DPSidebarReduceMotion = savedMotion;

        // The field lines up with Dia's tab rows: its text starts where a tab's favicon does, and ⚙︎ is centred on a tab's close
        // button, both read from a laid-out row in the sidebar's coordinates; until one is read, its own insets.
        [urlField mouseEntered:pointer];  // 🔗 ⚙︎ shown.
        [urlField layoutSubtreeIfNeeded];
        NSRect ownSite = urlField.siteButton.frame, ownLabel = urlField.label.frame;
        CHECK(NSMaxX(ownSite) == NSWidth(urlField.bounds) - DPSidebarFieldTrailing && NSMinX(ownLabel) == DPSidebarFieldTextInset,
              "with no tab row read, the field keeps its own insets");
        _TtC5ARCUI24FeatheredTruncatingLabel *(^tabTitle)(void) = ^_TtC5ARCUI24FeatheredTruncatingLabel *{
            _TtC5ARCUI24FeatheredTruncatingLabel *label = [[_TtC5ARCUI24FeatheredTruncatingLabel alloc] initWithFrame:NSMakeRect(30, 12.5, 104, 16)];
            label.bezeled = label.drawsBackground = label.editable = NO;
            return label;
        };
        NSView *(^favicon)(CGFloat) = ^NSView *(CGFloat x) {  // Dia's favicon holder: a view around an image view.
            NSView *holder = [[NSView alloc] initWithFrame:NSMakeRect(x, 12.5, 16, 16)];
            [holder addSubview:[[NSImageView alloc] initWithFrame:holder.bounds]];
            return holder;
        };
        _TtC5TabUI14TabContentView *row = [[_TtC5TabUI14TabContentView alloc] initWithFrame:NSMakeRect(6, 300, NSWidth(container.bounds) - 12, 41)];
        NSView *rowIcon = favicon(9), *unlaid = favicon(-8);  // One Dia hasn't laid out yet sits at -8.
        NSButton *rowClose = [[NSButton alloc] initWithFrame:NSMakeRect(NSWidth(row.bounds) - 30, 12.5, 16, 16)];
        rowClose.hidden = YES;  // Not hovered: Dia doesn't lay it out.
        for (NSView *view in @[unlaid, rowIcon, tabTitle(), rowClose]) [row addSubview:view];
        [container addSubview:row];
        [row layout];
        CGFloat iconX = NSMinX(row.frame) + 9, closeX = NSMinX(row.frame) + NSMidX(rowClose.frame);
        CHECK(theme.iconLeading == iconX && theme.closeTrailing == 0, "a tab row's favicon edge is read when Dia lays it out; a hidden close button isn't");
        Turn();
        Turn();
        [urlField layoutSubtreeIfNeeded];
        // Its text's ink, not its origin: the first glyph's left side bearing is taken off, so the letter's edge meets the
        // favicon's, and the frame stays on the backing pixel. Again when the text changes to one starting with another letter.
        CGFloat tolerance = InkTolerance(window), scale = window.backingScaleFactor ?: 2;
        NSString *shownBefore = urlField.label.stringValue;
        for (NSString *text in @[shownBefore, @"anthropic.com", @"Wikipedia.org"]) {
            urlField.label.stringValue = text;
            urlField.needsLayout = YES;
            [urlField layoutSubtreeIfNeeded];
            CGFloat inWindow = [urlField convertPoint:urlField.label.frame.origin toView:nil].x;
            CHECK(DPSidebarTextInkLeft(urlField.label) > 0 && fabs(InkX(urlField.label, container) - iconX) <= tolerance,
                  "the field's text's ink starts where the tab's favicon does");
            CHECK(fabs(inWindow * scale - round(inWindow * scale)) < 0.001, "on the backing pixel");
        }
        urlField.label.stringValue = shownBefore;
        urlField.needsLayout = YES;
        [urlField layoutSubtreeIfNeeded];
        CGFloat fieldX = NSMinX(urlField.frame);
        CHECK(NSEqualRects(urlField.siteButton.frame, ownSite), "⚙︎ stays at the field's inset until a close button is read");
        rowClose.hidden = NO;
        [row layout];
        Turn();
        Turn();
        [urlField layoutSubtreeIfNeeded];
        CHECK(theme.closeTrailing == NSWidth(container.bounds) - closeX && fabs(NSMidX(urlField.siteButton.frame) + fieldX - closeX) <= 0.5 &&
              NSMaxX(urlField.linkButton.frame) == NSMinX(urlField.siteButton.frame), "⚙︎ is centred on the tab's close button, 🔗 beside it");
        CHECK(fieldX == 6, "the field's own frame keeps its 6 pt inset");
        rowIcon.frame = NSMakeRect(12, 12.5, 16, 16);
        [row layout];
        CHECK(theme.iconLeading == iconX + 3, "the same row moving its favicon is read again");
        _TtC5TabUI14TabContentView *plain = [[_TtC5TabUI14TabContentView alloc] initWithFrame:NSMakeRect(6, 341, NSWidth(row.frame), 41)];
        [plain addSubview:favicon(9)];
        [plain addSubview:tabTitle()];
        [container addSubview:plain];
        [plain layout];
        rowIcon.frame = NSMakeRect(14, 12.5, 16, 16);
        [row layout];
        CHECK(theme.iconLeading == iconX, "the smallest favicon edge among rows wins");
        [row removeFromSuperview];
        [plain removeFromSuperview];
        [urlField mouseExited:pointer];
        window.appearance = nil;
        theme.tileFill = themedRest;
        DPDiaColorLoader = NULL;
        DPDiaResourcesPath = StubBundles(@"Other");
        [NSNotificationCenter.defaultCenter removeObserver:note];
        NSApp.appearance = nil;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        NSAppearance.currentAppearance = threadAppearance;
#pragma clang diagnostic pop

        // 🔗 presses Dia's own copy-link control, for its tracker-free URL and toast; without it, ours.
        _TtC13NavigationBar16AssistantBarView *bar = [[_TtC13NavigationBar16AssistantBarView alloc] initWithFrame:NSMakeRect(100, 0, 200, 30)];
        [toolbar addSubview:bar];  // In the main pane's toolbar, where the field looks for it.
        bar->$__lazy_storage_$_copyLinkButton = [[CopyLinkControl alloc] initWithFrame:NSMakeRect(0, 0, 22, 22)];
        DPSidebarFieldPasteboard = [NSPasteboard pasteboardWithUniqueName];
        DPSidebarToolbarURLSource = StubURL;
        gStubURL = @"https://example.org/?utm_source=x";
        int toasts = gToasts;
        DPSidebarFieldCopyLink(window);
        CHECK(gCopyPresses == 1 && gToasts == toasts && ![DPSidebarFieldPasteboard stringForType:NSPasteboardTypeString],
              "🔗 presses Dia's control and leaves the copy and toast to Dia");
        bar->$__lazy_storage_$_copyLinkButton.enabled = NO;
        DPSidebarFieldCopyLink(window);
        CHECK(gCopyPresses == 1 && [[DPSidebarFieldPasteboard stringForType:NSPasteboardTypeString] isEqual:gStubURL] && gToasts == toasts + 1,
              "a disabled control falls back to our copy and toast");
        bar->$__lazy_storage_$_copyLinkButton = nil;
        [DPSidebarFieldPasteboard clearContents];
        DPSidebarFieldCopyLink(window);
        CHECK([[DPSidebarFieldPasteboard stringForType:NSPasteboardTypeString] isEqual:gStubURL] && gToasts == toasts + 2, "no control falls back too");
        gStubURL = nil;
        [DPSidebarFieldPasteboard clearContents];
        DPSidebarFieldCopyLink(window);
        CHECK(![DPSidebarFieldPasteboard stringForType:NSPasteboardTypeString] && gToasts == toasts + 2, "nothing to copy copies nothing");
        [DPSidebarFieldPasteboard releaseGlobally];
        DPSidebarFieldPasteboard = nil;
        DPSidebarToolbarURLSource = NULL;
        [bar removeFromSuperview];

        // Command Bar opens ⌘L's bar as a card over this rect, and only while the sidebar toolbar shows.
        NSRect fieldRect = [urlField convertRect:urlField.bounds toView:nil];
        CHECK(!NSIsEmptyRect(fieldRect) && NSEqualRects(DPSidebarFieldWindowRect(window), fieldRect), "the card's anchor is the field's rect in the window");
        DPToolbarInSidebar.on = NO;
        CHECK(NSIsEmptyRect(DPSidebarFieldWindowRect(window)), "with the option off there's no anchor, whatever is still attached");
        DPToolbarInSidebar.on = YES;
        CHECK(NSIsEmptyRect(DPSidebarFieldWindowRect(nil)), "nor without a window");

        // A click on the field opens the command bar with ⌘L's menu item, and a click while one is open closes it.
        NSMenu *mainMenu = [NSMenu new];
        NSMenuItem *file = [mainMenu addItemWithTitle:@"File" action:nil keyEquivalent:@""];
        file.submenu = [NSMenu new];
        Clicker *opener = [Clicker new];
        [file.submenu addItemWithTitle:@"Open Location" action:@selector(hit:) keyEquivalent:@"l"].target = opener;
        NSApp.mainMenu = mainMenu;
        void (^idle)(void) = ^{ [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.06]]; Turn(); };
        NSEvent *click = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:NSMakePoint(20, 20) modifierFlags:0 timestamp:0
                                        windowNumber:window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
        int opens = gClicks;
        [urlField mouseDown:click];
        CHECK(gClicks == opens + 1 && !urlField.barOpenAtMouseDown && gCardAsk == window,
              "a click with no bar open asks Command Bar for the card, then sends ⌘L");
        gCardAsk = nil;
        DPCommandBarOverlay *overlay = [[DPCommandBarOverlay alloc] initWithFrame:window.contentView.bounds];
        [window.contentView addSubview:overlay];
        DPSet(window, &DPOverlayKey, overlay);
        CHECK(DPSidebarOpenCommandBar(window) == overlay, "Command Bar's overlay is the open bar");
        [urlField mouseDown:click];
        CHECK(gBarCancels == 1 && gClicks == opens + 1 && urlField.barOpenAtMouseDown && !DPSidebarOpenCommandBar(window) && !gCardAsk,
              "a click with the overlay open cancels it instead of sending ⌘L, and asks for no card");
        overlay = [[DPCommandBarOverlay alloc] initWithFrame:NSInsetRect(fieldRect, -2, -60)];  // The card over the field.
        [window.contentView addSubview:overlay];
        DPSet(window, &DPOverlayKey, overlay);
        [urlField mouseDown:click];
        CHECK(gBarCancels == 2 && gClicks == opens + 1 && !overlay.superview, "a click on the field closes an open card too");
        NSView *diaBar = [[_TtCC14DynamicPopover28DynamicPopoverViewControllerP33_AB0357A1429F4D6D7F128058B713C93F8RootView alloc] initWithFrame:NSMakeRect(0, 0, 200, 40)];
        [diaBar addSubview:[[BarText alloc] initWithFrame:NSMakeRect(0, 0, 200, 20)]];
        [window.contentView addSubview:diaBar];
        CHECK(DPSidebarOpenCommandBar(window) == diaBar, "Dia's popover is the open bar without the overlay");
        [urlField mouseDown:click];
        CHECK(gPopoverCancels == 1 && gClicks == opens + 1 && !diaBar.superview, "a click with Dia's bar open cancels it like Escape");
        [urlField mouseDown:click];
        CHECK(gClicks == opens + 2, "the next click opens it again");

        // The bar's own monitors can shut it on the click's way in: what was up before the click decides. That's read as the
        // pointer comes over the field and a turn after each key while it's there, since keys open and close a bar under it.
        NSEvent *key = [NSEvent keyEventWithType:NSEventTypeKeyUp location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:window.windowNumber
                                         context:nil characters:@"l" charactersIgnoringModifiers:@"l" isARepeat:NO keyCode:37];
        void (^keyed)(void) = ^{ [NSApp sendEvent:key]; idle(); };
        [urlField mouseEntered:click];
        overlay = [[DPCommandBarOverlay alloc] initWithFrame:window.contentView.bounds];
        [window.contentView addSubview:overlay];
        DPSet(window, &DPOverlayKey, overlay);
        keyed();  // ⌘L opened it.
        DPCancelCommandBar(overlay);  // As Command Bar's monitor does before the field sees the mouseDown.
        int cancels = gBarCancels;
        [urlField mouseDown:click];
        CHECK(urlField.barOpenAtMouseDown && gClicks == opens + 2 && gBarCancels == cancels, "a bar closed by the same click isn't reopened");
        idle();
        [urlField mouseDown:click];
        CHECK(!urlField.barOpenAtMouseDown && gClicks == opens + 3, "the click after that opens it");
        idle();
        DPSet(window, &DPOverlayKey, overlay);  // Up, then gone while hovered (Escape): the next click opens it.
        keyed();
        DPSet(window, &DPOverlayKey, nil);
        keyed();
        [urlField mouseDown:click];
        CHECK(gClicks == opens + 4, "a bar that closed before the click doesn't swallow it");
        idle();
        DPSet(window, &DPOverlayKey, overlay);
        keyed();
        [urlField mouseExited:click];
        DPSet(window, &DPOverlayKey, nil);
        [urlField mouseDown:click];
        CHECK(gClicks == opens + 5, "leaving the field forgets what it saw");
        NSApp.mainMenu = nil;

        if (failures) return 1;
        puts("PASS: Toolbar in Sidebar host text, docked rules and address field");
    }
    return 0;
}
