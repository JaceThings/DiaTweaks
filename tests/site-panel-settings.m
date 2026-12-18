#import "Patches/HideToolbar/SitePanelSettings.m"
#import "Patches/HideToolbar/SitePanelSettingRow.m"
#import "Patches/HideToolbar/SitePanelSettingMenu.m"

// Stubs for the data layer another part defines.
@implementation DPSiteContext
+ (instancetype)contextForWindow:(NSWindow *)window { return nil; }
@end
@implementation DPSiteSettingRow
@end

static NSMutableDictionary<NSNumber *, NSNumber *> *gTable;
static NSInteger gSetType = -1, gSetValue = -1;
static BOOL gSetResult = YES;
static NSURL *gOrigin;
static NSArray *gRowSpec;  // @[@[type, title, symbol]]

@interface DPFakeContext : DPSiteContext
@end
@implementation DPFakeContext
- (NSURL *)origin { return gOrigin; }
- (BOOL)hasVideo { return NO; }
@end

NSInteger DPContentSettingType(NSString *name) { return -1; }
DPSiteSetting DPGetSiteSetting(DPSiteContext *ctx, NSInteger type) { return (DPSiteSetting)[gTable[@(type)] integerValue]; }
BOOL DPSetSiteSetting(DPSiteContext *ctx, NSInteger type, DPSiteSetting value) {
    gSetType = type;
    gSetValue = value;
    if (gSetResult) gTable[@(type)] = @(value);
    return gSetResult;
}
NSIndexSet *DPChangedSiteSettings(DPSiteContext *ctx) { return [NSIndexSet indexSet]; }
NSString *DPSiteSettingLabel(DPSiteSetting value) {
    switch (value) {
        case DPSiteSettingAllow: return @"Allowed";
        case DPSiteSettingBlock: return @"Blocked";
        case DPSiteSettingAsk: return @"Ask";
        case DPSiteSettingSessionOnly: return @"This Session";
        default: return @"Default";
    }
}
NSString *DPSiteSettingRowLabel(DPSiteSettingRow *row) { return DPSiteSettingLabel(row.value == DPSiteSettingDefault ? row.fallback : row.value); }
NSColor *DPSitePanelThemeColor(NSWindow *window) { return NSColor.brownColor; }
NSArray<DPSiteSettingRow *> *DPSiteSettingRowsFor(NSIndexSet *changed, BOOL hasVideo, DPSiteSetting (^value)(NSInteger type)) {
    NSMutableArray *rows = [NSMutableArray array];
    for (NSArray *spec in gRowSpec) {
        DPSiteSettingRow *row = [DPSiteSettingRow new];
        row.type = [spec[0] integerValue];
        row.title = spec[1];
        row.symbol = spec[2];
        row.value = value(row.type);
        row.fallback = spec.count > 3 ? (DPSiteSetting)[spec[3] integerValue] : DPSiteSettingDefault;
        row.choices = spec.count > 4 ? @[@(DPSiteSettingAllow), @(DPSiteSettingBlock)] : @[@(DPSiteSettingAllow), @(DPSiteSettingBlock), @(DPSiteSettingAsk)];
        [rows addObject:row];
    }
    return rows;
}

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { fprintf(stderr, "FAIL: %s\n", msg); failures++; } } while (0)

static void collect(NSView *view, NSMutableArray *rows) {
    if ([view isKindOfClass:DPSiteSettingRowView.class]) [rows addObject:view];
    for (NSView *sub in view.subviews) collect(sub, rows);
}

// The glyph's drawn shape, in the circle's coordinates, as it is: its alignment rect offset by its frame.
static NSRect Shape(DPSiteSettingRowView *row) {
    NSRect shape = row.glyph.image.alignmentRect;
    return NSOffsetRect(shape, NSMinX(row.glyph.frame), NSMinY(row.glyph.frame));
}
static BOOL Centred(DPSiteSettingRowView *row) {
    NSRect shape = Shape(row);
    return row.glyph.superview == row.circle && !row.circle.isFlipped && fabs(NSMidX(shape) - 13) <= 0.5 && fabs(NSMidY(shape) - 13) <= 0.5;
}

