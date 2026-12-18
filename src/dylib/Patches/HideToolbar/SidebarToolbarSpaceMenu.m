#import "SidebarToolbarSpace.h"

// Dia's profile menu, opened by its header indicator, opens under the name row instead. Only while our forwarded click is in
// flight (or a moment after, should Dia open it a turn later) does a menu or popover move; after that, every call is one load.
NSUInteger DPSidebarSpaceMenusMoved;
static __weak DPSpaceNameRow *DPAnchor;
static void (^DPOpening)(void);
static NSUInteger DPAnchorGeneration;
static const CGFloat DPSpaceMenuGap = 4;
static const NSTimeInterval DPSpaceMenuLate = 0.3;

static DPSpaceNameRow *DPTakeAnchor(void) {
    DPSpaceNameRow *row = DPAnchor;
    void (^opening)(void) = DPOpening;
    DPAnchor = nil;
    DPOpening = nil;
    if (!row.window || row.hiddenOrHasHiddenAncestor) return nil;
    if (opening) opening();
    DPSidebarSpaceMenusMoved++;
    return row;
}

static NSPoint DPUnder(NSView *row) { return NSMakePoint(0, row.isFlipped ? NSHeight(row.bounds) + DPSpaceMenuGap : -DPSpaceMenuGap); }

// Its top-left corner at the row's bottom-left; no item positioned over the row, as a pop-up button would.
static BOOL DPMenu_popUp(NSMenu *self, SEL _cmd, NSMenuItem *item, NSPoint location, NSView *view) {
    DPSpaceNameRow *row = DPAnchor ? DPTakeAnchor() : nil;
    if (!row) return DPCallOriginal(DPMenu_popUp, self, item, location, view);
    row.menuOpen = YES;
    BOOL chosen = DPCallOriginal(DPMenu_popUp, self, nil, DPUnder(row), row);
    row.menuOpen = NO;
    return chosen;
}

static void DPMenu_context(id self, SEL _cmd, NSMenu *menu, NSEvent *event, NSView *view) {
    DPSpaceNameRow *row = DPAnchor ? DPTakeAnchor() : nil;
    if (!row) return DPCallOriginal(DPMenu_context, self, menu, event, view);
    row.menuOpen = YES;
    [menu popUpMenuPositioningItem:nil atLocation:DPUnder(row) inView:row];
    row.menuOpen = NO;
}

static void DPPopover_show(NSPopover *self, SEL _cmd, NSRect rect, NSView *view, NSRectEdge edge) {
    DPSpaceNameRow *row = DPAnchor ? DPTakeAnchor() : nil;
    if (!row) return DPCallOriginal(DPPopover_show, self, rect, view, edge);
    DPCallOriginal(DPPopover_show, self, row.bounds, row, row.isFlipped ? NSRectEdgeMaxY : NSRectEdgeMinY);
    if (!self.shown) return;
    row.menuOpen = YES;
    __weak DPSpaceNameRow *weakRow = row;
    __block id observer = [NSNotificationCenter.defaultCenter addObserverForName:NSPopoverDidCloseNotification object:self queue:nil
                                                                     usingBlock:^(NSNotification *note) {
        weakRow.menuOpen = NO;
        [NSNotificationCenter.defaultCenter removeObserver:observer];
        observer = nil;
    }];
}

static void DPInstallSpaceMenu(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPHookClass(NSMenu.class, @selector(popUpMenuPositioningItem:atLocation:inView:), (IMP)DPMenu_popUp);
        DPHookClass(object_getClass(NSMenu.class), @selector(popUpContextMenu:withEvent:forView:), (IMP)DPMenu_context);
        DPHookClass(NSPopover.class, @selector(showRelativeToRect:ofView:preferredEdge:), (IMP)DPPopover_show);
    });
}

