#import "LittleDia.h"
#import "Suggestions.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import <objc/message.h>

@interface DPAddressDropdownPanel : NSPanel
@end

@implementation DPAddressDropdownPanel
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface DPAddressView : NSView <NSTextFieldDelegate>
@property (nonatomic, weak) NSView *title;
@property (nonatomic) NSTextField *label, *field;
@property (nonatomic) NSButton *linkButton, *settingsButton;
@property (nonatomic, strong) DPLittleDiaSuggestionsController *suggestions;
@property (nonatomic, strong) DPAddressDropdownPanel *dropdown;
@property (nonatomic, copy) NSString *shownHost, *shownRest;
@property (nonatomic) BOOL hovered, beginning, ending;
@property (nonatomic, copy) NSString *notice;
@property (nonatomic) NSUInteger notices;
@end

@implementation DPAddressView

- (instancetype)init {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    self.wantsLayer = YES;
    DPTrackLittleDiaHover(self);
    self.layer.cornerRadius = 10;
    self.layer.masksToBounds = YES;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    _label = [NSTextField labelWithString:@""];
    _label.lineBreakMode = NSLineBreakByTruncatingTail;
    _label.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin;
    [self addSubview:_label];
    __weak typeof(self) weak = self;
    _linkButton = DPMakeAddressButton(@"link", @"Copy Link", ^{ DPCopyLittleDiaURL(weak.window, NO); });
    _settingsButton = DPMakeAddressButton(@"slider.horizontal.3", @"Site Menu", ^{ [weak showSiteMenu]; });
    _settingsButton.hidden = YES;
    [self addSubview:_settingsButton];
    _linkButton.hidden = YES;
    [self addSubview:_linkButton];
    return self;
}

- (void)dealloc {
    [self closeDropdown];
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }

- (NSView *)hitTest:(NSPoint)point {
    NSView *hit = [super hitTest:point];
    if (!hit || hit == self.linkButton || hit == self.settingsButton) return hit;
    return self.field && [hit isDescendantOf:self.field] ? hit : self;
}
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (void)resetCursorRects {
    [self addCursorRect:self.bounds cursor:NSCursor.IBeamCursor];
    if (!self.linkButton.hidden) [self addCursorRect:self.linkButton.frame cursor:NSCursor.arrowCursor];
    if (!self.settingsButton.hidden) [self addCursorRect:self.settingsButton.frame cursor:NSCursor.arrowCursor];
}
- (void)mouseDown:(NSEvent *)event { [self begin]; }

- (void)mouseEntered:(NSEvent *)event { self.hovered = YES; [self refresh]; }
- (void)mouseExited:(NSEvent *)event { self.hovered = NO; [self refresh]; }

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    NSEventModifierFlags mods = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask & ~(NSEventModifierFlagCapsLock | NSEventModifierFlagNumericPad | NSEventModifierFlagFunction);
    NSString *key = event.charactersIgnoringModifiers;
    // Without a Latin L on the layout, the key in L's place (code 37) is ⌘L.
    BOOL isL = [key caseInsensitiveCompare:@"l"] == NSOrderedSame || (event.keyCode == 37 && !(key.length == 1 && [key characterAtIndex:0] < 128 && isalpha([key characterAtIndex:0])));
    if (mods != NSEventModifierFlagCommand || !isL || self.window != NSApp.keyWindow) return NO;
    [self begin];
    return YES;
}

- (NSURL *)url {
    id page = DPLittleDiaPage(self.window);
    NSURL *url = page ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(url)) : nil;
    return [url isKindOfClass:NSURL.class] ? url : nil;
}

