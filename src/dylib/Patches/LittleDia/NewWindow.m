#import "LittleDia.h"
#import <Carbon/Carbon.h>

static NSMenuItem *gItem;
static EventHotKeyRef gHotKey;
static EventHandlerRef gHotKeyHandler;
static BOOL gTestHotKeyRegistered;
static NSDictionary *gRegisteredBinding;
static OSStatus gHotKeyError;
static OSStatus gHandlerError;
static NSTimeInterval gLastFireAt;
static const NSTimeInterval DPDoubleFireWindow = 0.08;
static const OSType DPLittleDiaHotKeySignature = 'LDia';
static const UInt32 DPLittleDiaHotKeyID = 1;
static NSString *const DPLittleDiaShortcutKey = @"littleDiaShortcut";

static NSMenu *DPFileMenu(void) { return [NSApp.mainMenu itemWithTitle:@"File"].submenu; }

static BOOL DPShouldRegisterGlobal(void) { return DPLittleDia.on && DPLittleDiaGlobalShortcut.on; }

NSDictionary *DPDefaultLittleDiaShortcut(void) {
    return @{ @"keyCode" : @(kVK_ANSI_N), @"modifiers" : @(NSEventModifierFlagOption | NSEventModifierFlagCommand), @"key" : @"N" };
}

static NSDictionary *DPConfiguredShortcut(void) {
    NSString *key = DPLittleDia.shortcut ?: DPLittleDiaShortcutKey;
    id saved = [DPSettingsDefaults() objectForKey:key];
    if ([saved isKindOfClass:NSDictionary.class]) return saved;
    return DPDefaultLittleDiaShortcut();
}

static BOOL DPValidHotKeyBinding(NSDictionary *binding, UInt32 *outKeyCode, UInt32 *outCarbonMods) {
    if (![binding isKindOfClass:NSDictionary.class] || !binding.count) return NO;
    id keyCode = binding[@"keyCode"], modifiers = binding[@"modifiers"], key = binding[@"key"];
    if (![keyCode isKindOfClass:NSNumber.class] || ![modifiers isKindOfClass:NSNumber.class] || ![key isKindOfClass:NSString.class] || ![key length]) return NO;
    NSEventModifierFlags flags = [modifiers unsignedIntegerValue];
    UInt32 carbon = 0;
    if (flags & NSEventModifierFlagCommand) carbon |= cmdKey;
    if (flags & NSEventModifierFlagOption) carbon |= optionKey;
    if (flags & NSEventModifierFlagControl) carbon |= controlKey;
    if (flags & NSEventModifierFlagShift) carbon |= shiftKey;
    BOOL functionKey = [key rangeOfString:@"^F([1-9]|1[0-2])$" options:NSRegularExpressionSearch].location != NSNotFound;
    if (!functionKey && !(carbon & (cmdKey | optionKey | controlKey))) return NO;
    if (outKeyCode) *outKeyCode = (UInt32)[keyCode unsignedIntValue];
    if (outCarbonMods) *outCarbonMods = carbon;
    return YES;
}

static NSString *DPMenuKeyEquivalent(NSString *key) {
    static NSDictionary<NSString *, NSNumber *> *named;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        named = @{ @"Space": @(' '), @"↩": @('\r'), @"⇥": @('\t'), @"⌫": @('\b'), @"⌦": @(NSDeleteFunctionKey),
                   @"←": @(NSLeftArrowFunctionKey), @"→": @(NSRightArrowFunctionKey),
                   @"↑": @(NSUpArrowFunctionKey), @"↓": @(NSDownArrowFunctionKey) };
    });
    if (named[key]) return [NSString stringWithFormat:@"%C", named[key].unsignedShortValue];
    if ([key hasPrefix:@"F"] && key.length > 1) {
        NSInteger number = [key substringFromIndex:1].integerValue;
        if (number >= 1 && number <= 12) return [NSString stringWithFormat:@"%C", (unichar)(NSF1FunctionKey + number - 1)];
    }
    return key.length == 1 ? key.lowercaseString : @"";
}

