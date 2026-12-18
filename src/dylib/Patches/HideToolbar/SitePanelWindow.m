#import "SitePanelCard.h"
#import "StdPatch/HoverShield.h"

// What a card's window needs to be placed and taken down: kept on the card until it's detached.
@interface DPSitePanelHost : NSObject
@property(strong) NSWindow *window;
@property(strong) NSView *chrome;
@property(weak) NSView *anchor;
@property(strong) id resizeObserver, themeObserver;
@property CGFloat radius;  // The sidebar's, for Dia's chrome
@end
@implementation DPSitePanelHost
@end

static char DPHostKey;
static DPSitePanelHost *DPHostOf(NSView *card) { return card ? DPGet(card, &DPHostKey) : nil; }

NSWindow *DPSitePanelWindowFor(NSView *card) { return DPHostOf(card).window; }
NSView *DPSitePanelChromeFor(NSView *card) { return DPHostOf(card).chrome; }

// Every view from the chrome down to the card fills its parent: Dia's chrome doesn't size its subviews, nor does its material.
static void DPFit(DPSitePanelHost *host, NSView *card) {
    NSView *root = host.window.contentView, *chrome = host.chrome;
    [root layoutSubtreeIfNeeded];
    NSRect want = NSInsetRect(root.bounds, DPSitePanelMargin, DPSitePanelMargin);
    if (!NSEqualRects(chrome.frame, want)) chrome.frame = want;  // Dia's root view insets it so too; ours is ours to place.
    NSMutableArray<NSView *> *chain = [NSMutableArray array];
    for (NSView *view = card; view && view != chrome; view = view.superview) [chain insertObject:view atIndex:0];
    for (NSView *view in chain) view.frame = view.superview.bounds;
    // After Dia's layout, which may round its chrome again: the sidebar's corners, with the shadow following.
    if (DPSitePanelIsDiaCard(host.window)) DPSitePanelRoundDia(chrome, chain.firstObject, host.radius);
}

void DPSitePanelPlace(NSView *card) {
    DPSitePanelHost *host = DPHostOf(card);
    NSView *anchor = host.anchor;
    NSWindow *parent = anchor.window, *window = host.window;
    if (!window || !parent || (window.parentWindow && window.parentWindow != parent)) return;
    NSRect sidebar = [parent convertRectToScreen:DPSitePanelSidebarRect(anchor)];
    NSRect field = [parent convertRectToScreen:DPSitePanelFieldFor(anchor)];
    NSRect frame = DPSitePanelFrame(sidebar, field, DPSitePanelVisibleFrame(parent), card.frame.size);
    [window setFrame:NSInsetRect(frame, -DPSitePanelMargin, -DPSitePanelMargin) display:NO];
    DPFit(host, card);
}

// The items made concentric with the card (action tiles, "…", extension tiles, setting rows) under `view`: those at the old
// inner radius take the new one. The header is left out; its favicon's corners aren't the card's.
static void DPSetItemRadius(NSView *view, CGFloat was, CGFloat now) {
    static Class extTile;
    if (!extTile) extTile = NSClassFromString(@"DPSiteExtTile");
    if (extTile && [view isKindOfClass:extTile]) [(id)view setRadius:now];
    if (view.layer && fabs(view.layer.cornerRadius - was) < 0.01) view.layer.cornerRadius = now;
    for (NSView *sub in view.subviews) DPSetItemRadius(sub, was, now);
}

// The sidebar's corners changed under the open card (its theme was read again): the card follows, chrome and items.
static void DPSitePanelRetheme(NSView *card) {
    DPSitePanelHost *host = DPHostOf(card);
    NSWindow *parent = host.anchor.window;
    CGFloat radius = parent ? DPSitePanelRadius(parent) : 0;
    if (!host.window || radius <= 0 || radius == host.radius) return;
    CGFloat was = DPPanelInnerRadius(host.radius, DPPanelInset), now = DPPanelInnerRadius(radius, DPPanelInset);
    host.radius = radius;
    if (DPSitePanelIsDiaCard(host.window)) DPFit(host, card);  // Rounds Dia's chrome again, at host.radius.
    else if ([host.chrome isKindOfClass:DPSitePanelChrome.class]) ((DPSitePanelChrome *)host.chrome).radius = radius;
    DPSitePanelCard *panel = [card isKindOfClass:DPSitePanelCard.class] ? (DPSitePanelCard *)card : nil;
    if (was != now) for (NSView *part in @[ panel.actions ?: NSNull.null, panel.body ?: NSNull.null ])
        if ([part isKindOfClass:NSView.class]) DPSetItemRadius(part, was, now);
}

NSWindow *DPSitePanelAttach(NSView *card, NSView *anchor) {
    NSWindow *parent = anchor.window;
    if (!parent) return nil;
    NSView *chrome = nil;
    CGFloat radius = DPSitePanelRadius(parent);  // The sidebar's tiles' and tabs' corners, in this window's theme.
    NSWindow *window = DPSitePanelDiaWindow(card, &chrome) ?: DPSitePanelOwnWindow(card, radius, &chrome);
    DPSitePanelHost *host = [DPSitePanelHost new];
    host.window = window, host.chrome = chrome, host.anchor = anchor, host.radius = radius;
    DPSet(card, &DPHostKey, host);
    window.hidesOnDeactivate = NO;
    window.animationBehavior = NSWindowAnimationBehaviorNone;
    window.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorMoveToActiveSpace;
    DPHoverShieldTagCard(window);  // HoverShield drops Dia's cards under a shield; this one is ours.
    DPSitePanelPlace(card);
    [parent addChildWindow:window ordered:NSWindowAbove];  // Moves with the browser window, and over it.
    DPHoverShieldAdd(card);  // The browser window stays key and hovers the rows under the card: the card shields them.
    __weak NSView *weakCard = card;  // Resizes and full screen move the field: follow it.
    host.resizeObserver = [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidResizeNotification object:parent queue:nil
                                                                      usingBlock:^(NSNotification *note) { DPSitePanelPlace(weakCard); }];
    if (DPSitePanelThemeNotification)  // Read once here; a theme change while it's open reads it again.
        host.themeObserver = [NSNotificationCenter.defaultCenter addObserverForName:DPSitePanelThemeNotification object:parent queue:nil
                                                                         usingBlock:^(NSNotification *note) { DPSitePanelRetheme(weakCard); }];
    DPSitePanelAnimateIn(chrome);
    return window;
}

void DPSitePanelDetach(NSView *card, BOOL animated) {
    DPSitePanelHost *host = DPHostOf(card);
    DPHoverShieldRemove(card);
    if (!host) return (void)[card removeFromSuperview];
    if (host.resizeObserver) [NSNotificationCenter.defaultCenter removeObserver:host.resizeObserver];
    host.resizeObserver = nil;
    if (host.themeObserver) [NSNotificationCenter.defaultCenter removeObserver:host.themeObserver];
    host.themeObserver = nil;
    DPSet(card, &DPHostKey, nil);  // Not this card's window any more, even while it fades.
    NSWindow *window = host.window;
    window.ignoresMouseEvents = YES;
    BOOL dia = DPSitePanelIsDiaCard(window);
    void (^gone)(void) = ^{
        [card removeFromSuperview];
        [window.parentWindow removeChildWindow:window];
        [window orderOut:nil];
        if (dia) DPSitePanelUnroundDia(host.chrome);  // Dia's window goes back as Dia made it.
        else window.contentView = nil;               // Dia's root view controller keeps its own view.
        [window close];
        host.window = nil, host.chrome = nil;
    };
    if (animated) DPSitePanelAnimateOut(host.chrome, gone);
    else gone();
}
