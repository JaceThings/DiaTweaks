// The whole card with its real grid and rows: the size rules, the scroll regions, and the keyboard.
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SitePanelCard.h"
#import "Patches/HideToolbar/HideToolbar.h"

void DPShowCopyToast(NSView *pane, NSString *message) {}
void DPSidebarFieldCopyLink(NSWindow *window) {}
void DPSidebarPinnedRefresh(NSWindow *window) {}
NSString *DPSiteSettingRowLabel(DPSiteSettingRow *row) { return DPSiteSettingLabel(row.value); }
NSMenuItem *DPMenuItem(NSString *title, void (^action)(void)) { return [NSMenuItem new]; }
NSInteger DPContentSettingType(NSString *name) { return 0; }
DPSiteSetting DPGetSiteSetting(DPSiteContext *ctx, NSInteger type) { return DPSiteSettingAllow; }
BOOL DPSetSiteSetting(DPSiteContext *ctx, NSInteger type, DPSiteSetting value) { return YES; }
NSIndexSet *DPChangedSiteSettings(DPSiteContext *ctx) { return [NSIndexSet indexSet]; }
NSString *DPSiteSettingLabel(DPSiteSetting value) { return @"Allowed"; }
@implementation DPSiteSettingRow
@end
static NSInteger gRows = 2;
NSArray<DPSiteSettingRow *> *DPSiteSettingRowsFor(NSIndexSet *changed, BOOL hasVideo, DPSiteSetting (^value)(NSInteger type)) {
    NSMutableArray *rows = [NSMutableArray array];
    for (NSInteger i = 0; i < gRows; i++) {
        DPSiteSettingRow *row = [DPSiteSettingRow new];
        row.title = i ? @"Microphone" : @"Camera"; row.symbol = @"video"; row.value = DPSiteSettingAllow; row.choices = @[ @1, @2 ];
        [rows addObject:row];
    }
    return rows;
}

@interface FakeInfo : NSObject
@property NSString *name, *id;
@property BOOL enabled, hasAction;
@end
@implementation FakeInfo
@end
@interface FakeExtensions : NSObject
@property NSArray *list;
- (NSArray *)listExtensions;
@end
@implementation FakeExtensions
- (NSArray *)listExtensions { return self.list; }
@end
@interface FakeContext : NSObject
@property FakeExtensions *extensions;
@end
@implementation FakeContext
@end
@interface FakeBrowser : NSObject
@property FakeContext *context;
@end
@implementation FakeBrowser
@end
@interface FakeWeb : NSObject
@end
@implementation FakeWeb
- (void)captureViewport:(void (^)(NSImage *))done {}
@end

static FakeBrowser *gBrowser;
@implementation DPSiteContext {
    NSWindow *__weak _w;
}
+ (instancetype)contextForWindow:(NSWindow *)window { DPSiteContext *c = [self new]; c->_w = window; return c; }
- (NSWindow *)window { return _w; }
- (id)browser { return gBrowser; }
- (id)webContents { return [FakeWeb new]; }
static BOOL gNoPage;
- (NSURL *)url { return gNoPage ? nil : [NSURL URLWithString:@"https://example.com/a"]; }
- (NSURL *)origin { return [NSURL URLWithString:@"https://example.com"]; }
- (BOOL)hasVideo { return NO; }
- (NSInteger)security { return 1; }
- (NSString *)title { return @"Example"; }
- (NSImage *)favicon { return nil; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static void Extensions(NSInteger count) {
    NSMutableArray *infos = [NSMutableArray array];
    for (NSInteger i = 0; i < count; i++) {
        FakeInfo *info = [FakeInfo new];
        info.name = [NSString stringWithFormat:@"Ext %ld", (long)i]; info.id = [NSString stringWithFormat:@"id%ld", (long)i]; info.enabled = YES; info.hasAction = YES;
        [infos addObject:info];
    }
    gBrowser.context.extensions.list = infos;
}

static NSRect gVisible;
static NSRect Visible(NSWindow *window) { return gVisible; }
static BOOL NoMotion(void) { return YES; }
static void Drain(void) { @autoreleasepool { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; } }
static NSEvent *Key(unsigned short code) {
    return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil
                          characters:@" " charactersIgnoringModifiers:@" " isARepeat:NO keyCode:code];
}
static int Highlighted(NSView *card) {
    int count = 0;
    for (NSView *item in DPSitePanelItems(card)) count += [(id)item hovered];
    return count;
}
static DPSitePanelCard *Open(NSView *anchor) { DPShowSitePanel(anchor); return (DPSitePanelCard *)DPSitePanelCardView(); }
static CGFloat TopOf(DPSitePanelCard *card) { return NSMaxY(card.actions.frame) + 10; }
static CGFloat Content(DPSitePanelCard *card) { return NSHeight(card.body.documentView.frame); }

