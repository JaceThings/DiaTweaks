#import "SitePanelCard.h"

// The sections under the action row, in order: Extensions, then Settings (when there are rows; never without a page).
NSArray<NSView *> *DPSitePanelSections(DPSiteContext *ctx) {
    NSMutableArray<NSView *> *views = [NSMutableArray array];
    for (id section in @[ DPSitePanelExtensions(ctx) ?: NSNull.null, (ctx.url ? DPSitePanelSettings(ctx) : nil) ?: NSNull.null ])
        if ([section isKindOfClass:NSView.class]) [views addObject:section];
    return views;
}

// ⚙︎ toggles. A close just before (the panel's own outside-click close, or ⚙︎ itself) means the click was meant to shut it.
void DPToggleSitePanel(NSView *anchor) {
    if (DPSitePanelCardView()) return DPCloseSitePanel();
    if (DPSitePanelJustClosed()) return;
    DPShowSitePanel(anchor);
}

// One card at a time: the open one goes first. The card sits beside the sidebar in its own child window, level with the field,
// no taller than the screen allows.
void DPShowSitePanel(NSView *anchor) {
    DPCloseSitePanel();
    NSWindow *window = anchor.window;
    DPSiteContext *ctx = window.contentView ? [DPSiteContext contextForWindow:window] : nil;
    if (!ctx) return;
    CGFloat max = DPSitePanelMaxHeight(DPSitePanelVisibleFrame(window));
    DPSitePanelCard *card = [[DPSitePanelCard alloc] initWithHeader:DPSitePanelHeaderView(ctx) actions:DPSitePanelActions(ctx)
                                                           sections:DPSitePanelSections(ctx) maxHeight:max];
    DPSitePanelAttach(card, anchor);
    DPSitePanelOpen(card, anchor);
}

// The open panel's local monitor: its keys, and clicks outside the card (but not on ⚙︎, which toggles it) close it.
NSEvent *DPSitePanelEvent(NSEvent *event) {
    NSView *card = nil, *anchor = nil;
    NSWindow *browser = DPSitePanelLive(&card, &anchor), *own = DPSitePanelWindowFor(card);
    if (!browser || (event.window && event.window != browser && event.window != own)) return event;
    if (event.type == NSEventTypeKeyDown) {
        if (event.keyCode != 53) return DPSitePanelKey(card, event) ? nil : event;
        DPCloseSitePanel();
        return nil;
    }
    NSPoint point = event.locationInWindow;
    if (event.window == own && NSPointInRect([card convertPoint:point fromView:nil], card.bounds)) return event;
    BOOL onAnchor = event.window == browser && anchor.window == browser && NSPointInRect([anchor convertPoint:point fromView:nil], anchor.bounds);
    if (onAnchor) return event;
    DPCloseSitePanel();
    return event.window == own ? nil : event;  // The outside click (not one on the card's shadow) still reaches the browser.
}
