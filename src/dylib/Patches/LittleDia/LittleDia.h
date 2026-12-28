#import "StdPatch/StdPatch.h"
#import <objc/runtime.h>

static inline BOOL DPSelectorReturns(id object, SEL sel, char expected) {
    if (!object || ![object respondsToSelector:sel]) return NO;
    Method method = class_getInstanceMethod([object class], sel);
    char ret[16] = {0};
    if (method) method_getReturnType(method, ret, sizeof(ret));
    return ret[0] == expected || (expected == 'B' && ret[0] == 'c');
}

#define DPDiaOpenURLEvents "_TtC13OpenURLClient19OpenURLEventManager"
#define DPDiaPopupWindow   "_TtC5Popup19PlatformPopupWindow"
#define DPDiaPopupBar      "_TtC5Popup22PopupNavigationBarView"
#define DPDiaPopupTitle    "_TtC13NavigationBar21AssistantBarTitleView"

extern DPPatch DPLittleDia, DPLittleDiaTabLinks, DPLittleDiaFollowRules, DPLittleDiaRemember, DPLittleDiaRememberPosition, DPLittleDiaLauncher, DPLittleDiaGlobalShortcut;

NSString *DPLittleDiaLinkKey(NSString *address);

void DPInstallLittleDiaBridge(void);
void DPTrackRuleLinks(NSArray<NSURL *> *urls);
NSRect DPLittleDiaFrame(void);
BOOL DPOpenLittleDiaInContext(id context, NSURL *url, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *));
BOOL DPLittleDiaStarting(void);
BOOL DPLittleDiaReady(void);
BOOL DPOpenDirectLittleDia(NSURL *url, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *window));
BOOL DPPromoteDirectLittleDiaWindow(NSWindow *window);
void DPNoteLittleDiaDidCreateWebContents(id browser, id page);

#define DPLittleDiaDefaultWidth 720.0
#define DPLittleDiaDefaultHeight 500.0
#define DPLittleDiaMinWidth 420.0
#define DPLittleDiaMinHeight 300.0
#define DPLittleDiaMaxWidth 2000.0
#define DPLittleDiaMaxHeight 1400.0
#define DPLittleDiaMaxAutoCloseMinutes 1440.0
#define DPLittleDiaEdgeInset 20.0
#define DPLittleDiaCascadeStep 24.0
#define DPLittleDiaDefaultPlacement @"topRight"

NSSize DPLittleDiaSize(void);
void DPSaveLittleDiaUserSize(NSSize size);
void DPSaveLittleDiaUserOrigin(NSPoint origin);
NSRect DPLittleDiaFitFrameInRect(NSRect frame, NSRect visible);
NSRect DPLittleDiaComputeFrame(NSArray<NSValue *> *screenFrames, NSArray<NSValue *> *visibleFrames, NSPoint mouse, NSArray<NSValue *> *openLittleFrames);
NSArray<NSView *> *DPLittleDiaRows(void);
void DPSyncLittleDiaEscape(void);
void DPTouchLittleDiaAutoClose(NSWindow *window);
void DPCancelLittleDiaAutoClose(NSWindow *window);
void DPSyncLittleDiaAutoClose(void);

void DPInstallLittleDiaRoute(void);
void DPOpenLinkInLittleDia(NSURL *url);
void DPOpenLinkInLittleDiaFrom(NSURL *url, NSDictionary *noted);
#define DPTabLinkWidth 0.8
#define DPTabLinkEdge 12
void DPOpenTabLinkInLittleDia(NSURL *url, NSWindow *source);
void DPOpenBlankLittleDia(void);

void DPInstallLittleDiaLinkMenu(void);
NSString *DPLittleDiaLinkMenuProblem(void);

NSDictionary *DPDefaultLittleDiaShortcut(void);
void DPInstallLittleDiaNewWindow(void);
void DPRefreshLittleDiaNewWindow(void);
NSString *DPLittleDiaNewWindowProblem(void);

void DPShowLittleDiaLauncher(void);
void DPToggleLittleDiaLauncher(void);
void DPHideLittleDiaLauncher(void);
BOOL DPLittleDiaLauncherVisible(void);
BOOL DPLittleDiaIsLauncherWindow(NSWindow *window);
static inline BOOL DPLittleDiaIsCloseKeyEquivalent(NSEvent *event) {
    if (!event || event.type != NSEventTypeKeyDown) return NO;
    NSEventModifierFlags mods = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask
        & ~(NSEventModifierFlagCapsLock | NSEventModifierFlagNumericPad | NSEventModifierFlagFunction);
    if (mods != NSEventModifierFlagCommand && mods != (NSEventModifierFlagCommand | NSEventModifierFlagShift)) return NO;
    NSString *key = event.charactersIgnoringModifiers;
    return (key.length == 1 && [key caseInsensitiveCompare:@"w"] == NSOrderedSame)
        || (event.keyCode == 13 && !(key.length == 1 && [key characterAtIndex:0] < 128 && isalpha([key characterAtIndex:0])));
}
NSURL *DPLittleDiaSearchURLForBrowser(NSString *text, id browser);

