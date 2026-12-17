#import "SidebarToolbarPinnedNative.h"

static const CGFloat DPNativeCell = 30, DPNativePitch = 32;

@implementation DPPinnedNativeHost (Trailing)
- (CGFloat)trailingItemWidth { return DPNativeCell; }
@end

@implementation DPPinnedNativeLayout {
    NSMutableArray<NSCollectionViewLayoutAttributes *> *_cells;
    CGFloat _width;
}

// Dia's flow-layout writes (sectionInset each layout) then land on a layout whose cells are Dia's 30 pt, not the 50 pt default.
- (instancetype)init {
    if ((self = [super init])) self.itemSize = NSMakeSize(DPNativeCell, DPNativeCell);
    return self;
}

// What Dia's model holds now: a drop index past it traps in Dia's acceptDrop, and our cells may be from before a pin or unpin.
- (NSInteger)liveCount {
    NSCollectionView *view = self.collectionView;
    id<NSCollectionViewDataSource> source = view.dataSource;
    NSInteger live = source ? [source collectionView:view numberOfItemsInSection:0] : view.numberOfSections ? [view numberOfItemsInSection:0] : 0;
    return MAX(0, MIN(live, (NSInteger)_cells.count));
}

+ (CGFloat)inlineWidthForCount:(NSInteger)count { return count > 0 ? count * DPNativePitch - (DPNativePitch - DPNativeCell) : 0; }

// Inline: one row of Dia's cells. Grid: six columns across the width, each cell centred in its 34 pt tile.
- (NSRect)cellFrame:(NSInteger)i {
    if (!_grid) return NSMakeRect(i * DPNativePitch, 0, DPNativeCell, DPNativeCell);
    CGFloat tile = (_width - (DPPinnedColumns - 1) * DPSidebarTileGap) / DPPinnedColumns;
    NSInteger row = i / DPPinnedColumns, column = i % DPPinnedColumns;
    CGFloat x = column * (tile + DPSidebarTileGap), y = row * (DPSidebarRowHeight + DPSidebarTileGap);
    return NSMakeRect(round(x + (tile - DPNativeCell) / 2), y + (DPSidebarRowHeight - DPNativeCell) / 2, DPNativeCell, DPNativeCell);
}

- (void)prepareLayout {
    [super prepareLayout];
    NSCollectionView *view = self.collectionView;
    NSInteger count = view.numberOfSections > 0 ? [view numberOfItemsInSection:0] : 0;
    _width = NSWidth(view.bounds);
    _cells = [NSMutableArray array];
    for (NSInteger i = 0; i < count; i++) {
        NSIndexPath *path = [NSIndexPath indexPathForItem:i inSection:0];
        NSCollectionViewLayoutAttributes *cell = [NSCollectionViewLayoutAttributes layoutAttributesForItemWithIndexPath:path];
        cell.frame = [self cellFrame:i];
        [_cells addObject:cell];
    }
    if (count == _count) return;
    _count = count;
    void (^onCount)(void) = _onCount;
    if (onCount) dispatch_async(dispatch_get_main_queue(), onCount);  // Dia reloaded with more or fewer: inline or grid, and the tab area.
}

- (NSSize)collectionViewContentSize {
    NSRect last = _cells.count ? [self cellFrame:(NSInteger)_cells.count - 1] : NSZeroRect;
    return NSMakeSize(_grid ? _width : NSMaxX(last), _grid && _cells.count ? NSMaxY(last) + (DPSidebarRowHeight - DPNativeCell) / 2 : NSMaxY(last));
}
- (NSArray *)layoutAttributesForElementsInRect:(NSRect)rect {
    return [_cells filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSCollectionViewLayoutAttributes *cell, id bindings) {
        return NSIntersectsRect(cell.frame, rect);
    }]];
}
- (NSCollectionViewLayoutAttributes *)layoutAttributesForItemAtIndexPath:(NSIndexPath *)path {
    return path.section == 0 && path.item < (NSInteger)_cells.count ? _cells[path.item] : nil;
}
- (BOOL)shouldInvalidateLayoutForBoundsChange:(NSRect)bounds { return NSWidth(bounds) != _width; }

// Dragging to reorder: the gap before the cell under the pointer, or after it past its middle. Dia's validate and accept do the rest.
- (NSCollectionViewLayoutAttributes *)layoutAttributesForDropTargetAtPoint:(NSPoint)point {
    NSInteger count = [self liveCount], best = count;
    if (!count) return [self layoutAttributesForInterItemGapBeforeIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]];
    CGFloat nearest = CGFLOAT_MAX;
    for (NSInteger i = 0; i <= count; i++) {
        NSRect cell = [self cellFrame:MIN(i, count - 1)];
        NSPoint gap = NSMakePoint(i < count ? NSMinX(cell) - 1 : NSMaxX(cell) + 1, NSMidY(cell));
        CGFloat distance = hypot(point.x - gap.x, point.y - gap.y);
        if (distance < nearest) { nearest = distance; best = i; }
    }
    return [self layoutAttributesForInterItemGapBeforeIndexPath:[NSIndexPath indexPathForItem:best inSection:0]];
}
- (NSCollectionViewLayoutAttributes *)layoutAttributesForInterItemGapBeforeIndexPath:(NSIndexPath *)path {
    NSInteger count = [self liveCount], i = MAX(0, MIN(path.item, count));
    NSRect cell = count ? [self cellFrame:MIN(i, count - 1)] : NSMakeRect(0, 0, 0, DPNativeCell);
    NSIndexPath *at = [NSIndexPath indexPathForItem:i inSection:0];
    NSCollectionViewLayoutAttributes *gap = [NSCollectionViewLayoutAttributes layoutAttributesForInterItemGapBeforeIndexPath:at];
    gap.frame = NSMakeRect(i < count ? NSMinX(cell) - 2 : NSMaxX(cell), NSMinY(cell), 2, NSHeight(cell));
    return gap;
}
@end