- (void)showSiteMenu {
    NSURL *url = self.url;
    if (!url.host.length || ![@[@"https", @"http"] containsObject:url.scheme.lowercaseString]) return;
    NSURLComponents *origin = [NSURLComponents new];
    origin.scheme = url.scheme;
    origin.host = url.host;
    origin.port = url.port;
    NSURLComponents *settings = [NSURLComponents componentsWithString:@"chrome://settings/content/siteDetails"];
    settings.queryItems = @[ [NSURLQueryItem queryItemWithName:@"site" value:origin.string] ];
    id page = DPLittleDiaPage(self.window);
    BOOL (^current)(void) = ^BOOL{ return DPLittleDiaPage(self.window) == page && [self.url isEqual:url]; };
    NSMenu *menu = [NSMenu new];
    NSMenuItem *copy = DPMenuItem(@"Copy Link", ^{ if (current()) DPCopyLittleDiaURL(self.window, NO); });
    copy.keyEquivalent = @"c";
    copy.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
    [menu addItem:copy];
    // The standard picker opens a second panel. Dia lists destinations in a submenu.
    NSMenu *share = [NSMenu new];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSArray *services = [NSSharingService sharingServicesForItems:@[url]];
#pragma clang diagnostic pop
    for (NSSharingService *service in services) {
        NSMenuItem *item = DPMenuItem(service.menuItemTitle ?: service.title, ^{
            if (current()) [service performWithItems:@[url]];
        });
        item.image = service.image;
        [share addItem:item];
    }
    if (share.numberOfItems) [menu addItemWithTitle:@"Share" action:nil keyEquivalent:@""].submenu = share;
    [menu addItem:NSMenuItem.separatorItem];
    NSMenu *site = [NSMenu new];
    [menu addItemWithTitle:@"Site Settings" action:nil keyEquivalent:@""].submenu = site;
    [site addItem:DPMenuItem(@"Clear Cache", ^{
        if (current()) DPLittleDiaGo(self.window, @selector(reloadWithoutCache));
    })];
    if ([page respondsToSelector:@selector(clearSiteDataAndReload:)]) {
        [site addItem:DPMenuItem(@"Clear Cookies", ^{
            if (!current()) return;
            NSAlert *alert = [NSAlert new];
            alert.messageText = [NSString stringWithFormat:@"Clear cookies and site data for %@?", url.host];
            alert.informativeText = @"The page will reload and you may be signed out.";
            [alert addButtonWithTitle:@"Cancel"];
            [alert addButtonWithTitle:@"Clear Cookies"];
            [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
                if (response != NSAlertSecondButtonReturn || !current()) return;
                NSError *error = nil;
                if (!((BOOL (*)(id, SEL, NSError **))objc_msgSend)(page, @selector(clearSiteDataAndReload:), &error))
                    DPShowLittleDiaNotice(self.window, error.localizedDescription ?: @"Couldn’t clear site data");
            }];
        })];
    }
    [site addItem:NSMenuItem.separatorItem];
    [site addItem:DPMenuItem(@"Advanced Settings…", ^{
        if (current()) DPLittleDiaNavigateToURL(self.window, settings.URL);
    })];
    NSString *status = DPLittleDiaConnectionLabel(page);
    if (status) {
        [menu addItem:NSMenuItem.separatorItem];
        [menu addItemWithTitle:status action:nil keyEquivalent:@""];
    }
    DPShowLittleDiaMenu(menu, self.settingsButton);
}

- (NSString *)pageTitle {
    id page = DPLittleDiaPage(self.window);
    NSString *title = page ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(title)) : nil;
    return [title isKindOfClass:NSString.class] ? title : nil;
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    [self refresh];
}

