// The card in Dia's own TabHoverMenuPopoverWindow, stubbed: made with -init (never initWithContentRect:), our card on its chrome,
// the fallback when the chrome is missing, HoverShield letting ours through and keeping Dia's away, and the show/hide animation.
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SitePanelCard.h"
#import "Patches/HideToolbar/HideToolbar.h"
#import "StdPatch/HoverShield.h"

void DPShowCopyToast(NSView *pane, NSString *message) {}
void DPSidebarFieldCopyLink(NSWindow *window) {}
NSView *DPSitePanelExtensions(DPSiteContext *ctx) { return [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 264, 100)]; }
NSView *DPSitePanelSettings(DPSiteContext *ctx) { return nil; }
@implementation DPSiteContext
+ (instancetype)contextForWindow:(NSWindow *)window { return [self new]; }
- (NSWindow *)window { return nil; }
- (id)browser { return nil; }
- (id)webContents { return nil; }
- (NSURL *)url { return [NSURL URLWithString:@"https://example.com"]; }
- (NSURL *)origin { return nil; }
- (BOOL)hasVideo { return NO; }
- (NSInteger)security { return 1; }
- (NSString *)title { return @"Example"; }
- (NSImage *)favicon { return nil; }
@end

static int gTrapped, gOrdered;
static BOOL gNoChrome;
static CGPathRef gDiaShadow;
static CALayer *gHairline;
static CGFloat gThemed = 9;
static CGFloat Themed(NSWindow *window) { return gThemed; }

@interface DPStubFlipped : NSView
@end
@implementation DPStubFlipped
- (BOOL)isFlipped { return YES; }
@end

// TabHoverMenuPopoverWindowRootViewController: a flipped root with the chrome 22pt in, kept in its lazy storage.
@interface DPStubRootVC : NSViewController {
@public
    NSView *$__lazy_storage_$_containerView;
}
@end
@implementation DPStubRootVC
- (void)loadView {
    NSView *root = [[DPStubFlipped alloc] initWithFrame:NSZeroRect];
    root.wantsLayer = YES;
    NSView *chrome = [[NSView alloc] initWithFrame:NSZeroRect];
    chrome.wantsLayer = YES;
    chrome.autoresizesSubviews = NO;
    chrome.layer.cornerRadius = 12;  // PopoverBackgroundView's: its face, a hairline a pixel in, and the shadow's path.
    CGPathRef path = CGPathCreateWithRoundedRect(CGRectMake(0, 0, 100, 100), 12, 12, NULL);
    chrome.layer.shadowPath = gDiaShadow = path;
    CALayer *hairline = gHairline = [CALayer layer];
    hairline.cornerRadius = 11;
    [chrome.layer addSublayer:hairline];
    [root addSubview:chrome];
    if (!gNoChrome) $__lazy_storage_$_containerView = chrome;
    self.view = root;
}
@end

@interface _TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow : NSWindow
@end
@implementation _TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow
- (instancetype)init {
    if (!(self = [super initWithContentRect:NSZeroRect styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO])) return nil;
    self.contentViewController = [DPStubRootVC new];
    self.releasedWhenClosed = NO, self.opaque = NO, self.backgroundColor = NSColor.clearColor, self.hasShadow = NO;
    return self;
}
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wobjc-designated-initializers"
- (instancetype)initWithContentRect:(NSRect)r styleMask:(NSWindowStyleMask)s backing:(NSBackingStoreType)b defer:(BOOL)d { gTrapped++; return nil; }
#pragma clang diagnostic pop
- (BOOL)canBecomeKeyWindow { return NO; }
- (void)orderWindow:(NSWindowOrderingMode)place relativeTo:(NSInteger)other { if (place != NSWindowOut) gOrdered++; [super orderWindow:place relativeTo:other]; }
@end

@interface _TtC5TabUIP33_DF90C98687C0C764C4DA74424665B38232TabPopoverMaterialBackgroundView : NSView
@end
@implementation _TtC5TabUIP33_DF90C98687C0C764C4DA74424665B38232TabPopoverMaterialBackgroundView
@end

