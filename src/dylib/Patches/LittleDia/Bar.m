#import "LittleDia.h"
#import <objc/message.h>

@interface DPLittleBar : NSObject
@property (nonatomic, weak) NSView *title;
@property (nonatomic) NSView *controls;
@property (nonatomic) NSButton *open;
@property (nonatomic) NSButton *profiles;
@property (nonatomic) NSView *address;
@property (nonatomic, weak) NSView *downloads, *indicator, *separator;
@property (nonatomic, copy) NSArray<NSLayoutConstraint *> *indicatorEdges;
@property (nonatomic, copy) NSString *profile;
@property (nonatomic) NSTimer *timer;
@property (nonatomic) BOOL refreshQueued;
@end

static const CGFloat DPInset = 6, DPGap = 2, DPControlsWidth = 76, DPChevron = 24, DPOpenLabelMax = 150;
static const NSTimeInterval DPBarSafetyInterval = 2.0;

@interface DPWindowControls : NSView
@property (nonatomic) BOOL hovered;
@end

@implementation DPWindowControls
- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect owner:self userInfo:nil]];
    return self;
}

// AppKit asks the titlebar group whether all traffic lights should display their glyphs.
- (BOOL)_mouseInGroup:(id)sender { return self.hovered; }
- (void)setHovered:(BOOL)hovered {
    _hovered = hovered;
    for (NSView *button in self.subviews) {
        if ([button respondsToSelector:@selector(mouseEnteredOrExited)])
            ((void (*)(id, SEL))objc_msgSend)(button, @selector(mouseEnteredOrExited));
        button.needsDisplay = YES;
    }
}
- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; }
@end

static NSColor *DPPageColor(id page) {
    id root = [page respondsToSelector:@selector(rootBackgroundColor)] ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(rootBackgroundColor)) : nil;
    float (*part)(id, SEL) = (void *)objc_msgSend;
    if ([root respondsToSelector:@selector(a)] && part(root, @selector(a)) > 0.99)
        return [NSColor colorWithSRGBRed:part(root, @selector(r)) green:part(root, @selector(g)) blue:part(root, @selector(b)) alpha:1];
    id theme = [page respondsToSelector:@selector(themeColor)] ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(themeColor)) : nil;
    unsigned char (*byte)(id, SEL) = (void *)objc_msgSend;
    if ([theme respondsToSelector:@selector(a)] && byte(theme, @selector(a)) == 255)
        return [NSColor colorWithSRGBRed:byte(theme, @selector(r)) / 255.0 green:byte(theme, @selector(g)) / 255.0 blue:byte(theme, @selector(b)) / 255.0 alpha:1];
    return nil;
}

static char DPColorKey, DPFrameLayerKey;

static void DPMatchPage(NSView *row, id page) {
    if (!row) return;
    // Chromium can publish the new background after committing the URL.
    NSColor *color = page ? (DPPageColor(page) ?: [NSColor.windowBackgroundColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace]) : nil;
    NSColor *current = DPGet(row, &DPColorKey);
    if ([current isEqual:color] || (!color && !current)) return;
    DPSet(row, &DPColorKey, color);
    row.wantsLayer = YES;
    CALayer *frame = DPGet(row.superview.superview, &DPFrameLayerKey);
    DPWithoutAnimation(^{
        row.layer.backgroundColor = color.CGColor;
        frame.backgroundColor = color.CGColor;
    });
    if (!color) {
        row.appearance = nil;
        return;
    }
    CGFloat luminance = 0.2126 * color.redComponent + 0.7152 * color.greenComponent + 0.0722 * color.blueComponent;
    row.appearance = [NSAppearance appearanceNamed:luminance > 0.55 ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua];
}

@interface DPBarButton : NSButton
@property (nonatomic, copy) void (^handler)(void);
@property (nonatomic) BOOL hovered, pill;
@property (nonatomic) NSImageView *pillIcon;
@property (nonatomic) NSTextField *pillLabel;
@end

@implementation DPBarButton