static void DPSyncMenuShortcut(NSDictionary *binding) {
    if (!gItem) return;
    if (!DPValidHotKeyBinding(binding, NULL, NULL)) {
        gItem.keyEquivalent = @"";
        gItem.keyEquivalentModifierMask = 0;
        return;
    }
    gItem.keyEquivalent = DPMenuKeyEquivalent(binding[@"key"]);
    gItem.keyEquivalentModifierMask = [binding[@"modifiers"] unsignedIntegerValue]
        & (NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl | NSEventModifierFlagShift);
}

static void DPFireLittleDiaHotKey(void) {
    if (!DPLittleDia.on || DPShortcutRecording()) return;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (gLastFireAt > 0 && now - gLastFireAt < DPDoubleFireWindow) return;
    gLastFireAt = now;
    if (DPLittleDiaLauncher.on) {
        DPToggleLittleDiaLauncher();
        return;
    }
    DPOpenBlankLittleDia();
}

static OSStatus DPLittleDiaHotKeyPressed(EventHandlerCallRef next, EventRef event, void *data) {
    EventHotKeyID hotKey = {0};
    OSStatus status = GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof hotKey, NULL, &hotKey);
    if (status != noErr || hotKey.signature != DPLittleDiaHotKeySignature || hotKey.id != DPLittleDiaHotKeyID) return eventNotHandledErr;
    DPFireLittleDiaHotKey();
    return noErr;
}

static void DPUnregisterHotKey(void) {
    if (gHotKey) {
        UnregisterEventHotKey(gHotKey);
        gHotKey = NULL;
    }
    gRegisteredBinding = nil;
    gHotKeyError = noErr;
}

static void DPSyncLittleDiaHotKey(BOOL show, NSDictionary *binding) {
    UInt32 keyCode = 0, carbonMods = 0;
    BOOL valid = DPValidHotKeyBinding(binding, &keyCode, &carbonMods);
    if (DPTesting) {
        gTestHotKeyRegistered = show && valid;
        gRegisteredBinding = gTestHotKeyRegistered ? [binding copy] : nil;
        return;
    }
    if (!show || !valid) {
        DPUnregisterHotKey();
        if (!show && gHotKeyHandler) {
            RemoveEventHandler(gHotKeyHandler);
            gHotKeyHandler = NULL;
            gHandlerError = noErr;
        }
        return;
    }
    if (gHotKey && [gRegisteredBinding isEqual:binding]) return;
    DPUnregisterHotKey();
    if (!gHotKeyHandler) {
        EventTypeSpec spec = { .eventClass = kEventClassKeyboard, .eventKind = kEventHotKeyPressed };
        gHandlerError = InstallEventHandler(GetApplicationEventTarget(), DPLittleDiaHotKeyPressed, 1, &spec, NULL, &gHotKeyHandler);
        if (gHandlerError != noErr) {
            gHotKeyHandler = NULL;
            gHotKeyError = gHandlerError;
            return;
        }
    }
    EventHotKeyID hotKey = { .signature = DPLittleDiaHotKeySignature, .id = DPLittleDiaHotKeyID };
    gHotKeyError = RegisterEventHotKey(keyCode, carbonMods, hotKey, GetApplicationEventTarget(), 0, &gHotKey);
    if (gHotKeyError == noErr && gHotKey) {
        gRegisteredBinding = [binding copy];
    } else {
        gHotKey = NULL;
        gRegisteredBinding = nil;
    }
}

static BOOL DPLittleDiaHotKeyRegistered(void) { return DPTesting ? gTestHotKeyRegistered : gHotKey != NULL; }

