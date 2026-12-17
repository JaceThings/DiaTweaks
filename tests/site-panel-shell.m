// The card's parts and its fallback window: no Dia classes here, so the card opens in our own panel (Dia's is site-panel-diacard).
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SitePanelCard.h"
#import "Patches/HideToolbar/HideToolbar.h"
#import "StdPatch/HoverShield.h"

// Stubs for what other parts and HideToolbar define.
static BOOL gHasSettings = YES;
static NSView *gExtensionsView, *gSettingsView;
static NSURL *gURL;
static NSString *gTitle;
static NSImage *gFavicon;
static NSInteger gSecurity;
void DPShowCopyToast(NSView *pane, NSString *message) {}
static NSWindow *gCopiedIn;
void DPSidebarFieldCopyLink(NSWindow *window) { gCopiedIn = window; }
NSView *DPSitePanelExtensions(DPSiteContext *ctx) { return gExtensionsView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 264, 100)]; }
NSView *DPSitePanelSettings(DPSiteContext *ctx) { return gHasSettings ? (gSettingsView = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 264, 60)]) : nil; }

@interface DPFakeWeb : NSObject
@end
@implementation DPFakeWeb
- (void)captureViewport:(void (^)(NSImage *))done { done(nil); }
@end

@implementation DPSiteContext {
    NSWindow *__weak _w;
}
+ (instancetype)contextForWindow:(NSWindow *)window { DPSiteContext *c = [self new]; c->_w = window; return c; }
- (NSWindow *)window { return _w; }
- (id)browser { return nil; }
- (id)webContents { return [DPFakeWeb new]; }
- (NSURL *)url { return gURL; }
- (NSURL *)origin { return [NSURL URLWithString:@"https://example.com"]; }
- (BOOL)hasVideo { return NO; }
- (NSInteger)security { return gSecurity; }
- (NSString *)title { return gTitle; }
- (NSImage *)favicon { return gFavicon; }
@end

NSArray<NSView *> *DPSitePanelSections(DPSiteContext *ctx);

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static NSView *Find(NSView *root, NSString *name) {
    for (NSView *v in root.subviews) {
        if ([v.accessibilityLabel isEqual:name] || [v.identifier isEqual:name]) return v;
        NSView *found = Find(v, name);
        if (found) return found;
    }
    return nil;
}
static NSString *Text(NSView *root, NSString *identifier) { return ((NSTextField *)Find(root, identifier)).stringValue; }