- (instancetype)initWithSymbol:(NSString *)symbol size:(CGFloat)size label:(NSString *)label {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    self.bordered = NO;
    self.wantsLayer = YES;
    self.layer.cornerRadius = 10;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    NSImageSymbolConfiguration *config = [NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightMedium];
    self.image = [[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:label] imageWithSymbolConfiguration:config];
    self.imagePosition = NSImageOnly;
    self.accessibilityLabel = label;
    self.toolTip = label;
    self.target = self;
    self.action = @selector(run:);
    [self updateTint];
    return self;
}

- (void)run:(id)sender { if (self.handler) self.handler(); }

- (NSSize)intrinsicContentSize {
    return self.pill ? NSMakeSize(30 + NSWidth(self.pillLabel.frame) + 9, 28) : NSMakeSize(28, 28);
}

- (NSView *)hitTest:(NSPoint)point { return [super hitTest:point] ? self : nil; }

- (BOOL)mouseDownCanMoveWindow { return NO; }

- (void)updateTint {
    if (!self.enabled) self.contentTintColor = NSColor.tertiaryLabelColor;
    else self.contentTintColor = self.hovered || self.pill ? NSColor.labelColor : NSColor.secondaryLabelColor;
    self.pillIcon.contentTintColor = self.pillLabel.textColor = NSColor.labelColor;
    self.pillIcon.alphaValue = self.pillLabel.alphaValue = self.hovered ? 1 : 0.88;
    self.needsDisplay = YES;
}

- (void)setEnabled:(BOOL)enabled {
    if (enabled == self.enabled) return;
    super.enabled = enabled;
    [self updateTint];
}

- (void)updateTrackingAreas {
    for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                       options:NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect
                                                         owner:self
                                                      userInfo:nil]];
    [super updateTrackingAreas];
}

- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; [self updateTint]; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; [self updateTint]; }

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)rect {
    CGFloat fill = 0;
    if (self.pill) fill = self.hovered ? 0.12 : 0.08;
    else if (self.hovered && self.enabled) fill = 0.08;
    self.layer.backgroundColor = fill ? [NSColor.labelColor colorWithAlphaComponent:fill].CGColor : nil;
    [super drawRect:rect];
}

@end

NSButton *DPMakeAddressButton(NSString *symbol, NSString *label, void (^action)(void)) {
    DPBarButton *button = [[DPBarButton alloc] initWithSymbol:symbol size:13 label:label];
    button.handler = action;
    return button;
}

// A label that truncates reports the width it has, not the width its text needs.
static CGFloat DPTextWidth(NSTextField *label) { return ceil([label.cell cellSizeForBounds:NSMakeRect(0, 0, 10000, 16)].width); }

static NSButton *DPMakeOpenInDiaButton(void (^action)(void)) {
    DPBarButton *button = [[DPBarButton alloc] initWithSymbol:@"arrow.up.forward" size:12 label:@"Open in Dia"];
    button.pill = YES;
    button.pillIcon = [NSImageView imageViewWithImage:button.image];
    button.image = nil;
    button.pillIcon.frame = NSMakeRect(10, 6, 16, 16);
    button.pillLabel = [NSTextField labelWithString:@"Open in Dia"];
    button.pillLabel.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    button.pillLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    button.pillLabel.frame = NSMakeRect(30, 6, DPTextWidth(button.pillLabel), 16);
    [button addSubview:button.pillIcon];
    [button addSubview:button.pillLabel];
    button.toolTip = @"Open this page in a tab (⌘O)";
    button.keyEquivalent = @"o";
    button.keyEquivalentModifierMask = NSEventModifierFlagCommand;
    button.handler = action;
    [button updateTint];
    return button;
}

