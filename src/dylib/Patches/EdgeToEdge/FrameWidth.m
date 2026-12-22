#import "EdgeToEdge.h"
#import "Settings/Settings.h"

static CGFloat DPSelectedFrameWidth = -1;

CGFloat DPPageFrameWidth(void) { return DPSelectedFrameWidth; }

static void DPReadFrameWidth(void) {
    CGFloat width = DPSavedPageFrameWidth();
    if (width == DPSelectedFrameWidth) return;
    DPSelectedFrameWidth = width;
    if (DPEdgeToEdge.on) DPRelayoutContainers();
}

void DPInstallPageFrameWidth(void) {
    DPReadFrameWidth();
    [NSNotificationCenter.defaultCenter addObserverForName:DPPatchesDidChangeNotification object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *note) { DPReadFrameWidth(); }];
}

static CGFloat DPDefaultFrameWidth(void) {
    NSView *fallback = nil;
    for (NSView *container in DPContainers) {
        if (!container.window || container.hiddenOrHasHiddenAncestor || !DPRequestedFrame(container)) continue;
        if (container.window.isKeyWindow) return DPNativePageFrameWidth(container, DPRequestedFrame(container).rectValue);
        if (!fallback) fallback = container;
    }
    return fallback ? DPNativePageFrameWidth(fallback, DPRequestedFrame(fallback).rectValue) : DPWindowPadding;
}

@interface DPFrameWidthRow : NSStackView
@property NSSlider *slider;
@property NSTextField *value;
@property NSButton *resetButton;
@end

@implementation DPFrameWidthRow
- (void)refresh {
    CGFloat width = DPSavedPageFrameWidth();
    self.slider.doubleValue = width >= 0 ? width : DPDefaultFrameWidth();
    self.value.stringValue = self.slider.doubleValue == 0 ? @"None"
        : [NSString stringWithFormat:@"%g pt", self.slider.doubleValue];
    self.resetButton.enabled = self.slider.enabled && width >= 0;
}

- (void)setEnabled:(BOOL)enabled {
    self.slider.enabled = enabled;
    [self refresh];
}

- (void)applyWidth:(CGFloat)width {
    if (width >= 0) [DPSettingsDefaults() setDouble:width forKey:DPPageFrameWidthKey];
    else [DPSettingsDefaults() removeObjectForKey:DPPageFrameWidthKey];
    [self refresh];
    [NSNotificationCenter.defaultCenter postNotificationName:DPPatchesDidChangeNotification object:nil];
}

- (void)changeWidth:(CGFloat)width {
    CGFloat current = DPSavedPageFrameWidth();
    if (width == current) return [self refresh];
    if (current != 0 || !DPSavedOn(&DPSquareSidebarCorners)) {
        [self applyWidth:width];
        return;
    }

    [self refresh];
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"Restore the page frame?";
    alert.informativeText = @"This turns off Square Corners Next to Sidebar.";
    [alert addButtonWithTitle:@"Show Frame"];
    [alert addButtonWithTitle:@"Cancel"];
    DPPresentAlert(alert, self.window, ^(NSModalResponse response) {
        if (response != NSAlertFirstButtonReturn) return;
        DPSetPatch(&DPSquareSidebarCorners, NO, YES);
        [self applyWidth:width];
    });
}

- (void)tune:(NSSlider *)sender { [self changeWidth:round(sender.doubleValue)]; }

- (void)reset:(id)sender { [self changeWidth:-1]; }
@end

NSArray<NSView *> *DPPageFrameRows(void) {
    DPFrameWidthRow *row = [DPFrameWidthRow new];
    row.identifier = DPLeadingOption;
    row.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    row.alignment = NSLayoutAttributeCenterY;
    row.spacing = 8;
    row.slider = [NSSlider sliderWithValue:0 minValue:0 maxValue:DPMaxPageFrameWidth target:row action:@selector(tune:)];
    row.slider.continuous = NO;
    row.slider.accessibilityLabel = @"Frame around the page";
    [row.slider setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    [row.slider.widthAnchor constraintGreaterThanOrEqualToConstant:96].active = YES;
    row.value = [NSTextField labelWithString:@""];
    row.value.alignment = NSTextAlignmentRight;
    row.value.textColor = NSColor.secondaryLabelColor;
    [row.value.widthAnchor constraintEqualToConstant:42].active = YES;
    NSImage *icon = [NSImage imageWithSystemSymbolName:@"arrow.counterclockwise" accessibilityDescription:@"Reset to Dia’s default"];
    row.resetButton = [NSButton buttonWithImage:icon target:row action:@selector(reset:)];
    row.resetButton.bordered = NO;
    row.resetButton.controlSize = NSControlSizeSmall;
    row.resetButton.toolTip = @"Reset to Dia’s default frame width";
    row.resetButton.accessibilityLabel = row.resetButton.toolTip;
    [row addArrangedSubview:[NSTextField labelWithString:@"Frame around the page"]];
    [row addArrangedSubview:row.slider];
    [row addArrangedSubview:row.value];
    [row addArrangedSubview:row.resetButton];
    [row refresh];
    return @[ row ];
}
