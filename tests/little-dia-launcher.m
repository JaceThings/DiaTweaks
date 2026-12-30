#import <AppKit/AppKit.h>
#import <objc/message.h>
#import "Patches/LittleDia/LittleDia.h"
#import "runloop.h"

DPPatch DPLittleDia, DPLittleDiaTabLinks, DPLittleDiaFollowRules, DPLittleDiaRemember;
BOOL DPTesting = YES;
NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";

static NSMutableArray<NSURL *> *gOpened;
static NSDictionary *gOpenedNoted;
static int gBlankOpened;
static id gBrowser;
static BOOL gShortcutRecording;
static BOOL gAppActive = YES;
static int gActivateCalls;
static int gNoteCalls;
static BOOL gNotedWhileInactive;
static NSDictionary *gFakeNotedStack;
static int gLinkArrivedCalls;
static int gRestoreCalls;
static NSWindow *gRestoredWindow;
static NSDictionary *gRestoredNoted;
static int gReturnCalls;
static pid_t gReturnedPID;
static NSWindow *gReturnedWindow;
static NSArray<NSDictionary *> *gReturnedStack;
static NSArray<NSDictionary *> *gFakeWindowStack;
static int gHideAgainCalls;
static BOOL gFakeHideAgain;

NSURL *DPAddressURL(NSString *typed) {
    NSString *text = [typed stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!text.length || [text rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound) return nil;
    return [text containsString:@"."] ? [NSURL URLWithString:[@"https://" stringByAppendingString:text]] : nil;
}

void DPOpenLinkInLittleDiaFrom(NSURL *url, NSDictionary *noted) {
    if (url) [gOpened addObject:url];
    gOpenedNoted = [noted copy];
}
void DPOpenLinkInLittleDia(NSURL *url) { DPOpenLinkInLittleDiaFrom(url, nil); }
void DPOpenBlankLittleDia(void) { gBlankOpened++; }
BOOL DPShortcutRecording(void) { return gShortcutRecording; }
NSDictionary *DPNoteStackForLink(void) {
    gNoteCalls++;
    gNotedWhileInactive = !gAppActive;
    return gFakeNotedStack ?: @{ @"stack" : @[], @"source" : @0 };
}
void DPLinkArrived(void) { gLinkArrivedCalls++; }
void DPRestoreStack(NSWindow *little, NSDictionary *noted) {
    gRestoreCalls++;
    gRestoredWindow = little;
    gRestoredNoted = [noted copy];
}
void DPReturnToSource(pid_t pid, NSWindow *little, NSArray<NSDictionary *> *stack) {
    gReturnCalls++;
    gReturnedPID = pid;
    gReturnedWindow = little;
    gReturnedStack = [stack copy];
}
NSArray<NSDictionary *> *DPWindowStack(void) { return gFakeWindowStack ?: @[]; }
BOOL DPHideAgain(void) {
    gHideAgainCalls++;
    return gFakeHideAgain;
}
id DPCommandBrowser(void) { return gBrowser; }
NSArray<NSWindow *> *DPPutAwayWindows(void) { return @[]; }
id DPBrowserOfWindow(NSWindow *window) { return nil; }
id DPMsg(id object, SEL sel) { return [object respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(object, sel) : nil; }
static BOOL gFakeOwnFS;
BOOL DPLittleDiaActiveFullScreenOnScreen(NSScreen *screen) { return gFakeOwnFS; }
NSMenuItem *DPMenuItem(NSString *title, void (^action)(void)) {
    return [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
}
void DPOnLaunch(void (^block)(void)) { block(); }
void DPOnQuit(void (^block)(void)) {}

@interface FakeEngine : NSObject
@property (nonatomic, copy) NSString *url;
@end
@implementation FakeEngine
@end

@interface FakePreferences : NSObject
@property (nonatomic, strong) FakeEngine *engine;
@end
@implementation FakePreferences
- (id)getDefaultSearchEngine { return self.engine; }
@end

@interface FakeContext : NSObject
@property (nonatomic, strong) FakePreferences *preferences;
@end
@implementation FakeContext
@end

@interface FakeBrowser : NSObject
@property (nonatomic, strong) FakeContext *context;
@end
@implementation FakeBrowser
@end

#import "Patches/LittleDia/Suggestions.m"
#import "Patches/LittleDia/Launcher.m"
#import "Patches/LittleDia/NewWindow.m"
#import "Patches/LittleDia/Profile.m"

BOOL DPIsLittleDiaWindow(NSWindow *window) { return YES; }
BOOL DPLittleDiaWindowIsClosed(NSWindow *window) { return NO; }
id DPLittleDiaPage(NSWindow *window) { return nil; }
NSString *DPLittleDiaProfileName(NSWindow *window) { return @"Personal"; }
BOOL DPPromoteDirectLittleDiaWindow(NSWindow *window) { return YES; }
void DPPromoteLittleDiaWindow(NSWindow *window) {}
void DPBeginPromoteLittleDiaWindow(NSWindow *window) {}
void DPBringBackPutAway(NSWindow *little) {}
NSString *DPLittleDiaURL(NSWindow *window) { return @"https://example.com"; }
NSView *DPMakeAddressView(NSView *title) { return [NSView new]; }
void DPRefreshAddressView(NSView *view) {}
BOOL DPIsKind(id object, const char *className) { return object && [NSStringFromClass([object class]) isEqualToString:@(className)]; }
NSView *DPFindView(NSView *root, BOOL (^match)(NSView *view)) {
    if (!root) return nil;
    if (match(root)) return root;
    for (NSView *sub in root.subviews) {
        NSView *found = DPFindView(sub, match);
        if (found) return found;
    }
    return nil;
}
NSView *DPSubview(NSView *parent, const char *name) {
    for (NSView *view in parent.subviews) if (DPIsKind(view, name)) return view;
    return nil;
}
NSArray<NSView *> *DPFindViews(const char *className) { return @[]; }
BOOL DPHasLabel(NSView *view, NSString *label) { return [view.accessibilityLabel isEqualToString:label]; }
id DPGet(id object, const void *key) { return object ? objc_getAssociatedObject(object, key) : nil; }
void DPSet(id object, const void *key, id value) { if (object) objc_setAssociatedObject(object, key, value, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
void DPHook(const char *className, SEL sel, IMP replacement) {}
IMP DPPushOriginalIMP(id object, SEL sel, IMP replacement, DPHookFrame *frame) { return (IMP)abort; }
void DPPopOriginalIMP(DPHookFrame *frame) {}

#import "Patches/LittleDia/Bar.m"

@interface CountingBarMenuDelegate : NSObject <NSMenuDelegate>
@property NSInteger updates;
@end
@implementation CountingBarMenuDelegate
- (void)menuNeedsUpdate:(NSMenu *)menu { self.updates++; }
@end

@interface FakeBarAppDelegate : NSObject <NSApplicationDelegate>
@property (nonatomic, strong) NSArray *appleScriptWindows;
@end
@implementation FakeBarAppDelegate
@end

@interface FakeRGBAColor : NSObject
@property float r, g, b, a;
@end
@implementation FakeRGBAColor
@end

@interface FakeColorPage : NSObject
@property (nonatomic, strong) FakeRGBAColor *bg;
@end
@implementation FakeColorPage
- (id)rootBackgroundColor {
    return self.bg;
}
@end

static NSMenu *gPoppedBarMenu;
static BOOL DPMenu_captureBarPopUp(NSMenu *self, SEL _cmd, NSMenuItem *item, NSPoint location, NSView *view) {
    gPoppedBarMenu = self;
    return YES;
}

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static BOOL gPanelShown;
static BOOL DPPanel_isVisible(id self, SEL _cmd) { return gPanelShown; }
static void DPPanel_makeKeyAndOrderFront(id self, SEL _cmd, id sender) { gPanelShown = YES; }
static void DPPanel_orderOut(id self, SEL _cmd, id sender) { gPanelShown = NO; }
static NSPoint DPEvent_mouseLocation(id self, SEL _cmd) { return NSMakePoint(-100000, -100000); }
static BOOL DPApp_isActive(id self, SEL _cmd) { return gAppActive; }
static void DPApp_activateIgnoringOtherApps(id self, SEL _cmd, BOOL flag) {
    gActivateCalls++;
    gAppActive = YES;
}

static void DPOpenLauncherFromBackground(void) {
    gActivateCalls = 0;
    gNoteCalls = 0;
    gNotedWhileInactive = NO;
    gLinkArrivedCalls = 0;
    gRestoreCalls = 0;
    gRestoredWindow = nil;
    gRestoredNoted = nil;
    gReturnCalls = 0;
    gReturnedPID = 0;
    gReturnedWindow = nil;
    gReturnedStack = nil;
    gHideAgainCalls = 0;
    gFakeHideAgain = NO;
    gOpenedNoted = nil;
    gAppActive = NO;
    gLastFireAt = 0;
    DPFireLittleDiaHotKey();
}

static void DPSwapMethod(Class cls, SEL sel, IMP imp) {
    class_replaceMethod(cls, sel, imp, method_getTypeEncoding(class_getInstanceMethod(cls, sel)));
}

int main(void) {
    @autoreleasepool {
        setenv("DIATWEAKS_DOMAIN", [NSString stringWithFormat:@"com.diapatches.little-dia-launcher.%d", getpid()].UTF8String, 1);
        [NSApplication sharedApplication];
        // Track the panel's visibility without ever ordering a real window onto the host's desktop or reading its cursor.
        DPSwapMethod(DPLittleDiaLauncherPanel.class, @selector(isVisible), (IMP)DPPanel_isVisible);
        DPSwapMethod(DPLittleDiaLauncherPanel.class, @selector(makeKeyAndOrderFront:), (IMP)DPPanel_makeKeyAndOrderFront);
        DPSwapMethod(DPLittleDiaLauncherPanel.class, @selector(orderOut:), (IMP)DPPanel_orderOut);
        DPSwapMethod(object_getClass(NSEvent.class), @selector(mouseLocation), (IMP)DPEvent_mouseLocation);
        DPSwapMethod(NSApplication.class, @selector(isActive), (IMP)DPApp_isActive);
        DPSwapMethod(NSApplication.class, @selector(activateIgnoringOtherApps:), (IMP)DPApp_activateIgnoringOtherApps);
        gOpened = [NSMutableArray array];
        FakeEngine *engine = [FakeEngine new];
        engine.url = @"https://kagi.com/search?q={searchTerms}";
        FakePreferences *preferences = [FakePreferences new];
        preferences.engine = engine;
        FakeContext *context = [FakeContext new];
        context.preferences = preferences;
        FakeBrowser *browser = [FakeBrowser new];
        browser.context = context;
        gBrowser = browser;

        DPLittleDia.on = YES;
        DPLittleDiaLauncher.on = YES;

        DPToggleLittleDiaLauncher();
        CHECK(DPLittleDiaLauncherVisible(), "the launcher opens");
        CHECK(gBlankOpened == 0, "no blank Little Dia window opens");

        DPLittleDiaLauncherController *controller = [DPLittleDiaLauncherController shared];
        controller.field.stringValue = @"example.com/page";
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(insertNewline:)];
        CHECK(!DPLittleDiaLauncherVisible(), "the launcher closes after Return");
        CHECK(gOpened.count == 1 && [gOpened.lastObject.absoluteString isEqual:@"https://example.com/page"], "the URL opens in Little Dia");

        DPToggleLittleDiaLauncher();
        controller.field.stringValue = @"weather tokyo";
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(insertNewline:)];
        CHECK(gOpened.count == 2 && [gOpened.lastObject.absoluteString isEqual:@"https://kagi.com/search?q=weather%20tokyo"],
              "the search query opens on the default engine");

        DPToggleLittleDiaLauncher();
        controller.field.stringValue = @"   ";
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(insertNewline:)];
        CHECK(DPLittleDiaLauncherVisible(), "an empty query keeps the launcher open");
        CHECK(gOpened.count == 2, "an empty query opens nothing");
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(cancelOperation:)];
        CHECK(controller.resignObserver == nil, "the app-resign observer is removed when the launcher closes");

        DPToggleLittleDiaLauncher();
        controller.field.stringValue = @"example.com";
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(cancelOperation:)];
        CHECK(!DPLittleDiaLauncherVisible(), "Escape closes the launcher");
        CHECK(gOpened.count == 2, "Escape opens nothing");

        DPToggleLittleDiaLauncher();
        [controller windowDidResignKey:[NSNotification notificationWithName:NSWindowDidResignKeyNotification object:controller.panel]];
        CHECK(!DPLittleDiaLauncherVisible(), "resigning key closes the launcher");

        DPToggleLittleDiaLauncher();
        CHECK(DPLittleDiaLauncherVisible(), "the launcher reopens");
        DPToggleLittleDiaLauncher();
        CHECK(!DPLittleDiaLauncherVisible(), "pressing ⌥⌘N again closes the launcher");

        DPToggleLittleDiaLauncher();
        DPLittleDiaLauncher.on = NO;
        DPLittleDiaLauncher.apply(&DPLittleDiaLauncher);
        CHECK(!DPLittleDiaLauncherVisible(), "turning the tweak off closes the launcher");

        DPLittleDiaLauncher.on = NO;
        DPLittleDiaGlobalShortcut.on = YES;
        NSMenu *mainMenu = [[NSMenu alloc] initWithTitle:@"Main"];
        NSMenuItem *fileRoot = [[NSMenuItem alloc] initWithTitle:@"File" action:nil keyEquivalent:@""];
        fileRoot.submenu = [[NSMenu alloc] initWithTitle:@"File"];
        [mainMenu addItem:fileRoot];
        NSApp.mainMenu = mainMenu;
        DPInstallLittleDiaNewWindow();
        DPRefreshLittleDiaNewWindow();
        CHECK(DPLittleDiaHotKeyRegistered(), "global ⌥⌘N hotkey registers when Little Dia is on and ready");
        [NSApp sendAction:gItem.action to:gItem.target from:gItem];
        CHECK(gBlankOpened == 1, "with the launcher off, ⌥⌘N opens a blank Little Dia window");

        DPLittleDiaLauncher.on = YES;
        gLastFireAt = 0;
        [NSApp sendAction:gItem.action to:gItem.target from:gItem];
        CHECK(DPLittleDiaLauncherVisible(), "with the launcher on, ⌥⌘N shows the launcher");
        CHECK(gBlankOpened == 1, "no extra blank window opens");

        DPLittleDia.on = NO;
        DPLittleDiaLauncher.apply(&DPLittleDiaLauncher);
        CHECK(!DPLittleDiaLauncherVisible(), "turning Little Dia off closes the launcher");
        DPRefreshLittleDiaNewWindow();
        CHECK(!DPLittleDiaHotKeyRegistered(), "global ⌥⌘N hotkey unregisters when Little Dia is turned off");
        DPLittleDia.on = YES;
        DPRefreshLittleDiaNewWindow();
        CHECK(DPLittleDiaHotKeyRegistered() && [DPFileMenu() indexOfItem:gItem] >= 0, "re-enabling restores the shortcut and menu item");
        DPLittleDiaLauncher.on = YES;
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(DPLittleDiaLauncherVisible(), "launcher opens immediately");
        DPFireLittleDiaHotKey();
        CHECK(DPLittleDiaLauncherVisible(), "double-fire within debounce window does not immediately toggle launcher closed");
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(!DPLittleDiaLauncherVisible(), "pressing hotkey again after debounce closes launcher");

        DPLittleDia.shortcut = @"littleDiaShortcut";
        [DPSettingsDefaults() setObject:@{} forKey:@"littleDiaShortcut"];
        DPRefreshLittleDiaNewWindow();
        CHECK(!DPLittleDiaHotKeyRegistered() && gItem.keyEquivalent.length == 0, "clearing configured shortcut unregisters hotkey and menu key equivalent");
        [DPSettingsDefaults() setObject:@{ @"keyCode" : @1, @"modifiers" : @(NSEventModifierFlagControl | NSEventModifierFlagCommand), @"key" : @"S" }
                                 forKey:@"littleDiaShortcut"];
        DPRefreshLittleDiaNewWindow();
        CHECK(DPLittleDiaHotKeyRegistered() && [gItem.keyEquivalent isEqualToString:@"s"] && gItem.keyEquivalentModifierMask == (NSEventModifierFlagControl | NSEventModifierFlagCommand),
              "custom configured shortcut updates both hotkey registration and File menu key equivalent");
        [DPSettingsDefaults() setObject:@{ @"keyCode" : @49, @"modifiers" : @(NSEventModifierFlagOption | NSEventModifierFlagCommand), @"key" : @"Space" }
                                 forKey:@"littleDiaShortcut"];
        DPRefreshLittleDiaNewWindow();
        CHECK(DPLittleDiaHotKeyRegistered() && [gItem.keyEquivalent isEqualToString:@" "],
              "named shortcut key updates both hotkey registration and File menu key equivalent");
        [DPSettingsDefaults() removeObjectForKey:@"littleDiaShortcut"];
        DPRefreshLittleDiaNewWindow();
        CHECK(DPLittleDiaHotKeyRegistered() && [gItem.keyEquivalent isEqualToString:@"n"], "removing custom shortcut restores default Option-Command-N");

        CHECK([DPMenuKeyEquivalent(@"←") characterAtIndex:0] == NSLeftArrowFunctionKey, "arrow binding uses the AppKit function key");
        DPLittleDiaGlobalShortcut.on = NO;
        DPLittleDiaGlobalShortcut.apply(&DPLittleDiaGlobalShortcut);
        CHECK(!DPLittleDiaHotKeyRegistered(), "turning Global Shortcut off unregisters global hotkey");
        CHECK([DPFileMenu() indexOfItem:gItem] >= 0 && [gItem.keyEquivalent isEqualToString:@"n"],
              "turning Global Shortcut off keeps the in-app File menu shortcut active");
        CHECK(DPLittleDiaGlobalShortcut.verify(&DPLittleDiaGlobalShortcut) == nil, "verify passes when Global Shortcut is off and unregistered");
        DPLittleDiaLauncher.on = YES;
        gLastFireAt = 0;
        [NSApp sendAction:gItem.action to:gItem.target from:gItem];
        CHECK(DPLittleDiaLauncherVisible(), "with Global Shortcut off, in-app menu action still opens launcher");
        gLastFireAt = 0;
        [NSApp sendAction:gItem.action to:gItem.target from:gItem];
        CHECK(!DPLittleDiaLauncherVisible(), "with Global Shortcut off, in-app menu action toggles launcher closed");
        DPLittleDiaLauncher.on = NO;
        int blankInApp = gBlankOpened;
        gLastFireAt = 0;
        [NSApp sendAction:gItem.action to:gItem.target from:gItem];
        CHECK(gBlankOpened == blankInApp + 1, "with Global Shortcut off and launcher off, in-app menu action still opens blank window");
        DPLittleDiaGlobalShortcut.on = YES;
        DPLittleDiaGlobalShortcut.apply(&DPLittleDiaGlobalShortcut);
        CHECK(DPLittleDiaHotKeyRegistered(), "turning Global Shortcut back on re-registers global hotkey");

        DPLittleDiaLauncher.on = YES;
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(DPLittleDiaLauncherVisible(), "global hotkey opens the launcher when Ask Where to Go First is on");
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(!DPLittleDiaLauncherVisible(), "global hotkey toggles the launcher closed when pressed again");

        DPLittleDiaLauncher.on = NO;
        int blankBefore = gBlankOpened;
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(gBlankOpened == blankBefore + 1 && !DPLittleDiaLauncherVisible(),
              "global hotkey opens a blank Little Dia window when Ask Where to Go First is off");

        gShortcutRecording = YES;
        DPLittleDiaLauncher.on = YES;
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(!DPLittleDiaLauncherVisible(), "global hotkey does not open the launcher while recording a shortcut");
        DPLittleDiaLauncher.on = NO;
        blankBefore = gBlankOpened;
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(gBlankOpened == blankBefore, "global hotkey does not open a blank window while recording a shortcut");
        gShortcutRecording = NO;

        DPLittleDiaLauncher.on = YES;
        gFakeNotedStack = @{ @"source" : @4242, @"stack" : @[ @{ @"number" : @99, @"pid" : @4242 } ] };
        DPOpenLauncherFromBackground();
        CHECK(DPLittleDiaLauncherVisible(), "global ⌥⌘N from a background app opens the launcher");
        CHECK(gNoteCalls == 1 && gNotedWhileInactive, "launcher captures the window stack before activating Dia");
        CHECK(gActivateCalls == 1 && gAppActive, "launcher activates Dia when invoked from a background app");
        CHECK(gLinkArrivedCalls == 1, "launcher notifies stack tracking that a Little Dia activation arrived");
        CHECK(gRestoreCalls == 1 && gRestoredWindow == controller.panel && [gRestoredNoted isEqual:gFakeNotedStack],
              "launcher restores Dia's normal windows behind the source app");

        controller.field.stringValue = @"example.com";
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(insertNewline:)];
        CHECK(!DPLittleDiaLauncherVisible(), "submitting from background-invoked launcher closes the launcher");
        CHECK([gOpened.lastObject.absoluteString isEqual:@"https://example.com"], "submitting opens the entered URL");
        CHECK([gOpenedNoted isEqual:gFakeNotedStack] && [gOpenedNoted[@"source"] intValue] == 4242,
              "submitting passes the preserved background stack and source PID to DPOpenLinkInLittleDiaFrom");
        CHECK(gReturnCalls == 0, "submitting does not return focus to the source app");

        DPOpenLauncherFromBackground();
        CHECK(DPLittleDiaLauncherVisible(), "re-opening from background opens the launcher before Escape");
        [controller control:controller.field textView:[NSTextView new] doCommandBySelector:@selector(cancelOperation:)];
        CHECK(!DPLittleDiaLauncherVisible(), "Escape closes the background-invoked launcher");
        CHECK(gReturnCalls == 1 && gReturnedPID == 4242 && gReturnedWindow == controller.panel && [gReturnedStack isEqual:gFakeNotedStack[@"stack"]],
              "Escape returns focus to the source app");

        DPOpenLauncherFromBackground();
        CHECK(DPLittleDiaLauncherVisible(), "re-opening from background opens the launcher before toggling closed");
        gLastFireAt = 0;
        DPFireLittleDiaHotKey();
        CHECK(!DPLittleDiaLauncherVisible(), "pressing ⌥⌘N again closes the background-invoked launcher");
        CHECK(gReturnCalls == 1 && gReturnedPID == 4242, "pressing ⌥⌘N again returns focus to the source app");

        DPOpenLauncherFromBackground();
        CHECK(DPLittleDiaLauncherVisible(), "re-opening from background opens the launcher before resigning key");
        [controller windowDidResignKey:[NSNotification notificationWithName:NSWindowDidResignKeyNotification object:controller.panel]];
        CHECK(!DPLittleDiaLauncherVisible(), "resigning key closes the background-invoked launcher");
        CHECK(gReturnCalls == 0, "passive key resignation does not yank focus back to the source app");

        DPOpenLauncherFromBackground();
        CHECK(DPLittleDiaLauncherVisible(), "re-opening from background opens the launcher before resigning active");
        gAppActive = NO;
        [NSNotificationCenter.defaultCenter postNotificationName:NSApplicationDidResignActiveNotification object:NSApp];
        DPPumpUntil(^BOOL { return !DPLittleDiaLauncherVisible(); });
        CHECK(!DPLittleDiaLauncherVisible(), "resigning app focus closes the background-invoked launcher");
        CHECK(gReturnCalls == 0, "passive app resignation does not yank focus back to the source app");
        CHECK(gHideAgainCalls == 1, "passive app resignation cleans up put-away windows via DPHideAgain");

        NSApp.mainMenu = nil;
        DPLittleDia.on = NO;
        DPRefreshLittleDiaNewWindow();
        CHECK(!DPLittleDiaHotKeyRegistered(), "global ⌥⌘N hotkey unregisters even when the File menu is absent");
        DPLittleDia.on = YES;
        DPRefreshLittleDiaNewWindow();
        CHECK(DPLittleDiaHotKeyRegistered(), "global ⌥⌘N hotkey registers even when the File menu is absent");
        NSApp.mainMenu = mainMenu;

        gAppActive = YES;
        gFakeNotedStack = nil;

        DPSwapMethod(NSMenu.class, @selector(popUpMenuPositioningItem:atLocation:inView:), (IMP)DPMenu_captureBarPopUp);
        NSArray<NSString *> *names = @[ @"Personal", @"Work", @"Study", @"Travel" ];
        NSMutableArray *scriptProfiles = [NSMutableArray array];
        for (NSString *n in names) [scriptProfiles addObject:@{ @"name" : n }];
        FakeBarAppDelegate *appDel = [FakeBarAppDelegate new];
        appDel.appleScriptWindows = @[ @{ @"windowId" : @"w1", @"appleScriptProfiles" : scriptProfiles } ];
        NSApp.delegate = appDel;

        NSImage *img = [[NSImage alloc] initWithSize:NSMakeSize(16, 16)];
        NSMenu *moveMenu = [[NSMenu alloc] initWithTitle:@"Move to Profile"];
        for (NSString *n in names) {
            NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:n action:nil keyEquivalent:@""];
            it.image = img;
            [moveMenu addItem:it];
        }
        CountingBarMenuDelegate *moveDel = [CountingBarMenuDelegate new];
        moveMenu.delegate = moveDel;

        NSMenu *tabsMenu = [[NSMenu alloc] initWithTitle:@"Tabs"];
        NSMenuItem *moveRoot = [[NSMenuItem alloc] initWithTitle:@"Move to Profile" action:nil keyEquivalent:@""];
        moveRoot.submenu = moveMenu;
        [tabsMenu addItem:moveRoot];
        CountingBarMenuDelegate *tabsDel = [CountingBarMenuDelegate new];
        tabsMenu.delegate = tabsDel;
        NSMenuItem *tabsRoot = [[NSMenuItem alloc] initWithTitle:@"Tabs" action:nil keyEquivalent:@""];
        tabsRoot.submenu = tabsMenu;
        [mainMenu addItem:tabsRoot];

        NSWindow *profWin = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 200, 40)
                                                        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSButton *profBtn = DPMakeProfilesButton();
        [profWin.contentView addSubview:profBtn];
        DPShowProfiles(profBtn);
        CHECK(tabsDel.updates == 1 && moveDel.updates == 1, "DPShowProfiles updates Tabs and Move to Profile menus once total, not once per profile");
        CHECK(gPoppedBarMenu.numberOfItems == 4 && gPoppedBarMenu.itemArray[0].image == img && gPoppedBarMenu.itemArray[3].image == img,
              "DPShowProfiles attaches every profile image from the hoisted submenu");

        NSWindow *barWin = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 400, 40)
                                                       styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        barWin.alphaValue = 0;
        barWin.ignoresMouseEvents = YES;
        NSView *barRow = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 400, 40)];
        NSView *titleView = [[NSView alloc] initWithFrame:NSMakeRect(80, 6, 200, 28)];
        [barRow addSubview:titleView];
        [barWin.contentView addSubview:barRow];
        DPLittleBar *bar = DPMakeBar(titleView);
        CHECK(bar.timer == nil, "DPMakeBar does not run a polling timer while window is hidden");
        [barWin orderFront:nil];
        DPEnsureBarTimer(bar);
        CHECK(fabs(bar.timer.timeInterval - 2.0) < 0.001 && bar.timer.tolerance >= 0.49,
              "DPMakeBar schedules its relaxed safety timer at 2.0 s with >=0.5 s tolerance when visible");
        DPStopBarTimer(bar);
        CHECK(bar.timer == nil, "DPStopBarTimer clears the bar timer cleanly");
        [barWin orderOut:nil];

        FakeRGBAColor *dark = [FakeRGBAColor new];
        dark.r = 0.1f; dark.g = 0.1f; dark.b = 0.15f; dark.a = 1.0f;
        FakeColorPage *page = [FakeColorPage new];
        page.bg = dark;
        DPMatchPage(barRow, page);
        CHECK([barRow.appearance.name isEqual:NSAppearanceNameDarkAqua], "dark page tints the toolbar");
        dark.r = dark.g = dark.b = 1;
        DPMatchPage(barRow, page);
        CHECK([barRow.appearance.name isEqual:NSAppearanceNameAqua], "late page color updates without another navigation");
        DPMatchPage(barRow, nil);
        CHECK(barRow.layer.backgroundColor == NULL && barRow.appearance == nil, "DPMatchPage(row, nil) clears bar tint and appearance");

        // The launcher should stay on the fullscreen Space that opened it.
        gFakeOwnFS = YES;
        DPLittleDiaLauncher.on = YES;
        DPToggleLittleDiaLauncher();
        DPDrainMainQueue(0.05);
        CHECK(controller.overFullScreen && (controller.panel.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces) == 0
              && (controller.panel.collectionBehavior & NSWindowCollectionBehaviorFullScreenAuxiliary) != 0,
              "launcher on own Dia fullscreen sets overFullScreen and pins without CanJoinAllSpaces");
        DPLittleDiaBackground *surface = (DPLittleDiaBackground *)controller.panel.contentView;
        CHECK(surface.layer.masksToBounds && surface.layer.cornerRadius > 0, "launcher clips its themed surface to rounded corners");
        surface.surfaceColor = NSColor.redColor;
        CHECK(CGColorEqualToColor(surface.layer.backgroundColor, NSColor.redColor.CGColor), "launcher applies the profile surface");
        surface.surfaceColor = nil;
        CHECK(!CGColorEqualToColor(surface.layer.backgroundColor, NSColor.redColor.CGColor), "a missing profile clears the previous tint");
        controller.field.stringValue = @"https://example.com/own-fs";
        [controller submit];
        CHECK(!DPLittleDiaLauncherVisible(), "submitting from own Dia fullscreen closes launcher");
        gFakeOwnFS = NO;

        if (failures) return 1;
        puts("PASS: Little Dia launcher opens, resolves URLs and searches, and dismisses cleanly");
    }
    return 0;
}