void DPShowLittleDiaMenu(NSMenu *menu, NSButton *button) {
    // In another app's fullscreen Space, AppKit orders the menu and its glass backing
    // on Dia's Space. Move both only for the duration of this menu's tracking loop.
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSMapTable *saved = nil;
    id observer = nil;
    if (button.window.styleMask & NSWindowStyleMaskNonactivatingPanel) {
        saved = [NSMapTable weakToStrongObjectsMapTable];
        observer = [center addObserverForName:@"NSWindowDidLayoutNotification" object:nil queue:nil usingBlock:^(NSNotification *note) {
            NSWindow *window = note.object;
            if (window.level != NSPopUpMenuWindowLevel || [saved objectForKey:window]) return;
            [saved setObject:@(window.collectionBehavior) forKey:window];
            window.collectionBehavior = NSWindowCollectionBehaviorManaged | NSWindowCollectionBehaviorFullScreenAuxiliary |
                NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorIgnoresCycle | NSWindowCollectionBehaviorCanJoinAllApplications;
            [window orderFrontRegardless];
        }];
    }
    [menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(0, NSHeight(button.bounds) + 4) inView:button];
    if (observer) [center removeObserver:observer];
    for (NSWindow *window in saved) window.collectionBehavior = [[saved objectForKey:window] unsignedIntegerValue];
}

static void DPShowProfiles(NSButton *button) {
    __weak NSWindow *weakWindow = button.window;
    NSString *url = weakWindow ? DPLittleDiaURL(weakWindow) : @"";
    if (!url.length) return NSBeep();
    NSMenu *menu = [NSMenu new];
    [DPLittleDiaProfiles() enumerateObjectsUsingBlock:^(NSString *name, NSUInteger i, BOOL *stop) {
        NSMenuItem *item = DPMenuItem(name, ^{
            NSWindow *window = weakWindow;
            if (!window || !DPIsLittleDiaWindow(window)) return;
            DPBringBackPutAway(window);
            DPOpenInProfile(url, i, ^(BOOL opened) {
                NSWindow *live = weakWindow;
                if (!opened) return NSBeep();
                if (!live || !DPIsLittleDiaWindow(live) || DPLittleDiaWindowIsClosed(live)) return;
                [live performClose:nil];
            });
        });
        item.image = DPLittleDiaProfileImage(name);
        if (@available(macOS 27, *)) DPSetValueForKey(item, @"preferredImageVisibility", @1);  // 1: .visible
        [menu addItem:item];
    }];
    DPShowLittleDiaMenu(menu, button);
}

static NSButton *DPMakeProfilesButton(void) {
    DPBarButton *button = [[DPBarButton alloc] initWithSymbol:@"chevron.down" size:10 label:@"Open in Another Profile"];
    button.pill = YES;
    __weak DPBarButton *weakButton = button;
    button.handler = ^{ DPShowProfiles(weakButton); };
    button.hidden = DPLittleDiaProfiles().count < 2;
    [button updateTint];
    return button;
}

@implementation DPLittleBar
- (void)dealloc { [_timer invalidate]; }
- (void)windowControl:(NSButton *)sender {
    if (sender.tag == NSWindowCloseButton) [sender.window performClose:sender];
    else if (sender.tag == NSWindowMiniaturizeButton) [sender.window miniaturize:sender];
}
@end

static char DPBarKey, DPHiddenByUsKey, DPDiaOriginKey, DPDiaSizeKey;
static NSMapTable<NSWindow *, DPLittleBar *> *DPBarsByWindow;

static BOOL DPNameOpenButton(DPLittleBar *bar) {
    NSString *profile = DPLittleDiaProfileName(bar.title.window);
    if (!profile.length || [profile isEqual:bar.profile]) return NO;
    bar.profile = profile;
    DPBarButton *open = (DPBarButton *)bar.open;
    NSString *label = DPOpenInLabel(profile, DPLittleDiaProfiles().count);
    if ([label isEqual:open.pillLabel.stringValue]) return NO;
    open.pillLabel.stringValue = label;
    open.pillLabel.frame = NSMakeRect(30, 6, MIN(DPTextWidth(open.pillLabel), DPOpenLabelMax), 16);
    open.toolTip = [NSString stringWithFormat:@"Open this page in a tab in %@ (⌘O)", profile];
    [open invalidateIntrinsicContentSize];
    return YES;
}

static void DPStopBarTimer(DPLittleBar *bar) {
    [bar.timer invalidate];
    bar.timer = nil;
}

static void DPUpdateBarNow(DPLittleBar *bar) {
    if (!bar.title) return DPStopBarTimer(bar);
    if (!DPLittleDia.on) return;
    NSWindow *window = bar.title.window;
    if (!window || DPLittleDiaWindowIsClosed(window)) return DPStopBarTimer(bar);
    if (DPNameOpenButton(bar)) DPRelayoutLittleDiaBars();
    DPRefreshAddressView(bar.address);
    DPMatchPage(bar.title.superview, DPLittleDiaPage(window));
}

