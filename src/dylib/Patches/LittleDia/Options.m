#import "LittleDia.h"
#import <objc/message.h>

static NSString *const DPWidthKey = @"littleDiaWidth", *const DPHeightKey = @"littleDiaHeight",
                       *const DPPlacementKey = @"littleDiaPlacement",
                       *const DPFrameKey = @"littleDiaFrame",
                       *const DPSavedWidthKey = @"littleDiaSavedWidth", *const DPSavedHeightKey = @"littleDiaSavedHeight",
                       *const DPSavedOriginXKey = @"littleDiaSavedOriginX", *const DPSavedOriginYKey = @"littleDiaSavedOriginY",
                       *const DPAutoCloseKey = @"littleDiaAutoCloseMinutes";

static double DPSavedSetting(NSString *key, double fallback, double low, double high) {
    NSUserDefaults *defaults = DPSettingsDefaults();
    id raw = [defaults objectForKey:key];
    if (!raw) return fallback;
    double value = [defaults doubleForKey:key];
    if (!isfinite(value) || value <= 0) return fallback;
    return MIN(MAX(round(value), low), high);
}

NSSize DPLittleDiaSize(void) {
    return NSMakeSize(DPSavedSetting(DPWidthKey, DPLittleDiaDefaultWidth, DPLittleDiaMinWidth, DPLittleDiaMaxWidth),
                      DPSavedSetting(DPHeightKey, DPLittleDiaDefaultHeight, DPLittleDiaMinHeight, DPLittleDiaMaxHeight));
}

static NSString *DPLittleDiaPlacement(void) {
    // Unknown values already fall back to top right in both the menu and frame calculation.
    return [DPSettingsDefaults() stringForKey:DPPlacementKey] ?: DPLittleDiaDefaultPlacement;
}

static const int DPAutoClosePresets[] = { 0, 120, 360, 720, 1440 };

// Legacy intervals round up so an upgrade never closes a window sooner.
static double DPLittleDiaAutoCloseMinutes(void) {
    double raw = [DPSettingsDefaults() doubleForKey:DPAutoCloseKey];
    if (!isfinite(raw) || raw <= 0) return 0;
    for (size_t i = 1; i < sizeof DPAutoClosePresets / sizeof *DPAutoClosePresets; i++)
        if (raw <= DPAutoClosePresets[i]) return DPAutoClosePresets[i];
    return 0;
}

static void DPRefreshLittleDiaOptionsStatus(void);

static NSRect DPLittleDiaSavedFrame(void) {
    NSString *saved = [DPSettingsDefaults() stringForKey:DPFrameKey];
    return saved ? NSRectFromString(saved) : NSZeroRect;
}

static NSSize DPLittleDiaSavedSizeValue(void) {
    NSUserDefaults *defaults = DPSettingsDefaults();
    if ([defaults objectForKey:DPSavedWidthKey] && [defaults objectForKey:DPSavedHeightKey]) {
        double w = [defaults doubleForKey:DPSavedWidthKey], h = [defaults doubleForKey:DPSavedHeightKey];
        if (isfinite(w) && isfinite(h) && w >= DPLittleDiaMinWidth && h >= DPLittleDiaMinHeight) {
            return NSMakeSize(round(w), round(h));
        }
    }
    NSRect legacy = DPLittleDiaSavedFrame();
    BOOL ok = legacy.size.width >= DPLittleDiaMinWidth && legacy.size.height >= DPLittleDiaMinHeight;
    return ok ? NSMakeSize(round(legacy.size.width), round(legacy.size.height)) : NSZeroSize;
}

static NSPoint DPReadSavedOrigin(BOOL *outHas) {
    NSUserDefaults *defaults = DPSettingsDefaults();
    if ([defaults objectForKey:DPSavedOriginXKey] && [defaults objectForKey:DPSavedOriginYKey]) {
        double x = [defaults doubleForKey:DPSavedOriginXKey], y = [defaults doubleForKey:DPSavedOriginYKey];
        if (isfinite(x) && isfinite(y)) {
            if (outHas) *outHas = YES;
            return NSMakePoint(round(x), round(y));
        }
    }
    NSRect legacy = DPLittleDiaSavedFrame();
    BOOL ok = !NSIsEmptyRect(legacy) && isfinite(legacy.origin.x) && isfinite(legacy.origin.y);
    if (outHas) *outHas = ok;
    return ok ? NSMakePoint(round(legacy.origin.x), round(legacy.origin.y)) : NSZeroPoint;
}

static BOOL DPLittleDiaHasSavedSize(void) {
    return !NSEqualSizes(DPLittleDiaSavedSizeValue(), NSZeroSize);
}

static BOOL DPLittleDiaHasSavedOrigin(void) {
    BOOL has = NO;
    DPReadSavedOrigin(&has);
    return has;
}