static void choose(DPSiteSettingRowView *row, NSString *title) {
    for (NSMenuItem *item in [row choiceMenu].itemArray)
        if ([item.title isEqualToString:title]) { [NSApp sendAction:item.action to:item.target from:item]; return; }
    CHECK(NO, "menu item not found");
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPFakeContext *ctx = [DPFakeContext new];
        gOrigin = [NSURL URLWithString:@"https://example.com"];
        gTable = [@{@10: @(DPSiteSettingAllow), @20: @(DPSiteSettingBlock)} mutableCopy];

        gRowSpec = @[];
        CHECK(DPSitePanelSettings(ctx) == nil, "nil for no rows");

        gRowSpec = @[@[@10, @"Camera", @"video"], @[@20, @"Location", @"location"]];
        NSView *view = DPSitePanelSettings(ctx);
        CHECK(view != nil, "view built");
        NSMutableArray<DPSiteSettingRowView *> *rows = [NSMutableArray array];
        collect(view, rows);
        CHECK(rows.count == 2, "row count");
        CHECK([rows[0].row.title isEqualToString:@"Camera"] && [rows[1].row.title isEqualToString:@"Location"], "row order");
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Allowed"], "first subtitle");
        CHECK([rows[1].subtitle.stringValue isEqualToString:@"Blocked"], "second subtitle");
        CHECK(NSWidth(rows[0].frame) == 216 && NSHeight(rows[0].frame) == 40 && NSMinY(rows[1].frame) == NSMaxY(rows[0].frame) + 2, "row size");
        CHECK(NSWidth(view.frame) == 216 && NSHeight(view.frame) == 28 + 40 + 2 + 40, "the section is its header and rows");
        CHECK([rows[0].accessibilityLabel isEqualToString:@"Camera, Allowed"], "accessibility label");

        // Every row's glyph: its drawn shape centred in the circle, and the same share of it.
        NSArray *symbols = @[ @"video.fill", @"mic.fill", @"location.fill", @"bell.fill", @"macwindow.on.rectangle", @"speaker.wave.2.fill", @"pip.fill",
                              @"doc.on.clipboard.fill", @"arrow.down.circle.fill", @"curlybraces", @"photo.fill", @"hammer.fill", @"video", @"location" ];
        NSMutableArray *spec = [NSMutableArray array];
        for (NSUInteger i = 0; i < symbols.count; i++) [spec addObject:@[ @(100 + i), symbols[i], symbols[i] ]];
        gRowSpec = spec;
        NSMutableArray<DPSiteSettingRowView *> *all = [NSMutableArray array];
        collect(DPSitePanelSettings(ctx), all);
        CHECK(all.count == symbols.count, "a row per symbol");
        // The alignment rect's height is the cap-height band, which scales with the point size alone: 12.5 pt's, for every row.
        NSImage *capRef = [[NSImage imageWithSystemSymbolName:@"circle" accessibilityDescription:nil]
                              imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:12.5 weight:NSFontWeightSemibold]];
        for (DPSiteSettingRowView *row in all) {
            if (!Centred(row)) fprintf(stderr, "  %s: shape %s\n", row.row.symbol.UTF8String, NSStringFromRect(Shape(row)).UTF8String);
            CHECK(Centred(row), "the glyph's alignment rect is centred in the circle");
            CHECK(fabs(NSHeight(Shape(row)) - NSHeight(capRef.alignmentRect)) < 0.01, "every row's glyph at 12.5 pt, 48% of the circle");
        }
        gRowSpec = @[@[@10, @"Camera", @"video"], @[@20, @"Location", @"location"]];

        NSArray *titles = [[rows[0] choiceMenu].itemArray valueForKey:@"title"];
        CHECK([titles isEqualToArray:(@[@"Allow", @"Block", @"Ask", @"", @"Reset"])], "menu titles");
        CHECK([rows[0] choiceMenu].itemArray[0].state == NSControlStateValueOn, "current value checked");
        CHECK([rows[0] choiceMenu].itemArray[1].state == NSControlStateValueOff, "other not checked");

        choose(rows[0], @"Block");
        CHECK(gSetType == 10 && gSetValue == DPSiteSettingBlock, "Block sent");
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Blocked"], "subtitle updated");
        CHECK([rows[0].accessibilityLabel isEqualToString:@"Camera, Blocked"], "accessibility updated");

        choose(rows[1], @"Reset");
        CHECK(gSetType == 20 && gSetValue == DPSiteSettingDefault, "Reset sends Default");
        CHECK([rows[1].subtitle.stringValue isEqualToString:@"Default"], "reset subtitle");

        gSetResult = NO;
        choose(rows[0], @"Ask");
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Blocked"], "failure leaves subtitle");
        gSetResult = YES;

        gRowSpec = @[@[@29, @"Automatic Picture-in-Picture", @"pip.fill", @(DPSiteSettingAllow)]];
        rows = [NSMutableArray array];
        collect(DPSitePanelSettings(ctx), rows);
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Allowed"], "a Default value shows its fallback");
        choose(rows[0], @"Block");
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Blocked"], "a set value shows itself");
        choose(rows[0], @"Reset");
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Allowed"], "reset goes back to the fallback");

        // An Allow/Block-only setting is a plain toggle: a click flips it, no menu.
        gRowSpec = @[@[@29, @"Automatic Picture-in-Picture", @"pip.fill", @(DPSiteSettingAllow), @"toggle"]];
        rows = [NSMutableArray array];
        collect(DPSitePanelSettings(ctx), rows);
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Enabled"], "a toggle shows Enabled for its allowed default");
        [rows[0] mouseDown:[NSEvent new]];
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Disabled"] && rows[0].row.value == DPSiteSettingBlock, "a click turns a toggle off");
        [rows[0] mouseDown:[NSEvent new]];
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Enabled"] && rows[0].row.value == DPSiteSettingAllow, "a second click turns it back on");
        [rows[0] activate];
        CHECK(rows[0].row.value == DPSiteSettingBlock, "Return on the highlighted toggle flips it as a click does");

        gOrigin = nil;
        CHECK(DPSitePanelSettings(ctx) == nil, "nil origin");
    }
    if (failures) return 1;
    puts("site-panel-settings: ok");
    return 0;
}
