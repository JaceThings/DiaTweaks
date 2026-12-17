// The card never outlives its field or its window: every way the field goes (detach on toggle off, pause, tabs at the top,
// the floating sidebar sliding out; a hidden ancestor) and the window closing close it, and say so to the field.
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SitePanelCard.h"

void DPShowCopyToast(NSView *pane, NSString *message) {}
void DPSidebarFieldCopyLink(NSWindow *window) {}
NSView *DPSitePanelExtensions(DPSiteContext *ctx) { return nil; }
NSView *DPSitePanelSettings(DPSiteContext *ctx) { return nil; }

@implementation DPSiteContext
+ (instancetype)contextForWindow:(NSWindow *)window { return [self new]; }
- (NSWindow *)window { return nil; }
- (id)browser { return nil; }
- (id)webContents { return nil; }
- (NSURL *)url { return nil; }
- (NSURL *)origin { return nil; }
- (BOOL)hasVideo { return NO; }
- (NSInteger)security { return 0; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Turn(double seconds) { @autoreleasepool { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; } }

static NSWindow *Browser(void) {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 400, 300) styleMask:NSWindowStyleMaskTitled
                                                     backing:NSBackingStoreBuffered defer:NO];
    window.releasedWhenClosed = NO;
    [window orderFront:nil];
    return window;
}

// A field holding ⚙︎, in a sidebar container, as Toolbar in Sidebar lays it out.
static NSButton *Field(NSWindow *window, NSView **field) {
    *field = [[NSView alloc] initWithFrame:NSMakeRect(10, 250, 200, 34)];
    NSButton *gear = [NSButton buttonWithTitle:@"⚙︎" target:nil action:nil];
    gear.frame = NSMakeRect(170, 5, 24, 24);
    [*field addSubview:gear];
    [window.contentView addSubview:*field];
    return gear;
}

static NSUInteger Guards(NSView *anchor) {
    NSUInteger count = 0;
    for (NSView *view in anchor.subviews) count += [view isKindOfClass:NSClassFromString(@"DPSitePanelGuardView")];
    return count;
}

static BOOL NoMotion(void) { return YES; }
static int gChanges;
static NSWindow *gChanged;

static BOOL Closed(NSWindow *window, NSView *card) {
    return DPSitePanelCardView() == nil && card.window == nil && !DPSitePanelShownIn(window) && window.childWindows.count == 0;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPSitePanelReduceMotion = NoMotion;
        [NSNotificationCenter.defaultCenter addObserverForName:DPSitePanelDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            gChanges++, gChanged = note.object;
        }];
        NSWindow *window = Browser();
        NSView *field;
        NSButton *gear = Field(window, &field);

        DPShowSitePanel(gear);
        NSView *card = DPSitePanelCardView();
        CHECK(card && DPSitePanelShownIn(window) && gChanges == 1 && gChanged == window, "opening tells the field's window");
        CHECK(Guards(gear) == 1 && ![[gear hitTest:NSMakePoint(5, 5)] isKindOfClass:NSClassFromString(@"DPSitePanelGuardView")],
              "the guard on ⚙︎ is never hit");
        [field removeFromSuperview];  // Detach: off, paused, tabs at the top, the floating sidebar out of sight.
        CHECK(Closed(window, card), "the field leaving the window closes the card and its window");
        CHECK(gChanges == 2 && gChanged == window, "and tells the field's window it closed");
        Turn(0.05);
        CHECK(Guards(gear) == 0, "the guard comes off ⚙︎");

        [window.contentView addSubview:field];
        Turn(0.35);
        DPShowSitePanel(gear);
        card = DPSitePanelCardView();
        field.hidden = YES;
        CHECK(card && Closed(window, card), "the field hiding closes it");
        field.hidden = NO;

        // Closing the window, with no resign-key first, takes the card with it, armed or not.
        DPShowSitePanel(gear);
        card = DPSitePanelCardView();
        [window close];
        CHECK(card && Closed(window, card), "the window closing closes it, before it's armed");
        [window orderFront:nil];
        DPShowSitePanel(gear);
        card = DPSitePanelCardView();
        Turn(0.05);
        [window close];
        CHECK(card && Closed(window, card), "and once it's armed");

        // A move inside the window isn't leaving it; a newer card isn't closed by an older card's guard.
        [window orderFront:nil];
        DPShowSitePanel(gear);
        NSView *second = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 300, 300)];
        [window.contentView addSubview:second];
        card = DPSitePanelCardView();
        [second addSubview:field];
        CHECK(DPSitePanelCardView() == card, "the field moving within its window keeps the card");
        Turn(0.05);
        DPShowSitePanel(gear);
        NSView *newer = DPSitePanelCardView();
        CHECK(newer && newer != card && card.window == nil, "a second show replaces the first");
        Turn(0.05);
        CHECK(DPSitePanelCardView() == newer && Guards(gear) == 1, "the first card's guard doesn't close the second");
        DPCloseSitePanel();
        Turn(0.05);
        CHECK(Guards(gear) == 0 && Closed(window, newer), "close takes the guard off");
    }
    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("site-panel-close: ok\n");
    return 0;
}
