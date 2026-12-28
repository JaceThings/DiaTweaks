#import <AppKit/AppKit.h>
#import <objc/message.h>
#import "Patches/LittleDia/LittleDia.h"
#import "Patches/LittleDia/Suggestions.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import "runloop.h"

DPPatch DPLittleDia, DPLittleDiaFollowRules, DPLittleDiaRemember, DPLittleDiaRememberPosition;
void DPClearLittleDiaPendingGeometry(void) {}
BOOL DPLittleDiaWindowIsMediaFullScreen(NSWindow *window) { return NO; }
BOOL DPLittleDiaAnyMediaFullScreen(void) { return NO; }
void DPExitLittleDiaWindowMediaFullScreen(NSWindow *window, BOOL tellWebContents) {}

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";
static BOOL gIsLittle = YES, gPromoted = NO, gPromotePending = NO, gClosed = NO, gSafetyReady = YES, gMedia = NO, gDownload = NO;
static id gPage;

BOOL DPIsLittleDiaWindow(NSWindow *window) { return window && gIsLittle; }
BOOL DPLittleDiaWindowIsPromoted(NSWindow *window) { return gPromoted; }
BOOL DPLittleDiaWindowIsPromotionPending(NSWindow *window) { return gPromotePending; }
BOOL DPLittleDiaWindowIsClosed(NSWindow *window) { return gClosed; }
id DPLittleDiaPage(NSWindow *window) { return gPage; }
BOOL DPLittleDiaSafetyHooksReady(void) { return gSafetyReady; }
BOOL DPLittleDiaPageHasActiveMedia(id page) { return gMedia; }
BOOL DPLittleDiaPageHasActiveDownload(id page) { return gDownload; }
NSURL *DPAddressURL(NSString *typed) {
    NSString *text = [typed stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!text.length || [text rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound) return nil;
    return [text containsString:@"."] ? [NSURL URLWithString:[@"https://" stringByAppendingString:text]] : nil;
}

NSURL *DPLittleDiaSearchURLForBrowser(NSString *text, id browser) {
    NSString *q = [text stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet];
    return [NSURL URLWithString:[@"https://kagi.com/search?q=" stringByAppendingString:q ?: @""]];
}

#import "Patches/LittleDia/Options.m"
#import "Patches/LittleDia/Suggestions.m"

#pragma mark - Fakes for Suggestions

@interface FakeMatch : NSObject
@property (nonatomic, copy) NSString *destinationUrlSpec;
@property (nonatomic, copy) NSString *contents;
@property (nonatomic, copy) NSString *descText;
@property (nonatomic, copy) NSString *inlineAutocompleteText;
@property (nonatomic, copy) NSString *fillIntoEdit;
@property (nonatomic, copy) NSString *matchType;
@property (nonatomic) BOOL allowedToBeDefaultMatch;
@property (nonatomic) BOOL deletable;
@end
@implementation FakeMatch
- (NSString *)description { return self.descText ?: [super description]; }
@end

@interface FakeResult : NSObject
@property (nonatomic, copy) NSArray *combinedMatches;
@end
@implementation FakeResult
@end

@interface FakeACBrowser : NSObject
@property (nonatomic) BOOL lastPreventInline;
@property (nonatomic, copy) void (^lastCompletion)(id, BOOL);
@property (nonatomic, strong) NSMutableArray *deletedMatches;
@property (nonatomic) NSUInteger iconRequests;
@end
@implementation FakeACBrowser
- (instancetype)init {
    if ((self = [super init])) _deletedMatches = [NSMutableArray array];
    return self;
}
- (BOOL)autocomplete:(NSString *)input
      cursorPosition:(int)cursorPosition
preventInlineAutocomplete:(BOOL)preventInline
          startFresh:(BOOL)startFresh
             keyword:(NSString *)keyword
               error:(NSError **)error
          completion:(void (^)(id, BOOL))completion {
    self.lastPreventInline = preventInline;
    self.lastCompletion = completion;
    return YES;
}
- (id)context { return self; }
- (void)favicon:(NSURL *)url iconTypes:(NSInteger)types sizeInPixels:(NSInteger)size fallbackToHost:(BOOL)fallback completion:(void (^)(NSImage *))done {
    self.iconRequests++;
    done([NSImage imageWithSystemSymbolName:@"globe" accessibilityDescription:nil]);
}
- (void)deleteAutocompleteMatch:(id)match {
    [self.deletedMatches addObject:match];
}
@end

#pragma mark - Fake Page & Window for Auto-Close

@interface FakeSafetyPage : NSObject
@property (nonatomic, strong) NSURL *url;
@property (nonatomic) BOOL isLoading, hadFormOrUserEdits, hasDirtyTextField, willRunUnloadEvents, freeformTextFieldActive, passwordTextFieldActive, undoableFieldActive;
@end
@implementation FakeSafetyPage
@end

@interface FakeAutoWindow : NSWindow
@property (nonatomic) BOOL fakeKey, fakeVisible;
@property (nonatomic, strong) NSWindow *fakeSheet;
@end
@implementation FakeAutoWindow
- (BOOL)isKeyWindow { return self.fakeKey; }
- (BOOL)isVisible { return self.fakeVisible; }
- (NSWindow *)attachedSheet { return self.fakeSheet; }
@end

#pragma mark - Suggestions Engine Tests

static FakeMatch *DPMakeMatch(NSString *url, NSString *contents, NSString *desc, NSString *inlineText, NSString *fill, NSString *type, BOOL def, BOOL del) {
    FakeMatch *m = [FakeMatch new];
    m.destinationUrlSpec = url; m.contents = contents; m.descText = desc;
    m.inlineAutocompleteText = inlineText; m.fillIntoEdit = fill; m.matchType = type;
    m.allowedToBeDefaultMatch = def; m.deletable = del;
    return m;
}

static void TestSuggestionsEngine(void) {
    for (NSColor *color in @[NSColor.whiteColor, NSColor.blackColor, NSColor.redColor]) {
        NSImage *icon = [NSImage imageWithSize:NSMakeSize(16, 16) flipped:NO drawingHandler:^BOOL(NSRect rect) {
            [color setFill];
            NSRectFill(NSInsetRect(rect, 3, 3));
            return YES;
        }];
        CHECK(DPAdaptiveFavicon(icon).isTemplate == ![color isEqual:NSColor.redColor] && !icon.isTemplate,
              "only monochrome glyphs adapt without modifying Chromium's image");
    }

    FakeACBrowser *browser = [FakeACBrowser new];
    NSTextField *field = [NSTextField textFieldWithString:@""];
    DPLittleDiaSuggestionsController *sc = [DPLittleDiaSuggestionsController new];
    sc.field = field;
    sc.browserProvider = ^id { return browser; };
    [sc beginSession];

    FakeMatch *yt = DPMakeMatch(@"https://www.youtube.com/", @"youtube.com", @"YouTube", @"outube.com", @"https://www.youtube.com/", nil, YES, YES);
    FakeMatch *ytDup = DPMakeMatch(@"https://youtube.com/", @"youtube.com", nil, nil, nil, nil, NO, NO);
    FakeMatch *search = DPMakeMatch(@"https://kagi.com/search?q=y", @"y", @"Search Kagi", nil, nil, @"search-suggest", NO, NO);

    field.stringValue = @"y";
    [sc textDidChange];
    FakeResult *res = [FakeResult new];
    res.combinedMatches = @[ yt, ytDup, search ];
    browser.lastCompletion(res, NO);
    browser.lastCompletion(res, YES);
    DPDrainMainQueue(0.05);
    CHECK(sc.items.count == 2, "duplicate URLs are deduplicated");
    CHECK(browser.iconRequests == 1, "unchanged results reuse the favicon across autocomplete updates");
    CHECK([sc.items.firstObject.title isEqual:@"YouTube"] && [sc.items.firstObject.subtitle isEqual:@"youtube.com"],
          "title-first matches show the page name and URL once each");
    CHECK(sc.view.selectedIndex == 0 && sc.hasInlineCompletion && [sc.inlineSuffix isEqualToString:@"outube.com"], "inline suffix applied for top default match");
    CHECK([field.stringValue isEqualToString:@"youtube.com"], "field displays typed text + inline suffix");
    NSURL *sub = [sc resolveSubmission];
    CHECK([sub.absoluteString isEqualToString:@"https://www.youtube.com/"], "typing 'y' then Return navigates straight to ranked-first youtube.com");

    FakeMatch *gh = DPMakeMatch(@"https://github.com/", @"github.com", @"GitHub", nil, nil, nil, YES, NO);
    field.stringValue = @"g";
    [sc textDidChange];
    FakeResult *ghRes = [FakeResult new];
    ghRes.combinedMatches = @[ gh ];
    browser.lastCompletion(ghRes, YES);
    DPDrainMainQueue(0.05);
    CHECK([sc.inlineSuffix isEqualToString:@"ithub.com"] && [[sc resolveSubmission].absoluteString isEqualToString:@"https://github.com/"],
          "inline completion computes host suffix dynamically with no hardcoded domains");

    void (^staleCB)(id, BOOL) = browser.lastCompletion;
    field.stringValue = @"rust";
    [sc textDidChange];
    staleCB(res, YES);
    DPDrainMainQueue(0.05);
    CHECK(!sc.hasInlineCompletion && ![sc.items.firstObject.destinationURL.host containsString:@"youtube"],
          "stale autocomplete callback from earlier requestID is discarded");

    field.stringValue = @"you";
    [sc textDidChange];
    FakeMatch *yt2 = DPMakeMatch(@"https://www.youtube.com/", @"youtube.com", @"YouTube", @"tube.com", nil, nil, YES, YES);
    FakeResult *res2 = [FakeResult new];
    res2.combinedMatches = @[ yt2, search ];
    browser.lastCompletion(res2, YES);
    DPDrainMainQueue(0.05);
    CHECK([sc.inlineSuffix isEqualToString:@"tube.com"], "inline suffix works for 'you'");

    [sc handleCommand:@selector(deleteBackward:)];
    field.stringValue = @"you";
    [sc textDidChange];
    CHECK(browser.lastPreventInline == YES, "deleteBackward suppresses inline autocomplete on next query");
    browser.lastCompletion(res2, NO);
    DPDrainMainQueue(0.05);
    CHECK(!sc.hasInlineCompletion, "inline completion stays suppressed after Backspace");

    CHECK([sc handleCommand:@selector(moveDown:)] && sc.selectedIndex == 0, "moveDown selects first suggestion");
    CHECK([sc deleteSelectedMatch] && browser.deletedMatches.count == 1, "deleting a deletable match calls deleteAutocompleteMatch:");
    browser.lastCompletion(res2, YES);
    DPDrainMainQueue(0.05);
    CHECK(sc.items.count == 1, "late results cannot restore a deleted match");
    CHECK([field.stringValue isEqual:@"y"] && [[sc resolveSubmission].absoluteString isEqual:@"https://kagi.com/search?q=y"],
          "deleting a selected match updates the field to match Return");
    CHECK([sc handleCommand:@selector(moveDown:)] && sc.selectedIndex == -1, "moveDown wraps cleanly back to user input");
    CHECK([sc handleCommand:@selector(moveUp:)] && sc.selectedIndex == 0, "moveUp wraps to last suggestion");
    CHECK([sc handleCommand:@selector(insertTab:)] && sc.selectedIndex == -1 && [field.stringValue isEqualToString:@"y"],
          "Tab accepts selected match into field without closing");

    field.stringValue = @"you";
    [sc textDidChange];
    browser.lastCompletion(res2, NO);
    DPDrainMainQueue(0.05);
    sc.view.onDelete(0);
    browser.lastCompletion(res2, YES);
    DPDrainMainQueue(0.05);
    CHECK([field.stringValue isEqual:@"you"] && !sc.hasInlineCompletion, "removing the inline match restores the typed query");

    field.stringValue = @"swift concurrency";
    [sc textDidChange];
    CHECK([[sc resolveSubmission].absoluteString isEqualToString:@"https://kagi.com/search?q=swift%20concurrency"],
          "plain text without top default match uses profile search engine");

    DPLittleDiaSuggestion *match = [DPLittleDiaSuggestion new];
    sc.view.items = @[match, match, match, match, match];
    sc.view.frame = NSMakeRect(0, 0, 480, sc.view.preferredHeight);
    [sc.view layoutSubtreeIfNeeded];
    CHECK(sc.view.scroll.contentSize.height == 4 * DPSuggestionRowHeight, "only four results occupy the viewport");
    [sc handleCommand:@selector(moveUp:)];
    CHECK(sc.selectedIndex == 4 && NSMaxY(sc.view.scroll.documentVisibleRect) == 5 * DPSuggestionRowHeight,
          "wrapping to the last result scrolls it fully into view");
    [sc endSession];
    CHECK(sc.items.count == 0 && sc.selectedIndex == -1 && !sc.hasInlineCompletion && sc.view.hidden,
          "endSession clears all suggestions, selection, inline state, and hides view");
}

#pragma mark - Auto-Close Safety Tests

static void TestAutoCloseSafety(void) {
    NSUserDefaults *defaults = DPSettingsDefaults();
    DPLittleDia.on = YES;
    [defaults removeObjectForKey:DPAutoCloseKey];
    CHECK(DPLittleDiaAutoCloseMinutes() == 0, "auto-close is off by default");

    FakeAutoWindow *w = [[FakeAutoWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 400, 300)
                                                          styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    w.fakeVisible = YES;
    w.fakeKey = NO;
    FakeSafetyPage *page = [FakeSafetyPage new];
    page.url = [NSURL URLWithString:@"https://example.com/article"];
    gPage = page;
    gIsLittle = YES; gPromoted = NO; gPromotePending = NO; gClosed = NO; gSafetyReady = YES; gMedia = NO; gDownload = NO;
    [defaults setDouble:120 forKey:DPAutoCloseKey];
    NSTimeInterval t0 = NSProcessInfo.processInfo.systemUptime;
    DPSet(w, &DPAutoCloseLastActivityKey, @(t0 - 7300));

    CHECK(DPLittleDiaWindowSafeToAutoClose(w, t0), "owned idle safe popup is eligible for auto-close");

    struct { const char *label; void (^mutate)(BOOL on); } blockers[] = {
        { "normal window",     ^(BOOL on) { gIsLittle = !on; } },
        { "promoted window",   ^(BOOL on) { gPromoted = on; } },
        { "pending promotion", ^(BOOL on) { gPromotePending = on; } },
        { "key window",        ^(BOOL on) { w.fakeKey = on; } },
        { "attached sheet",    ^(BOOL on) { w.fakeSheet = on ? [NSWindow new] : nil; } },
        { "missing hooks",     ^(BOOL on) { gSafetyReady = !on; } },
        { "active media",      ^(BOOL on) { gMedia = on; } },
        { "active download",   ^(BOOL on) { gDownload = on; } },
        { "loading page",      ^(BOOL on) { page.isLoading = on; } },
        { "form/user edits",   ^(BOOL on) { page.hadFormOrUserEdits = on; } },
        { "dirty text field",  ^(BOOL on) { page.hasDirtyTextField = on; } },
        { "beforeunload",      ^(BOOL on) { page.willRunUnloadEvents = on; } },
        { "active text field", ^(BOOL on) { page.freeformTextFieldActive = on; } },
        { "password field",    ^(BOOL on) { page.passwordTextFieldActive = on; } },
        { "undoable field",    ^(BOOL on) { page.undoableFieldActive = on; } },
    };
    CHECK(!DPLittleDiaWindowSafeToAutoClose(w, t0 - 300), "recently active window is not closed");
    for (size_t i = 0; i < sizeof(blockers) / sizeof(*blockers); i++) {
        blockers[i].mutate(YES);
        CHECK(!DPLittleDiaWindowSafeToAutoClose(w, t0), blockers[i].label);
        blockers[i].mutate(NO);
    }

    for (NSString *sensitive in @[ @"https://accounts.google.com/ServiceLogin", @"https://example.com/oauth/authorize?code=1", @"https://shop.example.com/checkout", @"https://app.example.com/signin" ]) {
        page.url = [NSURL URLWithString:sensitive];
        CHECK(!DPLittleDiaWindowSafeToAutoClose(w, t0), "sensitive auth/checkout URL blocks auto-close");
    }
    gDownload = NO;
    [defaults setDouble:120 forKey:DPAutoCloseKey];
    DPTouchLittleDiaAutoClose(w);
    dispatch_source_t t1 = DPGet(w, &DPAutoCloseTimerKey);
    CHECK(t1 != nil, "auto-close creates a reusable dispatch_source_t timer when inactive and safe");
    DPTouchLittleDiaAutoClose(w);
    DPTouchLittleDiaAutoClose(w);
    dispatch_source_t t2 = DPGet(w, &DPAutoCloseTimerKey);
    CHECK(t1 == t2, "repeated touches reuse the exact same timer without accumulating dispatch_after blocks");
    gDownload = YES;
    DPTouchLittleDiaAutoClose(w);
    CHECK(DPGet(w, &DPAutoCloseTimerKey) == nil, "active download cancels and pauses timer instead of accumulating timers");
    gDownload = NO;
    DPCancelLittleDiaAutoClose(w);
    [defaults removeObjectForKey:DPAutoCloseKey];
}

static void TestGeometryPlacementAndDefaults(void) {
    DPLittleDia.on = YES;
    NSUserDefaults *defaults = DPSettingsDefaults();
    [defaults removeObjectForKey:DPWidthKey];
    [defaults removeObjectForKey:DPHeightKey];
    [defaults removeObjectForKey:DPPlacementKey];
    [defaults removeObjectForKey:DPAutoCloseKey];
    DPResetLittleDiaSavedGeometry();
    DPLittleDiaRemember.on = NO;
    DPLittleDiaRememberPosition.on = NO;
    NSArray<NSValue *> *screens = @[
        [NSValue valueWithRect:NSMakeRect(0, 0, 1512, 982)],
        [NSValue valueWithRect:NSMakeRect(1512, 0, 1920, 1080)],
    ];
    NSArray<NSValue *> *visibles = @[
        [NSValue valueWithRect:NSMakeRect(0, 0, 1512, 949)],
        [NSValue valueWithRect:NSMakeRect(1512, 0, 1920, 1055)],
    ];
    NSPoint onLaptop = NSMakePoint(400, 400);
    NSPoint onExternal = NSMakePoint(2000, 400);

    NSRect defFrame = DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[]);
    CHECK(NSEqualRects(defFrame, NSMakeRect(1512 - 20 - 720, 949 - 20 - 500, 720, 500)),
          "default frame is 720x500 top-right with 20 pt inset");

    NSRect cascaded = DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[ [NSValue valueWithRect:defFrame] ]);
    CHECK(NSEqualRects(cascaded, NSMakeRect(NSMinX(defFrame) - 24, NSMinY(defFrame) - 24, 720, 500)),
          "second visible popup cascades down-left by 24 pt");

    struct { NSString *name; NSRect want; } placements[] = {
        { @"center",      NSMakeRect(round((1512 - 720) / 2.0), round((949 - 500) / 2.0), 720, 500) },
        { @"topLeft",     NSMakeRect(20, 949 - 20 - 500, 720, 500) },
        { @"bottomLeft",  NSMakeRect(20, 20, 720, 500) },
        { @"bottomRight", NSMakeRect(1512 - 20 - 720, 20, 720, 500) },
    };
    for (size_t i = 0; i < sizeof(placements) / sizeof(*placements); i++) {
        [DPSettingsDefaults() setObject:placements[i].name forKey:DPPlacementKey];
        CHECK(NSEqualRects(DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[]), placements[i].want),
              "placement choice honors 20 pt inset / centering inside visibleFrame");
    }
    [DPSettingsDefaults() setObject:@"topRight" forKey:DPPlacementKey];

    DPSaveLittleDiaUserSize(NSMakeSize(720, 500));
    DPSaveLittleDiaUserOrigin(NSMakePoint(100, 120));
    DPLittleDiaRemember.on = NO;
    DPLittleDiaRememberPosition.on = NO;
    NSRect resetEveryOpen = DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[]);
    CHECK(NSEqualRects(resetEveryOpen, defFrame), "with both remember toggles OFF, every open resets to configured default");

    DPLittleDiaRemember.on = YES;
    DPLittleDiaRememberPosition.on = NO;
    NSRect sizeOnly = DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[]);
    CHECK(NSEqualSizes(sizeOnly.size, NSMakeSize(720, 500)) && NSMaxX(sizeOnly) == 1512 - 20 && NSMaxY(sizeOnly) == 949 - 20,
          "Remember Size ON + Remember Position OFF uses saved size at configured default corner");

    DPLittleDiaRemember.on = NO;
    DPLittleDiaRememberPosition.on = YES;
    NSRect posOnly = DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[]);
    CHECK(NSEqualSizes(posOnly.size, NSMakeSize(720, 500)) && NSEqualPoints(posOnly.origin, NSMakePoint(100, 120)),
          "Remember Position ON + Remember Size OFF uses default size at saved origin");
    NSRect posCascaded = DPLittleDiaComputeFrame(screens, visibles, onLaptop, @[ [NSValue valueWithRect:posOnly] ]);
    CHECK(NSEqualPoints(posCascaded.origin, NSMakePoint(100 - 24, 120 - 24)),
          "simultaneous second popup cascades instead of stacking at identical remembered origin");

    DPLittleDiaRemember.on = YES;
    DPLittleDiaRememberPosition.on = YES;
    DPSaveLittleDiaUserSize(NSMakeSize(1600, 1000));
    NSRect laptopClamped = DPLittleDiaComputeFrame(@[ screens[0] ], @[ visibles[0] ], onLaptop, @[]);
    CHECK(NSWidth(laptopClamped) <= 1512 && NSHeight(laptopClamped) <= 949, "large saved size clamps to laptop visibleFrame");
    CHECK(NSEqualSizes(DPLittleDiaSavedSizeValue(), NSMakeSize(1600, 1000)), "clamping does NOT overwrite saved size preference");

    DPSaveLittleDiaUserOrigin(NSMakePoint(2200, 200));
    NSRect unplugged = DPLittleDiaComputeFrame(@[ screens[0] ], @[ visibles[0] ], onLaptop, @[]);
    CHECK(NSContainsRect(visibles[0].rectValue, unplugged), "unplugged monitor falls back safely onto active display");
    CHECK(NSEqualPoints(DPReadSavedOrigin(NULL), NSMakePoint(2200, 200)), "unplugged fallback does NOT erase saved origin");
    // Reconnecting the external display restores it cleanly.
    NSRect reconnected = DPLittleDiaComputeFrame(screens, visibles, onExternal, @[]);
    CHECK(NSEqualPoints(reconnected.origin, NSMakePoint(1512 + 1920 - 1600, 55)) || NSIntersectsRect(reconnected, visibles[1].rectValue),
          "reconnected external display honors saved monitor");

    [DPSettingsDefaults() setDouble:840 forKey:DPWidthKey];
    DPResetLittleDiaSavedGeometry();
    CHECK(!DPLittleDiaHasSavedSize() && !DPLittleDiaHasSavedOrigin(), "Reset Saved Size & Position clears saved values");
    CHECK(DPLittleDiaSize().width == 840, "Reset Saved Size & Position preserves explicit default width");

    DPSaveLittleDiaUserSize(NSMakeSize(710, 490));
    DPSaveLittleDiaUserOrigin(NSMakePoint(120, 140));
    struct { double raw, want; } acCases[] = {
        { 30, 120 }, { 60, 120 }, { 180, 360 }, { 500, 720 }, { 1000, 1440 }, { 1440, 1440 }, { 5000, 0 },
    };
    for (size_t i = 0; i < sizeof(acCases) / sizeof(*acCases); i++) {
        [DPSettingsDefaults() setDouble:acCases[i].raw forKey:DPAutoCloseKey];
        CHECK(DPLittleDiaAutoCloseMinutes() == acCases[i].want, "auto-close normalizes legacy value upward without shortening");
    }
    [DPSettingsDefaults() setDouble:45 forKey:DPAutoCloseKey];
    __attribute__((objc_precise_lifetime)) NSArray<NSView *> *rows = DPLittleDiaRows();
    DPDefaultSizeRow *sizeRow = (DPDefaultSizeRow *)rows[1];
    DPLittleDiaOptionsController *controller = [(DPResetSavedRow *)rows.lastObject controller];
    NSButton *resetDefaultSizeBtn = sizeRow.resetDefaultsButton;
    NSPopUpButton *autoPopUp = (NSPopUpButton *)DPFindView(rows[2], ^BOOL(NSView *view) {
        return [view isKindOfClass:NSPopUpButton.class];
    });
    CHECK(resetDefaultSizeBtn && resetDefaultSizeBtn.enabled, "Default Window Size reset icon enabled when custom default dimensions set");
    [resetDefaultSizeBtn performClick:nil];
    CHECK(NSEqualSizes(DPLittleDiaSize(), NSMakeSize(720, 500)), "Default Window Size reset icon restores 720x500");
    CHECK(!resetDefaultSizeBtn.enabled, "Default Window Size reset icon disables once back at built-in defaults");
    CHECK(NSEqualSizes(DPLittleDiaSavedSizeValue(), NSMakeSize(710, 490))
          && DPLittleDiaHasSavedOrigin() && NSEqualPoints(DPReadSavedOrigin(NULL), NSMakePoint(120, 140)),
          "Default Window Size reset icon does NOT clear remembered size or position");
    [controller.resetButton performClick:nil];
    CHECK(!DPLittleDiaHasSavedOrigin() && !DPLittleDiaHasSavedSize(), "reset clears both saved dimensions and placement");
    CHECK(autoPopUp && autoPopUp.numberOfItems == 5, "auto-close dropdown has exactly 5 items (Off, 2h, 6h, 12h, 24h)");
    CHECK([[autoPopUp itemTitles] isEqualToArray:(@[ @"Off", @"2 hours", @"6 hours", @"12 hours", @"24 hours" ])],
          "auto-close dropdown titles match exact required presets with no custom item");
    CHECK(autoPopUp && [autoPopUp.selectedItem.representedObject doubleValue] == 120,
          "auto-close dropdown maps legacy 45 min UP to 2 hours");
    CHECK(DPLittleDiaAutoCloseMinutes() == 120 && [DPSettingsDefaults() doubleForKey:DPAutoCloseKey] == 45,
          "rendering auto-close dropdown agrees with runtime without silently overwriting raw legacy pref");
    [DPSettingsDefaults() setDouble:0 forKey:DPAutoCloseKey];
}

int main(void) {
    @autoreleasepool {
        setenv("DIATWEAKS_DOMAIN", [NSString stringWithFormat:@"com.diapatches.little-dia-suggestions.%d", getpid()].UTF8String, 1);
        [NSApplication sharedApplication];
        TestSuggestionsEngine();
        TestAutoCloseSafety();
        TestGeometryPlacementAndDefaults();
    }
    if (failures) return 1;
    puts("PASS: Little Dia shared suggestions, safe optional auto-close, and geometry/defaults");
    return 0;
}