- (void)refresh {
    BOOL editing = self.field != nil;
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        DPWithoutAnimation(^{
            self.layer.backgroundColor = [NSColor.labelColor colorWithAlphaComponent:editing ? 0.10 : 0.08].CGColor;
            self.layer.borderWidth = editing ? 1 : 0;
            self.layer.borderColor = editing ? [NSColor.controlAccentColor colorWithAlphaComponent:0.55].CGColor : nil;
        });
    }];
    NSURL *url = editing ? nil : self.url;
    BOOL showLink = self.hovered && url.absoluteString.length;
    BOOL showSettings = showLink && url.host.length && [@[@"https", @"http"] containsObject:url.scheme.lowercaseString];
    if (showSettings) self.settingsButton.frame = NSMakeRect(NSWidth(self.bounds) - 29, 0, 28, 28);
    if (showLink) self.linkButton.frame = NSMakeRect(NSWidth(self.bounds) - (showSettings ? 57 : 29), 0, 28, 28);
    if (self.linkButton.hidden == showLink || self.settingsButton.hidden == showSettings) {
        self.settingsButton.hidden = !showSettings;
        self.linkButton.hidden = !showLink;
        [self.window invalidateCursorRectsForView:self];
    }
    if (editing) {
        [self layoutDropdown];
        return;
    }
    NSString *host = url.host ?: @"", *rest = @"";
    if ([host hasPrefix:@"www."]) host = [host substringFromIndex:4];
    if (!url) {
        NSTextView *shown = (NSTextView *)DPFindView(self.title, ^BOOL(NSView *view) { return [view isKindOfClass:NSTextView.class]; });
        host = shown.string ?: @"";
    } else if (self.hovered) {
        NSString *path = url.path ?: @"";
        if ([path isEqual:@"/"]) path = @"";
        rest = url.query.length ? [NSString stringWithFormat:@"%@?%@", path, url.query] : path;
    } else {
        NSString *pageTitle = self.pageTitle;
        if (pageTitle.length && ![pageTitle isEqual:url.absoluteString] && ![pageTitle isEqual:host]
            && ![pageTitle hasPrefix:[host stringByAppendingString:@"/"]])
            rest = [@"  ·  " stringByAppendingString:pageTitle];
    }
    if (self.notice) {
        host = self.notice;
        rest = @"";
    }
    if (![host isEqualToString:self.shownHost] || ![rest isEqualToString:self.shownRest]) {
        self.shownHost = host;
        self.shownRest = rest;
        NSFont *font = [NSFont systemFontOfSize:13];
        NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:host attributes:@{NSFontAttributeName : [NSFont systemFontOfSize:13 weight:NSFontWeightMedium], NSForegroundColorAttributeName : NSColor.labelColor}];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:rest attributes:@{NSFontAttributeName : font, NSForegroundColorAttributeName : NSColor.secondaryLabelColor}]];
        self.label.attributedStringValue = text;
    }
    CGFloat height = ceil(self.label.intrinsicContentSize.height);
    NSRect frame = NSMakeRect(10, round((NSHeight(self.bounds) - height) / 2), MAX(0, NSWidth(self.bounds) - (showLink ? 42 : 20) - (showSettings ? 28 : 0)), height);
    if (!NSEqualRects(self.label.frame, frame)) self.label.frame = frame;
}

- (void)setFrameSize:(NSSize)size {
    [super setFrameSize:size];
    [self refresh];
}

- (void)layoutDropdown {
    if (!self.suggestions || !self.window) return;
    CGFloat height = [self.suggestions.view preferredHeight];
    if (height <= 0) {
        [self.dropdown orderOut:nil];
        return;
    }
    if (!self.dropdown) {
        DPAddressDropdownPanel *panel = [[DPAddressDropdownPanel alloc] initWithContentRect:NSMakeRect(0, 0, 320, height)
                                                                                  styleMask:NSWindowStyleMaskBorderless
                                                                                    backing:NSBackingStoreBuffered
                                                                                      defer:NO];
        panel.hasShadow = YES;
        panel.opaque = NO;
        panel.backgroundColor = NSColor.clearColor;
        panel.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
        NSView *bg = [[DPLittleDiaBackground alloc] initWithFrame:panel.contentView.bounds radius:12];
        self.suggestions.view.frame = bg.bounds;
        self.suggestions.view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [bg addSubview:self.suggestions.view];
        panel.contentView = bg;
        self.dropdown = panel;
    }
    self.dropdown.appearance = self.effectiveAppearance;
    DPLittleDiaBackground *background = (DPLittleDiaBackground *)self.dropdown.contentView;
    CGColorRef toolbar = self.superview.layer.backgroundColor;
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        NSColor *base = toolbar ? [NSColor colorWithCGColor:toolbar] : NSColor.windowBackgroundColor;
        background.surfaceColor = [base blendedColorWithFraction:0.05 ofColor:NSColor.labelColor];
    }];
    NSRect inWin = [self convertRect:self.bounds toView:nil];
    NSRect onScreen = [self.window convertRectToScreen:inWin];
    CGFloat width = MAX(320, MIN(NSWidth(onScreen), NSWidth(self.window.frame) - 24));
    CGFloat x = NSMidX(onScreen) - width / 2;
    NSRect visible = (self.window.screen ?: NSScreen.mainScreen).visibleFrame;
    if (!NSIsEmptyRect(visible)) {
        x = MAX(NSMinX(visible) + 8, MIN(x, NSMaxX(visible) - width - 8));
    }
    CGFloat y = NSMinY(onScreen) - height - 7;
    NSRect frame = NSMakeRect(x, y, width, height);
    self.dropdown.level = self.window.level;
    [self.dropdown setFrame:frame display:YES animate:NO];
    if (self.dropdown.parentWindow != self.window) [self.window addChildWindow:self.dropdown ordered:NSWindowAbove];
    [self.dropdown orderFront:nil];
}