void DPSaveLittleDiaUserSize(NSSize size) {
    if (!isfinite(size.width) || !isfinite(size.height)) return;
    if (size.width < DPLittleDiaMinWidth || size.height < DPLittleDiaMinHeight) return;
    NSUserDefaults *defaults = DPSettingsDefaults();
    [defaults setDouble:round(size.width) forKey:DPSavedWidthKey];
    [defaults setDouble:round(size.height) forKey:DPSavedHeightKey];
    DPRefreshLittleDiaOptionsStatus();
}

void DPSaveLittleDiaUserOrigin(NSPoint origin) {
    if (!isfinite(origin.x) || !isfinite(origin.y)) return;
    NSUserDefaults *defaults = DPSettingsDefaults();
    [defaults setDouble:round(origin.x) forKey:DPSavedOriginXKey];
    [defaults setDouble:round(origin.y) forKey:DPSavedOriginYKey];
    DPRefreshLittleDiaOptionsStatus();
}

static void DPResetLittleDiaSavedGeometry(void) {
    NSUserDefaults *defaults = DPSettingsDefaults();
    [defaults removeObjectForKey:DPSavedWidthKey];
    [defaults removeObjectForKey:DPSavedHeightKey];
    [defaults removeObjectForKey:DPSavedOriginXKey];
    [defaults removeObjectForKey:DPSavedOriginYKey];
    [defaults removeObjectForKey:DPFrameKey];
    DPClearLittleDiaPendingGeometry();
    DPRefreshLittleDiaOptionsStatus();
}

// Fit a rect strictly inside `visible` (shrinking only when larger than visible) without mutating saved preferences.
NSRect DPLittleDiaFitFrameInRect(NSRect frame, NSRect visible) {
    if (NSIsEmptyRect(visible)) return frame;
    CGFloat w = MIN(MAX(round(NSWidth(frame)), DPLittleDiaMinWidth), NSWidth(visible));
    CGFloat h = MIN(MAX(round(NSHeight(frame)), DPLittleDiaMinHeight), NSHeight(visible));
    CGFloat x = round(MIN(MAX(NSMinX(frame), NSMinX(visible)), NSMaxX(visible) - w));
    CGFloat y = round(MIN(MAX(NSMinY(frame), NSMinY(visible)), NSMaxY(visible) - h));
    return NSMakeRect(x, y, w, h);
}

static NSPoint DPOriginForPlacement(NSString *placement, NSSize size, NSRect visible) {
    CGFloat insetX = MIN(DPLittleDiaEdgeInset, MAX(0, (NSWidth(visible) - size.width) / 2));
    CGFloat insetY = MIN(DPLittleDiaEdgeInset, MAX(0, (NSHeight(visible) - size.height) / 2));
    if ([placement isEqualToString:@"center"])
        return NSMakePoint(round(NSMidX(visible) - size.width / 2), round(NSMidY(visible) - size.height / 2));
    if ([placement isEqualToString:@"topLeft"])
        return NSMakePoint(round(NSMinX(visible) + insetX), round(NSMaxY(visible) - insetY - size.height));
    if ([placement isEqualToString:@"bottomRight"])
        return NSMakePoint(round(NSMaxX(visible) - insetX - size.width), round(NSMinY(visible) + insetY));
    if ([placement isEqualToString:@"bottomLeft"])
        return NSMakePoint(round(NSMinX(visible) + insetX), round(NSMinY(visible) + insetY));
    // Default: topRight (20 pt inset, matching Little Arc and YAB).
    return NSMakePoint(round(NSMaxX(visible) - insetX - size.width), round(NSMaxY(visible) - insetY - size.height));
}