static void CheckSizes(NSView *anchor) {
    gVisible = NSMakeRect(0, 0, 1440, 1000);
    Extensions(9);
    DPSitePanelCard *card = Open(anchor);
    NSArray<NSView *> *sections = card.body.documentView.subviews;
    CHECK(NSWidth(card.frame) == 236 && sections.count == 2, "236 wide: extensions and settings under the action row");
    CHECK(card.header.superview == card && card.actions.superview == card && NSMinY(card.body.frame) == TopOf(card), "the header and actions stay fixed over the body");
    CGFloat y = 0;
    for (NSView *s in sections) {
        CHECK(NSMinX(s.frame) == 10 && NSWidth(s.frame) == 216 && fabs(NSMinY(s.frame) - y) < 0.01, "sections 10pt in, 216 wide, 4pt apart");
        y = NSMaxY(s.frame) + 4;
    }
    CHECK(fabs(Content(card) - (y - 4 + 10)) < 0.01 && NSHeight(card.frame) == ceil(TopOf(card) + Content(card)), "the card is its parts, 10pt under the last");

    Extensions(0), gNoPage = YES;  // A new tab: no host row and no settings.
    card = Open(anchor);
    CHECK(NSHeight(card.frame) == 180 && Content(card) < 180 - TopOf(card), "few parts: 180pt tall");
    CHECK(NSMinY([card convertRect:card.body.documentView.subviews[0].frame fromView:card.body.documentView]) == TopOf(card), "the spare space at the bottom");
    CHECK(card.body.documentView.subviews.count == 1, "a new tab has no settings");

    gNoPage = NO;
    for (NSNumber *count in @[ @0, @1, @3, @12, @40 ]) {
        Extensions(count.integerValue);
        card = Open(anchor);
        CHECK(NSHeight(card.frame) >= 180 && NSHeight(card.frame) <= 520, "between 180 and 520");
        CHECK(NSHeight(card.frame) == ceil(MIN(MAX(TopOf(card) + Content(card), 180), 520)), "its parts, kept to 180…520");
    }

    // A short screen: min(520, 300 − 16); the body scrolls, the header and actions don't.
    gVisible = NSMakeRect(0, 0, 1440, 300);
    Extensions(40);
    card = Open(anchor);
    CHECK(NSHeight(card.frame) == 284, "a short screen caps the card at its visible height − 16");
    CHECK(NSHeight(card.body.frame) == 284 - TopOf(card) && Content(card) > NSHeight(card.body.frame), "the body scrolls under the fixed top");
    CHECK(card.body.hasVerticalScroller && card.body.verticalScrollElasticity != NSScrollElasticityNone, "with a scroller");
    gVisible = NSMakeRect(0, 0, 1440, 1000);
    DPCloseSitePanel();
}