@interface DPVisibleWindow : NSWindow
@end
@implementation DPVisibleWindow
- (BOOL)isVisible { return YES; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Turn(double seconds) { @autoreleasepool { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]]; } }
static BOOL gReduce = YES;
static BOOL Reduce(void) { return gReduce; }
static NSRect FieldRect(NSWindow *window) { return NSMakeRect(24, 495, 200, 30); }
static NSRect SidebarRect(NSView *anchor) { return NSMakeRect(0, 0, 240, 600); }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPSitePanelReduceMotion = Reduce;
        DPSitePanelFieldRect = FieldRect;
        DPSitePanelSidebarRect = SidebarRect;
        NSWindow *browser = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        browser.releasedWhenClosed = NO;
        NSView *anchor = [[NSView alloc] initWithFrame:NSMakeRect(180, 500, 20, 20)];
        [browser.contentView addSubview:anchor];

        // Dia's window, made with -init, our card on Dia's material on Dia's chrome.
        DPShowSitePanel(anchor);
        NSView *card = DPSitePanelCardView();
        NSWindow *own = card.window;
        NSView *chrome = DPSitePanelChromeFor(card);
        CHECK(DPSitePanelIsDiaCard(own) && gTrapped == 0, "Dia's card window, made with -init");
        CHECK(chrome == ((DPStubRootVC *)own.contentViewController)->$__lazy_storage_$_containerView, "on the root controller's chrome");
        CHECK([card.superview isKindOfClass:NSClassFromString(@"_TtC5TabUIP33_DF90C98687C0C764C4DA74424665B38232TabPopoverMaterialBackgroundView")]
              && card.superview.superview == chrome, "on Dia's material background");
        CHECK(NSEqualSizes(chrome.bounds.size, card.frame.size) && NSEqualRects(card.superview.frame, chrome.bounds), "the chrome and material fit the card");
        CHECK(NSWidth(card.frame) == 236 && NSHeight(card.frame) >= 180, "the card keeps its size");
        CHECK(NSEqualRects(NSInsetRect(own.frame, 22, 22), [own convertRectToScreen:[card convertRect:card.bounds toView:nil]]), "22pt around the card");
        NSRect frame = [browser convertRectFromScreen:[own convertRectToScreen:[card convertRect:card.bounds toView:nil]]];
        CHECK(NSMinX(frame) == 244 && NSMaxY(frame) == 525 && NSWidth(frame) == 236, "beside the sidebar, top level with the field");
        CHECK(own.parentWindow == browser && DPHoverShieldIsOwnCard(own) && DPHoverShielded(card), "a tagged child window, the card a shield");
        CHECK(!own.hidesOnDeactivate && own.animationBehavior == NSWindowAnimationBehaviorNone, "stays up when Dia deactivates");
        CHECK(chrome.layer.cornerRadius == 10 && gHairline.cornerRadius == 9 && card.superview.layer.cornerRadius == 10, "no theme read: the sidebar's standard 10pt");
        DPCloseSitePanel();
        Turn(0.35);
        DPSitePanelThemeRadius = Themed;
        DPSitePanelThemeNotification = @"DPTestThemeDidChange";
        DPShowSitePanel(anchor);
        card = DPSitePanelCardView();
        own = card.window;
        chrome = DPSitePanelChromeFor(card);
        CALayer *face = chrome.layer;
        CALayer *hairline = gHairline;  // Ours: a later Dia window makes its own.
        CHECK(face.cornerRadius == 9 && face.cornerCurve == kCACornerCurveContinuous && hairline.cornerRadius == 8, "Dia's chrome takes the sidebar's radius, the hairline a pixel in");
        CHECK(!CGPathEqualToPath(face.shadowPath, gDiaShadow) && CGRectEqualToRect(CGPathGetBoundingBox(face.shadowPath), face.bounds), "the shadow path follows");
        CHECK(card.superview.layer.cornerRadius == 9 && card.superview.layer.masksToBounds, "and the material is clipped to it");
        gThemed = 14;
        [NSNotificationCenter.defaultCenter postNotificationName:@"DPTestThemeDidChange" object:browser];
        CHECK(face.cornerRadius == 14 && hairline.cornerRadius == 13 && card.superview.layer.cornerRadius == 14
                  && CGRectEqualToRect(CGPathGetBoundingBox(face.shadowPath), face.bounds),
              "a theme change while open rounds Dia's chrome again");
        gThemed = 9;
        [NSNotificationCenter.defaultCenter postNotificationName:@"DPTestThemeDidChange" object:browser];
        DPSitePanelThemeNotification = nil;

        // One card at a time: Dia's own card doesn't order in anywhere while ours is up; ours does, even under a shield.
        NSWindow *dia = [[NSClassFromString(@"_TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow") alloc] init];
        gOrdered = 0;
        [dia orderWindow:NSWindowAbove relativeTo:0];
        CHECK(gOrdered == 0 && DPHoverShieldBlocksCards(), "Dia's card is blocked while ours is open");
        [dia orderWindow:NSWindowOut relativeTo:0];  // Never blocked: Dia must always be able to take its card down.
        NSPoint mouse = NSEvent.mouseLocation;
        NSWindow *cover = [[DPVisibleWindow alloc] initWithContentRect:NSMakeRect(mouse.x - 50, mouse.y - 50, 100, 100) styleMask:NSWindowStyleMaskBorderless
                                                               backing:NSBackingStoreBuffered defer:NO];
        DPHoverShieldAdd(cover.contentView);
        CHECK(DPHoverShieldOver(mouse, nil) == cover.contentView, "the pointer is under a shield");
        [own orderWindow:NSWindowAbove relativeTo:0];
        CHECK(gOrdered == 1, "our tagged window orders in under a shield");
        [dia orderWindow:NSWindowAbove relativeTo:0];
        CHECK(gOrdered == 1, "an untagged one doesn't");
        DPCloseSitePanel();
        CHECK(!DPHoverShieldBlocksCards() && own.parentWindow == nil && !own.visible && card.superview == nil, "close takes our card down and unblocks Dia's");
        CHECK(face.cornerRadius == 12 && face.cornerCurve == kCACornerCurveCircular && hairline.cornerRadius == 11 && CGPathEqualToPath(face.shadowPath, gDiaShadow),
              "Dia's window goes back with its own corners and shadow");
        DPSitePanelThemeRadius = NULL;
        [dia orderWindow:NSWindowAbove relativeTo:0];
        CHECK(gOrdered == 1, "still under a shield: Dia's stays out");
        DPHoverShieldRemove(cover.contentView);
        [dia orderWindow:NSWindowAbove relativeTo:0];
        CHECK(gOrdered == 2, "no shield, no panel: Dia's card orders in again");
        [dia orderOut:nil];

        // No chrome in the root controller: our own panel instead, and Dia's window isn't left behind.
        gNoChrome = YES;
        Turn(0.35);
        DPShowSitePanel(anchor);
        card = DPSitePanelCardView();
        CHECK(card && [card.window isKindOfClass:NSClassFromString(@"DPSitePanelWindow")] && card.window.parentWindow == browser, "falls back to our panel");
        CHECK([DPSitePanelChromeFor(card) isKindOfClass:DPSitePanelChrome.class] && browser.childWindows.count == 1, "with our chrome, one child window");
        DPCloseSitePanel();
        gNoChrome = NO;

        // The animation: a fade and a spring from 0.92 in; out a little stiffer, the window going once it ends.
        gReduce = NO;
        DPShowSitePanel(anchor);
        card = DPSitePanelCardView();
        own = card.window;
        CALayer *layer = DPSitePanelChromeFor(card).layer;
        CASpringAnimation *spring = (CASpringAnimation *)[layer animationForKey:@"transform_animation"];
        CABasicAnimation *fade = (CABasicAnimation *)[layer animationForKey:@"alpha_animation"];
        CATransform3D from = [spring.fromValue CATransform3DValue];
        CHECK([spring isKindOfClass:CASpringAnimation.class] && fabs(from.m11 - 0.92) < 0.001 && CATransform3DIsIdentity([spring.toValue CATransform3DValue]),
              "a spring from 0.92 to full size");
        CHECK(fabs(spring.stiffness - pow(2 * M_PI / 0.25, 2)) < 0.01 && fabs(spring.damping - 4 * M_PI * 0.75 / 0.25) < 0.01, "damping 0.75, response 0.25");
        CHECK(fabs(fade.duration - 0.1) < 0.001 && [fade.fromValue doubleValue] == 0 && [fade.toValue doubleValue] == 1, "a 0.1s fade in");
        DPCloseSitePanel();
        spring = (CASpringAnimation *)[layer animationForKey:@"transform_animation"];
        CHECK(fabs(spring.damping - 4 * M_PI * 0.6 / 0.2) < 0.01 && fabs([spring.toValue CATransform3DValue].m11 - 0.92) < 0.001 && !spring.removedOnCompletion,
              "out: stiffer, back to 0.92, held");
        CHECK(DPSitePanelCardView() == nil && !DPHoverShieldBlocksCards() && own.ignoresMouseEvents, "the panel is closed at once");
        CHECK(own.parentWindow == browser, "its window fades before it goes");
        Turn(0.6);
        CHECK(own.parentWindow == nil && !own.visible && browser.childWindows.count == 0, "then goes");
        gReduce = YES;
        DPShowSitePanel(anchor);
        CHECK(![DPSitePanelChromeFor(DPSitePanelCardView()).layer animationForKey:@"transform_animation"], "Reduce Motion: no animation");
        DPCloseSitePanel();
        CHECK(browser.childWindows.count == 0, "and no fade");
    }
    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("site-panel-diacard: ok\n");
    return 0;
}
