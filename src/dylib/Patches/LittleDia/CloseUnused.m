#import "LittleDia.h"

extern DPPatch DPLittleDiaCloseUnused;

static NSString *const DPChoiceKey = @"littleDiaCloseUnusedAfter";
static NSString *const DPSameAsTabCleanup = @"tabCleanup", *const DPNever = @"never";
// How long Little Dia waits before trying again when the window is in use as the time runs out.
#define DPRetry 60

static char DPTokenKey;
static id gScrollMonitor;

// Dia saves Tab Cleanup in its own defaults: a switch, and the threshold as the name of a case of its enum.
// Dia saves no threshold until you pick one, and shows 12 hours until then.
static NSTimeInterval DPTabCleanupInterval(void) {
    NSUserDefaults *dia = NSUserDefaults.standardUserDefaults;
    id enabled = [dia objectForKey:@"autoCleanInactiveTabsEnabled"];
    if (![enabled respondsToSelector:@selector(boolValue)] || ![enabled boolValue]) return 0;
    NSString *threshold = [dia stringForKey:@"autoCleanInactiveTabsThreshold"] ?: @"twelveHours";
    NSDictionary<NSString *, NSNumber *> *seconds = @{
        @"twentySeconds" : @20, @"oneHour" : @3600, @"fourHours" : @14400, @"eightHours" : @28800,
        @"twelveHours" : @43200, @"twentyFourHours" : @86400, @"threeDays" : @259200, @"sevenDays" : @604800,
    };
    return threshold ? seconds[threshold].doubleValue : 0;
}

// Any other saved value is a number of seconds, so a test can set a short one with `defaults write`.
static NSTimeInterval DPCloseInterval(void) {
    NSString *choice = DPChoice(&DPLittleDiaCloseUnused);
    if ([choice isEqualToString:DPSameAsTabCleanup]) return DPTabCleanupInterval();
    return [choice isEqualToString:DPNever] ? 0 : MAX(choice.doubleValue, 0);
}

static BOOL DPCloses(NSWindow *window) { return DPLittleDia.on && DPLittleDiaCloseUnused.on && DPIsLittleDiaWindow(window); }

// Its own window, a panel over it like the address bar or Peek, a sheet, or the pointer over it all mean it's being used.
static BOOL DPInUse(NSWindow *window) {
    if (window.isKeyWindow || window.attachedSheet || (NSApp.isActive && window.isMainWindow)) return YES;
    return window.isVisible && !window.isMiniaturized && NSPointInRect(NSEvent.mouseLocation, window.frame);
}

static void DPDisarm(NSWindow *window) { DPSet(window, &DPTokenKey, nil); }

// Wall-clock time, so a Mac that slept through the deadline closes the window as it wakes.
static void DPArmAfter(NSWindow *window, NSTimeInterval interval) {
    if (!DPCloses(window) || interval <= 0) return DPDisarm(window);
    NSObject *token = [NSObject new];
    DPSet(window, &DPTokenKey, token);
    __weak NSWindow *weakWindow = window;
    __weak NSObject *weakToken = token;
    dispatch_after(dispatch_walltime(NULL, (int64_t)(interval * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSWindow *w = weakWindow;
        if (!w || !weakToken || DPGet(w, &DPTokenKey) != weakToken || !DPCloses(w)) return;
        if (DPInUse(w)) return DPArmAfter(w, MIN(interval, DPRetry));
        DPDisarm(w);
        [w performClose:nil];
    });
}

static void DPArm(NSWindow *window) {
    if (!window.isKeyWindow) DPArmAfter(window, DPCloseInterval());
}

static void DPArmAll(void) {
    for (NSWindow *window in NSApp.windows)
        if (DPIsLittleDiaWindow(window)) DPArm(window);
}

static void DPApplyCloseUnused(DPPatch *patch) {
    DPArmAll();
    // Scrolling a window without clicking it doesn't make it key, so it counts as using it too, at most once a second.
    static NSTimeInterval lastScroll;
    DPSyncMonitor(&gScrollMonitor, DPLittleDia.on && patch->on, NSEventMaskScrollWheel, ^NSEvent *(NSEvent *event) {
        if (event.timestamp - lastScroll < 1 || !DPCloses(event.window)) return event;
        lastScroll = event.timestamp;
        DPArm(event.window);
        return event;
    });
}

static void DPInstallCloseUnused(void) {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:NSWindowDidResignKeyNotification object:nil queue:nil usingBlock:^(NSNotification *note) { DPArm(note.object); }];
    [center addObserverForName:NSWindowDidBecomeKeyNotification object:nil queue:nil usingBlock:^(NSNotification *note) { DPDisarm(note.object); }];
    [center addObserverForName:NSWindowWillCloseNotification object:nil queue:nil usingBlock:^(NSNotification *note) { DPDisarm(note.object); }];
    DPApplyCloseUnused(&DPLittleDiaCloseUnused);
}

static NSString *DPTabCleanupLabel(void) {
    NSTimeInterval interval = DPTabCleanupInterval();
    if (interval <= 0) return @"Same as Tab Cleanup (Never)";
    NSDateComponentsFormatter *format = [NSDateComponentsFormatter new];
    format.unitsStyle = NSDateComponentsFormatterUnitsStyleFull;
    format.allowedUnits = NSCalendarUnitDay | NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond;
    format.maximumUnitCount = 1;
    return [NSString stringWithFormat:@"Same as Tab Cleanup (%@)", [format stringFromTimeInterval:interval].capitalizedString];
}

static NSMenu *DPCloseUnusedChoices(void) {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Close"];
    [menu addItemWithTitle:DPTabCleanupLabel() action:nil keyEquivalent:@""].representedObject = DPSameAsTabCleanup;
    [menu addItemWithTitle:@"Never" action:nil keyEquivalent:@""].representedObject = DPNever;
    [menu addItemWithTitle:@"After 5 Minutes" action:nil keyEquivalent:@""].representedObject = @"300";
    [menu addItemWithTitle:@"After 15 Minutes" action:nil keyEquivalent:@""].representedObject = @"900";
    [menu addItemWithTitle:@"After 1 Hour" action:nil keyEquivalent:@""].representedObject = @"3600";
    return menu;
}

DP_PATCH(DPLittleDiaCloseUnused) {
    .key = @"littleDiaCloseUnused",
    .defaultOn = YES,
    .order = 104,
    .title = @"Close When Unused",
    .detail = @"Closes a Little Dia window you haven’t used for a while. The time starts when you switch away from it and starts again when you come back. "
              @"Same as Tab Cleanup waits as long as Dia does before cleaning up tabs, and never closes it if Tab Cleanup is off.",
    .symbol = @"timer",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
    .choice = DPChoiceKey,
    .defaultChoice = DPSameAsTabCleanup,
    .choices = DPCloseUnusedChoices,
    .install = DPInstallCloseUnused,
    .apply = DPApplyCloseUnused,
};
