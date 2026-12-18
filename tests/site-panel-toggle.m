#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SitePanelCard.h"

// Stubs for what other parts and HideToolbar define.
void DPShowCopyToast(NSView *pane, NSString *message) {}
void DPSidebarFieldCopyLink(NSWindow *window) {}
NSView *DPSitePanelExtensions(DPSiteContext *ctx) { return nil; }
NSView *DPSitePanelSettings(DPSiteContext *ctx) { return nil; }

@implementation DPSiteContext {
    NSWindow *__weak _w;
}
+ (instancetype)contextForWindow:(NSWindow *)window { DPSiteContext *c = [self new]; c->_w = window; return c; }
- (NSWindow *)window { return _w; }
- (id)browser { return nil; }
- (id)webContents { return nil; }
- (NSURL *)url { return nil; }
- (NSURL *)origin { return nil; }
- (BOOL)hasVideo { return NO; }
- (NSInteger)security { return 0; }
@end

@interface DPFocusView : NSView
@end
@implementation DPFocusView
- (BOOL)acceptsFirstResponder { return YES; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

// Which window AppKit calls key; this process is never active, so it has none of its own.
static NSWindow *gKey;
static NSWindow *Fake_keyWindow(NSApplication *self, SEL _cmd) { return gKey; }

static void Turn(double seconds) { @autoreleasepool { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; } }
static NSView *Card(void) { return DPSitePanelCardView(); }
static BOOL Filled(void) { return ((DPSitePanelCard *)Card()).header.subviews.count > 0; }
static void Cards(NSView *view, NSMutableArray *found) {
    for (NSView *sub in view.subviews) [sub isKindOfClass:DPSitePanelCard.class] ? [found addObject:sub] : Cards(sub, found);
}
// Cards in any window, and how many of those are blank (their content torn down).
static int Visible(int *blank) {
    int count = 0;
    if (blank) *blank = 0;
    for (NSWindow *window in NSApp.windows) {
        NSMutableArray<DPSitePanelCard *> *cards = [NSMutableArray array];
        Cards(window.contentView, cards);
        for (DPSitePanelCard *card in cards) {
            count++;
            if (card.header.subviews.count == 0 && blank) (*blank)++;
        }
    }
    return count;
}
static BOOL NoMotion(void) { return YES; }
static void Post(NSWindow *window) { [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResignKeyNotification object:window]; }
static NSEvent *Down(NSWindow *window, NSPoint point) {
    return [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:point modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                          windowNumber:window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
}
// A click as the app sees it: the panel's local monitor first, then the window. (sendEvent: alone skips local monitors.)
static void Click(NSWindow *window, NSPoint point) {
    NSEvent *event = DPSitePanelEvent(Down(window, point));
    if (event) [NSApp sendEvent:event];
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPSitePanelReduceMotion = NoMotion;
        DPHook("NSApplication", @selector(keyWindow), (IMP)Fake_keyWindow);
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 400, 300) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        [window orderFront:nil];
        NSButton *anchor = [NSButton buttonWithTitle:@"⚙︎" target:nil action:nil];
        anchor.frame = NSMakeRect(10, 10, 40, 20);
        DPFocusView *web = [[DPFocusView alloc] initWithFrame:NSMakeRect(100, 100, 50, 50)], *other = [[DPFocusView alloc] initWithFrame:NSMakeRect(200, 100, 50, 50)];
        for (NSView *view in @[anchor, web, other]) [window.contentView addSubview:view];
        [window makeFirstResponder:web];
        gKey = window;

        // Showing moves the window's first responder, and the same click goes on: none of it may close or blank the panel.
        DPToggleSitePanel(anchor);
        NSView *popover = Card();
        CHECK(popover && DPSitePanelShownIn(window) && Filled(), "the panel shows with its content");
        [window makeFirstResponder:other];
        Post(window);
        [NSApp sendEvent:[NSEvent mouseEventWithType:NSEventTypeLeftMouseUp location:NSMakePoint(20, 20) modifierFlags:0 timestamp:0
                                        windowNumber:window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1]];
        Turn(0.05);
        int blank;
        CHECK(Card() == popover && Filled(), "the opening click's churn doesn't close the panel");
        CHECK(Visible(&blank) == 1 && blank == 0, "one card on screen, not blank");

        // Armed, a click inside the card, or a click in another window the browser opened (the share picker), keeps it open.
        CHECK(popover.window.parentWindow == window && [window.childWindows isEqual:@[ popover.window ]], "the card is in a child window of the browser");
        Click(popover.window, [popover convertPoint:NSMakePoint(NSMidX(popover.bounds), NSMidY(popover.bounds)) toView:nil]);
        Post(window);
        Turn(0.05);
        CHECK(Card() == popover, "a click inside the card keeps it open");

        // Armed, a first responder that didn't move is no tab switch.
        [window makeFirstResponder:other];  // The responder from before arming came back: no tab switch.
        Turn(0.02);
        CHECK(Card() == popover, "a first responder that didn't move keeps it open");

        // ⚙︎ again closes it, the click right after reopens nothing, and one later opens a fresh one.
        Click(window, NSMakePoint(20, 20));
        CHECK(Card() == popover, "a click on ⚙︎ isn't an outside click");
        DPToggleSitePanel(anchor);
        Turn(0.05);
        CHECK(Card() == nil && popover.superview == nil && Visible(NULL) == 0 && !DPSitePanelShownIn(window), "⚙︎ closes the open panel");
        DPToggleSitePanel(anchor);
        Turn(0.05);
        CHECK(Card() == nil, "a click just after the close doesn't reopen it");
        Turn(0.3);
        DPToggleSitePanel(anchor);
        NSView *second = Card();
        Turn(0.05);
        CHECK(second && second != popover && Card() == second && Filled(), "the next click opens a fresh panel");
        CHECK(Visible(&blank) == 1 && blank == 0, "still one card on screen, not blank");

        // A second show while one is up keeps it to one.
        DPShowSitePanel(anchor);
        Turn(0.05);
        CHECK(Card() && Filled() && Visible(&blank) == 1 && blank == 0, "showing again leaves one live card");

        // Real close triggers once armed: a tab switch, an outside click, another app or window taking key.
        [window makeFirstResponder:web];
        Turn(0.05);
        CHECK(Card() == nil && Visible(NULL) == 0, "a tab switch closes it");
        Turn(0.35);
        DPToggleSitePanel(anchor);
        Turn(0.05);
        Click(window, NSMakePoint(390, 290));
        Turn(0.05);
        CHECK(Card() == nil && Visible(NULL) == 0, "an outside click closes it");
        Turn(0.35);
        DPToggleSitePanel(anchor);
        Turn(0.05);
        gKey = nil;
        Post(window);
        Turn(0.05);
        CHECK(Card() == nil && Visible(NULL) == 0, "losing key to another app closes it");
        Turn(0.35);
        DPToggleSitePanel(anchor);
        Turn(0.05);
        NSEvent *escape = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:window.windowNumber
                                            context:nil characters:@"\e" charactersIgnoringModifiers:@"\e" isARepeat:NO keyCode:53];
        NSEvent *down = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:window.windowNumber
                                          context:nil characters:@" " charactersIgnoringModifiers:@" " isARepeat:NO keyCode:125];
        CHECK(DPSitePanelEvent(down) == nil && DPSitePanelHighlighted(Card()), "the browser window's arrow keys still move the highlight");
        CHECK(DPSitePanelEvent(escape) == nil && Card() == nil, "Escape closes it and is used up");

        // A click on the card's shadow, in its window's padding, is outside the card: it closes it and goes nowhere.
        Turn(0.35);
        DPToggleSitePanel(anchor);
        Turn(0.05);
        NSWindow *own = Card().window;
        CHECK(DPSitePanelEvent(Down(own, NSMakePoint(5, 5))) == nil && Card() == nil, "a click on the shadow closes it");

        // Three open/close cycles leave no window behind.
        for (int i = 0; i < 3; i++) {
            Turn(0.35);
            DPToggleSitePanel(anchor);
            Turn(0.05);
            CHECK(Card() && window.childWindows.count == 1, "one child window while open");
            DPToggleSitePanel(anchor);
        }
        Turn(0.05);
        int orphans = 0;
        for (NSWindow *w in NSApp.windows) orphans += w != window && (w.visible || w.parentWindow || w.contentView.subviews.count);
        CHECK(window.childWindows.count == 0 && orphans == 0 && Visible(NULL) == 0, "no orphan windows after three cycles");
    }
    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("site-panel-toggle: ok\n");
    return 0;
}