NSRect DPLittleDiaComputeFrame(NSArray<NSValue *> *screenFrames, NSArray<NSValue *> *visibleFrames, NSPoint mouse, NSArray<NSValue *> *openLittleFrames) {
    NSUInteger count = MIN(screenFrames.count, visibleFrames.count);
    if (!count) return NSMakeRect(0, 0, DPLittleDiaDefaultWidth, DPLittleDiaDefaultHeight);

    NSUInteger pointerIdx = 0;
    for (NSUInteger i = 0; i < count; i++) {
        if (NSMouseInRect(mouse, screenFrames[i].rectValue, NO)) {
            pointerIdx = i;
            break;
        }
    }

    NSSize wanted = DPLittleDiaRemember.on ? DPLittleDiaSavedSizeValue() : NSZeroSize;
    if (NSEqualSizes(wanted, NSZeroSize)) wanted = DPLittleDiaSize();

    // A disconnected display must not erase the saved position.
    BOOL useSavedOrigin = NO;
    NSPoint savedOrigin = DPLittleDiaRememberPosition.on ? DPReadSavedOrigin(&useSavedOrigin) : NSZeroPoint;
    NSUInteger targetIdx = pointerIdx;
    if (useSavedOrigin) {
        NSRect probe = { savedOrigin, wanted };
        CGFloat bestArea = 0;
        for (NSUInteger i = 0; i < count; i++) {
            NSRect overlap = NSIntersectionRect(probe, screenFrames[i].rectValue);
            CGFloat area = NSWidth(overlap) * NSHeight(overlap);
            if (area <= bestArea || NSWidth(overlap) < MIN(120, wanted.width * 0.25)
                || NSHeight(overlap) < MIN(80, wanted.height * 0.25)) continue;
            bestArea = area;
            targetIdx = i;
        }
        useSavedOrigin = bestArea > 0;
    }
    NSRect visible = visibleFrames[targetIdx].rectValue;
    NSSize fittedSize = wanted;
    if (wanted.width > NSWidth(visible)) fittedSize.width = MAX(DPLittleDiaMinWidth, round(NSWidth(visible) * 0.9));
    if (wanted.height > NSHeight(visible)) fittedSize.height = MAX(DPLittleDiaMinHeight, round(NSHeight(visible) * 0.9));

    NSPoint origin = useSavedOrigin ? savedOrigin : DPOriginForPlacement(DPLittleDiaPlacement(), fittedSize, visible);
    NSRect result = NSMakeRect(origin.x, origin.y, fittedSize.width, fittedSize.height);

    for (NSValue *value in openLittleFrames) {
        NSRect other = value.rectValue;
        if (!NSIntersectsRect(other, visible)) continue;
        if (useSavedOrigin && (fabs(NSMinX(other) - origin.x) > 4 || fabs(NSMinY(other) - origin.y) > 4)) continue;
        result.origin.x = NSMinX(other) - DPLittleDiaCascadeStep;
        result.origin.y = NSMinY(other) - DPLittleDiaCascadeStep;
        break;
    }
    return DPLittleDiaFitFrameInRect(result, visible);
}

@interface DPDefaultSizeRow : NSView <NSTextFieldDelegate>
@property (nonatomic, strong) NSTextField *widthField;
@property (nonatomic, strong) NSTextField *heightField;
@property (nonatomic, strong) NSButton *resetDefaultsButton;
@end

@implementation DPDefaultSizeRow

- (void)refreshResetButton {
    NSSize cur = DPLittleDiaSize();
    BOOL differs = fabs(cur.width - DPLittleDiaDefaultWidth) >= 0.5 || fabs(cur.height - DPLittleDiaDefaultHeight) >= 0.5;
    self.resetDefaultsButton.enabled = self.widthField.enabled && differs;
}

- (void)setEnabled:(BOOL)enabled {
    self.widthField.enabled = enabled;
    self.heightField.enabled = enabled;
    [self refreshResetButton];
}

- (void)dimensionBoundsFor:(NSControl *)control key:(NSString **)outKey low:(double *)outLow high:(double *)outHigh fallback:(double *)outFallback {
    BOOL isWidth = (control == self.widthField);
    if (outKey) *outKey = isWidth ? DPWidthKey : DPHeightKey;
    if (outLow) *outLow = isWidth ? DPLittleDiaMinWidth : DPLittleDiaMinHeight;
    if (outHigh) *outHigh = isWidth ? DPLittleDiaMaxWidth : DPLittleDiaMaxHeight;
    if (outFallback) *outFallback = isWidth ? DPLittleDiaDefaultWidth : DPLittleDiaDefaultHeight;
}

