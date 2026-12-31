#import "Patches/CommandBarProfiles/CommandBarProfiles.h"
#import <objc/message.h>
#import "runloop.h"

static int failures;
static void expect(BOOL ok, NSString *what) {
    if (!ok) printf("FAIL: %s\n", what.UTF8String), failures++;
}

char DPOverlayKey;
static int cancels;
@implementation DPCommandBarOverlay
- (NSView *)viewUnder:(NSPoint)point { return nil; }
@end
void DPCancelCommandBar(DPCommandBarOverlay *overlay) { cancels++; }

@interface FakeProfile : NSObject
@property NSString *name;
@property NSNumber *orderedIndex;
@property NSMutableArray *appleScriptTabs;
@property int focused;
@end
@implementation FakeProfile
- (void)focus:(id)command { self.focused++; }
@end

@interface FakeTab : NSObject
@property NSString *tabId, *URL;
@property __weak id movedTo;
@end
@implementation FakeTab
- (void)moveToProfile:(NSScriptCommand *)command {
    id to = command.evaluatedArguments[@"destination"];
    [command suspendExecution];
    dispatch_async(dispatch_get_main_queue(), ^{
        self.movedTo = to;
        [command resumeExecutionWithResult:nil];
    });
}
@end

@interface FakeWindow : NSObject
@property NSString *windowId;
@property NSArray *appleScriptProfiles;
@property id activeProfile, activeTab;
@end
@implementation FakeWindow
@end

@interface FakeDelegate : NSObject <NSApplicationDelegate>
@property NSArray *appleScriptWindows;
@end
@implementation FakeDelegate
@end

@interface FakeMatch : NSObject
@property NSString *contents, *matchType, *providerType;
@property int relevance;
@end
@implementation FakeMatch
@end

@interface ArcAutocompleteMatch : NSObject
@end
@implementation ArcAutocompleteMatch
@end

@interface FakeResult : NSObject
@property NSArray *combinedMatches;
@property NSDictionary *perProviderMatches;
@end
@implementation FakeResult
- (instancetype)init:(NSArray *)combined perProviderMatches:(NSDictionary *)providers {
    if ((self = [super init])) _combinedMatches = combined, _perProviderMatches = providers;
    return self;
}
@end

static NSArray<NSString *> *titles(NSArray *rows) { return [rows valueForKey:@"title"]; }

static NSView *made(const char *name, Class base, NSRect frame) {
    Class cls = objc_getClass(name);
    if (!cls) objc_registerClassPair(cls = objc_allocateClassPair(base, name, 0));
    return [[cls alloc] initWithFrame:frame];
}

static NSEvent *key(NSWindow *window, unsigned short code, NSString *text) {
    return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:window.windowNumber
                             context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:code];
}