static void DPEnsureBarTimer(DPLittleBar *bar) {
    NSWindow *window = bar.title.window;
    if (!window || !window.visible || window.miniaturized || DPLittleDiaWindowIsClosed(window)) {
        DPStopBarTimer(bar);
        return;
    }
    if (bar.timer) return;
    __weak DPLittleBar *weakBar = bar;
    NSTimer *timer = [NSTimer scheduledTimerWithTimeInterval:DPBarSafetyInterval repeats:YES block:^(NSTimer *t) {
        DPLittleBar *live = weakBar;
        if (!live || !live.title) return [t invalidate];
        if (!DPLittleDia.on) return;
        NSWindow *w = live.title.window;
        if (!w || !w.visible || w.miniaturized || DPLittleDiaWindowIsClosed(w)) return DPStopBarTimer(live);
        if (w.occlusionState & NSWindowOcclusionStateVisible) DPUpdateBarNow(live);
    }];
    timer.tolerance = 0.5;
    bar.timer = timer;
}

static void DPRemoveBar(NSView *title) {
    DPLittleBar *bar = DPGet(title, &DPBarKey);
    if (!bar) return;
    DPSet(title, &DPBarKey, nil);
    DPStopBarTimer(bar);
    if (title.window && [DPBarsByWindow objectForKey:title.window] == bar) [DPBarsByWindow removeObjectForKey:title.window];
    DPTeardownLittleDiaAddressForWindow(title.window);
    for (NSView *view in @[ bar.controls, bar.open, bar.profiles ]) [view removeFromSuperview];
    if (bar.indicator) {
        bar.indicator.translatesAutoresizingMaskIntoConstraints = NO;
        [title.superview.superview addSubview:bar.indicator];
        [NSLayoutConstraint activateConstraints:bar.indicatorEdges];
    }
    bar.separator.hidden = NO;
    [bar.address removeFromSuperview];
    title.alphaValue = 1;
    DPMatchPage(title.superview, nil);
    title.window.contentView.needsLayout = YES;
    for (NSView *view in title.superview.subviews)
        if ([DPGet(view, &DPHiddenByUsKey) boolValue]) {
            view.hidden = NO;
            DPSet(view, &DPHiddenByUsKey, nil);
        }
    NSValue *origin = DPGet(title, &DPDiaOriginKey), *size = DPGet(title, &DPDiaSizeKey);
    DPSet(title, &DPDiaOriginKey, nil);
    DPSet(title, &DPDiaSizeKey, nil);
    if (origin) [title setFrameOrigin:origin.pointValue];
    if (size) [title setFrameSize:size.sizeValue];
}

void DPRefreshLittleDiaBarForWindow(NSWindow *window) {
    DPLittleBar *bar = window ? [DPBarsByWindow objectForKey:window] : nil;
    if (!bar) return;
    DPEnsureBarTimer(bar);
    if (bar.refreshQueued) return;
    bar.refreshQueued = YES;
    __weak DPLittleBar *weakBar = bar;
    dispatch_async(dispatch_get_main_queue(), ^{
        DPLittleBar *live = weakBar;
        if (!live) return;
        live.refreshQueued = NO;
        DPUpdateBarNow(live);
    });
}

void DPTeardownLittleDiaBarForWindow(NSWindow *window) {
    DPLittleBar *bar = window ? [DPBarsByWindow objectForKey:window] : nil;
    if (!bar) return;
    DPStopBarTimer(bar);
    if (DPLittleDiaWindowIsClosed(window)) {
        [DPBarsByWindow removeObjectForKey:window];
        DPMatchPage(bar.title.superview, nil);
    }
}