- (void)commitField:(NSTextField *)sender {
    NSString *key = nil;
    double low = 0, high = 0, fallback = 0;
    [self dimensionBoundsFor:sender key:&key low:&low high:&high fallback:&fallback];
    NSString *trimmed = [sender.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSScanner *scanner = [NSScanner scannerWithString:trimmed];
    double parsed = 0;
    BOOL valid = trimmed.length && [scanner scanDouble:&parsed] && scanner.isAtEnd && isfinite(parsed) && parsed > 0;
    double value = valid ? round(MIN(MAX(parsed, low), high)) : DPSavedSetting(key, fallback, low, high);
    sender.stringValue = [NSString stringWithFormat:@"%.0f", value];
    [DPSettingsDefaults() setDouble:value forKey:key];
    [self refreshResetButton];
}

- (void)resetDefaultDimensions:(id)sender {
    NSUserDefaults *defaults = DPSettingsDefaults();
    [defaults setDouble:DPLittleDiaDefaultWidth forKey:DPWidthKey];
    [defaults setDouble:DPLittleDiaDefaultHeight forKey:DPHeightKey];
    self.widthField.stringValue = [NSString stringWithFormat:@"%.0f", DPLittleDiaDefaultWidth];
    self.heightField.stringValue = [NSString stringWithFormat:@"%.0f", DPLittleDiaDefaultHeight];
    [self refreshResetButton];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification {
    if (notification.object == self.widthField || notification.object == self.heightField) {
        [self commitField:notification.object];
    }
}

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)command {
    double step = 0;
    if (command == @selector(moveUp:)) step = 10;
    else if (command == @selector(moveDown:)) step = -10;
    else if (command == @selector(moveUpAndModifySelection:)) step = 100;
    else if (command == @selector(moveDownAndModifySelection:)) step = -100;
    if (step == 0 || (control != self.widthField && control != self.heightField)) return NO;
    NSString *key = nil;
    double low = 0, high = 0, fallback = 0;
    [self dimensionBoundsFor:control key:&key low:&low high:&high fallback:&fallback];
    double current = textView.string.doubleValue;
    if (!isfinite(current) || current <= 0) current = DPSavedSetting(key, fallback, low, high);
    double next = round(MIN(MAX(current + step, low), high));
    ((NSTextField *)control).stringValue = [NSString stringWithFormat:@"%.0f", next];
    [DPSettingsDefaults() setDouble:next forKey:key];
    [self refreshResetButton];
    [textView selectAll:nil];
    return YES;
}

@end

static NSTextField *DPMakeCompactDimensionField(double value, NSString *accessibilityLabel, id target) {
    NSTextField *field = [NSTextField textFieldWithString:[NSString stringWithFormat:@"%.0f", round(value)]];
    field.alignment = NSTextAlignmentRight;
    field.controlSize = NSControlSizeSmall;
    field.font = [NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightRegular];
    field.bezelStyle = NSTextFieldRoundedBezel;
    field.accessibilityLabel = accessibilityLabel;
    field.target = target;
    field.delegate = target;
    field.action = @selector(commitField:);
    [field.widthAnchor constraintEqualToConstant:58].active = YES;
    return field;
}

static NSTextField *DPMakeDimensionTag(NSString *text) {
    NSTextField *tag = [NSTextField labelWithString:text];
    tag.font = [NSFont systemFontOfSize:11 weight:NSFontWeightMedium];
    tag.textColor = NSColor.secondaryLabelColor;
    return tag;
}

static NSView *DPAlignedSettingRow(NSView *row, NSView *leading, NSView *trailing);

static DPDefaultSizeRow *DPMakeDefaultSizeRow(NSSize size) {
    DPDefaultSizeRow *row = [DPDefaultSizeRow new];

    NSTextField *label = [NSTextField labelWithString:@"Default Window Size"];
    label.font = [NSFont systemFontOfSize:13];
    label.textColor = NSColor.labelColor;

    NSButton *resetIcon = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"arrow.counterclockwise" accessibilityDescription:@"Reset default window size"]
                                             target:row
                                             action:@selector(resetDefaultDimensions:)];
    resetIcon.bordered = NO;
    resetIcon.bezelStyle = NSBezelStyleInline;
    resetIcon.controlSize = NSControlSizeSmall;
    resetIcon.contentTintColor = NSColor.secondaryLabelColor;
    resetIcon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:11 weight:NSFontWeightMedium];
    resetIcon.accessibilityLabel = @"Reset default window size";
    resetIcon.toolTip = [NSString stringWithFormat:@"Reset default window size to %.0f×%.0f pt", DPLittleDiaDefaultWidth, DPLittleDiaDefaultHeight];
    [resetIcon.widthAnchor constraintEqualToConstant:20].active = YES;
    [resetIcon.heightAnchor constraintEqualToConstant:20].active = YES;

    NSTextField *wTag = DPMakeDimensionTag(@"W");
    NSTextField *widthField = DPMakeCompactDimensionField(size.width, @"Default window width in points", row);
    NSTextField *times = DPMakeDimensionTag(@"×");
    NSTextField *hTag = DPMakeDimensionTag(@"H");
    NSTextField *heightField = DPMakeCompactDimensionField(size.height, @"Default window height in points", row);
    NSTextField *unit = DPMakeDimensionTag(@"pt");

    NSStackView *trailing = [NSStackView stackViewWithViews:@[ resetIcon, wTag, widthField, times, hTag, heightField, unit ]];
    trailing.spacing = 6;
    trailing.alignment = NSLayoutAttributeCenterY;
    [trailing setCustomSpacing:8 afterView:resetIcon];
    [trailing setCustomSpacing:4 afterView:wTag];
    [trailing setCustomSpacing:4 afterView:hTag];
    [trailing setCustomSpacing:5 afterView:heightField];

    DPAlignedSettingRow(row, label, trailing);

    row.widthField = widthField;
    row.heightField = heightField;
    row.resetDefaultsButton = resetIcon;
    [row refreshResetButton];
    return row;
}