- (void)closeDropdown {
    if (!self.dropdown) return;
    [self.dropdown.parentWindow removeChildWindow:self.dropdown];
    [self.dropdown orderOut:nil];
    self.dropdown.contentView = nil;
    self.dropdown = nil;
}

- (void)begin {
    if (self.field) {
        [self.window makeFirstResponder:self.field];
        return;
    }
    self.notice = nil;
    DPTouchLittleDiaAutoClose(self.window);
    [self refresh];
    NSString *urlString = self.url.absoluteString;
    NSString *shown = (!urlString.length || [urlString isEqual:@"about:blank"]) ? @"" : urlString;
    NSTextField *field = [NSTextField textFieldWithString:shown ?: self.label.stringValue];
    field.bezeled = NO;
    field.drawsBackground = NO;
    field.focusRingType = NSFocusRingTypeNone;
    field.font = [NSFont systemFontOfSize:13];
    field.usesSingleLineMode = YES;
    field.cell.scrollable = YES;
    field.delegate = self;
    CGFloat height = ceil(field.intrinsicContentSize.height);
    field.frame = NSMakeRect(8, round((NSHeight(self.bounds) - height) / 2), MAX(0, NSWidth(self.bounds) - 16), height);
    field.autoresizingMask = NSViewWidthSizable;
    [self addSubview:field];
    self.field = field;
    self.label.hidden = YES;

    DPLittleDiaSuggestionsController *suggestions = [DPLittleDiaSuggestionsController new];
    suggestions.field = field;
    __weak typeof(self) weak = self;
    suggestions.browserProvider = ^id {
        NSWindow *w = weak.window;
        if (!w || !DPIsLittleDiaWindow(w)) return nil;
        return DPBrowserOfWindow(w) ?: DPBrowserOfContents(DPLittleDiaPage(w));
    };
    suggestions.onLayoutChange = ^{ [weak layoutDropdown]; };
    suggestions.onSubmitURL = ^(NSURL *url) {
        DPAddressView *selfRef = weak;
        if (!selfRef) return;
        NSWindow *w = selfRef.window;
        [selfRef end];
        DPLittleDiaNavigateToURL(w, url);
    };
    [suggestions beginSession];
    self.suggestions = suggestions;

    [self refresh];
    // selectText: focuses the field itself; focusing it first ends the editing straight away.
    self.beginning = YES;
    [field selectText:nil];
    self.beginning = NO;
}

- (void)end {
    if ((!self.field && !self.suggestions && !self.dropdown) || self.ending) return;
    self.ending = YES;
    [self.suggestions endSession];
    [self closeDropdown];
    self.suggestions = nil;
    [self.field removeFromSuperview];
    self.field = nil;
    self.label.hidden = NO;
    Class hostClass = objc_getClass("WebContentsHostView");
    NSView *page = hostClass ? DPFindView(self.window.contentView, ^BOOL(NSView *view) { return [view isKindOfClass:hostClass] && !view.isHiddenOrHasHiddenAncestor; }) : nil;
    if (page) [self.window makeFirstResponder:DPFindView(page, ^BOOL(NSView *view) { return view.acceptsFirstResponder; })];
    self.ending = NO;
    [self refresh];
}

