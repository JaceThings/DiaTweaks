#import "LittleDia.h"
#import "Suggestions.h"
#import "Commands/GroupTabs/GroupTabs.h"

static const CGFloat DPLauncherWidth = 400, DPLauncherInputHeight = 44, DPLauncherInset = 20;

@interface DPLittleDiaLauncherPanel : NSPanel
@end

@implementation DPLittleDiaLauncherPanel
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return NO; }
- (void)performClose:(id)sender {
    if (DPLittleDia.on) DPToggleLittleDiaLauncher();
}
- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if (DPLittleDia.on && self.isKeyWindow && DPLittleDiaIsCloseKeyEquivalent(event)) {
        [self performClose:nil];
        return YES;
    }
    return [super performKeyEquivalent:event];
}
@end

static id DPLauncherBrowser(void) {
    id browser = DPCommandBrowser();
    if (browser) return browser;
    for (NSWindow *window in DPPutAwayWindows()) {
        id candidate = DPBrowserOfWindow(window);
        if (candidate) return candidate;
    }
    return nil;
}

// The native command panel is transient. Its profile tint remains on the browser window.
static NSColor *DPLauncherSurface(NSWindow *window) {
    NSView *tint = DPFindView(window.contentView, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaWindowTint); });
    for (NSView *view in tint.subviews) {
        if (!DPIsKind(view, DPDiaGradientView) || view.hidden || view.alphaValue <= 0) continue;
        for (CALayer *layer in view.layer.sublayers) {
            if (![layer isKindOfClass:CAGradientLayer.class]) continue;
            NSArray *colors = ((CAGradientLayer *)layer).colors;
            if (!colors.count) continue;
            NSColor *start = [NSColor colorWithCGColor:(__bridge CGColorRef)colors.firstObject];
            NSColor *end = [NSColor colorWithCGColor:(__bridge CGColorRef)colors.lastObject];
            NSColor *accent = [start blendedColorWithFraction:0.5 ofColor:end];
            CGFloat strength = MIN(0.25, accent.alphaComponent * view.alphaValue * 0.5);
            NSColor *base = [NSColor.windowBackgroundColor blendedColorWithFraction:0.04 ofColor:NSColor.labelColor];
            return [base blendedColorWithFraction:strength ofColor:[accent colorWithAlphaComponent:1]];
        }
    }
    return nil;
}

@interface DPLittleDiaLauncherController : NSObject <NSTextFieldDelegate, NSWindowDelegate>
@property (nonatomic, strong) DPLittleDiaLauncherPanel *panel;
@property (nonatomic, strong) NSTextField *field;
@property (nonatomic, strong) DPLittleDiaSuggestionsController *suggestions;
@property (nonatomic, strong) id resignObserver;
@property (nonatomic, copy) NSDictionary *notedStack;
@property (nonatomic) NSRect anchorTopRight;
@property (nonatomic) BOOL closing;
@property (nonatomic) BOOL overFullScreen;
@end

static DPLittleDiaLauncherController *DPLauncher;

@implementation DPLittleDiaLauncherController

+ (DPLittleDiaLauncherController *)shared {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ DPLauncher = [DPLittleDiaLauncherController new]; });
    return DPLauncher;
}

