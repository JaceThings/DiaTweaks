#import "SidebarToolbar.h"

// 🔗 and ⚙︎: borderless, with Dia's hover fill under the pointer.
@interface DPFieldButton : NSButton
@property (nonatomic) BOOL hovered;
@end

@implementation DPFieldButton
- (BOOL)wantsUpdateLayer { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
    NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; }
- (void)setHovered:(BOOL)hovered { _hovered = hovered; self.needsDisplay = YES; }
// Concentric with the field: its standard radius less this button's inset from the field's edge.
- (void)updateLayer {
    CGFloat inset = self.superview ? MIN(NSMinY(self.frame), NSHeight(self.superview.bounds) - NSMaxY(self.frame)) : 0;
    CGFloat radius = DPSidebarInnerRadius(self.window, inset);
    if (self.layer.cornerRadius != radius) self.layer.cornerRadius = radius;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        self.layer.backgroundColor = self.hovered && self.enabled ? [[NSColor.labelColor colorWithAlphaComponent:0.1] CGColor] : nil;
    }];
}
@end

NSButton *DPSidebarFieldButton(NSString *symbol, NSString *tip, id target, SEL action) {
    NSImageSymbolConfiguration *config = [NSImageSymbolConfiguration configurationWithPointSize:13 weight:NSFontWeightMedium];
    NSImage *image = [[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:tip] imageWithSymbolConfiguration:config];
    DPFieldButton *button = [DPFieldButton buttonWithImage:image target:target action:action];
    button.bordered = NO;
    button.wantsLayer = YES;
    button.contentTintColor = NSColor.secondaryLabelColor;
    button.toolTip = tip;
    button.accessibilityLabel = tip;
    return button;
}
