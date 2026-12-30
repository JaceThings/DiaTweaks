#import "Patches/LittleDia/Route.m"

void DPTrackRuleLinks(NSArray<NSURL *> *urls) {}
DPPatch DPLittleDia, DPLittleDiaFollowRules, DPLittleDiaRemember, DPLittleDiaRememberPosition;
NSRect DPLittleDiaComputeFrame(NSArray<NSValue *> *screenFrames, NSArray<NSValue *> *visibleFrames, NSPoint mouse, NSArray<NSValue *> *openLittleFrames) {
    return visibleFrames.count ? visibleFrames[0].rectValue : NSZeroRect;
}
BOOL DPLittleDiaActiveFullScreenOnScreen(NSScreen *screen) { return NO; }
BOOL DPIsLittleDiaWindow(NSWindow *window) { return NO; }
BOOL DPLittleDiaWindowIsPromoted(NSWindow *window) { return NO; }
BOOL DPLittleDiaWindowIsMediaFullScreen(NSWindow *window) { return NO; }
NSWindow *DPActiveLittleDiaWindow(NSWindow *window) { return window; }
BOOL DPOpenDirectLittleDia(NSURL *url, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *window)) { return NO; }
void DPLinkArrived(void) {}
NSDictionary *DPNoteStackForLink(void) { return nil; }
void DPBringBackPutAway(NSWindow *little) {}
BOOL DPLittleDiaStarting(void) { return NO; }
void DPPutLittleDiaOver(NSWindow *little, NSWindow *window) {}
void DPEditLittleDiaAddress(NSWindow *window) {}

static BOOL gTabsAtTop;
BOOL DPTabsAtTop(NSWindow *window) { return gTabsAtTop; }

@interface _TtC11ContentPane15ContentPaneView : NSView
@end
@implementation _TtC11ContentPane15ContentPaneView
@end

static int failures;

// Window is far off screen so its whole frame counts; rects are window-relative.
static void frame(NSString *what, BOOL tabsAtTop, NSSize size, NSRect pane, NSRect want) {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:(NSRect){{-30000, -30000}, size} styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    window.alphaValue = 0;
    window.ignoresMouseEvents = YES;
    [window.contentView addSubview:[[NSClassFromString(@(DPDiaContentPane)) alloc] initWithFrame:pane]];
    [window orderFront:nil];
    gTabsAtTop = tabsAtTop;
    NSRect got = DPOverWindowFrame(window);
    got.origin.x -= NSMinX(window.frame);
    got.origin.y -= NSMinY(window.frame);
    if (!NSEqualRects(got, want)) printf("FAIL %s: %s, want %s\n", what.UTF8String, NSStringFromRect(got).UTF8String, NSStringFromRect(want).UTF8String), failures++;
    [window orderOut:nil];
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSSize size = NSMakeSize(1200, 800);
        frame(@"sidebar", NO, size, NSMakeRect(190, 0, 1010, 800), NSMakeRect(291, 12, 808, 776));
        frame(@"sidebar, padded page", NO, size, NSMakeRect(196, 6, 998, 788), NSMakeRect(296, 12, 798, 776));
        frame(@"top", YES, size, NSMakeRect(0, 0, 1200, 760), NSMakeRect(120, 12, 960, 736));
        frame(@"top, tabs hidden", YES, size, NSMakeRect(0, 0, 1200, 800), NSMakeRect(120, 12, 960, 776));
        frame(@"short", NO, NSMakeSize(1200, 300), NSMakeRect(190, 0, 1010, 300), NSMakeRect(291, -30, 808, 360));
        frame(@"short, tabs at the top", YES, NSMakeSize(1200, 300), NSMakeRect(0, 0, 1200, 260), NSMakeRect(120, -50, 960, 360));
    }
    if (failures) return 1;
    puts("PASS: over-the-page frame in both layouts");
    return 0;
}