- (DPLittleDiaLauncherPanel *)makePanel {
    DPLittleDiaLauncherPanel *panel = [[DPLittleDiaLauncherPanel alloc] initWithContentRect:NSMakeRect(0, 0, DPLauncherWidth, DPLauncherInputHeight)
                                                                                 styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                                                                   backing:NSBackingStoreBuffered
                                                                                     defer:NO];
    panel.animationBehavior = NSWindowAnimationBehaviorNone;
    panel.floatingPanel = YES;
    panel.worksWhenModal = YES;
    panel.hasShadow = YES;
    panel.opaque = NO;
    panel.hidesOnDeactivate = NO;
    panel.backgroundColor = NSColor.clearColor;
    panel.movableByWindowBackground = NO;
    panel.delegate = self;

    NSView *background = [[DPLittleDiaBackground alloc] initWithFrame:panel.contentView.bounds radius:15];

    NSView *inputRow = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, DPLauncherWidth, DPLauncherInputHeight)];
    inputRow.translatesAutoresizingMaskIntoConstraints = NO;

    NSImageView *icon = [[NSImageView alloc] initWithFrame:NSZeroRect];
    icon.image = [NSImage imageWithSystemSymbolName:@"magnifyingglass" accessibilityDescription:nil];
    icon.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize:16 weight:NSFontWeightMedium];
    icon.contentTintColor = NSColor.secondaryLabelColor;
    icon.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *field = [[NSTextField alloc] initWithFrame:NSZeroRect];
    field.bezeled = NO;
    field.drawsBackground = NO;
    field.focusRingType = NSFocusRingTypeNone;
    field.usesSingleLineMode = YES;
    field.cell.scrollable = YES;
    field.font = [NSFont systemFontOfSize:15 weight:NSFontWeightRegular];
    field.placeholderString = @"Search or enter URL";
    field.delegate = self;
    field.translatesAutoresizingMaskIntoConstraints = NO;

    DPLittleDiaSuggestionsController *suggestions = [DPLittleDiaSuggestionsController new];
    suggestions.field = field;
    __weak typeof(self) weak = self;
    suggestions.browserProvider = ^id {
        return DPLauncherBrowser();
    };
    suggestions.onLayoutChange = ^{ [weak updatePanelHeight]; };
    suggestions.onSubmitURL = ^(NSURL *url) { [weak openURL:url]; };
    suggestions.view.translatesAutoresizingMaskIntoConstraints = NO;

    [inputRow addSubview:icon];
    [inputRow addSubview:field];
    [background addSubview:inputRow];
    [background addSubview:suggestions.view];
    [NSLayoutConstraint activateConstraints:@[
        [inputRow.topAnchor constraintEqualToAnchor:background.topAnchor],
        [inputRow.leadingAnchor constraintEqualToAnchor:background.leadingAnchor],
        [inputRow.trailingAnchor constraintEqualToAnchor:background.trailingAnchor],
        [inputRow.heightAnchor constraintEqualToConstant:DPLauncherInputHeight],

        [icon.leadingAnchor constraintEqualToAnchor:inputRow.leadingAnchor constant:16],
        [icon.centerYAnchor constraintEqualToAnchor:inputRow.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:18],
        [icon.heightAnchor constraintEqualToConstant:18],
        [field.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:14],
        [field.centerYAnchor constraintEqualToAnchor:inputRow.centerYAnchor],
        [field.trailingAnchor constraintEqualToAnchor:inputRow.trailingAnchor constant:-16],

        [suggestions.view.topAnchor constraintEqualToAnchor:inputRow.bottomAnchor],
        [suggestions.view.leadingAnchor constraintEqualToAnchor:background.leadingAnchor],
        [suggestions.view.trailingAnchor constraintEqualToAnchor:background.trailingAnchor],
        [suggestions.view.bottomAnchor constraintEqualToAnchor:background.bottomAnchor],
    ]];
    panel.contentView = background;
    panel.initialFirstResponder = field;
    self.field = field;
    self.suggestions = suggestions;
    return panel;
}

- (void)updatePanelHeight {
    if (!self.panel) return;
    CGFloat extra = [self.suggestions.view preferredHeight];
    CGFloat height = DPLauncherInputHeight + extra;
    NSRect anchor = self.anchorTopRight;
    if (NSIsEmptyRect(anchor)) return;
    NSRect frame = NSMakeRect(NSMinX(anchor), NSMaxY(anchor) - height, NSWidth(anchor), height);
    if (!NSEqualRects(self.panel.frame, frame)) {
        [self.panel setFrame:frame display:YES animate:NO];
        [self.panel invalidateShadow];
    }
}

- (void)show {
    if (!DPLittleDia.on || !DPLittleDiaLauncher.on) return;
    if (!self.panel) self.panel = [self makePanel];
    NSWindow *source = NSApp.mainWindow;
    if (!DPIsKind(source, DPDiaWindow)) {
        source = nil;
        for (NSWindow *window in [NSApp.orderedWindows arrayByAddingObjectsFromArray:DPPutAwayWindows()])
            if (DPIsKind(window, DPDiaWindow)) { source = window; break; }
    }
    self.panel.appearance = source.effectiveAppearance;
    [self.panel.effectiveAppearance performAsCurrentDrawingAppearance:^{
        ((DPLittleDiaBackground *)self.panel.contentView).surfaceColor = DPLauncherSurface(source);
    }];
    self.closing = NO;
    BOOL wasActive = NSApp.isActive;
    NSScreen *screen = DPLittleDiaScreenAtPoint(NSEvent.mouseLocation);
    NSDictionary *noted = wasActive ? nil : DPNoteStackForLink();
    BOOL overFS = wasActive ? DPLittleDiaActiveFullScreenOnScreen(screen) : [noted[@"overFullScreen"] boolValue];
    self.overFullScreen = overFS;
    self.notedStack = noted;
    self.field.stringValue = @"";
    [self.suggestions beginSession];
    NSRect visible = screen.visibleFrame;
    CGFloat w = MIN(DPLauncherWidth, MAX(320, NSWidth(visible) - 2 * DPLauncherInset));
    NSRect frame = NSMakeRect(round(NSMaxX(visible) - w - DPLauncherInset), round(NSMaxY(visible) - DPLauncherInputHeight - DPLauncherInset),
                              w, DPLauncherInputHeight);
    self.anchorTopRight = frame;
    [self.panel setFrame:frame display:NO];
    self.panel.level = NSFloatingWindowLevel;
    // A reused launcher may still belong to the previous fullscreen Space.
    NSWindowCollectionBehavior behavior = NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
    self.panel.collectionBehavior = behavior | NSWindowCollectionBehaviorCanJoinAllSpaces;
    [self.panel makeKeyAndOrderFront:nil];
    self.panel.collectionBehavior = behavior;
    if (!overFS && !wasActive) {
        [NSApp activateIgnoringOtherApps:YES];
        DPLinkArrived();
        DPRestoreStack(self.panel, noted);
    }
    [self.panel makeFirstResponder:self.field];
    if (!self.resignObserver)
        self.resignObserver = [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidResignActiveNotification object:nil
                                                                              queue:NSOperationQueue.mainQueue
                                                                         usingBlock:^(NSNotification *note) { DPHideLittleDiaLauncher(); }];
}

