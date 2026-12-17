#import "SitePanelCard.h"

// Dia's tab hover card window, with our card on its chrome. `-init` is the real initializer (initWithContentRect:… traps): it
// builds the borderless, clear, shadowless window, its root view controller, and the controller's PopoverBackgroundView 22 pt
// inside the window, which draws the 12 pt corners, hairlines and shadow. Our card goes on Dia's TabPopoverMaterialBackgroundView
// on that chrome, as Dia's own content does. Anything missing (a class, the ivar, a nil) gives nil, and the caller falls back.
NSWindow *DPSitePanelDiaWindow(NSView *card, NSView **chromeOut) {
    Class windowClass = objc_getClass(DPDiaPinnedTabCard), materialClass = objc_getClass(DPDiaTabPopoverMaterial);
    if (![windowClass isSubclassOfClass:NSWindow.class] || ![materialClass isSubclassOfClass:NSView.class]) return nil;
    NSWindow *window = nil;
    @try {
        window = [[windowClass alloc] init];
        NSViewController *root = [window.contentViewController isKindOfClass:NSViewController.class] ? window.contentViewController : nil;
        NSView *rootView = root.view;  // Loads it, and with it the chrome.
        NSView *chrome = root ? DPDiaObject(root, DPDiaHoverCardChromeIvar) : nil;
        if (![chrome isKindOfClass:NSView.class] || ![chrome isDescendantOf:rootView]) {
            [window close];
            return nil;
        }
        NSView *material = [[materialClass alloc] initWithFrame:(NSRect){NSZeroPoint, card.frame.size}];
        if (!material) {
            [window close];
            return nil;
        }
        [chrome addSubview:material];
        card.frame = material.bounds;
        [material addSubview:card];
        *chromeOut = chrome;
        return window;
    } @catch (NSException *e) {
        [window close];
        return nil;
    }
}

// The fallback: our own borderless, non-activating panel. It never becomes key: the browser window keeps key, its local monitor
// still reads the arrows, Return and Escape, and typing in the page is never at stake.
@interface DPSitePanelWindow : NSPanel
@end
@implementation DPSitePanelWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

NSWindow *DPSitePanelOwnWindow(NSView *card, CGFloat radius, NSView **chromeOut) {
    NSWindowStyleMask style = NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel;
    NSRect frame = NSInsetRect((NSRect){NSZeroPoint, card.frame.size}, -DPSitePanelMargin, -DPSitePanelMargin);
    DPSitePanelWindow *panel = [[DPSitePanelWindow alloc] initWithContentRect:frame styleMask:style backing:NSBackingStoreBuffered defer:NO];
    panel.releasedWhenClosed = NO;
    panel.opaque = NO;
    panel.backgroundColor = NSColor.clearColor;
    panel.hasShadow = NO;  // The chrome casts the card's shadow itself.
    // A clear window lets the pointer fall through to the tabs below (and their hover tooltips); claim it explicitly.
    panel.ignoresMouseEvents = NO;
    panel.acceptsMouseMovedEvents = YES;
    panel.becomesKeyOnlyIfNeeded = YES;
    DPSitePanelChrome *chrome = [[DPSitePanelChrome alloc] initWithCard:card radius:radius];
    NSView *root = [[NSView alloc] initWithFrame:(NSRect){NSZeroPoint, frame.size}];
    chrome.frame = (NSRect){{DPSitePanelMargin, DPSitePanelMargin}, card.frame.size};
    [root addSubview:chrome];
    panel.contentView = root;
    *chromeOut = chrome;
    return panel;
}

BOOL DPSitePanelIsDiaCard(NSWindow *window) { return window && DPIsKind(window, DPDiaPinnedTabCard); }
