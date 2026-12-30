#import "Toast.h"

static DPCapToaster *DPCapCurrentToast;

@implementation DPCapToaster

+ (DPCapToaster *)current { return DPCapCurrentToast; }

+ (void)setCurrent:(DPCapToaster *)toast { DPCapCurrentToast = toast; }

- (void)showButtons:(NSArray<NSView *> *)buttons {
    for (NSView *old in self.buttons.arrangedSubviews.copy) [self.buttons removeArrangedSubview:old], [old removeFromSuperview];
    for (NSView *button in buttons) [self.buttons addArrangedSubview:button];
    self.buttons.hidden = !buttons.count;
}

// Keeps the toast centred where it is as its text or buttons change.
- (void)refit {
    NSPanel *panel = self.panel;
    [self.stack layoutSubtreeIfNeeded];
    NSRect frame = panel.frame;
    CGFloat width = ceil(self.stack.fittingSize.width);
    frame.origin.x = round(NSMidX(frame) - width / 2);
    frame.size.width = width;
    [panel setFrame:frame display:YES];
}

- (void)fadeAfter:(NSTimeInterval)delay {
    [self.timer invalidate];
    __weak DPCapToaster *weakSelf = self;
    self.timer = [NSTimer scheduledTimerWithTimeInterval:delay repeats:NO block:^(NSTimer *timer) {
        DPCapToaster *toast = weakSelf;
        if (!toast || toast.dismissed) return;
        if (toast.holding || NSPointInRect(NSEvent.mouseLocation, toast.panel.frame)) return [toast fadeAfter:1];
        [toast dismiss];
    }];
}

- (void)dismissNow {
    self.dismissed = YES;
    [self.timer invalidate];
    [self.panel.parentWindow removeChildWindow:self.panel];
    [self.panel orderOut:nil];
    if (DPCapCurrentToast == self) DPCapCurrentToast = nil;
}

- (void)dismiss {
    if (self.dismissed) return;
    self.dismissed = YES;
    [self.timer invalidate];
    NSPanel *panel = self.panel;
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = DPCapFade;
        context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
        panel.animator.alphaValue = 0;
        [panel.animator setFrame:NSOffsetRect(panel.frame, 0, DPCapDrop) display:YES];
    } completionHandler:^{
        [panel.parentWindow removeChildWindow:panel];
        [panel orderOut:nil];
    }];
    if (DPCapCurrentToast == self) DPCapCurrentToast = nil;
}

- (void)save:(id)sender {
    NSURL *url = DPCapSaveToDownloads(self.image, self.png, self.page);
    self.label.stringValue = url ? @"Saved to Downloads" : @"Couldn’t save to Downloads";
    if (url) {
        self.saved = url;
        [self showButtons:@[ [[DPCapPillButton alloc] initWithTitle:@"Show in Finder" primary:NO target:self action:@selector(reveal:)] ]];
        [self fadeAfter:4];
    }
    [self refit];
}

- (void)share:(NSView *)sender {
    NSURL *file = self.saved ?: DPCapWriteTemporary(self.png, self.page);
    if (!file) return NSBeep();
    self.picker = [[NSSharingServicePicker alloc] initWithItems:@[ file ]];
    self.picker.delegate = self;
    self.holding = YES;
    [self.picker showRelativeToRect:sender.bounds ofView:sender preferredEdge:NSRectEdgeMinY];
}

- (void)sharingServicePicker:(NSSharingServicePicker *)picker didChooseSharingService:(NSSharingService *)service {
    self.holding = NO;
    [self fadeAfter:service ? 0.5 : 3];
}

- (void)reveal:(id)sender {
    if (self.saved) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ self.saved ]];
    [self dismiss];
}

@end
