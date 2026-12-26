#import "Toast.h"

// The page's window stays key while a toast shows, so the first click presses the button instead of focusing the toast.

@implementation DPCapPillButton

- (instancetype)initWithTitle:(NSString *)title primary:(BOOL)primary target:(id)target action:(SEL)action {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    self.title = title;
    self.primary = primary;
    self.target = target;
    self.action = action;
    self.font = [NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect
                                                         owner:self userInfo:nil]];
    self.translatesAutoresizingMaskIntoConstraints = NO;
    [self setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
    [self setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
    self.accessibilityRole = NSAccessibilityButtonRole;
    self.accessibilityLabel = title;
    return self;
}

- (NSDictionary *)textAttributes {
    return @{ NSFontAttributeName : self.font, NSForegroundColorAttributeName : self.primary ? NSColor.alternateSelectedControlTextColor : NSColor.labelColor };
}

- (NSSize)intrinsicContentSize { return NSMakeSize(ceil([self.title sizeWithAttributes:self.textAttributes].width) + 24, DPCapButtonHeight); }

- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }

- (BOOL)isFlipped { return YES; }

- (void)drawRect:(NSRect)dirty {
    NSRect bounds = self.bounds;
    NSColor *fill = self.primary ? NSColor.controlAccentColor : [NSColor.labelColor colorWithAlphaComponent:self.pressing ? 0.2 : self.hovering ? 0.14 : 0.08];
    if (self.primary && (self.hovering || self.pressing)) fill = [fill blendedColorWithFraction:self.pressing ? 0.2 : 0.08 ofColor:NSColor.blackColor] ?: fill;
    [fill setFill];
    [[NSBezierPath bezierPathWithRoundedRect:bounds xRadius:bounds.size.height / 2 yRadius:bounds.size.height / 2] fill];
    NSDictionary *attributes = self.textAttributes;
    NSSize text = [self.title sizeWithAttributes:attributes];
    [self.title drawAtPoint:NSMakePoint(round(NSMidX(bounds) - text.width / 2), round(NSMidY(bounds) - text.height / 2)) withAttributes:attributes];
}

- (void)mouseEntered:(NSEvent *)event {
    self.hovering = YES;
    self.needsDisplay = YES;
}

- (void)mouseExited:(NSEvent *)event {
    self.hovering = NO;
    self.needsDisplay = YES;
}

// Tracks to the mouse-up, so letting go outside the button cancels, as with any button.
- (void)mouseDown:(NSEvent *)event {
    self.pressing = YES;
    self.needsDisplay = YES;
    while (YES) {
        NSEvent *next = [self.window nextEventMatchingMask:NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp];
        BOOL inside = NSPointInRect([self convertPoint:next.locationInWindow fromView:nil], self.bounds);
        if (next.type == NSEventTypeLeftMouseUp) {
            self.pressing = NO;
            self.needsDisplay = YES;
            if (inside) [self sendAction:self.action to:self.target];
            return;
        }
        if (self.pressing != inside) {
            self.pressing = inside;
            self.needsDisplay = YES;
        }
    }
}

- (BOOL)accessibilityPerformPress { return [self sendAction:self.action to:self.target]; }

@end