// Moving a constrained view during Dia's initial layout interrupts popup sizing.
static void DPAttachProgress(DPLittleBar *bar) {
    NSView *row = bar.address.superview;
    if (!row || !DPIsKind(row.superview, DPDiaPopupBar)) return;
    NSView *popup = row.superview;
    NSView *indicator = DPSubview(popup, DPDiaLoadingIndicator);
    if (!indicator) return;
    NSMutableArray *edges = [NSMutableArray array];
    for (NSLayoutConstraint *c in popup.constraints)
        if (c.firstItem == indicator || c.secondItem == indicator) [edges addObject:c];
    bar.indicatorEdges = edges;
    bar.indicator = indicator;
    [NSLayoutConstraint deactivateConstraints:edges];
    [bar.address addSubview:indicator positioned:NSWindowBelow relativeTo:nil];
    indicator.translatesAutoresizingMaskIntoConstraints = YES;
    indicator.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    indicator.frame = bar.address.bounds;
    for (NSView *child in popup.subviews) {
        if (child.class == NSView.class && NSHeight(child.frame) == 1 && !child.hidden) {
            bar.separator = child;
            child.hidden = YES;
            break;
        }
    }
}

static DPLittleBar *DPMakeBar(NSView *title) {
    DPLittleBar *bar = [DPLittleBar new];
    bar.title = title;
    title.window.contentView.needsLayout = YES;
    __weak NSView *weakTitle = title;
    NSWindowStyleMask style = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable;
    bar.controls = [[DPWindowControls alloc] initWithFrame:NSMakeRect(0, 0, DPControlsWidth, 24)];
    for (NSWindowButton kind = NSWindowCloseButton; kind <= NSWindowZoomButton; kind++) {
        NSButton *button = [NSWindow standardWindowButton:kind forStyleMask:style];
        button.tag = kind;
        button.enabled = kind != NSWindowZoomButton;
        button.target = bar;
        button.action = @selector(windowControl:);
        NSSize size = button.fittingSize;
        button.frame = NSMakeRect(round(18 + kind * 20 - size.width / 2), round(12 - size.height / 2), size.width, size.height);
        [bar.controls addSubview:button];
    }
    bar.open = DPMakeOpenInDiaButton(^{
        NSWindow *window = weakTitle.window;
        if (!window || !DPPromoteDirectLittleDiaWindow(window)) NSBeep();
    });
    bar.profiles = DPMakeProfilesButton();
    DPNameOpenButton(bar);
    bar.address = DPMakeAddressView(title);
    dispatch_async(dispatch_get_main_queue(), ^{ DPAttachProgress(bar); });
    if (title.window) {
        if (!DPBarsByWindow) DPBarsByWindow = [NSMapTable weakToWeakObjectsMapTable];
        [DPBarsByWindow setObject:bar forKey:title.window];
    }
    DPEnsureBarTimer(bar);
    return bar;
}

// Newer Dia shows and hides its Downloads button inside a stack, so hide the row's view that holds it.
static NSView *DPDownloadsHolder(DPLittleBar *bar, NSView *row) {
    if (bar.downloads.superview == row) return bar.downloads;
    NSArray<NSView *> *ours = @[ bar.open, bar.profiles, bar.address, bar.controls, bar.title ];
    for (NSView *view in row.subviews)
        if (!view.hidden && ![ours containsObject:view] && DPFindView(view, ^BOOL(NSView *each) { return DPHasLabel(each, @"Downloads"); }))
            return bar.downloads = view;
    return nil;
}

static CGFloat DPProfileControlsWidth(DPLittleBar *bar) {
    return bar.open.intrinsicContentSize.width + (bar.profiles.hidden ? 0 : DPGap + DPChevron);
}