static NSRect gField, gSidebar;
static NSRect FieldRect(NSWindow *window) { return gField; }
static NSRect SidebarRect(NSView *anchor) { return gSidebar; }
static BOOL NoMotion(void) { return YES; }
static BOOL Motion(void) { return NO; }
static CGFloat gThemed = 18;
static CGFloat Themed(NSWindow *window) { return window ? gThemed : 0; }
static NSWindow *gBrowser;
static NSRect InWindow(NSView *view) { return [gBrowser convertRectFromScreen:[view.window convertRectToScreen:[view convertRect:view.bounds toView:nil]]]; }

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPSitePanelReduceMotion = NoMotion;
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 600) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        DPSiteContext *ctx = [DPSiteContext contextForWindow:window];
        gBrowser = window;

        // Sections under the action row: Extensions, then Settings, which a new tab never has.
        gURL = [NSURL URLWithString:@"https://www.example.com/a"];
        NSArray<NSView *> *sections = DPSitePanelSections(ctx);
        CHECK(sections.count == 2 && sections[0] == gExtensionsView && sections[1] == gSettingsView, "extensions then settings");
        gHasSettings = NO;
        CHECK(DPSitePanelSections(ctx).count == 1, "nil settings is skipped");
        gHasSettings = YES, gURL = nil;
        CHECK(DPSitePanelSections(ctx).count == 1, "no page: settings hidden");

        // The action row: the buttons on the tile grid, 48 by 32, 8 pt apart, "…" in the fourth column.
        NSView *actions = DPSitePanelActions(ctx);
        CHECK(![(NSButton *)Find(actions, @"Share") isEnabled] && ![(NSButton *)Find(actions, @"Copy Link") isEnabled], "share and copy link disabled without a url");
        CHECK([(NSButton *)Find(actions, @"Screenshot") isEnabled], "screenshot present when capture responds");
        gURL = [NSURL URLWithString:@"https://www.example.com/a"];
        actions = DPSitePanelActions(ctx);
        CHECK([(NSButton *)Find(actions, @"Share") isEnabled] && [(NSButton *)Find(actions, @"Copy Link") isEnabled], "enabled with a url");
        CHECK(NSWidth(actions.frame) == 216 && NSHeight(actions.frame) == 32, "the row is 216 by 32");
        NSArray *names = @[ @"Share", @"Screenshot", @"Copy Link", @"DPSiteMore" ];
        for (NSUInteger i = 0; i < names.count; i++) {
            NSButton *button = (NSButton *)Find(actions, names[i]);
            CHECK(NSWidth(button.frame) == 48 && NSHeight(button.frame) == 32 && button.layer.cornerRadius == 4, "a tile-sized button, concentric with the 10pt card");
            CHECK(NSMinX(button.frame) == i * 56, "on the tile columns");
            CHECK(button.layer.backgroundColor && [button acceptsFirstMouse:nil], "filled, and takes the first click");
        }
        DPSiteTile *share = (DPSiteTile *)Find(actions, @"Share");
        CGColorRef rest = CGColorRetain(share.layer.backgroundColor);
        share.hovered = YES;
        CHECK(!CGColorEqualToColor(rest, share.layer.backgroundColor), "hover takes the hovered fill");
        CGColorRelease(rest);
        CHECK(![share.layer animationForKey:@"hover_fade"], "Reduce Motion: the fill changes at once");
        DPSitePanelReduceMotion = Motion;
        share.hovered = NO;
        CABasicAnimation *ease = (CABasicAnimation *)[share.layer animationForKey:@"hover_fade"];
        CHECK(ease && fabs(ease.duration - DPHoverFade) < 0.001 && DPHoverFade == 0.12, "the fill eases as the field's buttons do");
        [share.layer removeAllAnimations];
        share.hovered = NO;
        CHECK(![share.layer animationForKey:@"hover_fade"], "no change, no fade");
        DPSitePanelReduceMotion = NoMotion;
        [(NSButton *)Find(actions, @"Copy Link") performClick:nil];
        CHECK(gCopiedIn == window, "Copy Link copies as the field's 🔗 does, in the card's window");

        // The header: title (2 lines at most), the host with its lock, the "…" menu.
        gTitle = @"Example Domain";
        NSView *header = DPSitePanelHeaderView(ctx);
        CHECK(NSWidth(header.frame) == 236 && header.isFlipped, "the header is the card's width");
        CHECK([Text(header, @"DPSiteTitle") isEqual:@"Example Domain"] && [Text(header, @"DPSiteHost") isEqual:@"www.example.com"], "title and host");
        NSTextField *title = (NSTextField *)Find(header, @"DPSiteTitle"), *host = (NSTextField *)Find(header, @"DPSiteHost");
        CHECK(title.font.pointSize == 13 && title.maximumNumberOfLines == 2 && host.font.pointSize == 13, "13pt title and host");
        CHECK(host.lineBreakMode == NSLineBreakByTruncatingHead && [host.textColor isEqual:NSColor.secondaryLabelColor], "the host is secondary, truncated at its head");
        CHECK(fabs(NSMinX(title.frame) + 2 - 10) < 0.5 && NSMaxX(title.frame) - 2 <= 226.5 && NSMinY(title.frame) == 14, "10pt sides, 14 down");
        CHECK(fabs(NSMinY(host.frame) - NSMaxY(title.frame) - 5) < 0.5, "the host 5pt under the title");
        CHECK(!Find(header, @"DPSiteFavicon"), "no favicon: left out");
        CHECK(!Find(header, @"DPSiteMore") && NSMaxX(host.frame) - 2 <= 226.5, "… is in the action row; the host keeps the side margin");
        gSecurity = 0;
        CHECK(!Find(DPSitePanelHeaderView(ctx), @"DPSiteLock"), "no lock while the security state is unknown");
        gSecurity = 1;
        header = DPSitePanelHeaderView(ctx);
        NSButton *lock = (NSButton *)Find(header, @"DPSiteLock");
        CHECK(lock && [lock.accessibilityLabel isEqual:@"Secure"] && NSMaxX(lock.frame) < NSMinX(Find(header, @"DPSiteHost").frame) + 2, "a lock before the host when secure");
        gSecurity = 2;
        CHECK([Find(DPSitePanelHeaderView(ctx), @"DPSiteLock").accessibilityLabel isEqual:@"Not Secure"], "lock.open when insecure");
        gTitle = [@"" stringByPaddingToLength:400 withString:@"Long title words " startingAtIndex:0];
        gFavicon = [NSImage imageWithSystemSymbolName:@"globe" accessibilityDescription:nil];
        header = DPSitePanelHeaderView(ctx);
        title = (NSTextField *)Find(header, @"DPSiteTitle");
        CHECK(NSHeight(title.frame) > 20 && NSHeight(title.frame) < 40, "a long title takes two lines, no more");
        NSView *favicon = Find(header, @"DPSiteFavicon");
        CHECK(favicon && NSWidth(favicon.frame) == 16 && fabs(NSMinX(title.frame) + 2 - NSMaxX(favicon.frame) - 7) < 0.5, "a 16pt favicon 7pt before the title");
        // The lock and host line starts at the title's text, not under the favicon; the lock centred on the host's capitals.
        gSecurity = 1;
        header = DPSitePanelHeaderView(ctx);
        title = (NSTextField *)Find(header, @"DPSiteTitle"), host = (NSTextField *)Find(header, @"DPSiteHost"), lock = (NSButton *)Find(header, @"DPSiteLock");
        CGFloat titleX = NSMinX(title.frame) + 2, lockX = NSMinX(lock.frame) + NSMinX(lock.image.alignmentRect);
        CHECK(lock && fabs(lockX - titleX) < 0.01 && titleX > NSMaxX(favicon.frame), "the host line's leading x is the title's");
        CGFloat capMid = NSMinY(host.frame) + DPPanelHeaderTextTop(host, NSHeight(host.frame)) + host.font.ascender - host.font.capHeight / 2;
        CGFloat lockMid = NSMinY(lock.frame) + lock.image.size.height - NSMidY(lock.image.alignmentRect);
        CHECK(fabs(lockMid - capMid) <= 0.5 && NSMinX(host.frame) + 2 > NSMaxX(lock.frame) - 1, "the lock centred on the host text, before it");
        CHECK(NSHeight(header.frame) >= NSMaxY(host.frame), "the header holds the host line");
        gSecurity = 0;
        host = (NSTextField *)Find(DPSitePanelHeaderView(ctx), @"DPSiteHost");
        CHECK(fabs(NSMinX(host.frame) + 2 - titleX) < 0.01, "without a lock, the host starts at the title's text");
        gURL = [NSURL URLWithString:@"https://a-very-long-subdomain.of-a-very-long-host-name.example.co.uk/a"];
        host = (NSTextField *)Find(DPSitePanelHeaderView(ctx), @"DPSiteHost");
        CHECK(NSMaxX(host.frame) - 2 <= 226.5 && host.intrinsicContentSize.width > NSWidth(host.frame), "a long host truncates inside the margin");
        gURL = [NSURL URLWithString:@"https://www.example.com/a"];
        gTitle = nil;
        CHECK([Text(DPSitePanelHeaderView(ctx), @"DPSiteTitle") isEqual:@"www.example.com"], "no title: the host");
        gURL = nil, gSecurity = 1;
        header = DPSitePanelHeaderView(ctx);
        CHECK([Text(header, @"DPSiteTitle") isEqual:@"New Tab"] && !Find(header, @"DPSiteHost") && !Find(header, @"DPSiteLock") && !Find(header, @"DPSiteFavicon"),
              "no page: New Tab, no host, lock or favicon");
        gFavicon = nil, gSecurity = 0;

        // Placement: beside the sidebar, top level with the field, kept on screen.
        NSRect screen = NSMakeRect(0, 0, 1440, 900);
        NSRect f = DPSitePanelFrame(NSMakeRect(0, 0, 250, 900), NSMakeRect(10, 800, 230, 34), screen, NSMakeSize(280, 300));
        CHECK(NSMinX(f) == 254 && NSMaxY(f) == 834, "4pt right of the sidebar, its top level with the field's");
        f = DPSitePanelFrame(NSMakeRect(0, 0, 250, 900), NSMakeRect(10, 200, 230, 34), screen, NSMakeSize(280, 300));
        CHECK(NSMinY(f) == 8 && NSHeight(f) == 300, "shifted up rather than off the bottom");
        f = DPSitePanelFrame(NSMakeRect(1100, 0, 250, 900), NSMakeRect(1110, 895, 230, 34), screen, NSMakeSize(280, 300));
        CHECK(NSMaxX(f) == 1432 && NSMaxY(f) == 892, "kept 8pt inside the screen's right and top");
        CHECK(NSEqualRects(DPSitePanelFrame(NSMakeRect(-5000, 0, 250, 900), NSMakeRect(-4990, 500, 230, 34), NSZeroRect, NSMakeSize(280, 300)),
                           NSMakeRect(-4746, 234, 280, 300)), "no screen: unclamped");
        CHECK(DPSitePanelMaxHeight(screen) == 520 && DPSitePanelMaxHeight(NSMakeRect(0, 0, 800, 300)) == 284 && DPSitePanelMaxHeight(NSZeroRect) == 520,
              "max height min(520, visible − 16)");
        CHECK(DPSitePanelCardHeight(100, 20, 520) == 180 && DPSitePanelCardHeight(100, 1000, 520) == 520 && DPSitePanelCardHeight(100, 200, 520) == 300
              && DPSitePanelCardHeight(100, 20, 150) == 150, "180 at least, the max at most");

        // The card in the fallback window: a borderless non-activating child panel with the hover card's chrome.
        NSView *anchor = [[NSView alloc] initWithFrame:NSMakeRect(180, 500, 20, 20)];
        [window.contentView addSubview:anchor];
        gField = NSMakeRect(24, 495, 200, 30), gSidebar = NSMakeRect(0, 0, 240, 600);
        DPSitePanelFieldRect = FieldRect;
        DPSitePanelSidebarRect = SidebarRect;
        gURL = [NSURL URLWithString:@"https://example.com/a"];
        DPShowSitePanel(anchor);
        DPSitePanelCard *card = (DPSitePanelCard *)DPSitePanelCardView();
        NSPanel *own = (NSPanel *)card.window;
        DPSitePanelChrome *chrome = (DPSitePanelChrome *)DPSitePanelChromeFor(card);
        CHECK([card isKindOfClass:DPSitePanelCard.class] && own != window && own == DPSitePanelWindowFor(card), "the card opens in its own window");
        CHECK([own isKindOfClass:NSClassFromString(@"DPSitePanelWindow")] && !DPSitePanelIsDiaCard(own), "no Dia class: the fallback panel");
        CHECK(own.parentWindow == window && [window.childWindows isEqual:@[ own ]], "a child window of the browser window");
        CHECK((own.styleMask & NSWindowStyleMaskNonactivatingPanel) && !(own.styleMask & NSWindowStyleMaskTitled), "borderless and non-activating");
        CHECK(!own.opaque && !own.hasShadow && !own.canBecomeKeyWindow && !own.ignoresMouseEvents && own.acceptsMouseMovedEvents, "clear, never key, claims the pointer");
        CHECK(DPHoverShielded(card) && DPHoverShieldBlocksCards(), "the card shields the sidebar, and Dia's cards are blocked");
        CHECK([chrome isKindOfClass:DPSitePanelChrome.class] && chrome.surface.layer.cornerRadius == 10 && chrome.surface.layer.masksToBounds && chrome.surface.layer.cornerCurve == kCACornerCurveContinuous,
              "no theme read: the sidebar's standard 10pt, continuous, clipped");
        CHECK(chrome.shadowLayer.shadowOpacity == (float)0.10 && chrome.shadowLayer.shadowRadius == 8 && chrome.shadowLayer.shadowOffset.height == -4 && chrome.shadowLayer.shadowPath,
              "the hover card's shadow");
        CHECK(chrome.surface.layer.borderWidth > 0 && chrome.innerBorder.borderWidth > 0, "two hairlines");
        DPSitePanelMaterial *material = (DPSitePanelMaterial *)chrome.surface.subviews.firstObject;
        CHECK([material isKindOfClass:DPSitePanelMaterial.class] && material.material.material == NSVisualEffectMaterialTitlebar
              && material.material.blendingMode == NSVisualEffectBlendingModeBehindWindow, "the titlebar material behind the window");
        CHECK(NSEqualRects(NSInsetRect(own.frame, 22, 22), [own convertRectToScreen:[card convertRect:card.bounds toView:nil]]), "22pt clear around the card");
        NSRect frame = InWindow(card);
        CHECK(NSMinX(frame) == 244 && NSMaxY(frame) == 525, "4pt right of the sidebar, top level with the field");
        CHECK(NSWidth(frame) == 236 && NSHeight(frame) >= 180, "236 wide, at least 180 tall");
        CHECK(card.header.superview == card && card.actions.superview == card && card.body.documentView.subviews.count == 2, "header, actions and the sections");
        CHECK(NSMinY(card.actions.frame) == NSMaxY(card.header.frame) + 12 && NSMinX(card.actions.frame) == 10, "the action row 12pt under the header, 10pt in");
        CHECK(DPSitePanelShownIn(window) && !DPSitePanelShownIn(nil), "shown in the browser window");

        // The sidebar's own radius, once read: the card's corners and shadow, and everything inside concentric with them.
        DPSitePanelThemeRadius = Themed;
        DPSitePanelThemeNotification = @"DPTestThemeDidChange";
        DPShowSitePanel(anchor);
        chrome = (DPSitePanelChrome *)DPSitePanelChromeFor(DPSitePanelCardView());
        DPSitePanelCard *themed = (DPSitePanelCard *)DPSitePanelCardView();
        CHECK(chrome.surface.layer.cornerRadius == 18 && CGRectEqualToRect(CGPathGetBoundingBox(chrome.shadowLayer.shadowPath), chrome.bounds), "the theme's radius, the shadow following");
        CHECK(fabs(chrome.innerBorder.cornerRadius - (18 - chrome.innerBorder.borderWidth)) < 0.01, "the inner hairline a pixel in");
        CHECK(((NSView *)Find(themed.actions, @"Share")).layer.cornerRadius == 8 && ((NSView *)Find(themed.actions, @"DPSiteMore")).layer.cornerRadius == 8,
              "buttons 10pt in: 18 − 10");
        // The theme read again while the card is open: corners, shadow, hairline and items follow.
        gThemed = 16;
        [NSNotificationCenter.defaultCenter postNotificationName:@"DPTestThemeDidChange" object:window];
        CHECK(chrome.surface.layer.cornerRadius == 16 && CGRectEqualToRect(CGPathGetBoundingBox(chrome.shadowLayer.shadowPath), chrome.bounds)
                  && fabs(chrome.innerBorder.cornerRadius - (16 - chrome.innerBorder.borderWidth)) < 0.01,
              "a theme change while open: the card takes the new radius");
        CHECK(((NSView *)Find(themed.actions, @"Share")).layer.cornerRadius == 6 && ((NSView *)Find(themed.actions, @"DPSiteMore")).layer.cornerRadius == 6,
              "and its buttons stay concentric: 16 − 10");
        gThemed = 18;
        DPSitePanelThemeNotification = nil;
        DPSitePanelThemeRadius = NULL;
        card = (DPSitePanelCard *)DPSitePanelCardView();
        own = (NSPanel *)card.window;

        // A second open replaces the first; a resize follows the field; close leaves nothing.
        DPShowSitePanel(anchor);
        CHECK(card.superview == nil && !own.visible && own.parentWindow == nil && window.childWindows.count == 1, "a second open removes the first and its window");
        NSView *open = DPSitePanelCardView();
        gSidebar = NSMakeRect(0, 0, 300, 600);
        [window setFrame:NSMakeRect(-30000, -30000, 900, 600) display:NO];
        frame = InWindow(open);
        CHECK(NSMinX(frame) == 304 && NSMaxY(frame) == 525, "a resize puts the card back beside the sidebar");
        DPCloseSitePanel();
        CHECK(DPSitePanelCardView() == nil && open.superview == nil && !DPSitePanelShownIn(window) && window.childWindows.count == 0, "close leaves no card or window");
        CHECK(!DPHoverShielded(open) && !DPHoverShieldBlocksCards(), "close lowers the shield and lets Dia's cards back");
    }
    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("site-panel-shell: ok\n");
    return 0;
}
