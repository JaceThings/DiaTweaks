#import "SitePanelLayout.h"

// The grid's tiles, by frame from the top. A pin badge hangs past a tile's edge: ask the tiles before deciding a point misses.
@interface DPSiteExtGrid : NSView
@end
@implementation DPSiteExtGrid
- (BOOL)isFlipped { return YES; }
- (NSView *)hitTest:(NSPoint)point {
    NSPoint local = [self convertPoint:point fromView:self.superview];
    for (NSView *sub in self.subviews.reverseObjectEnumerator) {
        NSView *hit = [sub isKindOfClass:DPSiteExtTile.class] ? [sub hitTest:local] : nil;
        if (hit) return hit;
    }
    return [super hitTest:point];
}
@end

// The section: its header over the grid, or over the grid's scroll view once there are more than DPExtMaxRows rows.
@interface DPSiteExtRoot : DPSiteExtGrid
@end
@implementation DPSiteExtRoot
- (NSView *)hitTest:(NSPoint)point {
    NSPoint local = [self convertPoint:point fromView:self.superview];
    for (NSView *sub in self.subviews.reverseObjectEnumerator) {
        NSView *hit = [sub isKindOfClass:DPSiteExtGrid.class] ? [sub hitTest:local] : nil;
        if (hit) return hit;
    }
    return [super hitTest:point];
}
@end

CGFloat DPExtGridHeight(NSInteger tiles, BOOL *scrolls) {
    NSInteger rows = (MAX(tiles, 1) + DPExtColumns - 1) / DPExtColumns, shown = MIN(rows, DPExtMaxRows);
    if (scrolls) *scrolls = rows > DPExtMaxRows;
    return shown * DPExtTileH + (shown - 1) * DPExtGap;
}

// The section for the extensions' tiles and the "+" tile, which goes last.
NSView *DPSiteExtSection(NSArray<DPSiteExtTile *> *extensions, DPSiteExtTile *add) {
    NSUInteger count = extensions.count;
    NSArray<DPSiteExtTile *> *tiles = [extensions arrayByAddingObject:add];
    BOOL scrolls = NO;
    CGFloat height = count ? DPExtGridHeight((NSInteger)tiles.count, &scrolls) : DPPanelActionHeight;
    NSString *title = scrolls ? [NSString stringWithFormat:@"Extensions · %lu", (unsigned long)count] : @"Extensions";
    DPSiteExtRoot *root = [[DPSiteExtRoot alloc] initWithFrame:NSMakeRect(0, 0, DPPanelContentWidth, DPPanelHeaderHeight + height)];
    [root addSubview:DPSitePanelHeader(title)];
    if (!count) {  // Nothing installed: one wide "+ Add Extension" tile.
        [add addCaption:@"Add Extension"];
        add.frame = NSMakeRect(0, DPPanelHeaderHeight, DPPanelContentWidth, DPPanelActionHeight);
        [root addSubview:add];
        return root;
    }
    NSInteger rows = ((NSInteger)tiles.count + DPExtColumns - 1) / DPExtColumns;
    CGFloat full = rows * DPExtTileH + (rows - 1) * DPExtGap;
    // Scrolling, the grid is a badge's reach wider and taller than its tiles, so the last column's and row's badges stay in.
    CGFloat extra = scrolls ? DPExtBadgeReach : 0;
    DPSiteExtGrid *grid = [[DPSiteExtGrid alloc] initWithFrame:NSMakeRect(0, 0, DPPanelContentWidth + extra, full + extra)];
    [tiles enumerateObjectsUsingBlock:^(DPSiteExtTile *tile, NSUInteger i, BOOL *stop) {
        NSInteger row = (NSInteger)i / DPExtColumns, column = (NSInteger)i % DPExtColumns;
        tile.frame = NSMakeRect(column * (DPExtTileW + DPExtGap), row * (DPExtTileH + DPExtGap), DPExtTileW, DPExtTileH);
        [grid addSubview:tile];
    }];
    if (!scrolls) {
        grid.frame = NSMakeRect(0, DPPanelHeaderHeight, DPPanelContentWidth, full);
        [root addSubview:grid];
        return root;
    }
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, DPPanelHeaderHeight, DPPanelContentWidth + extra, height)];
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.identifier = @"DPSiteExtScroll";
    scroll.contentView.drawsBackground = NO;
    scroll.documentView = grid;
    [root addSubview:scroll];
    return root;
}