- (void)controlTextDidChange:(NSNotification *)note {
    if (note.object == self.field) [self.suggestions textDidChange];
}

- (void)controlTextDidEndEditing:(NSNotification *)note {
    if (self.beginning) return;
    BOOL go = [note.userInfo[@"NSTextMovement"] integerValue] == NSTextMovementReturn;
    NSURL *resolved = go ? [self.suggestions resolveSubmission] : nil;
    NSString *typed = self.field.stringValue;
    NSWindow *window = self.window;
    [self end];
    if (!go) return;
    if (resolved) DPLittleDiaNavigateToURL(window, resolved);
    else if ([typed stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) NSBeep();
}

- (BOOL)control:(NSControl *)control textView:(NSTextView *)textView doCommandBySelector:(SEL)command {
    if (command == @selector(cancelOperation:)) {
        [self end];
        return YES;
    }
    return [self.suggestions handleCommand:command];
}

@end

NSView *DPMakeAddressView(NSView *title) {
    DPAddressView *view = [DPAddressView new];
    view.title = title;
    return view;
}

void DPRefreshAddressView(NSView *view) {
    if ([view isKindOfClass:DPAddressView.class]) [(DPAddressView *)view refresh];
}

static DPAddressView *DPAddressIn(NSWindow *window) {
    return (DPAddressView *)DPFindView(window.contentView.superview, ^BOOL(NSView *view) { return [view isKindOfClass:DPAddressView.class]; });
}

void DPTeardownLittleDiaAddressForWindow(NSWindow *window) {
    DPAddressView *address = window ? DPAddressIn(window) : nil;
    [address end];
}

// Chromium focuses the new window's page a moment after it opens, which would end the typing.
static void DPEditAddressSoon(NSWindow *window, int tries) {
    if (!DPLittleDia.on || !window || DPLittleDiaWindowIsClosed(window)) return;
    NSWindow *surface = DPActiveLittleDiaWindow(window);
    DPAddressView *address = DPAddressIn(surface);
    if (address && surface.isKeyWindow) return [address begin];
    __weak NSWindow *weak = window;
    if (tries > 0 && surface.visible)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            if (weak) DPEditAddressSoon(weak, tries - 1);
        });
}

void DPEditLittleDiaAddress(NSWindow *window) {
    __weak NSWindow *weak = window;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ if (weak) DPEditAddressSoon(weak, 20); });
}

void DPShowLittleDiaNotice(NSWindow *window, NSString *message) {
    DPAddressView *address = DPAddressIn(window);
    if (!address || address.field) return;
    address.notice = message;
    NSUInteger notice = ++address.notices;
    [address refresh];
    __weak DPAddressView *weak = address;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (weak.notices != notice) return;
        weak.notice = nil;
        [weak refresh];
    });
}

void DPCopyLittleDiaURL(NSWindow *window, BOOL markdown) {
    NSString *url = DPLittleDiaURL(window);
    if (!url.length) return NSBeep();
    NSString *title = ((id (*)(id, SEL))objc_msgSend)(DPLittleDiaPage(window), @selector(title));
    if (![title isKindOfClass:NSString.class] || !title.length) title = url;
    NSPasteboard *pasteboard = NSPasteboard.generalPasteboard;
    [pasteboard clearContents];
    if (markdown) [pasteboard setString:[NSString stringWithFormat:@"[%@](%@)", title, url] forType:NSPasteboardTypeString];
    else {
        [pasteboard setString:url forType:NSPasteboardTypeString];
        [pasteboard setString:url forType:NSPasteboardTypeURL];
    }
    DPShowLittleDiaNotice(window, markdown ? @"Copied URL as Markdown" : @"Copied current URL");
}