static void DPPlaceBar(DPLittleBar *bar) {
    NSView *title = bar.title, *row = title.superview;
    if (title.window) {
        if (!DPBarsByWindow) DPBarsByWindow = [NSMapTable weakToWeakObjectsMapTable];
        [DPBarsByWindow setObject:bar forKey:title.window];
    }
    CGFloat mid = NSMidY(title.frame);
    if (bar.controls.superview != row) [row addSubview:bar.controls];
    [bar.controls setFrameOrigin:NSMakePoint(0, round(mid - 12))];
    NSSize open = bar.open.intrinsicContentSize;
    if (bar.open.superview != row) [row addSubview:bar.open];
    if (bar.profiles.superview != row) [row addSubview:bar.profiles];
    CGFloat top = round(mid - open.height / 2);
    bar.open.frame = NSMakeRect(NSWidth(row.bounds) - DPInset - DPProfileControlsWidth(bar), top, open.width, open.height);
    bar.profiles.frame = NSMakeRect(NSMaxX(bar.open.frame) + DPGap, top, DPChevron, open.height);
    // Dia's address stays, unseen, so its frame keeps telling this layout where the address belongs.
    if (title.alphaValue != 0) title.alphaValue = 0;
    if (bar.address.superview != row) [row addSubview:bar.address positioned:NSWindowAbove relativeTo:title];
    bar.address.frame = NSMakeRect(NSMinX(title.frame), top, NSWidth(title.frame), open.height);
    NSView *downloads = DPDownloadsHolder(bar, row);
    if (downloads && !downloads.hidden) {
        downloads.hidden = YES;
        DPSet(downloads, &DPHiddenByUsKey, @YES);
    }
    DPEnsureBarTimer(bar);
}

static BOOL DPInPopupBar(NSView *view) {
    for (NSView *each = view.superview; each; each = each.superview)
        if (DPIsKind(each, DPDiaPopupBar)) return YES;
    return NO;
}

static NSRect DPTitleFrame(NSView *title, DPLittleBar *bar) {
    NSRect bounds = title.superview.bounds;
    NSPoint diaOrigin = [DPGet(title, &DPDiaOriginKey) pointValue];
    NSSize diaSize = [DPGet(title, &DPDiaSizeKey) sizeValue];
    CGFloat left = DPControlsWidth;
    CGFloat right = NSWidth(bounds) - 2 * DPInset - DPProfileControlsWidth(bar);
    return NSMakeRect(left, diaOrigin.y, MAX(0, right - left), diaSize.height);
}

static DPLittleBar *DPBarFor(NSView *title) {
    DPLittleBar *bar = DPGet(title, &DPBarKey);
    if (!bar) DPSet(title, &DPBarKey, bar = DPMakeBar(title));
    return bar;
}

static DPLittleBar *DPActiveBar(NSView *title) {
    if (DPLittleDia.on && DPIsLittleDiaWindow(title.window)) return DPBarFor(title);
    DPRemoveBar(title);
    return nil;
}

// Dia's own address title shares this class, so anything that isn't, or won't be, a Little Dia bar passes straight through.
static BOOL DPTitlePassesThrough(NSView *title) {
    BOOL wanted = DPLittleDia.on && DPIsLittleDiaWindow(title.window);
    return (!wanted && !DPGet(title, &DPBarKey)) || !DPInPopupBar(title);
}

static void DPTitle_setFrameOrigin(NSView *self, SEL _cmd, NSPoint origin) {
    if (DPTitlePassesThrough(self)) return DPCallOriginal(DPTitle_setFrameOrigin, self, origin);
    DPSet(self, &DPDiaOriginKey, [NSValue valueWithPoint:origin]);
    DPLittleBar *bar = DPActiveBar(self);
    if (!bar) return DPCallOriginal(DPTitle_setFrameOrigin, self, origin);
    DPCallOriginal(DPTitle_setFrameOrigin, self, DPTitleFrame(self, bar).origin);
    DPPlaceBar(bar);
}

static void DPTitle_setFrameSize(NSView *self, SEL _cmd, NSSize size) {
    if (DPTitlePassesThrough(self)) return DPCallOriginal(DPTitle_setFrameSize, self, size);
    DPSet(self, &DPDiaSizeKey, [NSValue valueWithSize:size]);
    if (!DPGet(self, &DPDiaOriginKey)) DPSet(self, &DPDiaOriginKey, [NSValue valueWithPoint:self.frame.origin]);
    DPLittleBar *bar = DPActiveBar(self);
    if (!bar) return DPCallOriginal(DPTitle_setFrameSize, self, size);
    DPCallOriginal(DPTitle_setFrameSize, self, DPTitleFrame(self, bar).size);
    DPPlaceBar(bar);
}

