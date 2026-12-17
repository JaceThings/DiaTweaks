#import "site-panel-ext.h"

static double Scale(CALayer *layer) { return round(layer.transform.m11 * 1000) / 1000; }
static double Angle(CALayer *layer) { return fabs(atan2(layer.transform.m12, layer.transform.m11)); }
static BOOL ReduceMotion(void) { return YES; }
static BOOL Animated(DPSitePinBadge *badge) {
    return badge.face.animationKeys.count || badge.glyph.animationKeys.count || badge.glyph.mask.animationKeys.count || badge.layer.animationKeys.count;
}

int main(void) {
    @autoreleasepool {
        FakeBrowser *browser = Browser();
        FakeCtx *ctx = [FakeCtx new];
        ctx.fakeBrowser = browser;
        NSArray<DPSiteExtTile *> *tiles = Tiles(DPSitePanelExtensions(ctx));

        // Unpinned, shown only on hover: fades and grows in while the pointer is over the tile, or stays on the badge.
        NSEvent *move = [NSEvent mouseEventWithType:NSEventTypeMouseMoved location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil eventNumber:0 clickCount:0 pressure:0];
        DPSiteExtTile *one = tiles[0];
        DPSitePinBadge *badge = one.badge;
        CHECK(badge && !badge.shown && badge.face.opacity == 0 && Scale(badge.face) == 0.8, "an unpinned tile's badge starts hidden, shrunk");
        NSRect disc = NSInsetRect(badge.frame, 2, 2);
        CHECK(fabs(NSWidth(disc) - 18) < 0.01 && fabs(NSMaxX(disc) - NSWidth(one.bounds) - 4) < 0.01 && fabs(NSMaxY(disc) - NSHeight(one.bounds) - 4) < 0.01,
              "an 18pt disc hangs 4pt past the bottom-right corner");
        CHECK(NSWidth(badge.frame) >= 22 && NSHeight(badge.frame) >= 22 && NSWidth(badge.face.bounds) == 18
              && NSEqualPoints(NSPointFromCGPoint(badge.face.position), NSMakePoint(11, 11)), "a 22pt hit area centred on the disc");
        CHECK([badge.symbol isEqual:@"pin"], "an unpinned extension's badge is the pin outline");
        [one mouseEntered:move];
        CHECK(badge.shown && badge.face.opacity == 1 && Scale(badge.face) == 1, "hovering the tile shows the badge");
        CHECK([badge.face animationForKey:@"pin_fade"].duration == DPHoverFade && [badge.face animationForKey:@"pin_scale"], "it fades and grows in");
        [one mouseExited:move];
        CHECK(!badge.shown && badge.face.opacity == 0 && Scale(badge.face) == 0.8 && [badge.face animationForKey:@"pin_fade"], "leaving fades it out");
        [badge mouseEntered:move];
        CHECK(!badge.shown && badge.face.opacity == 0, "a hidden badge doesn't bring itself up");
        [badge mouseExited:move];
        [one mouseEntered:move];
        [badge mouseEntered:move];
        [one mouseExited:move];
        CHECK(badge.shown && badge.face.opacity == 1, "off the tile onto the part of the badge past it, the badge stays");

        // Under the pointer the badge lifts: grows, the pin tilts, the fill brightens; pressed it shrinks; leaving, it settles back.
        CHECK(Scale(badge.face) == 1.15 && Angle(badge.glyph) > 0.3 && Angle(badge.glyph) < 0.4, "hovering the badge lifts it and tilts the pin");
        CHECK([badge.face animationForKey:@"pin_scale"].class == CASpringAnimation.class && [badge.glyph animationForKey:@"pin_tilt"], "on springs");
        [badge mouseExited:move];
        [one mouseEntered:move];
        CHECK(Scale(badge.face) == 1 && Angle(badge.glyph) < 0.001, "off the badge it springs back");
        CGColorRef rest = CGColorRetain(badge.face.backgroundColor);
        [badge mouseEntered:move];
        CHECK(!CGColorEqualToColor(rest, badge.face.backgroundColor), "the fill brightens under the pointer");
        CGColorRelease(rest);
        [badge setValue:@YES forKey:@"pressed"];
        [badge refresh];
        CHECK(Scale(badge.face) == 0.92 && Angle(badge.glyph) < 0.001, "pressed, it shrinks");
        [badge setValue:@NO forKey:@"pressed"];
        [badge refresh];
        [badge mouseExited:move];
        [one mouseExited:move];

        // A highlight from the keyboard shows it too.
        one.hovered = YES;
        CHECK(badge.shown && badge.face.opacity == 1, "a highlighted tile shows its badge");
        one.hovered = NO;
        CHECK(!badge.shown, "and hides it after");
        CHECK([badge.accessibilityLabel isEqualToString:@"Pin to Sidebar"] && [badge.toolTip isEqualToString:@"Pin to Sidebar"], "unpinned badge says Pin to Sidebar");
        CHECK(one.accessibilityChildren.firstObject == badge && badge.isAccessibilityElement && [badge.accessibilityRole isEqual:NSAccessibilityButtonRole],
              "VoiceOver reaches the badge as a button while it is hidden");

        // Reduce Motion: every change at once, no animation left on the badge.
        BOOL (*reduce)(void) = DPSitePanelReduceMotion;
        DPSitePanelReduceMotion = ReduceMotion;
        DPSiteExtTile *two = tiles[1];
        [two mouseEntered:move];
        [two.badge mouseEntered:move];
        [two togglePin];
        CHECK(two.badge.face.opacity == 1 && Scale(two.badge.face) == 1.15 && !Animated(two.badge), "Reduce Motion: shown and lifted, nothing animates");
        [two.badge mouseExited:move];
        [two mouseExited:move];
        CHECK(two.badge.face.opacity == 0 && !Animated(two.badge), "and hidden at once");
        DPSitePanelReduceMotion = reduce;

        // Clicking the badge falls back to the pinned order: append, then remove.
        FakeOrderedExtensions *ordered = [FakeOrderedExtensions new];
        ordered.list = browser.context.extensions.list;
        ordered.order = @[ @"ddd" ];
        browser.context.extensions = ordered;
        browser.executed = nil;
        gClosed = 0;
        tiles = Tiles(DPSitePanelExtensions(ctx));
        CHECK(tiles[3].pinned && tiles[3].badge.shown && tiles[3].badge.face.opacity == 1 && Scale(tiles[3].badge.face) == 1 && !tiles[0].pinned,
              "a pinned tile's badge shows at rest");
        CHECK(!tiles[0].badge.shown && tiles[0].badge.face.opacity == 0, "an unpinned one's doesn't");
        CHECK([tiles[3].badge.symbol isEqual:@"pin.fill"] && [tiles[0].badge.symbol isEqual:@"pin"], "pin.fill when pinned, pin when not");
        CHECK([tiles[3].badge.accessibilityLabel isEqualToString:@"Unpin from Sidebar"], "pinned badge says Unpin from Sidebar");
        [tiles[0] mouseEntered:move];
        [tiles[0].badge mouseEntered:move];
        [tiles[0].badge performClick:nil];
        CHECK([ordered.order isEqual:(@[ @"ddd", @"aaa" ])] && tiles[0].pinned && tiles[0].badge.shown && [tiles[0].badge.symbol isEqual:@"pin.fill"],
              "pinning appends the id, keeps the badge up and fills the pin");
        CHECK(Angle(tiles[0].badge.glyph) < 0.001 && [tiles[0].badge.glyph animationForKey:@"pin_tilt"] && [tiles[0].badge.glyph.mask animationForKey:@"pin_drop"],
              "the click drops the pin with a pop");
        [tiles[0].badge mouseExited:move];
        [tiles[0] mouseExited:move];
        CHECK(gRefreshed == 1, "pinning refreshes the sidebar");
        [tiles[3].badge performClick:nil];
        CHECK([ordered.order isEqual:(@[ @"aaa" ])] && !tiles[3].pinned && [tiles[3].badge.symbol isEqual:@"pin"], "unpinning removes the id and outlines the pin");
        CHECK(gRefreshed == 2 && browser.executed == nil && gClosed == 0, "the badge never runs the extension or closes the panel");

        // The tile hands a click on its badge to the badge, even past its own edge, from the moment it starts to fade in.
        NSView *grid = tiles[0].superview;
        [tiles[0] mouseEntered:move];
        NSPoint corner = [grid convertPoint:NSMakePoint(NSMaxX(tiles[0].badge.frame) - 2, NSMaxY(tiles[0].badge.frame) - 2) fromView:tiles[0]];
        CHECK([tiles[0] hitTest:corner] == tiles[0].badge, "a click on the badge goes to the badge");
        NSPoint middle = [grid convertPoint:NSMakePoint(10, 10) fromView:tiles[0]];
        CHECK([tiles[0] hitTest:middle] == tiles[0], "a click elsewhere goes to the tile");
        NSPoint past = [grid convertPoint:NSMakePoint(NSWidth(tiles[0].bounds) + 3, NSHeight(tiles[0].bounds) + 3) fromView:tiles[0]];
        CHECK([tiles[0] hitTest:past] == tiles[0].badge && [grid hitTest:[grid convertPoint:past toView:grid.superview]] == tiles[0].badge,
              "past the tile's corner, the grid finds the badge");
        [tiles[0] mouseExited:move];
        CHECK([tiles[1] hitTest:[grid convertPoint:NSMakePoint(NSMidX(tiles[1].badge.frame), NSMidY(tiles[1].badge.frame)) fromView:tiles[1]]] == tiles[1],
              "a hidden badge takes no clicks");

        // In a window, leaving the tile hides the badge on the next turn: an enter on the badge in between keeps it up.
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 300, 300) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:YES];
        [window.contentView addSubview:grid];
        [tiles[3] mouseEntered:move];
        [tiles[3] mouseExited:move];
        CHECK(tiles[3].badge.face.opacity == 1, "leaving the tile doesn't hide the badge in the same turn");
        [tiles[3].badge mouseEntered:move];
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        CHECK(tiles[3].badge.face.opacity == 1, "the pointer on the badge by then keeps it");
        [tiles[3].badge mouseExited:move];
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        CHECK(tiles[3].badge.face.opacity == 0 && !tiles[3].badge.shown, "off both, it goes");
        [tiles[0] mouseEntered:move];
        [tiles[0] mouseExited:move];
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        CHECK(tiles[0].badge.face.opacity == 1 && tiles[0].badge.shown, "a pinned tile's badge stays after the pointer leaves");
        [grid removeFromSuperview];

        // ArcBrowser's own pinExtension:/unpinExtension: win over the order.
        FakePinningBrowser *pinning = [FakePinningBrowser new];
        pinning.calls = [NSMutableArray array];
        pinning.context = browser.context;
        ctx.fakeBrowser = pinning;
        tiles = Tiles(DPSitePanelExtensions(ctx));
        [tiles[2].badge performClick:nil];
        [tiles[0].badge performClick:nil];
        CHECK([pinning.calls isEqual:(@[ @"pin ccc", @"unpin aaa" ])] && [ordered.order isEqual:(@[ @"aaa" ])], "the browser pins and unpins by id");
        CHECK(pinning.executed == nil && gRefreshed == 4, "and refreshes without running anything");

        // With no way to pin, the badge stays as it was.
        browser.context.extensions = [FakeExtensions new];
        browser.context.extensions.list = ordered.list;
        ctx.fakeBrowser = browser;
        tiles = Tiles(DPSitePanelExtensions(ctx));
        [tiles[0].badge performClick:nil];
        CHECK(!tiles[0].pinned && gRefreshed == 4, "nothing to pin with leaves it unpinned");

    }
    if (failures) return 1;
    puts("PASS: site panel pin badges");
    return 0;
}
