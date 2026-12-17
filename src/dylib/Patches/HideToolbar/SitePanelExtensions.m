#import "SitePanelLayout.h"
#import <objc/message.h>

id DPExtCall(id object, SEL selector) {
    if (![object respondsToSelector:selector]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

NSArray *DPExtList(id browser) {
    id raw = DPExtCall(DPExtCall(DPExtCall(browser, @selector(context)), @selector(extensions)), @selector(listExtensions));
    return [raw isKindOfClass:NSArray.class] ? raw : @[];
}

// Chromium's icon can be blank: try it, then the pinned toolbar view's, then a symbol.
NSImage *DPExtIcon(id info, NSString *name, NSWindow *window) {
    id raw = DPValueForKey(info, @"icon");
    NSImage *icon = [raw isKindOfClass:NSImage.class] && ((NSImage *)raw).size.width > 0 ? raw : nil;
    if (!icon && name.length) {
        NSView *pinned = DPFindView(window.contentView, ^BOOL(NSView *view) {
            return DPIsKind(view, DPDiaPinnedExtension) && [view.accessibilityLabel isEqualToString:name];
        });
        icon = ((NSImageView *)DPFindView(pinned, ^BOOL(NSView *view) { return [view isKindOfClass:NSImageView.class]; })).image;
    }
    icon = [icon ?: [NSImage imageWithSystemSymbolName:@"puzzlepiece.extension" accessibilityDescription:nil] copy];
    icon.size = NSMakeSize(DPExtIconSize, DPExtIconSize);
    return icon;
}

static DPSiteExtTile *DPExtTile(NSImage *icon, NSString *label, CGFloat alpha, NSWindow *window) {
    DPSiteExtTile *tile = [[DPSiteExtTile alloc] initWithIcon:icon label:label];
    tile.radius = DPPanelItemRadius(window);
    tile.alphaValue = alpha;
    return tile;
}

static void DPExtContextMenu(DPSiteContext *ctx, NSString *extensionID, NSEvent *event, NSView *tile) {
    id browser = ctx.browser;
    if (extensionID && [browser respondsToSelector:@selector(showExtensionContextMenu:)]) {
        [browser performSelector:@selector(showExtensionContextMenu:) withObject:extensionID];
        return;
    }
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@""];
    [menu addItem:DPMenuItem(@"Manage Extensions…", ^{ DPSiteOpen(ctx.window, @"dia://extensions"); })];
    [NSMenu popUpContextMenu:menu withEvent:event forView:tile];
}

NSView *DPSitePanelExtensions(DPSiteContext *ctx) {
    NSMutableArray<DPSiteExtTile *> *tiles = [NSMutableArray array];
    NSArray *pinned = DPExtPinnedIDs(ctx.browser);
    for (id info in DPExtList(ctx.browser)) {
        id name = DPValueForKey(info, @"name"), extensionID = DPValueForKey(info, @"id"), hasAction = DPValueForKey(info, @"hasAction");
        if (![name isKindOfClass:NSString.class] || ![extensionID isKindOfClass:NSString.class] || (hasAction && ![hasAction boolValue])) continue;
        DPSiteExtTile *tile = DPExtTile(DPExtIcon(info, name, ctx.window), name, [DPValueForKey(info, @"enabled") boolValue] ? 1 : 0.4, ctx.window);
        __weak DPSiteExtTile *weakTile = tile;
        tile.onClick = ^{
            id browser = ctx.browser;
            if ([browser respondsToSelector:@selector(executeExtensionAction:)])
                [browser performSelector:@selector(executeExtensionAction:) withObject:extensionID];
            DPCloseSitePanel();
        };
        tile.onContext = ^(NSEvent *event) { DPExtContextMenu(ctx, extensionID, event, weakTile); };
        tile.onPin = ^BOOL(BOOL pin) {
            if (!DPExtSetPinned(ctx.browser, extensionID, pin)) return NO;
            DPSidebarPinnedRefresh(ctx.window);  // The sidebar shows it now, not at its next throttled read.
            return YES;
        };
        [tile addPinBadge:[pinned containsObject:extensionID]];
        [tiles addObject:tile];
    }
    DPSiteExtTile *add = DPExtTile([NSImage imageWithSystemSymbolName:@"plus" accessibilityDescription:nil], @"Add Extension", 1, ctx.window);
    add.onClick = ^{ DPSiteOpen(ctx.window, @"https://chromewebstore.google.com/category/extensions"); };
    return DPSiteExtSection(tiles, add);
}
