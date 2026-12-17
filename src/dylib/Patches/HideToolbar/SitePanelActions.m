#import "SitePanelLayout.h"
#import "HideToolbar.h"
#import <objc/message.h>

static NSView *DPContentPaneFor(NSWindow *window) {
    for (NSView *pane in DPFindViews(DPDiaContentPane)) if (pane.window == window) return pane;
    return nil;
}

static void DPToast(DPSiteContext *ctx, NSString *message) {
    NSView *pane = DPContentPaneFor(ctx.window);
    if (pane) DPShowCopyToast(pane, message);
}

static void DPCopyImage(NSImage *image) {
    NSPasteboard *board = NSPasteboard.generalPasteboard;
    [board clearContents];
    [board writeObjects:@[ image ]];
}

@interface DPSiteActionTarget : NSObject
@property(strong) DPSiteContext *ctx;
@end

@implementation DPSiteActionTarget
- (void)share:(NSButton *)sender {
    if (!self.ctx.url) return;
    NSSharingServicePicker *picker = [[NSSharingServicePicker alloc] initWithItems:@[ self.ctx.url ]];
    [picker showRelativeToRect:sender.bounds ofView:sender preferredEdge:NSRectEdgeMinY];
}
- (void)screenshot:(NSButton *)sender {
    DPSiteContext *ctx = self.ctx;
    id web = ctx.webContents;
    DPCloseSitePanel();
    if (![web respondsToSelector:@selector(captureViewport:)]) return;
    void (^done)(NSImage *) = ^(NSImage *image) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!image) return;
            DPCopyImage(image);
            DPToast(ctx, @"Screenshot Copied");
        });
    };
    ((void (*)(id, SEL, id))objc_msgSend)(web, @selector(captureViewport:), done);
}
// The same as the field's 🔗: Dia's own copy-link control, so the link is copied without trackers and Dia shows its toast.
- (void)copyLink:(NSButton *)sender {
    NSWindow *window = self.ctx.window;
    DPCloseSitePanel();
    if (self.ctx.url) DPSidebarFieldCopyLink(window);
}
@end

// The action buttons on the tile grid, a tile each, in its columns from the left; "…" always takes the last column.
NSView *DPSitePanelActions(DPSiteContext *ctx) {
    DPSiteActionTarget *target = [DPSiteActionTarget new];
    target.ctx = ctx;
    NSMutableArray<DPSiteTile *> *tiles = [NSMutableArray array];
    void (^add)(NSString *, NSString *, SEL, BOOL) = ^(NSString *symbol, NSString *label, SEL action, BOOL enabled) {
        DPSiteTile *tile = [[DPSiteTile alloc] initWithSymbol:symbol label:label];
        tile.target = target;
        tile.action = action;
        tile.enabled = enabled;
        tile.layer.cornerRadius = DPPanelItemRadius(ctx.window);
        [tiles addObject:tile];
    };
    add(@"square.and.arrow.up", @"Share", @selector(share:), ctx.url != nil);
    if ([ctx.webContents respondsToSelector:@selector(captureViewport:)]) add(@"camera.viewfinder", @"Screenshot", @selector(screenshot:), YES);
    add(@"link", @"Copy Link", @selector(copyLink:), ctx.url != nil);
    NSView *row = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, DPPanelContentWidth, DPPanelActionHeight)];
    [tiles enumerateObjectsUsingBlock:^(DPSiteTile *tile, NSUInteger i, BOOL *stop) {
        tile.frame = NSMakeRect(i * (DPExtTileW + DPExtGap), 0, DPExtTileW, DPPanelActionHeight);
        [row addSubview:tile];
    }];
    NSButton *more = DPSitePanelMoreButton(ctx);
    more.frame = NSMakeRect((DPExtColumns - 1) * (DPExtTileW + DPExtGap), 0, DPExtTileW, DPPanelActionHeight);
    [row addSubview:more];
    DPSet(row, &DPSitePanelActions, target);  // Buttons hold their target weakly.
    return row;
}