static void DPPopulateAutoCloseMenu(NSPopUpButton *popUp, NSTextField *noteLabel) {
    [popUp removeAllItems];
    double raw = [DPSettingsDefaults() doubleForKey:DPAutoCloseKey];
    double normalized = DPLittleDiaAutoCloseMinutes();
    for (size_t i = 0; i < sizeof DPAutoClosePresets / sizeof *DPAutoClosePresets; i++) {
        int minutes = DPAutoClosePresets[i];
        [popUp addItemWithTitle:minutes ? [NSString stringWithFormat:@"%d hours", minutes / 60] : @"Off"];
        popUp.lastItem.representedObject = @(minutes);
        if (minutes == normalized) [popUp selectItem:popUp.lastItem];
    }
    noteLabel.hidden = !isfinite(raw) || raw <= 0 || raw == normalized;
    if (!noteLabel.hidden) {
        noteLabel.stringValue = [NSString stringWithFormat:@"Previous value (%.0f min) now uses %@.", raw, popUp.titleOfSelectedItem];
    }
}

@interface DPLittleDiaOptionsController : NSObject
@property (nonatomic, weak) NSTextField *autoCloseNote;
@property (nonatomic, weak) NSButton *resetButton;
@property (nonatomic, weak) NSTextField *statusLabel;
@end

@interface DPResetSavedRow : NSView
@property (nonatomic, strong) DPLittleDiaOptionsController *controller;
@end

@implementation DPResetSavedRow
- (void)setEnabled:(BOOL)enabled {
    self.controller.resetButton.enabled = enabled && (DPLittleDiaHasSavedSize() || DPLittleDiaHasSavedOrigin());
}
@end

@implementation DPLittleDiaOptionsController

- (void)refreshStatus {
    if (!self.statusLabel) return;
    NSSize s = DPLittleDiaSavedSizeValue();
    BOOL hasSize = !NSEqualSizes(s, NSZeroSize), hasOrigin = DPLittleDiaHasSavedOrigin();
    if (hasSize && hasOrigin) {
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Custom size (%.0f×%.0f pt) and position saved.", s.width, s.height];
    } else if (hasSize) {
        self.statusLabel.stringValue = [NSString stringWithFormat:@"Custom size saved (%.0f×%.0f pt).", s.width, s.height];
    } else if (hasOrigin) {
        self.statusLabel.stringValue = @"Custom position saved.";
    } else {
        self.statusLabel.stringValue = @"Using defaults above.";
    }
    self.resetButton.enabled = hasSize || hasOrigin;
}

- (void)pickPlacement:(NSPopUpButton *)sender {
    NSString *value = sender.selectedItem.representedObject;
    if (![value isKindOfClass:NSString.class]) return;
    NSUserDefaults *defaults = DPSettingsDefaults();
    [defaults setObject:value forKey:DPPlacementKey];
    if (![defaults objectForKey:DPSavedWidthKey] && [defaults objectForKey:DPFrameKey])
        DPSaveLittleDiaUserSize(DPLittleDiaSavedSizeValue());
    for (NSString *key in @[ DPSavedOriginXKey, DPSavedOriginYKey, DPFrameKey ]) [defaults removeObjectForKey:key];
    DPClearLittleDiaPendingGeometry();
    [self refreshStatus];
}

- (void)pickAutoClose:(NSPopUpButton *)sender {
    NSNumber *minutes = sender.selectedItem.representedObject;
    if (![minutes isKindOfClass:NSNumber.class]) return;
    [DPSettingsDefaults() setDouble:minutes.doubleValue forKey:DPAutoCloseKey];
    self.autoCloseNote.hidden = YES;
    DPSyncLittleDiaAutoClose();
}

- (void)resetSaved:(id)sender {
    DPResetLittleDiaSavedGeometry();
}

@end