void DPSidebarSpaceMenuUnder(DPSpaceNameRow *row, void (^opening)(void), void (^click)(void)) {
    if (!row) return click();
    DPInstallSpaceMenu();
    NSUInteger generation = ++DPAnchorGeneration;
    DPAnchor = row;
    DPOpening = opening;
    click();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(DPSpaceMenuLate * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (DPAnchorGeneration != generation) return;
        DPAnchor = nil;
        DPOpening = nil;
    });
}

// The indicator's title ("Primary"), as Dia styled it for the current space and theme: its title view draws an attributed string
// in a CATextLayer; a plain text layer or a text field showing text count too, should Dia change how it draws it.
NSString *const DPSpaceIndicatorStyleDidChange = @"DPSpaceIndicatorStyleDidChange";

static BOOL DPStyleOfLayer(CALayer *layer, NSFont **font, NSColor **color, int depth) {
    if ([layer isKindOfClass:CATextLayer.class]) {
        CATextLayer *text = (CATextLayer *)layer;
        id string = text.string;
        if ([string isKindOfClass:NSAttributedString.class] && [string length]) {
            NSDictionary *attributes = [string attributesAtIndex:0 effectiveRange:NULL];
            if ([attributes[NSFontAttributeName] isKindOfClass:NSFont.class]) *font = attributes[NSFontAttributeName];
            if ([attributes[NSForegroundColorAttributeName] isKindOfClass:NSColor.class]) *color = attributes[NSForegroundColorAttributeName];
            if (*font || *color) return YES;
        } else if ([string isKindOfClass:NSString.class] && [string length]) {
            CFTypeRef face = text.font;
            if (face && CFGetTypeID(face) == CTFontGetTypeID()) *font = [NSFont fontWithName:CFBridgingRelease(CTFontCopyPostScriptName((CTFontRef)face)) size:text.fontSize];
            else if ([(__bridge id)face isKindOfClass:NSFont.class]) *font = [(__bridge NSFont *)face fontWithSize:text.fontSize];
            if (text.foregroundColor) *color = [NSColor colorWithCGColor:text.foregroundColor];
            return YES;
        }
    }
    if (depth > 3) return NO;
    for (CALayer *sublayer in layer.sublayers) if (DPStyleOfLayer(sublayer, font, color, depth + 1)) return YES;
    return NO;
}

void DPSpaceIndicatorStyle(NSView *button, NSFont **font, NSColor **color) {
    *font = nil;
    *color = nil;
    if (!button) return;
    NSView *title = DPFindView(button, ^BOOL(NSView *view) { return DPIsKind(view, DPDiaProfileIndicatorTitle); });
    if (title.layer && DPStyleOfLayer(title.layer, font, color, 0)) return;
    NSTextField *field = (NSTextField *)DPFindView(button, ^BOOL(NSView *view) {
        return [view isKindOfClass:NSTextField.class] && !view.hidden && [(NSTextField *)view stringValue].length;
    });
    if (!field) return;
    *font = field.font;
    *color = field.textColor;
}

NSFont *DPSpaceIndicatorFallbackFont(void) { return [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold]; }
NSColor *DPSpaceIndicatorFallbackColor(void) { return NSColor.labelColor; }

// Dia restyles the title when the space or theme changes and lays it out; the rows look again then, once per turn.
static NSArray *DPLastStyle;
static BOOL DPStylePosting;
static void DPTitle_layout(NSView *self, SEL _cmd) {
    DPCallOriginal(DPTitle_layout, self);
    NSFont *font = nil;
    NSColor *color = nil;
    if (!self.layer || !DPStyleOfLayer(self.layer, &font, &color, 0)) return;
    NSArray *style = @[font ?: NSNull.null, color ?: NSNull.null];
    if ([style isEqualToArray:DPLastStyle ?: @[]] || DPStylePosting) return;
    DPLastStyle = style;
    DPStylePosting = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        DPStylePosting = NO;
        [NSNotificationCenter.defaultCenter postNotificationName:DPSpaceIndicatorStyleDidChange object:nil];
    });
}

void DPInstallSpaceIndicatorStyle(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ DPHook(DPDiaProfileIndicatorTitle, @selector(layout), (IMP)DPTitle_layout); });
}