void DPRelayoutLittleDiaBars(void) {
    Class titleClass = objc_getClass(DPDiaPopupTitle);
    if (!titleClass) return;
    for (NSView *bar in DPFindViews(DPDiaPopupBar)) {
        NSView *title = DPFindView(bar, ^BOOL(NSView *view) { return [view isKindOfClass:titleClass]; });
        if (!title) continue;
        NSValue *origin = DPGet(title, &DPDiaOriginKey), *size = DPGet(title, &DPDiaSizeKey);
        [title setFrameOrigin:origin ? origin.pointValue : title.frame.origin];
        [title setFrameSize:size ? size.sizeValue : title.frame.size];
    }
}

static void DPPopupContent_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPPopupContent_layout, self);
    CALayer *backdrop = DPGet(self, &DPFrameLayerKey);
    const CGFloat inset = 4;
    BOOL framed = backdrop != nil;
    BOOL wanted = DPLittleDia.on && DPIsLittleDiaWindow(self.window);
    if (!wanted && !framed) return;
    NSView *bar = nil, *page = nil;
    for (NSView *child in self.subviews) {
        if (DPIsKind(child, DPDiaPopupBar)) bar = child;
        else if (DPIsKind(child.subviews.firstObject, DPDiaContentPane)) page = child;
    }
    if (!page || !bar) return;
    wanted = wanted && !bar.hidden;
    if (wanted != framed) {
        if (wanted) {
            self.wantsLayer = YES;
            backdrop = [CALayer layer];
            backdrop.frame = self.bounds;
            backdrop.autoresizingMask = kCALayerWidthSizable | kCALayerHeightSizable;
            backdrop.backgroundColor = bar.subviews.firstObject.layer.backgroundColor;
            [self.layer insertSublayer:backdrop atIndex:0];
        } else {
            [backdrop removeFromSuperlayer];
        }
        DPSet(self, &DPFrameLayerKey, wanted ? backdrop : nil);
        page.wantsLayer = YES;
        page.layer.masksToBounds = wanted;
        page.layer.cornerCurve = wanted ? kCACornerCurveContinuous : kCACornerCurveCircular;
        if (!wanted) page.layer.cornerRadius = 0;
        page.layer.borderWidth = wanted ? 0.5 : 0;
        page.layer.borderColor = wanted ? [NSColor.labelColor colorWithAlphaComponent:0.13].CGColor : nil;
    }
    if (!wanted && !framed) return;
    NSRect bounds = self.bounds;
    bounds.size.height = NSMinY(bar.frame);
    NSRect frame = bounds;
    if (wanted) {
        CGFloat outer = [self.window respondsToSelector:@selector(_cornerRadius)]
            ? ((CGFloat (*)(id, SEL))objc_msgSend)(self.window, @selector(_cornerRadius)) : 0;
        CGFloat radius = MAX(0, (outer > 0 ? outer : 16) - inset);
        if (page.layer.cornerRadius != radius) page.layer.cornerRadius = radius;
        frame = NSMakeRect(inset, inset, NSWidth(bounds) - 2 * inset, NSHeight(bounds) - inset);
    }
    if (!NSEqualRects(page.frame, frame)) page.frame = frame;
    // Dia sizes the content pane independently of its clipping container.
    NSView *pane = page.subviews.firstObject;
    if (!NSEqualRects(pane.frame, page.bounds)) pane.frame = page.bounds;
}

// Dia can resize the pane again after the popup has laid out its container.
static void DPLittlePane_setFrameSize(NSView *self, SEL _cmd, NSSize size) {
    NSView *container = self.superview;
    if (DPGet(container.superview, &DPFrameLayerKey)) size = container.bounds.size;
    DPCallOriginal(DPLittlePane_setFrameSize, self, size);
}

void DPInstallLittleDiaBar(void) {
    DPHook(DPDiaContentPane, @selector(setFrameSize:), (IMP)DPLittlePane_setFrameSize);
    DPHook("_TtC5Popup16PopupContentView", @selector(layout), (IMP)DPPopupContent_layout);
    DPHook(DPDiaPopupTitle, @selector(setFrameOrigin:), (IMP)DPTitle_setFrameOrigin);
    DPHook(DPDiaPopupTitle, @selector(setFrameSize:), (IMP)DPTitle_setFrameSize);
}
