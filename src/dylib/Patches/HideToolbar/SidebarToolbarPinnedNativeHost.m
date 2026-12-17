#import "SidebarToolbarPinnedNative.h"

// The grid's tiles look like the field: a resting pinned tile's fill and radius, as the theme read them.
static NSColor *DPHostTileFill(NSView *host) { return DPSidebarTileColor(DPSidebarThemeFor(host.window), NO, NO); }

@implementation DPPinnedNativeHost {
    NSMutableArray<CALayer *> *_tiles;
    NSView *_backdrop;  // Holds the tiles, under Dia's view, so AppKit's own sublayer order can't put them on top.
    id _themeObserver;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.wantsLayer = YES;
    self.autoresizesSubviews = NO;  // Dia's view is framed only by placeDia.
    _backdrop = [[NSView alloc] initWithFrame:self.bounds];
    _backdrop.wantsLayer = YES;
    [self addSubview:_backdrop];
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)wantsUpdateLayer { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (void)mouseDown:(NSEvent *)event {}  // Between cells: taken, so the field behind doesn't open the address.
- (void)setGrid:(BOOL)grid { if (grid != _grid) { _grid = grid; self.needsLayout = YES; } }
- (void)setCount:(NSInteger)count { if (count != _count) { _count = count; self.needsLayout = YES; } }
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; self.needsDisplay = YES; }
// The tiles' fill follows the theme as the field's does: Dia restyling its tiles, or a light/dark switch read again a turn later.
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if (_themeObserver) [NSNotificationCenter.defaultCenter removeObserver:_themeObserver];
    _themeObserver = nil;
    if (!self.window) return;
    __weak DPPinnedNativeHost *weakSelf = self;
    _themeObserver = [NSNotificationCenter.defaultCenter addObserverForName:DPSidebarThemeDidChange object:self.window queue:nil
                                                                 usingBlock:^(NSNotification *note) { weakSelf.needsDisplay = YES; }];
}
- (void)dealloc { if (_themeObserver) [NSNotificationCenter.defaultCenter removeObserver:_themeObserver]; }

- (void)placeDia {
    NSView *dia = self.dia;
    if (dia.superview != self || NSEqualRects(dia.frame, self.bounds)) return;
    DPPinnedNativePlacing(YES);
    dia.frame = self.bounds;
    DPPinnedNativePlacing(NO);
}

// One rounded tile per pinned extension in the grid, as Dia's pinned sites; none inline, where Dia's cells show their own hover.
- (void)layout {
    [super layout];
    [self placeDia];
    if (!NSEqualRects(_backdrop.frame, self.bounds)) _backdrop.frame = self.bounds;
    NSInteger tiles = _grid ? _count : 0;
    if (!_tiles) _tiles = [NSMutableArray array];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    while ((NSInteger)_tiles.count < tiles) {
        CALayer *tile = [CALayer layer];
        tile.cornerCurve = kCACornerCurveContinuous;
        [_backdrop.layer addSublayer:tile];
        [_tiles addObject:tile];
        self.needsDisplay = YES;  // Its fill, in updateLayer.
    }
    CGFloat width = (NSWidth(self.bounds) - (DPPinnedColumns - 1) * DPSidebarTileGap) / DPPinnedColumns;
    CGFloat radius = DPSidebarThemeFor(self.window).tileRadius ?: DPSidebarTileRadius;
    [_tiles enumerateObjectsUsingBlock:^(CALayer *tile, NSUInteger i, BOOL *stop) {
        NSInteger row = (NSInteger)i / DPPinnedColumns, column = (NSInteger)i % DPPinnedColumns;
        NSRect frame = NSMakeRect(column * (width + DPSidebarTileGap), row * (DPSidebarRowHeight + DPSidebarTileGap), width, DPSidebarRowHeight);
        if ((NSInteger)i < tiles != !tile.hidden) tile.hidden = (NSInteger)i >= tiles;
        if (!NSEqualRects(tile.frame, frame)) tile.frame = frame;
        if (tile.cornerRadius != radius) tile.cornerRadius = radius;
    }];
    [CATransaction commit];
}
- (void)updateLayer {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        CGColorRef fill = DPHostTileFill(self).CGColor;
        for (CALayer *tile in self->_tiles) tile.backgroundColor = fill;
    }];
}
@end
