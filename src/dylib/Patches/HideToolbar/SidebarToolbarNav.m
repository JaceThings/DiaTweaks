#import "SidebarToolbar.h"

static const CGFloat DPNativeSpacing = 2;

NSArray<NSString *> *DPSidebarNavFittingSized(CGFloat available, CGFloat size, CGFloat spacing) {
    NSInteger count = MAX(0, MIN(3, (NSInteger)floor((available + spacing) / (size + spacing))));
    return [@[@"back", @"forward", @"reload"] subarrayWithRange:NSMakeRange(0, count)];
}

// Dia's own back, forward and reload of the focused main pane, moved in. Without them (not made yet, or renamed) the group is empty.
@implementation DPSidebarNavView {
    __weak NSWindow *_lookedIn, *_cornerIn;  // The windows already searched, so a lookup happens once per window.
    __weak NSView *_corner;
    DPNavNative *_native;
}

- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super initWithFrame:frame])) self.autoresizingMask = NSViewMinXMargin;
    return self;
}

- (BOOL)mouseDownCanMoveWindow { return NO; }
- (NSArray<NSControl *> *)nativeControls { return _native.controls; }
- (void)giveBack { [_native giveBackFrom:self]; _native = nil; }
- (void)lend { [self giveBack]; _lookedIn = nil; }  // The next placeIn: looks for Dia's controls again.
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; if (!self.window) { [self giveBack]; _lookedIn = nil; } }
- (void)dealloc { [self giveBack]; }

// Once per navigation or tab switch: the focused main pane's controls move in, swapping panes when focus moved.
- (void)refresh {
    _lookedIn = self.window;
    _cornerIn = nil;  // The corner is looked for again with the controls, once per navigation.
    id controller = DPSidebarToolbarController(self.window, _native.controller);
    NSArray *dia = DPWindowSplit(self.window) ? nil : DPNavControlsOf(controller);  // Split panes show their toolbars, whole.
    BOOL had = _native != nil;
    if (_native && ![_native.controls isEqualToArray:dia ?: @[]]) [self giveBack];
    if (dia && !_native) _native = [DPNavNative take:dia of:controller into:self];
    if ((had || _native) && self.superview) [self placeIn:self.superview];  // New controls, or none: frame them.
}

- (NSView *)cornerFor:(NSWindow *)window {
    if (_cornerIn != window) {
        _cornerIn = window;
        NSView *root = window.contentView.superview ?: window.contentView;
        _corner = root ? DPFindView(root, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaSidebarCorner); }) : nil;
    }
    return _corner.window == window && !_corner.hiddenOrHasHiddenAncestor ? _corner : nil;
}

// Right-aligned in the header, in whatever room the header's own items leave; a narrow header drops reload, then forward, then back.
- (void)placeIn:(NSView *)header {
    if (self.superview != header) [header addSubview:self];
    if (_lookedIn != self.window) [self refresh];
    CGFloat low, high, midY, size = _native.size;
    DPNavSpan(header, [self cornerFor:header.window], &low, &high, &midY);
    NSArray *fit = _native ? DPSidebarNavFittingSized(high - low, size, DPNativeSpacing) : @[];
    CGFloat width = fit.count ? fit.count * (size + DPNativeSpacing) - DPNativeSpacing : 0;
    NSRect frame = NSMakeRect(high - width, round(midY - size / 2), width, size);
    if (!NSEqualRects(self.frame, frame) && DPMayAdjust(self)) self.frame = frame;
    _room = fit.count > 0;
    if (self.hidden != !fit.count) self.hidden = !fit.count;
    NSMutableArray *frames = [NSMutableArray array];
    for (NSUInteger i = 0; i < 3; i++) [frames addObject:@(i < fit.count ? NSMakeRect(i * (size + DPNativeSpacing), 0, size, size) : NSZeroRect)];
    [_native placeFrames:frames];
}
@end
