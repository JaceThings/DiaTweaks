#import "SidebarToolbar.h"
#import "Patches/CommandBar/CommandBarOverlay.h"

static NSMenuItem *DPMenuItemMatching(NSMenu *menu, BOOL (^match)(NSMenuItem *item)) {
    for (NSMenuItem *item in menu.itemArray) {
        if (match(item)) return item;
        NSMenuItem *found = item.submenu ? DPMenuItemMatching(item.submenu, match) : nil;
        if (found) return found;
    }
    return nil;
}

static BOOL DPPerformMenuItem(NSMenuItem *item) {
    if (item.action) [NSApp sendAction:item.action to:item.target from:item];
    return item.action != nil;
}

// Dia's own button for the page, read from the lazy ivar of the focused main pane's (hidden) address field. nil until Dia made it.
static NSControl *DPFieldControl(NSWindow *window, const char *ivar) {
    id control = DPDiaObject(DPSidebarAddressBar(window), ivar);
    return [control isKindOfClass:NSControl.class] ? control : nil;
}

// What the field shows for a page URL: the host, or the text itself when it isn't a URL. nil for nothing to show.
NSString *DPSidebarFieldHostForText(NSString *text) {
    text = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!text.length || [text hasPrefix:@"about:"]) return nil;
    NSString *host = DPSidebarToolbarHost(text);
    BOOL spaced = [text rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound;
    if (!host && !spaced) host = DPSidebarToolbarHost([@"https://" stringByAppendingString:text]);
    return host ?: text;
}

// The same command as Cmd+L.
void DPSidebarFieldOpenAddress(void) {
    DPPerformMenuItem(DPMenuItemMatching(NSApp.mainMenu, ^BOOL(NSMenuItem *item) {
        return [item.keyEquivalent isEqualToString:@"l"]
            && (item.keyEquivalentModifierMask & NSEventModifierFlagDeviceIndependentFlagsMask) == NSEventModifierFlagCommand;
    }));
}

// The overlay is Command Bar's (CommandBarOverlay.h), declared, so a rename there fails the link instead of the close.
NSView *DPSidebarOpenCommandBar(NSWindow *window) {
    if (!window) return nil;
    NSView *overlay = DPGet(window, &DPOverlayKey);
    if (overlay) return overlay;
    return DPFindView(window.contentView.superview, ^BOOL(NSView *view) {
        return DPIsKind(view, DPDiaPopover) && !view.isHiddenOrHasHiddenAncestor && !DPIsFloatingChat(view);
    });
}

void DPSidebarCloseCommandBar(NSView *bar) {
    if ([bar isKindOfClass:DPCommandBarOverlay.class]) return DPCancelCommandBar((DPCommandBarOverlay *)bar);
    NSView *text = DPFindView(bar, ^BOOL(NSView *view) { return [view isKindOfClass:NSTextView.class]; });
    [(NSTextView *)text doCommandBySelector:@selector(cancelOperation:)];
}

NSPasteboard *DPSidebarFieldPasteboard;

// Dia's own copy-link control, pressed: Dia copies the URL without trackers and shows its own toast. Without it, the raw URL and ours.
void DPSidebarFieldCopyLink(NSWindow *window) {
    NSControl *button = DPFieldControl(window, "$__lazy_storage_$_copyLinkButton");
    if (button.enabled && [button accessibilityPerformPress]) return;
    NSString *url = DPSidebarToolbarURL(window);
    if (!url.length) return;
    NSPasteboard *board = DPSidebarFieldPasteboard ?: NSPasteboard.generalPasteboard;
    [board clearContents];
    [board setString:url forType:NSPasteboardTypeString];
    NSView *pane = DPSidebarToolbarController(window, nil).view.superview
        ?: DPFindView(window.contentView, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaContentPane); });
    if (pane) DPShowCopyToast(pane, @"Copied Link");
}

// Dia's glyphs: its site-menu icon for ⚙︎ and its copy-link control's for 🔗, tinted as the sidebar's icons are. SF Symbols otherwise.
void DPSidebarFieldUseDiaIcons(NSButton *link, NSButton *site, NSWindow *window) {
    NSImage *settings = DPDiaImage(@"ARCClients_BaseAssets", @"SettingsIcon");
    NSImageView *dia = (NSImageView *)DPFindView(DPFieldControl(window, "$__lazy_storage_$_copyLinkButton"), ^BOOL(NSView *view) {
        return [view isKindOfClass:NSImageView.class] && ((NSImageView *)view).image.isTemplate;
    });
    if (settings.isTemplate && site.image != settings) site.image = settings;
    if (dia.image && link.image != dia.image) link.image = dia.image;
    NSColor *tint = DPDiaColor(@"BoostBrowser_DownloadsButton", @"ButtonTintColor", NSColor.secondaryLabelColor);
    if (![link.contentTintColor isEqual:tint]) link.contentTintColor = site.contentTintColor = tint;
}