- (void)close {
    if (self.closing) return;
    self.closing = YES;
    BOOL overFS = self.overFullScreen;
    self.overFullScreen = NO;
    self.notedStack = nil;
    [self.suggestions endSession];
    [self.panel orderOut:nil];
    if (self.resignObserver) {
        [NSNotificationCenter.defaultCenter removeObserver:self.resignObserver];
        self.resignObserver = nil;
    }
    if (!overFS && !NSApp.isActive) DPHideAgain();
    self.closing = NO;
}

- (void)dismiss {
    BOOL overFS = self.overFullScreen;
    NSDictionary *noted = self.notedStack;
    [self close];
    if (overFS || !noted) return;
    pid_t source = [noted[@"source"] intValue];
    NSArray<NSDictionary *> *stack = [noted[@"stack"] count] ? noted[@"stack"] : DPWindowStack();
    if (!DPHideAgain() && source) DPReturnToSource(source, self.panel, stack);
}

- (void)openURL:(NSURL *)url {
    if (!url) return (void)NSBeep();
    BOOL overFS = self.overFullScreen;
    NSDictionary *noted = self.notedStack;
    if (overFS && !noted) noted = @{ @"overFullScreen" : @YES };
    [self close];
    DPOpenLinkInLittleDiaFrom(url, noted);
}

- (void)submit {
    [self openURL:[self.suggestions resolveSubmission]];
}

- (void)controlTextDidChange:(NSNotification *)notification {
    if (notification.object == self.field) [self.suggestions textDidChange];
}

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)command {
    if (command == @selector(insertNewline:)) {
        [self submit];
        return YES;
    }
    if (command == @selector(cancelOperation:)) {
        [self dismiss];
        return YES;
    }
    return [self.suggestions handleCommand:command];
}

- (void)windowDidResignKey:(NSNotification *)notification {
    if (notification.object == self.panel) [self close];
}

@end

BOOL DPLittleDiaLauncherVisible(void) { return DPLauncher.panel.isVisible; }

BOOL DPLittleDiaIsLauncherWindow(NSWindow *window) { return DPLauncher && window != nil && window == DPLauncher.panel; }

void DPShowLittleDiaLauncher(void) { [[DPLittleDiaLauncherController shared] show]; }

void DPToggleLittleDiaLauncher(void) {
    if (DPLittleDiaLauncherVisible()) [[DPLittleDiaLauncherController shared] dismiss];
    else DPShowLittleDiaLauncher();
}

void DPHideLittleDiaLauncher(void) { [[DPLittleDiaLauncherController shared] close]; }

NSURL *DPLittleDiaSearchURLForBrowser(NSString *text, id browser) {
    id target = browser ?: DPCommandBrowser();
    id context = [target respondsToSelector:@selector(context)] ? DPMsg(target, @selector(context)) : nil;
    id preferences = DPValueForKey(context, @"preferences");
    id engine = [preferences respondsToSelector:@selector(getDefaultSearchEngine)] ? DPMsg(preferences, @selector(getDefaultSearchEngine)) : nil;
    NSString *query = [text stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet];
    query = [query stringByReplacingOccurrencesOfString:@"&" withString:@"%26"];
    query = [query stringByReplacingOccurrencesOfString:@"+" withString:@"%2B"];
    NSString *template = DPValueForKey(engine, @"url");
    if (![template isKindOfClass:NSString.class] || ![template containsString:@"{searchTerms}"] || [template containsString:@"{google:"])
        template = @"https://www.google.com/search?q={searchTerms}";
    template = [template stringByReplacingOccurrencesOfString:@"{searchTerms}" withString:query];
    static NSRegularExpression *rest;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ rest = [NSRegularExpression regularExpressionWithPattern:@"\\{[^}]*\\}" options:0 error:nil]; });
    return [NSURL URLWithString:[rest stringByReplacingMatchesInString:template options:0 range:NSMakeRange(0, template.length) withTemplate:@""]];
}

static void DPApplyLittleDiaLauncher(DPPatch *patch) {
    if (!patch->on || !DPLittleDia.on) DPHideLittleDiaLauncher();
}

static NSString *DPVerifyLittleDiaLauncher(DPPatch *patch) {
    if (!patch->on && DPLittleDiaLauncherVisible()) return @"the launcher stayed open when turned off";
    return nil;
}

DP_PATCH(DPLittleDiaLauncher) {
    .key = @"littleDiaLauncher",
    .defaultOn = YES,
    .order = 104,
    .title = @"Ask Where to Go First",
    .detail = @"Show a small floating address bar in the corner when you press your Little Dia shortcut instead of opening an empty window first.",
    .symbol = @"magnifyingglass",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
    .apply = DPApplyLittleDiaLauncher,
    .verify = DPVerifyLittleDiaLauncher,
};
