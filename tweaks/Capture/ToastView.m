#import "Toast.h"

@interface DPCapToastBackground : NSVisualEffectView
@end

@implementation DPCapToastBackground
- (void)updateLayer {
    [super updateLayer];
    self.layer.borderColor = NSColor.separatorColor.CGColor;
}
@end

static NSView *DPCapToastContent(DPCapToaster *toast, NSString *text, NSArray<NSView *> *buttons, CGFloat height) {
    NSImageSymbolConfiguration *weight = [NSImageSymbolConfiguration configurationWithPointSize:12 weight:NSFontWeightSemibold];
    NSImageView *icon = [NSImageView imageViewWithImage:[[NSImage imageWithSystemSymbolName:@"checkmark" accessibilityDescription:nil] imageWithSymbolConfiguration:weight]];
    icon.contentTintColor = NSColor.secondaryLabelColor;
    NSTextField *label = toast.label = [NSTextField labelWithString:text];
    label.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    label.textColor = NSColor.labelColor;
    label.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [label.widthAnchor constraintLessThanOrEqualToConstant:320].active = YES;

    NSStackView *row = [NSStackView stackViewWithViews:@[ icon, label ]];
    row.spacing = 6;
    NSStackView *buttonRow = toast.buttons = [NSStackView stackViewWithViews:buttons];
    buttonRow.spacing = 6;
    buttonRow.hidden = !buttons.count;
    NSStackView *stack = toast.stack = [NSStackView stackViewWithViews:@[ row, buttonRow ]];
    stack.alignment = NSLayoutAttributeCenterY;
    stack.spacing = 16;
    // Plain: Dia's insets. With buttons, they sit as far in from the end as from the top, so their curves follow the toast's.
    CGFloat inset = (height - DPCapButtonHeight) / 2;
    stack.edgeInsets = buttons.count ? NSEdgeInsetsMake(0, 16, 0, inset) : NSEdgeInsetsMake(0, 12, 0, 14);
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    DPCapToastBackground *background = [DPCapToastBackground new];
    background.material = NSVisualEffectMaterialPopover;
    background.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    background.state = NSVisualEffectStateActive;
    background.wantsLayer = YES;
    background.layer.cornerRadius = height / 2;
    background.layer.cornerCurve = kCACornerCurveContinuous;
    background.layer.masksToBounds = YES;
    background.layer.borderWidth = 0.5;
    background.layer.borderColor = NSColor.separatorColor.CGColor;
    [background addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:background.leadingAnchor], [stack.trailingAnchor constraintEqualToAnchor:background.trailingAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:background.centerYAnchor],
    ]];
    return background;
}

static void DPCapPresent(NSWindow *window, NSView *over, NSString *text, DPCapToaster *toast, NSArray<NSView *> *buttons) {
    if (!window || !text.length) return;
    [DPCapToaster.current dismissNow];
    CGFloat height = buttons.count ? DPCapActionHeight : DPCapPlainHeight;
    NSView *content = DPCapToastContent(toast, text, buttons, height);
    [toast.stack layoutSubtreeIfNeeded];
    CGFloat width = ceil(toast.stack.fittingSize.width);

    NSRect area = over.window == window ? [window convertRectToScreen:[over convertRect:over.visibleRect toView:nil]] : window.frame;
    NSRect frame = NSMakeRect(round(NSMidX(area) - width / 2), NSMaxY(area) - DPCapTopInset - height, width, height);
    NSPanel *panel = toast.panel = [[NSPanel alloc] initWithContentRect:NSOffsetRect(frame, 0, DPCapDrop)
                                                              styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                                                backing:NSBackingStoreBuffered defer:NO];
    panel.opaque = NO;
    panel.backgroundColor = NSColor.clearColor;
    panel.hasShadow = YES;
    panel.releasedWhenClosed = NO;
    panel.ignoresMouseEvents = !buttons.count;
    panel.contentView = content;
    panel.alphaValue = 0;
    [window addChildWindow:panel ordered:NSWindowAbove];
    DPCapToaster.current = toast;

    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = DPCapFade;
        context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        panel.animator.alphaValue = 1;
        [panel.animator setFrame:frame display:YES];
    }];
    [toast fadeAfter:DPCapFade + (buttons.count ? DPCapActionHold : DPCapPlainHold)];
}

void DPCapToast(NSWindow *window, NSView *over, NSString *text) { DPCapPresent(window, over, text, [DPCapToaster new], @[]); }

void DPCapCopiedToast(NSWindow *window, NSView *over, NSString *text, NSImage *image, NSData *png, id page) {
    DPCapToaster *toast = [DPCapToaster new];
    toast.image = image;
    toast.png = png;
    toast.page = page;
    NSArray *buttons = png ? @[ [[DPCapPillButton alloc] initWithTitle:@"Save" primary:YES target:toast action:@selector(save:)],
                                [[DPCapPillButton alloc] initWithTitle:@"Share" primary:NO target:toast action:@selector(share:)] ] : @[];
    DPCapPresent(window, over, text, toast, buttons);
}

void DPCapSavedToast(NSWindow *window, NSView *over, NSString *text, NSURL *saved) {
    DPCapToaster *toast = [DPCapToaster new];
    toast.saved = saved;
    NSArray *buttons = saved ? @[ [[DPCapPillButton alloc] initWithTitle:@"Show in Finder" primary:NO target:toast action:@selector(reveal:)] ] : @[];
    DPCapPresent(window, over, text, toast, buttons);
}