@interface Rows : NSObject <NSTableViewDataSource, NSTableViewDelegate>
@property NSArray<NSArray<NSString *> *> *shown;
@end
@implementation Rows
- (NSInteger)numberOfRowsInTableView:(NSTableView *)table { return self.shown.count; }
- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    NSView *cell = made(DPDiaSuggestionCell, NSView.class, NSMakeRect(0, 0, 300, 20));
    for (NSString *text in self.shown[row]) [cell addSubview:[NSTextField labelWithString:text]];
    return cell;
}
@end

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];

        expect(DPProfileNameMatches(@"Work", @"wo") && DPProfileNameMatches(@"Client Work", @"WORK"), @"the start of any word matches");
        expect(DPProfileNameMatches(@"École", @"eco"), @"accents don't matter");
        expect(!DPProfileNameMatches(@"Homework", @"work") && !DPProfileNameMatches(@"Work", @"works"), @"the middle of a word doesn't match");
        expect(!DPProfileNameMatches(@"Work", @"w") && DPProfileNameMatches(@"W", @"w"), @"one letter only matches a one-letter name");

        FakeTab *tab = [FakeTab new], *blank = [FakeTab new];
        tab.tabId = @"page", tab.URL = @"https://example.com/";
        blank.tabId = @"blank", blank.URL = @"chrome://newtab/";
        NSMutableArray<FakeProfile *> *profiles = [NSMutableArray array];
        for (NSString *name in @[ @"Personal", @"Work", @"Work Travel" ]) {
            FakeProfile *profile = [FakeProfile new];
            profile.name = name;
            profile.orderedIndex = @(profiles.count + 1);
            profile.appleScriptTabs = [NSMutableArray array];
            [profiles addObject:profile];
        }
        [profiles[0].appleScriptTabs addObjectsFromArray:@[ tab, blank ]];

        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 400, 300) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        window.releasedWhenClosed = NO;
        window.identifier = @"window";
        FakeWindow *script = [FakeWindow new];
        script.windowId = @"window", script.appleScriptProfiles = profiles, script.activeProfile = profiles[0], script.activeTab = tab;
        FakeDelegate *delegate = [FakeDelegate new];
        delegate.appleScriptWindows = @[ script ];
        NSApp.delegate = delegate;

        NSArray *both = @[ @"Switch to Work", @"Switch to Work Travel", @"Move tab to Work", @"Move tab to Work Travel" ];
        expect([titles(DPProfileRows(window, @" work ")) isEqual:both], @"typing a name offers to switch, then to move the tab");
        expect(!DPProfileRows(window, @"personal").count, @"the profile you're on isn't offered");
        expect(!DPProfileRows(window, @"").count && !DPProfileRows(window, @"weather").count, @"other searches get no rows");
        script.activeTab = blank;
        expect(DPProfileRows(window, @"travel").count == 1, @"a new tab page isn't offered to move");
        DPCommandBarOverlay *overlay = [DPCommandBarOverlay new];
        overlay.openedTab = blank, overlay.returnTab = tab;
        DPSet(window, &DPOverlayKey, overlay);
        expect([[DPProfileRows(window, @"travel").lastObject moves] isEqual:@"page"], @"with ⌘T's bar the tab behind it moves");
        DPSet(window, &DPOverlayKey, nil);
        script.activeTab = tab;

        NSView *bar = made(DPDiaCommandBar, NSView.class, NSMakeRect(0, 0, 400, 200));
        NSTextView *text = [[NSTextView alloc] initWithFrame:NSMakeRect(0, 150, 400, 30)];
        [bar addSubview:text];
        [window.contentView addSubview:bar];
        text.string = @"work";
        expect(DPProfileBar(window, @"wor") == bar && !DPProfileBar(window, @"home"), @"the bar is the one with the typed text in it");
        bar.hidden = YES;
        expect(!DPProfileBar(window, @"work"), @"a hidden bar isn't used");
        bar.hidden = NO;

        FakeMatch *first = [FakeMatch new], *second = [FakeMatch new];
        first.relevance = 900, second.relevance = 800;
        FakeResult *dia = [[FakeResult alloc] init:@[ first, second ] perProviderMatches:@{ @"Search" : @[ first, second ] }];
        NSArray *rows = DPProfileRows(window, @"work");
        FakeResult *whole = DPProfileResult(dia, rows, @"Work"), *part = DPProfileResult(dia, rows, @"wor");
        expect([[whole.combinedMatches[0] description] isEqual:@"Switch to Work"] && whole.combinedMatches[4] == first, @"a whole name puts switching first");
        expect(part.combinedMatches[0] == first && [[part.combinedMatches[1] description] isEqual:@"Switch to Work"] && part.combinedMatches.lastObject == second,
               @"part of a name leaves the first result where it is");
        expect(part.perProviderMatches[@"Search"] && [part.perProviderMatches[@"Bookmark"] count] == 4, @"Dia's own providers are kept");
        NSSet *addresses = [NSSet setWithArray:[part.perProviderMatches[@"Bookmark"] valueForKey:@"destinationUrlSpec"]];
        expect(addresses.count == 4, @"no two rows share an address, or Dia would drop one");
        FakeMatch *before = [FakeMatch new], *exact = [FakeMatch new];
        before.contents = @"workday", before.matchType = @"search-history", before.providerType = @"Search";
        exact.contents = @"work", exact.matchType = @"search-suggest", exact.providerType = @"Search";
        dia = [[FakeResult alloc] init:@[ before, exact, second ] perProviderMatches:@{}];
        whole = DPProfileResult(dia, rows, @"work"), part = DPProfileResult(dia, rows, @"wor");
        expect(whole.combinedMatches.count == 5 && whole.combinedMatches.lastObject == second, @"searches Dia would lift above a whole name are left out");
        expect(part.combinedMatches.count == 7, @"part of a name leaves every search in");
        expect(DPProfileResult(dia, @[], @"work") == dia, @"without rows the result isn't touched");

        NSTableView *table = (NSTableView *)made(DPDiaSuggestionsTable, NSTableView.class, NSMakeRect(0, 0, 400, 140));
        [table addTableColumn:[[NSTableColumn alloc] initWithIdentifier:@"row"]];
        Rows *source = [Rows new];
        source.shown = @[ @[ @"work", @"— Google" ], @[ @"Switch to Work", @"— profile" ], @[ @"Switch to Work", @"— example.com" ], @[ @"Move tab to Work Travel", @"— profile" ] ];
        table.dataSource = source, table.delegate = source;
        [bar addSubview:table];
        [window makeFirstResponder:text];
        text.string = @"work";
        [table reloadData];
        [table layoutSubtreeIfNeeded];
        DPSet(bar, &DPCommandBarProfiles, rows);
        DPWatchProfilePicks(YES);

        void (^pressReturn)(NSInteger) = ^(NSInteger row) {
            [table selectRowIndexes:[NSIndexSet indexSetWithIndex:row] byExtendingSelection:NO];
            [table rowViewAtRow:row makeIfNecessary:YES];
            [table viewAtColumn:0 row:row makeIfNecessary:YES];
            [NSApp sendEvent:key(window, 36, @"\r")];
            DPDrainMainQueue(0.05);
        };
        pressReturn(0);
        pressReturn(2);
        expect(!profiles[1].focused && !tab.movedTo, @"Return on Dia's own rows, even one titled like ours, is left to Dia");
        text.string = @"work";
        pressReturn(1);
        expect(profiles[1].focused == 1 && !tab.movedTo, @"Return on Switch to Work switches once");
        text.string = @"work";
        pressReturn(3);
        expect(tab.movedTo == profiles[2] && !profiles[2].focused, @"Return on Move tab moves it and stays put");
        DPWatchProfilePicks(NO);
        pressReturn(1);
        expect(profiles[1].focused == 1, @"with the tweak off nothing is watched");
        [window close];
    }
    if (failures) return 1;
    puts("PASS: a profile's name offers to switch to it and move the tab there");
    return 0;
}
