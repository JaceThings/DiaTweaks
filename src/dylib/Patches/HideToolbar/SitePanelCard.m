#import "SitePanelCard.h"

@interface DPSitePanelBodyView : NSView
@end
@implementation DPSitePanelBodyView
- (BOOL)isFlipped { return YES; }
// A pin badge hangs past its section's edge: ask every section, not only the one whose frame holds the point.
- (NSView *)hitTest:(NSPoint)point {
    NSPoint local = [self convertPoint:point fromView:self.superview];
    for (NSView *sub in self.subviews.reverseObjectEnumerator) {
        NSView *hit = [sub hitTest:local];
        if (hit) return hit;
    }
    return [super hitTest:point];
}
@end

CGFloat DPSitePanelCardHeight(CGFloat fixed, CGFloat body, CGFloat maxHeight) {
    return MIN(MAX(fixed + body, DPPanelMinHeight), maxHeight);
}

CGFloat DPSitePanelMaxHeight(NSRect visible) {
    return NSIsEmptyRect(visible) ? DPPanelMaxHeight : MIN(DPPanelMaxHeight, NSHeight(visible) - 2 * DPPanelScreenInset);
}

@implementation DPSitePanelCard
- (instancetype)initWithHeader:(NSView *)header actions:(NSView *)actions sections:(NSArray<NSView *> *)sections maxHeight:(CGFloat)maxHeight {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    _header = header, _actions = actions;
    self.accessibilityRole = NSAccessibilityGroupRole;
    self.accessibilityLabel = @"Site Panel";
    CGFloat y = NSHeight(header.frame) + DPPanelActionTop;
    header.frame = NSMakeRect(0, 0, DPPanelWidth, NSHeight(header.frame));
    actions.frame = NSMakeRect(DPPanelInset, y, DPPanelContentWidth, DPPanelActionHeight);
    CGFloat fixed = y + DPPanelActionHeight + DPPanelInset;

    DPSitePanelBodyView *body = [[DPSitePanelBodyView alloc] initWithFrame:NSZeroRect];
    CGFloat bottom = 0;
    for (NSView *section in sections) {
        section.frame = NSMakeRect(DPPanelInset, bottom, DPPanelContentWidth, NSHeight(section.frame));
        [body addSubview:section];
        bottom = NSMaxY(section.frame) + DPPanelSpacing;
    }
    CGFloat content = sections.count ? bottom - DPPanelSpacing + DPPanelBottomPadding : 0;
    CGFloat height = ceil(DPSitePanelCardHeight(fixed, content, floor(maxHeight)));  // Whole points: the window is.
    body.frame = NSMakeRect(0, 0, DPPanelWidth, content);

    NSScrollView *scroll = _body = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, fixed, DPPanelWidth, MAX(height - fixed, 0))];
    scroll.drawsBackground = NO;
    scroll.contentView.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.verticalScrollElasticity = content > height - fixed ? NSScrollElasticityAutomatic : NSScrollElasticityNone;
    scroll.documentView = body;
    for (NSView *view in @[ header, actions, scroll ]) [self addSubview:view];
    self.frame = NSMakeRect(0, 0, DPPanelWidth, height);
    NSTrackingAreaOptions options = NSTrackingMouseMoved | NSTrackingActiveAlways | NSTrackingInVisibleRect;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
// The pointer moves the one highlight the arrow keys move. Only what shows counts: a tile scrolled out sits under no pointer,
// and a tile's own bounds bound it (its visibleRect alone reaches past them).
- (void)mouseMoved:(NSEvent *)event {
    for (NSView *item in DPSitePanelItems(self))
        [(id)item setHovered:NSPointInRect([item convertPoint:event.locationInWindow fromView:nil], DPSitePanelHoverRect(item))];
}
@end
