#import "site-panel-ext.h"

static NSTextField *Label(NSView *root) {
    for (NSView *v in root.subviews) {
        if ([v isKindOfClass:NSTextField.class] && [((NSTextField *)v).stringValue hasPrefix:@"Extensions"]) return (NSTextField *)v;
        NSTextField *found = Label(v);
        if (found) return found;
    }
    return nil;
}

static NSView *Section(FakeCtx *ctx, NSInteger count) {
    NSMutableArray *list = [NSMutableArray array];
    for (NSInteger i = 0; i < count; i++) [list addObject:Info([NSString stringWithFormat:@"E%ld", (long)i], [NSString stringWithFormat:@"id%ld", (long)i], YES)];
    FakeBrowser *browser = Browser();
    browser.context.extensions.list = list;
    ctx.fakeBrowser = browser;
    return DPSitePanelExtensions(ctx);
}

static NSScrollView *Scroll(NSView *root) {
    for (NSView *v in root.subviews) if ([v.identifier isEqual:@"DPSiteExtScroll"]) return (NSScrollView *)v;
    return nil;
}

int main(void) {
    @autoreleasepool {
        FakeBrowser *browser = Browser();
        FakeCtx *ctx = [FakeCtx new];
        ctx.fakeBrowser = browser;
        const CGFloat W = 48, H = 32;

        NSView *root = DPSitePanelExtensions(ctx);
        NSArray<DPSiteExtTile *> *tiles = Tiles(root);
        CHECK(tiles.count == 6, "tile count is extensions plus 1");
        CHECK(root.frame.size.width == 216, "216pt wide");
        CHECK(NSMinX(tiles[0].frame) == 0 && fabs(NSMaxX(tiles[3].frame) - 216) < 0.01, "four columns span the content width");
        CHECK(fabs(NSMinX(tiles[1].frame) - (W + 8)) < 0.01 && fabs(NSWidth(tiles[0].frame) - W) < 0.01 && fabs(NSHeight(tiles[0].frame) - H) < 0.01,
              "48 by 32 tiles 8pt apart");
        CHECK(NSMinY(tiles[4].frame) > NSMinY(tiles[0].frame) && NSMinX(tiles[4].frame) == 0, "the fifth tile wraps");
        CHECK(fabs(NSHeight(root.frame) - (28 + 2 * H + 8)) < 0.01, "the section is its header and two rows");
        [tiles[0] updateLayer];
        CHECK(tiles[0].layer.cornerRadius == 4 && tiles[0].layer.cornerCurve == kCACornerCurveContinuous && tiles[0].layer.backgroundColor, "concentric corners: 10 − 10, kept to 4");
        CHECK(tiles[1].alphaValue == 0.4 && tiles[0].alphaValue == 1, "disabled tile at alpha 0.4");
        CHECK([tiles[0].toolTip isEqualToString:@"One"] && [tiles[0].accessibilityLabel isEqualToString:@"One"], "name as tooltip and label");
        [tiles[2] activate];  // Return on a highlighted tile does what a click does.
        CHECK([browser.executed isEqualToString:@"ccc"] && gClosed == 1, "click executes the action and closes the panel");
        CHECK(tiles.lastObject.badge == nil, "the plus tile has no pin badge");

        // 0: the header and one wide "+ Add Extension" tile.
        root = Section(ctx, 0);
        tiles = Tiles(root);
        CHECK(tiles.count == 1 && NSWidth(tiles[0].frame) == 216 && NSHeight(tiles[0].frame) == 32, "none: one wide tile");
        CHECK([tiles[0].caption.stringValue isEqual:@"Add Extension"] && [Label(root).stringValue isEqual:@"Extensions"], "it says Add Extension");
        [tiles[0] layout];
        CHECK(NSMaxX(tiles[0].icon.frame) < NSMinX(tiles[0].caption.frame) && fabs(NSMidX(tiles[0].bounds) - (NSMinX(tiles[0].icon.frame) + NSMaxX(tiles[0].caption.frame)) / 2) < 1,
              "icon and caption centred together");
        CHECK(NSHeight(root.frame) == 28 + 32, "header plus the tile");

        // 1 to 3: one row of normal tiles from the left, "+" last.
        for (NSInteger n = 1; n <= 3; n++) {
            root = Section(ctx, n);
            tiles = Tiles(root);
            BOOL row = YES;
            for (NSUInteger i = 0; i < tiles.count; i++) row &= NSMinY(tiles[i].frame) == NSMinY(tiles[0].frame) && fabs(NSMinX(tiles[i].frame) - i * (W + 8)) < 0.01;
            CHECK(tiles.count == (NSUInteger)n + 1 && row && fabs(NSWidth(tiles[0].frame) - W) < 0.01, "one row, left-aligned, normal size");
            CHECK(tiles.lastObject.badge == nil && !Scroll(root) && fabs(NSHeight(root.frame) - (28 + H)) < 0.01, "+ last, no scrolling");
        }

        // Many: three rows show, the grid scrolls, the header counts them.
        for (NSNumber *count in @[ @12, @40 ]) {
            NSInteger n = count.integerValue, rows = (n + 1 + 3) / 4;
            root = Section(ctx, n);
            NSScrollView *scroll = Scroll(root);
            CHECK(Tiles(root).count == (NSUInteger)n + 1 && scroll, "many: the grid scrolls");
            CHECK(fabs(NSHeight(scroll.frame) - (3 * H + 16)) < 0.01 && fabs(NSHeight(root.frame) - (28 + 3 * H + 16)) < 0.01, "three rows show");
            CHECK(fabs(NSHeight(scroll.documentView.frame) - (rows * H + (rows - 1) * 8 + 6)) < 0.01, "the grid holds every row, and room for the last badge's reach");
            NSString *want = [NSString stringWithFormat:@"Extensions · %ld", (long)n];
            CHECK([Label(root).stringValue isEqual:want], "the header counts them");
        }
        BOOL scrolls = YES;
        CHECK(fabs(DPExtGridHeight(4, &scrolls) - H) < 0.01 && !scrolls, "four tiles: one row");
        CHECK(fabs(DPExtGridHeight(12, &scrolls) - (3 * H + 16)) < 0.01 && !scrolls && DPExtGridHeight(13, &scrolls) > 0 && scrolls, "13 tiles scroll");

        ctx.fakeBrowser = nil;
        CHECK(Tiles(DPSitePanelExtensions(ctx)).count == 1, "nil browser gives only the plus tile");
        browser.context.extensions = nil;
        ctx.fakeBrowser = browser;
        CHECK(Tiles(DPSitePanelExtensions(ctx)).count == 1, "no list gives only the plus tile");
    }
    if (failures) return 1;
    puts("PASS: site panel extensions");
    return 0;
}