static NSView *DPAlignedSettingRow(NSView *row, NSView *leading, NSView *trailing) {
    leading.translatesAutoresizingMaskIntoConstraints = NO;
    trailing.translatesAutoresizingMaskIntoConstraints = NO;
    [row addSubview:leading];
    [row addSubview:trailing];
    [trailing setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
    [NSLayoutConstraint activateConstraints:@[
        [leading.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
        [leading.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [leading.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor],
        [leading.bottomAnchor constraintLessThanOrEqualToAnchor:row.bottomAnchor],
        [trailing.leadingAnchor constraintGreaterThanOrEqualToAnchor:leading.trailingAnchor constant:12],
        [trailing.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
        [trailing.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [trailing.topAnchor constraintGreaterThanOrEqualToAnchor:row.topAnchor],
        [trailing.bottomAnchor constraintLessThanOrEqualToAnchor:row.bottomAnchor],
    ]];
    return row;
}

static __weak DPLittleDiaOptionsController *gOptionsController;

static void DPRefreshLittleDiaOptionsStatus(void) {
    [gOptionsController refreshStatus];
}

NSArray<NSView *> *DPLittleDiaRows(void) {
    NSSize size = DPLittleDiaSize();
    DPLittleDiaOptionsController *controller = [DPLittleDiaOptionsController new];
    gOptionsController = controller;

    DPDefaultSizeRow *defaultSizeRow = DPMakeDefaultSizeRow(size);

    NSTextField *placementLabel = [NSTextField labelWithString:@"Opening Position"];
    placementLabel.font = [NSFont systemFontOfSize:13];
    NSPopUpButton *placementPopUp = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    placementPopUp.controlSize = NSControlSizeSmall;
    NSArray<NSArray<NSString *> *> *choices = @[
        @[ @"Top Right (Default)", DPLittleDiaDefaultPlacement ],
        @[ @"Center", @"center" ],
        @[ @"Top Left", @"topLeft" ],
        @[ @"Bottom Right", @"bottomRight" ],
        @[ @"Bottom Left", @"bottomLeft" ],
    ];
    NSString *currentPlacement = DPLittleDiaPlacement();
    for (NSArray<NSString *> *pair in choices) {
        [placementPopUp addItemWithTitle:pair[0]];
        placementPopUp.lastItem.representedObject = pair[1];
        if ([pair[1] isEqualToString:currentPlacement]) [placementPopUp selectItem:placementPopUp.lastItem];
    }
    placementPopUp.target = controller;
    placementPopUp.action = @selector(pickPlacement:);
    NSView *placementRow = DPAlignedSettingRow([NSView new], placementLabel, placementPopUp);

    NSTextField *autoCloseLabel = [NSTextField labelWithString:@"Auto-Close Inactive Little Dia"];
    autoCloseLabel.font = [NSFont systemFontOfSize:13];
    NSTextField *autoCloseNote = [NSTextField labelWithString:@""];
    autoCloseNote.font = [NSFont systemFontOfSize:11];
    autoCloseNote.textColor = NSColor.secondaryLabelColor;
    NSStackView *autoCloseText = [NSStackView stackViewWithViews:@[ autoCloseLabel, autoCloseNote ]];
    autoCloseText.orientation = NSUserInterfaceLayoutOrientationVertical;
    autoCloseText.alignment = NSLayoutAttributeLeading;
    autoCloseText.spacing = 2;
    NSPopUpButton *autoClosePopUp = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    autoClosePopUp.controlSize = NSControlSizeSmall;
    DPPopulateAutoCloseMenu(autoClosePopUp, autoCloseNote);
    autoClosePopUp.target = controller;
    autoClosePopUp.action = @selector(pickAutoClose:);
    NSView *autoCloseRow = DPAlignedSettingRow([NSView new], autoCloseText, autoClosePopUp);

    NSTextField *resetTitle = [NSTextField labelWithString:@"Saved Size & Position"];
    resetTitle.font = [NSFont systemFontOfSize:13];
    NSTextField *status = [NSTextField labelWithString:@""];
    status.font = [NSFont systemFontOfSize:11];
    status.textColor = NSColor.secondaryLabelColor;
    NSStackView *resetText = [NSStackView stackViewWithViews:@[ resetTitle, status ]];
    resetText.orientation = NSUserInterfaceLayoutOrientationVertical;
    resetText.alignment = NSLayoutAttributeLeading;
    resetText.spacing = 2;
    NSButton *resetBtn = [NSButton buttonWithTitle:@"Reset Saved Size & Position" target:controller action:@selector(resetSaved:)];
    resetBtn.controlSize = NSControlSizeSmall;
    DPResetSavedRow *resetRow = [DPResetSavedRow new];
    DPAlignedSettingRow(resetRow, resetText, resetBtn);
    resetRow.controller = controller;

    controller.autoCloseNote = autoCloseNote;
    controller.resetButton = resetBtn;
    controller.statusLabel = status;
    [controller refreshStatus];

    return @[ placementRow, defaultSizeRow, autoCloseRow, resetRow ];
}

#pragma mark - Escape

extern DPPatch DPLittleDiaEscape;

static BOOL DPHasCommandBarOverlay(NSWindow *window) {
    for (NSView *sub in window.contentView.subviews)
        if (DPIsKind(sub, "DPCommandBarOverlay") && !sub.isHidden) return YES;
    return NO;
}

static BOOL DPHasPeekCard(NSWindow *window) {
    return DPFindView(window.contentView, ^BOOL(NSView *view) { return DPIsKind(view, "DPPeekCard") && !view.isHiddenOrHasHiddenAncestor; }) != nil;
}

// Peek's and CommandBar's monitors take Escape too and may run first or second, so stand aside while either or a sheet is open.
static BOOL DPEscapeCloses(NSEvent *event) {
    if (!DPLittleDia.on || event.keyCode != 53 || event.isARepeat) return NO;
    NSEventModifierFlags mods = event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagShift | NSEventModifierFlagOption | NSEventModifierFlagControl);
    NSWindow *window = event.window;
    if (mods || !window.isKeyWindow || !DPIsLittleDiaWindow(window)) return NO;
    // Escape leaves video fullscreen even when the close shortcut is disabled.
    if (DPLittleDiaWindowIsMediaFullScreen(window)) {
        DPExitLittleDiaWindowMediaFullScreen(window, YES);
        return YES;
    }
    if (!DPLittleDiaEscape.on) return NO;
    if (window.attachedSheet || DPLittleDiaWindowIsPromoted(window)
        || (window.styleMask & NSWindowStyleMaskFullScreen) || DPHasPeekCard(window) || DPHasCommandBarOverlay(window)) return NO;
    NSResponder *responder = window.firstResponder;
    if ([responder isKindOfClass:NSText.class] && [(NSText *)responder isFieldEditor]) return NO;
    if ([responder conformsToProtocol:@protocol(NSTextInputClient)] && [(id<NSTextInputClient>)responder hasMarkedText]) return NO;
    [window performClose:nil];
    return YES;
}

static id gEscapeMonitor;

void DPSyncLittleDiaEscape(void) {
    BOOL need = DPLittleDia.on && (DPLittleDiaEscape.on || DPLittleDiaAnyMediaFullScreen());
    DPSyncMonitor(&gEscapeMonitor, need, NSEventMaskKeyDown, ^NSEvent *(NSEvent *event) {
        return DPEscapeCloses(event) ? nil : event;
    });
}

static void DPApplyEscape(DPPatch *patch) { DPSyncLittleDiaEscape(); }


#pragma mark - Safe Optional Inactive Auto-Close

static char DPAutoCloseTimerKey, DPAutoCloseLastActivityKey;

static BOOL DPPageBool(id page, SEL sel, BOOL unknownFallback) {
    if (![page respondsToSelector:sel]) return unknownFallback;
    return ((BOOL (*)(id, SEL))objc_msgSend)(page, sel);
}

static BOOL DPURLIsSensitiveAuthOrCheckout(NSURL *url) {
    if (!url) return YES;
    NSString *scheme = url.scheme.lowercaseString ?: @"";
    if ([scheme isEqualToString:@"about"]) return ![url.absoluteString.lowercaseString isEqualToString:@"about:blank"];
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return YES;
    NSString *host = url.host.lowercaseString ?: @"";
    NSString *path = url.path.lowercaseString ?: @"";
    NSString *query = url.query.lowercaseString ?: @"";
    NSString *combined = [NSString stringWithFormat:@"%@/%@?%@", host, path, query];
    static NSArray<NSString *> *sensitive;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        sensitive = @[ @"login", @"signin", @"sign-in", @"sign_in", @"signup", @"sign-up", @"sign_up",
                       @"logout", @"oauth", @"openid", @"saml", @"sso", @"authorize", @"consent",
                       @"2fa", @"mfa", @"otp", @"passkey", @"password", @"reset-password", @"recover",
                       @"checkout", @"payment", @"billing", @"callback", @"code=", @"id_token=",
                       @"access_token=", @"auth/", @"/auth", @"accounts." ];
    });
    for (NSString *token in sensitive) {
        if ([combined containsString:token]) return YES;
    }
    return NO;
}

static BOOL DPLittleDiaWindowSafeToAutoClose(NSWindow *window, NSTimeInterval now) {
    double minutes = DPLittleDiaAutoCloseMinutes();
    if (!DPLittleDia.on || minutes <= 0 || !window) return NO;
    if (!DPIsLittleDiaWindow(window) || DPLittleDiaWindowIsPromoted(window) || DPLittleDiaWindowIsPromotionPending(window) || DPLittleDiaWindowIsClosed(window)) return NO;
    if (DPLittleDiaWindowIsMediaFullScreen(window)) return NO;
    if (window.isKeyWindow || window.attachedSheet || !window.visible) return NO;
    if (window.styleMask & NSWindowStyleMaskFullScreen) return NO;
    NSResponder *responder = window.firstResponder;
    if ([responder isKindOfClass:NSText.class] && [(NSText *)responder isFieldEditor]) return NO;
    NSNumber *lastActive = DPGet(window, &DPAutoCloseLastActivityKey);
    if (!lastActive || now - lastActive.doubleValue < minutes * 60.0) return NO;
    if (!DPLittleDiaSafetyHooksReady()) return NO;
    id page = DPLittleDiaPage(window);
    if (!page) return NO;
    NSURL *url = [page respondsToSelector:@selector(url)] ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(url)) : nil;
    if (![url isKindOfClass:NSURL.class] || DPURLIsSensitiveAuthOrCheckout(url)) return NO;
    // Fail safe: if any safety signal is unavailable or true, do not auto-close.
    if (DPPageBool(page, @selector(isLoading), YES)) return NO;
    if (DPPageBool(page, @selector(hadFormOrUserEdits), YES)) return NO;
    if (DPPageBool(page, @selector(hasDirtyTextField), YES)) return NO;
    if (DPPageBool(page, @selector(willRunUnloadEvents), YES)) return NO;
    if (DPPageBool(page, @selector(freeformTextFieldActive), YES)) return NO;
    if (DPPageBool(page, @selector(passwordTextFieldActive), YES)) return NO;
    if (DPPageBool(page, @selector(undoableFieldActive), YES)) return NO;
    if (DPLittleDiaPageHasActiveMedia(page)) return NO;
    if (DPLittleDiaPageHasActiveDownload(page)) return NO;
    return YES;
}

void DPCancelLittleDiaAutoClose(NSWindow *window) {
    if (!window) return;
    dispatch_source_t timer = DPGet(window, &DPAutoCloseTimerKey);
    if (timer) {
        dispatch_source_cancel(timer);
        DPSet(window, &DPAutoCloseTimerKey, nil);
    }
}

void DPTouchLittleDiaAutoClose(NSWindow *window) {
    if (!DPIsLittleDiaWindow(window) || DPLittleDiaWindowIsClosed(window)) return;
    double minutes = DPLittleDiaAutoCloseMinutes();
    if (!DPLittleDia.on || minutes <= 0 || DPLittleDiaWindowIsPromoted(window) || window.isKeyWindow
        || DPLittleDiaWindowIsMediaFullScreen(window) || !window.visible) {
        DPCancelLittleDiaAutoClose(window);
        return;
    }
    // Pause without allocating/rescheduling timers during active downloads or media; resume when they finish.
    id page = DPLittleDiaPage(window);
    if (!page || DPLittleDiaPageHasActiveDownload(page) || DPLittleDiaPageHasActiveMedia(page)) {
        DPCancelLittleDiaAutoClose(window);
        return;
    }
    DPSet(window, &DPAutoCloseLastActivityKey, @(NSProcessInfo.processInfo.systemUptime));
    dispatch_source_t timer = DPGet(window, &DPAutoCloseTimerKey);
    if (!timer) {
        timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        __weak NSWindow *weakWindow = window;
        dispatch_source_set_event_handler(timer, ^{
            NSWindow *w = weakWindow;
            if (!w) return;
            DPCancelLittleDiaAutoClose(w);
            if (DPLittleDiaWindowSafeToAutoClose(w, NSProcessInfo.processInfo.systemUptime)) {
                [w performClose:nil];
            }
        });
        DPSet(window, &DPAutoCloseTimerKey, timer);
        dispatch_resume(timer);
    }
    uint64_t delay = (uint64_t)(minutes * 60.0 * NSEC_PER_SEC);
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)delay), DISPATCH_TIME_FOREVER, NSEC_PER_SEC);
}

