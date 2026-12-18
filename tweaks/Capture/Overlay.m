#import "Session.h"

// Dims the page around the selection, outlines it, and says what to do, or the size while dragging.

@implementation DPCapOverlayView

- (BOOL)isFlipped { return YES; }

- (NSView *)hitTest:(NSPoint)point { return nil; }

- (void)drawRect:(NSRect)dirty {
    NSRect selection = NSIntersectionRect(self.selection, self.bounds);
    CGFloat radius = self.selectionRadius;
    NSBezierPath *dim = [NSBezierPath bezierPathWithRect:self.bounds];
    NSBezierPath *hole = NSIsEmptyRect(selection) ? nil : [NSBezierPath bezierPathWithRoundedRect:selection xRadius:radius yRadius:radius];
    if (hole) {
        [dim appendBezierPath:hole];
        dim.windingRule = NSWindingRuleEvenOdd;
    }
    [[NSColor colorWithWhite:0 alpha:hole ? 0.32 : 0.18] setFill];
    [dim fill];

    if (hole) {
        // A dark line outside the white one, so the outline shows on light and dark pages alike.
        NSBezierPath *outer = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(selection, -1.5, -1.5) xRadius:radius + 1.5 yRadius:radius + 1.5];
        outer.lineWidth = 1;
        [[NSColor colorWithWhite:0 alpha:0.35] setStroke];
        [outer stroke];
        hole.lineWidth = 2;
        [NSColor.whiteColor setStroke];
        [hole stroke];
    }

    if (self.dragging && hole) {
        CGFloat scale = self.backingScale ?: 2;
        NSString *size = [NSString stringWithFormat:@"%.0f × %.0f", round(selection.size.width * scale), round(selection.size.height * scale)];
        [self drawPill:size at:NSMakePoint(NSMinX(selection), NSMaxY(selection) + 8) centered:NO];
    } else if (!self.frozen) {
        [self drawPill:@"Click an element or drag to capture. Press esc to cancel." at:NSMakePoint(NSMidX(self.bounds), 16) centered:YES];
    }
}

- (void)drawPill:(NSString *)text at:(NSPoint)point centered:(BOOL)centered {
    NSDictionary *attributes = @{ NSFontAttributeName : [NSFont systemFontOfSize:12 weight:NSFontWeightMedium], NSForegroundColorAttributeName : NSColor.whiteColor };
    NSSize size = [text sizeWithAttributes:attributes];
    NSRect pill = NSMakeRect(centered ? point.x - size.width / 2 - 12 : point.x, point.y, size.width + 24, size.height + 10);
    if (NSMaxY(pill) > NSMaxY(self.bounds) - 4) pill.origin.y = NSMaxY(self.bounds) - pill.size.height - 4;
    if (NSMaxX(pill) > NSMaxX(self.bounds) - 4) pill.origin.x = NSMaxX(self.bounds) - pill.size.width - 4;
    pill.origin.x = MAX(pill.origin.x, 4);
    [[NSColor colorWithWhite:0.1 alpha:0.78] setFill];
    [[NSBezierPath bezierPathWithRoundedRect:pill xRadius:pill.size.height / 2 yRadius:pill.size.height / 2] fill];
    [text drawAtPoint:NSMakePoint(pill.origin.x + 12, pill.origin.y + 5) withAttributes:attributes];
}

@end