static NSString *DPLittleDiaHotKeyStatus(void) {
    if (!DPShouldRegisterGlobal() || DPTesting) return nil;
    NSDictionary *binding = DPConfiguredShortcut();
    if (!binding.count) return nil;
    if (!DPValidHotKeyBinding(binding, NULL, NULL)) return @"Little Dia global shortcut is invalid.";
    if (gHandlerError != noErr) return [NSString stringWithFormat:@"Couldn’t install global shortcut handler (error %d).", (int)gHandlerError];
    if (gHotKeyError == eventHotKeyExistsErr) return @"Little Dia global shortcut is already in use by another app.";
    if (gHotKeyError != noErr) return [NSString stringWithFormat:@"Couldn’t register Little Dia global shortcut (error %d).", (int)gHotKeyError];
    return nil;
}

void DPRefreshLittleDiaNewWindow(void) {
    NSMenu *file = DPFileMenu();
    BOOL show = DPLittleDia.on;
    NSDictionary *binding = DPConfiguredShortcut();
    DPSyncMenuShortcut(show ? binding : nil);
    DPSyncLittleDiaHotKey(DPShouldRegisterGlobal(), binding);
    if (gItem && file && show != ([file indexOfItem:gItem] >= 0)) {
        NSInteger after = [file indexOfItemWithTitle:@"New Incognito Window"];
        if (show) [file insertItem:gItem atIndex:after >= 0 ? after + 1 : file.numberOfItems];
        else [file removeItem:gItem];
    }
}

@interface DPLittleDiaMenu : NSObject
@end

@implementation DPLittleDiaMenu
+ (void)dpNewLittleDiaWindow:(id)sender { DPFireLittleDiaHotKey(); }
@end

void DPInstallLittleDiaNewWindow(void) {
    gItem = [[NSMenuItem alloc] initWithTitle:@"New Little Dia Window" action:@selector(dpNewLittleDiaWindow:) keyEquivalent:@""];
    gItem.target = DPLittleDiaMenu.class;
    DPSyncMenuShortcut(DPConfiguredShortcut());
    DPOnLaunch(^{ DPRefreshLittleDiaNewWindow(); });
    DPOnQuit(^{
        DPUnregisterHotKey();
        if (gHotKeyHandler) {
            RemoveEventHandler(gHotKeyHandler);
            gHotKeyHandler = NULL;
        }
    });
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:DPPatchesDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) { DPRefreshLittleDiaNewWindow(); }];
    [center addObserverForName:NSWindowDidBecomeMainNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        NSMenu *file = DPFileMenu();
        if (file && ([file indexOfItem:gItem] >= 0) != DPLittleDia.on) DPRefreshLittleDiaNewWindow();
    }];
}

NSString *DPLittleDiaNewWindowProblem(void) {
    NSMenu *file = DPFileMenu();
    if (file) {
        BOOL shown = [file indexOfItem:gItem] >= 0;
        if (shown && !DPLittleDia.on) return @"New Little Dia Window stays in the File menu";
        if (!shown && DPLittleDia.on) return @"the File menu has no New Little Dia Window";
    }
    return DPLittleDiaHotKeyStatus();
}

static void DPApplyGlobalShortcut(DPPatch *patch) { DPRefreshLittleDiaNewWindow(); }

static NSString *DPVerifyGlobalShortcut(DPPatch *patch) {
    if (!patch->on && DPLittleDiaHotKeyRegistered()) return @"the global shortcut stayed registered when turned off";
    return patch->on ? DPLittleDiaHotKeyStatus() : nil;
}

DP_PATCH(DPLittleDiaGlobalShortcut) {
    .key = @"littleDiaGlobalShortcut",
    .defaultOn = YES,
    .order = 104,
    .title = @"Global Shortcut",
    .detail = @"Open Little Dia with your shortcut even when another app is in front (this overrides Finder’s ⌥⌘N New Folder with Selection). Turn off to keep the shortcut inside Dia only.",
    .symbol = @"keyboard",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
    .apply = DPApplyGlobalShortcut,
    .verify = DPVerifyGlobalShortcut,
};