void DPSyncLittleDiaAutoClose(void) {
    static double previous = -1;
    double minutes = DPLittleDia.on ? DPLittleDiaAutoCloseMinutes() : 0;
    if (minutes == previous) return;
    previous = minutes;
    for (NSWindow *window in NSApp.windows)
        if (DPIsLittleDiaWindow(window)) DPTouchLittleDiaAutoClose(window);
}

DP_PATCH(DPLittleDiaEscape) {
    .key = @"littleDiaEscapeCloses",
    .defaultOn = YES,
    .order = 104,
    .title = @"Close with Escape",
    .detail = @"Press Escape to close the Little Dia window. Pages that use Escape themselves, like a dialog on the page, won’t see it.",
    .symbol = @"escape",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
    .install = DPSyncLittleDiaEscape,
    .apply = DPApplyEscape,
};

DP_PATCH(DPLittleDiaFollowRules) {
    .key = @"littleDiaFollowRules",
    .order = 104,
    .title = @"Follow Link Rules",
    .detail = @"Lets Dia choose the profile for external links. By default they open in regular tabs. "
              @"Right-clicking a link and choosing Open Link in Little Dia still works.",
    .symbol = @"signpost.right.and.left.fill",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
};

DP_PATCH(DPLittleDiaRemember) {
    .key = @"littleDiaRemember",
    .defaultOn = NO,
    .order = 104,
    .title = @"Remember Size",
    .detail = @"Reuses the size you last resized a Little Dia window to. Off, opens at Default Window Size.",
    .symbol = @"arrow.up.left.and.arrow.down.right",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
};

DP_PATCH(DPLittleDiaRememberPosition) {
    .key = @"littleDiaRememberPosition",
    .defaultOn = NO,
    .order = 104,
    .title = @"Remember Position",
    .detail = @"Reuses where you last moved a Little Dia window. Off, opens at Opening Position.",
    .symbol = @"viewfinder",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
};