static inline NSScreen *DPLittleDiaScreenAtPoint(NSPoint point) {
    for (NSScreen *each in NSScreen.screens)
        if (NSMouseInRect(point, each.frame, NO)) return each;
    return NSScreen.mainScreen ?: NSScreen.screens.firstObject;
}

BOOL DPLittleDiaIsNormalBrowser(id browser);
BOOL DPLittleDiaIsPopupBrowser(id browser);
BOOL DPLittleDiaIsCreatingDirectPopup(void);
BOOL DPLittleDiaShouldSuppressPopupOrderFront(void);
NSWindow *DPLittleDiaBackingPopup(NSWindow *window);
NSWindow *DPActiveLittleDiaWindow(NSWindow *window);
NSWindow *DPLittleDiaNativeWindowOfPage(id page);
BOOL DPClaimDirectLittleDiaWindow(NSWindow *window, id browser, id page, NSRect frame, NSDictionary *noted, void (^claimed)(NSWindow *window));
void DPClearLittleDiaPendingGeometry(void);
BOOL DPIsLittleDiaWindow(NSWindow *window);
BOOL DPLittleDiaWindowIsPromoted(NSWindow *window);
BOOL DPLittleDiaWindowIsPromotionPending(NSWindow *window);
BOOL DPLittleDiaWindowIsClosed(NSWindow *window);
id DPLittleDiaPage(NSWindow *window);
NSWindow *DPLittleDiaWindowForPage(id page);
void DPInstallLittleDiaWindows(void);
void DPRefreshLittleDiaWindows(void);
BOOL DPLittleDiaActiveFullScreenOnScreen(NSScreen *screen);
void DPPromoteLittleDiaWindow(NSWindow *window);
void DPBeginPromoteLittleDiaWindow(NSWindow *window);
void DPCancelPromoteLittleDiaWindow(NSWindow *window);
void DPInstallLittleDiaActivity(void);
BOOL DPLittleDiaSafetyHooksReady(void);
BOOL DPLittleDiaPageHasActiveMedia(id page);
BOOL DPLittleDiaPageHasActiveDownload(id page);
BOOL DPLittleDiaWindowIsMediaFullScreen(NSWindow *window);
BOOL DPLittleDiaAnyMediaFullScreen(void);
void DPEnterLittleDiaMediaFullScreen(id page);
void DPExitLittleDiaMediaFullScreen(id page, BOOL tellWebContents);
void DPExitLittleDiaWindowMediaFullScreen(NSWindow *window, BOOL tellWebContents);

void DPInstallLittleDiaOver(void);
void DPSyncLittleDiaOver(void);
void DPPutLittleDiaOver(NSWindow *little, NSWindow *window);
BOOL DPLittleDiaIsOver(NSWindow *window);
void DPUncoverAllLittleDia(void);

void DPInstallLittleDiaStack(void);
NSDictionary *DPNoteStackForLink(void);
void DPRestoreStack(NSWindow *little, NSDictionary *noted);
void DPRestoreLittleDiaStack(void);
NSArray<NSDictionary *> *DPWindowStack(void);
void DPReturnToSource(pid_t pid, NSWindow *little, NSArray<NSDictionary *> *stack);
void DPBringBackPutAway(NSWindow *little);
NSArray<NSWindow *> *DPPutAwayWindows(void);
void DPLinkArrived(void);
BOOL DPHideAgain(void);

void DPInstallLittleDiaBar(void);
NSButton *DPMakeAddressButton(NSString *symbol, NSString *label, void (^action)(void));
void DPCopyLittleDiaURL(NSWindow *window, BOOL markdown);
void DPShowLittleDiaMenu(NSMenu *menu, NSButton *button);
void DPRelayoutLittleDiaBars(void);
void DPRefreshLittleDiaBarForWindow(NSWindow *window);
void DPTeardownLittleDiaBarForWindow(NSWindow *window);

NSView *DPMakeAddressView(NSView *title);
void DPRefreshAddressView(NSView *view);
void DPEditLittleDiaAddress(NSWindow *window);
void DPTeardownLittleDiaAddressForWindow(NSWindow *window);
void DPShowLittleDiaNotice(NSWindow *window, NSString *message);

void DPInstallLittleDiaShortcuts(void);
NSString *DPLittleDiaShortcutsProblem(void);

NSString *DPLittleDiaURL(NSWindow *window);
NSString *DPLittleDiaConnectionLabel(id page);
void DPLittleDiaGo(NSWindow *window, SEL action);
void DPLittleDiaNavigateToURL(NSWindow *window, NSURL *url);

NSArray<NSString *> *DPLittleDiaProfiles(void);
NSImage *DPLittleDiaProfileImage(NSString *name);
NSString *DPOpenInLabel(NSString *profile, NSUInteger profiles);
NSString *DPLittleDiaProfileName(NSWindow *window);
void DPOpenInProfile(NSString *url, NSUInteger index, void (^done)(BOOL opened));
