#import "SidebarToolbar.h"
#import "SitePanel.h"
#import "Patches/CommandBar/CommandBarOverlay.h"

@implementation DPSidebarFieldView {
    DPSidebarBarWatch *_bar;
    NSMutableArray *_observers;
}

- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    DPInstallSidebarToolbarURL();
    DPInstallSidebarTheme();
    self.wantsLayer = YES;
    self.layer.cornerRadius = DPSidebarTileRadius;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.accessibilityLabel = @"Address";
    self.accessibilityRole = NSAccessibilityButtonRole;
    _label = [NSTextField labelWithString:DPSidebarFieldPlaceholder];
    _label.lineBreakMode = NSLineBreakByTruncatingTail;
    _linkButton = DPSidebarFieldButton(@"link", @"Copy Link", self, @selector(copyLink));
    _siteButton = DPSidebarFieldButton(@"slider.horizontal.3", @"Site Settings", self, @selector(openSiteMenu));
    _linkButton.enabled = NO;
    _linkButton.alphaValue = _siteButton.alphaValue = 0;  // Shown while the pointer is over the field.
    _bar = [DPSidebarBarWatch new];
    for (NSView *view in @[_label, _linkButton, _siteButton]) [self addSubview:view];
    return self;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)wantsUpdateLayer { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
// As in Arc, a click opens the command bar as a card over the field (⌘L itself opens Dia's bar where it always does), and a
// click while it's open closes it.
- (void)mouseDown:(NSEvent *)event {
    NSView *bar = DPSidebarOpenCommandBar(self.window);
    _pressed = YES;
    self.needsDisplay = YES;
    _barOpenAtMouseDown = bar || _bar.seenOpen;  // The bar's own outside-click handling may have shut it already.
    [_bar forget];
    if (bar) DPSidebarCloseCommandBar(bar);
    else if (!_barOpenAtMouseDown) {
        DPAskForCard(self.window);
        DPSidebarFieldOpenAddress();
    }
    [_bar checkSoon];
}

- (void)copyLink { DPSidebarFieldCopyLink(self.window); }
- (void)openSiteMenu { DPToggleSitePanel(_siteButton); }

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
    NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect;
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { _hovered = YES; self.needsDisplay = YES; [self updateButtons]; [_bar watch:self.window]; }
- (void)mouseUp:(NSEvent *)event { _pressed = NO; self.needsDisplay = YES; }
- (void)mouseExited:(NSEvent *)event { _hovered = _pressed = NO; self.needsDisplay = YES; [self updateButtons]; [_bar watch:nil]; }

// 🔗 and ⚙︎ fade in over the field, and stay while the site panel they opened is up. The host gets their room back when they go.
- (void)updateButtons {
    BOOL show = _hovered || DPSitePanelShownIn(self.window);
    if (show == _buttonsShown) return;
    _buttonsShown = show;
    self.needsLayout = YES;
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = DPHoverFade;
        self->_linkButton.animator.alphaValue = self->_siteButton.animator.alphaValue = show ? 1 : 0;
    }];
}

- (void)setPinnedTiles:(NSArray<NSView *> *)tiles {
    if (tiles == _pinnedTiles || [tiles isEqualToArray:_pinnedTiles ?: @[]]) return;
    for (NSView *tile in _pinnedTiles) if (tile.superview == self) [tile removeFromSuperview];
    _pinnedTiles = tiles.copy;
    for (NSView *tile in _pinnedTiles) [self addSubview:tile];
    self.needsLayout = YES;
}

- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    for (id observer in _observers) [NSNotificationCenter.defaultCenter removeObserver:observer];
    _observers = nil;
    if (!self.window) return [_bar watch:nil];
    __weak DPSidebarFieldView *weakSelf = self;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSOperationQueue *main = NSOperationQueue.mainQueue;
    _observers = [NSMutableArray array];
    [_observers addObject:[center addObserverForName:DPSidebarToolbarURLDidChange object:nil queue:main
                                          usingBlock:^(NSNotification *note) { [weakSelf refresh]; }]];
    [_observers addObject:[center addObserverForName:DPSidebarThemeDidChange object:self.window queue:nil usingBlock:^(NSNotification *note) {
        DPSidebarFieldView *field = weakSelf;
        field.needsDisplay = field.linkButton.needsDisplay = field.siteButton.needsDisplay = YES;  // The buttons' corners follow,
        field.needsLayout = YES;                                                                  // and the tab rows' edges.
        [field refresh];
    }]];
    [_observers addObject:[center addObserverForName:DPSitePanelDidChangeNotification object:self.window queue:main
                                          usingBlock:^(NSNotification *note) { [weakSelf updateButtons]; }]];
    DPSidebarFieldUseDiaIcons(_linkButton, _siteButton, self.window);
    [self refresh];
}

- (void)dealloc {
    for (id observer in _observers) [NSNotificationCenter.defaultCenter removeObserver:observer];
}
@end