// Up/down and left/right move one highlight through "…", the actions, the tiles and the rows; Return does what a click does.
static void CheckKeys(NSView *anchor) {
    Extensions(40);
    DPSitePanelCard *card = Open(anchor);
    Drain();  // Armed.
    NSArray<NSView *> *items = DPSitePanelItems(card);
    CHECK(items.count == 4 + 41 + 2, "three actions and …, 41 tiles and two rows are reachable");
    CHECK([items[0].accessibilityLabel isEqual:@"Share"] && [items[3].identifier isEqual:@"DPSiteMore"], "reading order: the actions, … last");
    for (int i = 0; i < 4; i++) CHECK(fabs(NSMinX(items[i].frame) - NSMinX(items[4 + i].frame)) < 0.01 && NSWidth(items[i].frame) == 48, "the actions sit on the tile columns");
    CHECK(Highlighted(card) == 0, "nothing is highlighted at first");
    DPSitePanelEvent(Key(125));
    CHECK(DPSitePanelHighlighted(card) == items[0] && Highlighted(card) == 1, "down reaches Share");
    DPSitePanelEvent(Key(124));
    CHECK(DPSitePanelHighlighted(card) == items[1], "right moves along the action row");
    DPSitePanelEvent(Key(123));
    CHECK(DPSitePanelHighlighted(card) == items[0], "left moves back");
    NSClipView *grid = nil;
    for (NSView *v = items[44]; v; v = v.superview) if ([v isKindOfClass:NSClipView.class]) { grid = (NSClipView *)v; break; }
    CHECK(grid && NSMinY(grid.bounds) == 0, "the grid starts at its top");
    DPSitePanelMove(card, 44);
    CHECK(DPSitePanelHighlighted(card) == items[44] && NSMinY(grid.bounds) > 0, "a tile out of sight scrolls into view");
    DPSitePanelEvent(Key(125));
    DPSiteSettingRowView *row = (DPSiteSettingRowView *)DPSitePanelHighlighted(card);
    CHECK([row isKindOfClass:DPSiteSettingRowView.class], "down past the grid reaches the settings rows");
    CHECK(DPSitePanelEvent(Key(36)) == nil && row.row.value == DPSiteSettingBlock, "Return flips the highlighted on/off setting");
    for (int i = 0; i < 10; i++) DPSitePanelEvent(Key(125));
    CHECK(DPSitePanelHighlighted(card) == items.lastObject, "down stops at the last row");
    NSEvent *typed = Key(0);
    CHECK(DPSitePanelEvent(typed) == typed, "other keys reach the page");
    // The pointer takes the one highlight; a tile scrolled out under the action row doesn't.
    NSPoint over = [items[2] convertPoint:NSMakePoint(NSMidX(items[2].bounds), NSMidY(items[2].bounds)) toView:nil];
    [card mouseMoved:[NSEvent mouseEventWithType:NSEventTypeMouseMoved location:over modifierFlags:0 timestamp:0 windowNumber:0 context:nil eventNumber:0 clickCount:0 pressure:0]];
    CHECK(DPSitePanelHighlighted(card) == items[2] && Highlighted(card) == 1, "the pointer takes the one highlight");
    // Over one grid tile, only that tile: a tile that doesn't clip reports a visibleRect past its bounds, out to the whole grid.
    for (NSNumber *index in @[ @4, @24, @44 ]) {  // The last one scrolled into view.
        NSUInteger i = index.unsignedIntegerValue;
        [items[i] scrollRectToVisible:items[i].bounds];
        NSPoint at = [items[i] convertPoint:NSMakePoint(NSMidX(items[i].bounds), NSMidY(items[i].bounds)) toView:nil];
        [card mouseMoved:[NSEvent mouseEventWithType:NSEventTypeMouseMoved location:at modifierFlags:0 timestamp:0 windowNumber:0 context:nil eventNumber:0 clickCount:0 pressure:0]];
        CHECK(DPSitePanelHighlighted(card) == items[i] && Highlighted(card) == 1, "the pointer over a grid tile highlights only that tile");
        CHECK(NSContainsRect(items[i].bounds, DPSitePanelHoverRect(items[i])), "a tile's hover rect stays within its bounds");
    }
    for (NSView *item in items) [(id)item setHovered:item == items[2]];
    DPSitePanelMove(card, 2);
    CHECK(DPSitePanelEvent(Key(76)) == nil && DPSitePanelCardView() == nil, "Enter on a tile runs it and closes the panel");
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPSitePanelReduceMotion = NoMotion;
        DPSitePanelVisibleFrame = Visible;
        gBrowser = [FakeBrowser new];
        gBrowser.context = [FakeContext new];
        gBrowser.context.extensions = [FakeExtensions new];
    }
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 700) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    window.releasedWhenClosed = NO;
    NSView *anchor = [[NSView alloc] initWithFrame:NSMakeRect(10, 660, 20, 20)];
    [window.contentView addSubview:anchor];
    @autoreleasepool { CheckSizes(anchor); }
    Drain();
    @autoreleasepool { CheckKeys(anchor); }
    Drain();

    __weak NSView *closed;
    @autoreleasepool {
        NSView *closing = closed = Open(anchor);
        DPCloseSitePanel();
        DPCloseSitePanel();  // A second close is harmless.
        CHECK(DPSitePanelCardView() == nil && closing.superview == nil, "close clears the card from the window");
    }
    Drain();
    CHECK(closed == nil, "a closed card is deallocated");

    __weak NSView *shown[3];
    @autoreleasepool {
        for (int i = 0; i < 3; i++) shown[i] = Open(anchor);
    }
    Drain();
    int live = 0;
    for (int i = 0; i < 3; i++) live += shown[i] != nil;
    @autoreleasepool {
        CHECK(live == 1 && shown[2] == DPSitePanelCardView(), "three shows leave one live card");
        CHECK(window.childWindows.count == 1, "and one child window");
        DPCloseSitePanel();
    }
    Drain();
    CHECK(shown[2] == nil && window.childWindows.count == 0, "the last card and its window go on close");

    if (failures) { printf("%d failure(s)\n", failures); return 1; }
    printf("site-panel-layout: ok\n");
    return 0;
}
