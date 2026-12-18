#import "SitePanelLayout.h"
#import <QuartzCore/QuartzCore.h>

// TabPopoverActionButton's look: TabPopoverStandardIconView's 13 pt regular template symbol in labelColor, on a fill with the
// card's concentric corners. HoverableButton has no pressed colour, so pressed is hovered (the pointer is over it while pressed).
@implementation DPSiteTile
- (instancetype)initWithSymbol:(NSString *)symbol label:(NSString *)label {
    if (!(self = [super initWithFrame:NSMakeRect(0, 0, DPPanelActionHeight, DPPanelActionHeight)])) return nil;
    NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:13 weight:NSFontWeightRegular];
    self.image = [[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:label] imageWithSymbolConfiguration:size];
    self.imagePosition = NSImageOnly;
    self.bordered = NO;
    self.title = @"";
    self.wantsLayer = YES;
    self.layer.cornerRadius = DPPanelItemRadius(nil);
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.contentTintColor = DPPanelColor(DPPanelTonePrimary);
    self.toolTip = label;
    self.accessibilityLabel = label;
    NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
    [self refill:NO];
    return self;
}
- (NSEdgeInsets)alignmentRectInsets { return NSEdgeInsetsZero; }  // NSButton pads its frame past the alignment rect.
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }      // The card's window never becomes key.
- (void)refill:(BOOL)fade {
    DPPanelSetFill(self.layer, DPPanelCGColor(self, self.enabled && self.hovered ? DPPanelToneActionHover : DPPanelToneAction), fade);
}
- (void)setHovered:(BOOL)hovered {
    BOOL changed = hovered != _hovered;
    _hovered = hovered;
    [self refill:changed];
}
- (void)viewDidChangeEffectiveAppearance { [super viewDidChangeEffectiveAppearance]; [self refill:NO]; }
- (void)setEnabled:(BOOL)enabled { [super setEnabled:enabled]; self.alphaValue = enabled ? 1 : 0.4; [self refill:NO]; }
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; }
- (void)activate { if (self.enabled) [self performClick:nil]; }
@end
