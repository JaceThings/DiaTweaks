#import "AddressPill.h"
#import "Patches/CommandBar/CommandBarOverlay.h"
#import "Patches/ExtensionsShortcut/ExtensionsShortcut.h"

@implementation DPSidebarAddressCell

- (void)drawWithFrame:(NSRect)frame inView:(NSView *)view {
    NSColor *fill = [NSColor.labelColor colorWithAlphaComponent:self.isHighlighted ? 0.16 : 0.08];
    [fill setFill];
    [[NSBezierPath bezierPathWithRoundedRect:frame xRadius:10 yRadius:10] fill];
    NSRect content = self.title.length ? NSInsetRect(frame, 10, 0) : frame;
    [super drawInteriorWithFrame:content inView:view];
}

@end

@interface DPSidebarExtensionsButton : NSButton
@end

@implementation DPSidebarExtensionsButton
+ (Class)cellClass { return DPSidebarAddressCell.class; }
@end

@implementation DPSidebarAddressRow {
    NSButton *_extensions;
}

- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _address = [[DPSidebarAddressPill alloc] initWithFrame:NSZeroRect];
    [self addSubview:_address];

    _extensions = [[DPSidebarExtensionsButton alloc] initWithFrame:NSZeroRect];
    _extensions.bordered = NO;
    _extensions.title = @"";
    _extensions.image = [NSImage imageWithSystemSymbolName:@"puzzlepiece.extension" accessibilityDescription:nil]
        ?: [NSImage imageWithSystemSymbolName:@"puzzlepiece" accessibilityDescription:nil];
    _extensions.imagePosition = NSImageOnly;
    _extensions.imageScaling = NSImageScaleNone;
    _extensions.target = self;
    _extensions.action = @selector(openExtensions:);
    _extensions.toolTip = @"Extensions";
    [_extensions setAccessibilityLabel:@"Extensions"];
    [self addSubview:_extensions];
    [self layoutControls];
    return self;
}

- (void)setFrameSize:(NSSize)size {
    [super setFrameSize:size];
    [self layoutControls];
}

- (void)layoutControls {
    CGFloat height = NSHeight(self.bounds), width = NSWidth(self.bounds);
    CGFloat extensionWidth = MIN(height, width / 3), gap = 6;
    _address.frame = NSMakeRect(0, 0, MAX(0, width - gap - extensionWidth), height);
    _extensions.frame = NSMakeRect(width - extensionWidth, 0, extensionWidth, height);
}

- (void)openExtensions:(NSButton *)sender {
    DPCloseAnchoredCommandBar(self.address);
    DPPopUpExtensionsAtView(sender);
}

@end
