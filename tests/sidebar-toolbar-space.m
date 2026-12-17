#import <AppKit/AppKit.h>
#import <CoreText/CoreText.h>
#import "Patches/HideToolbar/SidebarToolbar.h"

DPPatch DPHideToolbar;
BOOL (*DPToolbarHostedHook)(NSWindow *window);
void (*DPToolbarSidebarSyncHook)(void);
void DPShowCopyToast(NSView *pane, NSString *message) {}
static BOOL gTabsAtTop;
BOOL DPTabsAtTop(NSWindow *window) { return gTabsAtTop; }
BOOL DPSidebarClosed(NSView *view) { return NO; }
BOOL DPInFloatingSidebar(NSView *view) { return NO; }
void DPRelayoutPanes(void) {}
void DPRelayoutCorner(NSView *header) {}
NSStackView *DPHeaderRow(NSView *header) {
    for (NSView *sub in header.subviews) if ([sub isKindOfClass:NSStackView.class]) return (NSStackView *)sub;
    return nil;
}

#define FLIPPED(name, super) @interface name : super @end @implementation name - (BOOL)isFlipped { return YES; } @end
FLIPPED(_TtC10TabSidebar17SidebarHeaderView, NSView)
FLIPPED(_TtC5ARCUI11FlippedView, NSView)
FLIPPED(_TtC10TabSidebar26SidebarContainerFooterView, NSView)
FLIPPED(_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView, NSView)
FLIPPED(_TtC10TabSidebarP33_4A67FA3C8324F2ECAC6E1F157A3ED50018PagingViewportView, NSView)
FLIPPED(_TtC7TabListP33_9A67AB465A78F9E1122D59704CA866E621SpacePagingScrollView, NSView)
FLIPPED(_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView, NSView)
// A page's tab list and the state Dia keeps for it: its space's theme colour for the section headers, read through Mirror.
@interface SpaceModel : NSObject
@property (nonatomic, strong) NSColor *color;
@property (nonatomic, copy) NSString *spaceID;  // Its controller's: the space the page shows.
@end
@implementation SpaceModel
- (id)safeSwiftValueForKey:(NSString *)key {
    if ([key isEqual:@"stateSubject"] || [key isEqual:@"currentValue"] || [key isEqual:@"delegate"]) return self;
    if ([key isEqual:@"spaceID"]) return self.spaceID;
    return [key isEqual:@"sectionHeaderThemeColor"] ? self.color : nil;
}
@end
@interface _TtC7TabList11TabListView : NSView
@property (nonatomic, strong) SpaceModel *model;
@end
@implementation _TtC7TabList11TabListView
- (BOOL)isFlipped { return YES; }
- (id)safeSwiftValueForKey:(NSString *)key { return [key isEqual:@"viewModel"] ? self.model : nil; }
@end
// Like Dia's palette colours: one colour per appearance.
static NSColor *Dynamic(NSColor *light, NSColor *dark) {
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
        return [[appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua] ? dark : light;
    }];
}
static NSColor *In(NSColor *color, NSAppearanceName name) {
    __block NSColor *resolved = nil;
    [[NSAppearance appearanceNamed:name] performAsCurrentDrawingAppearance:^{ resolved = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace]; }];
    return resolved;
}
static NSColor *Blended(NSColor *color, NSAppearanceName name, CGFloat fraction, NSColor *toward) {
    __block NSColor *blended = nil;
    [[NSAppearance appearanceNamed:name] performAsCurrentDrawingAppearance:^{ blended = [color blendedColorWithFraction:fraction ofColor:toward]; }];
    return blended;
}
static BOOL Near(NSColor *a, NSColor *b) {
    a = [a colorUsingColorSpace:NSColorSpace.sRGBColorSpace], b = [b colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    return a && b && fabs(a.redComponent - b.redComponent) < 0.01 && fabs(a.greenComponent - b.greenComponent) < 0.01 &&
           fabs(a.blueComponent - b.blueComponent) < 0.01 && fabs(a.alphaComponent - b.alphaComponent) < 0.01;
}
@interface _TtC10TabSidebar17SpaceSwitcherView : NSView
@property (nonatomic, strong) NSDictionary *itemViews;
@end
@implementation _TtC10TabSidebar17SpaceSwitcherView
- (id)safeSwiftValueForKey:(NSString *)key { return [key isEqualToString:@"itemViews"] ? self.itemViews : nil; }
@end
@interface _TtC10TabSidebar21SpaceSwitcherItemView : NSView
@property (nonatomic) BOOL isSelected;
@end
@implementation _TtC10TabSidebar21SpaceSwitcherItemView
- (id)safeSwiftValueForKey:(NSString *)key { return [key isEqualToString:@"isSelected"] ? @(self.isSelected) : nil; }
@end
typedef _TtC10TabSidebar21SpaceSwitcherItemView SwitcherItem;
// Dia's window tint: it repaints the space's colour in updateLayer.
@interface _TtC15WindowTreatment31WindowBackgroundOverlayTintView : NSView
@end
@implementation _TtC15WindowTreatment31WindowBackgroundOverlayTintView
- (BOOL)wantsUpdateLayer { return YES; }
- (void)updateLayer {}
@end
static int gTargetClicks, gDowns, gUps;
static BOOL gAskTrackingArea;  // A Dia handler that asks a mouse-down for what only an enter or exit has: AppKit throws.
@interface _TtC10TabSidebar29SidebarProfileIndicatorButton : NSControl
@end
@implementation _TtC10TabSidebar29SidebarProfileIndicatorButton
- (void)mouseDown:(NSEvent *)event {
    gDowns++;
    if (gAskTrackingArea) (void)event.trackingArea;
}
- (void)mouseUp:(NSEvent *)event { gUps++; }
@end
// Dia's indicator title ("Primary"): an attributed string in a text layer.
@interface _TtC16ProfileIndicator25ProfileIndicatorTitleView : NSView
@end
@implementation _TtC16ProfileIndicator25ProfileIndicatorTitleView
@end
static CATextLayer *gTitleLayer;
static void SetTitle(NSFont *font, NSColor *color) {
    gTitleLayer.string = [[NSAttributedString alloc] initWithString:@"Primary" attributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: color}];
}
// Dia's indicator opens its profile menu from the button; the test's NSMenu records where it was asked to open instead.
static NSView *gMenuView;
static NSMenuItem *gMenuItem;
static NSPoint gMenuAt;
static int gMenuOpens;
static BOOL gMenuOpenDuring, gIndicatorDroppedDuring;
static NSStackView *gStack;
static NSView *gWrapper;
static BOOL Record_popUp(NSMenu *self, SEL _cmd, NSMenuItem *item, NSPoint at, NSView *view) {
    gMenuOpens++;
    gMenuView = view, gMenuItem = item, gMenuAt = at;
    gMenuOpenDuring = [view isKindOfClass:NSClassFromString(@"DPSpaceNameRow")] && [[view valueForKey:@"menuOpen"] boolValue];
    gIndicatorDroppedDuring = [gStack visibilityPriorityForView:gWrapper] == NSStackViewVisibilityPriorityNotVisible;
    return NO;
}
@interface Clicker : NSObject
- (void)hit:(id)sender;
- (void)pop:(NSView *)sender;
@end
@implementation Clicker
- (void)hit:(id)sender { gTargetClicks++; }
- (void)pop:(NSView *)sender {
    NSMenu *menu = [NSMenu new];
    NSMenuItem *primary = [menu addItemWithTitle:@"Primary" action:nil keyEquivalent:@""];
    [menu popUpMenuPositioningItem:primary atLocation:NSMakePoint(3, 30) inView:sender];
}
@end

#import "sidebar-toolbar-sources.h"

// Where a label's first glyph's ink starts, in to's coordinates: measured apart from the tweak, from the glyph's bounding box in
// the label's font (CTFontGetBoundingRectsForGlyphs), after the cell's text inset. And the tolerance that ink has once the label
// is rounded to the backing pixel (a quarter point at 2x).
static CGFloat InkX(NSTextField *label, NSView *to) {
    CTFontRef font = (__bridge CTFontRef)label.font;
    unichar first = [label.stringValue characterAtIndex:0];
    CGGlyph glyph = 0;
    CTFontGetGlyphsForCharacters(font, &first, &glyph, 1);
    CGRect box = CTFontGetBoundingRectsForGlyphs(font, kCTFontOrientationHorizontal, &glyph, NULL, 1);
    return [to convertPoint:label.frame.origin fromView:label.superview].x + DPSidebarTextInset(label) + CGRectGetMinX(box);
}
static CGFloat InkTolerance(NSWindow *window) { return 0.5 / (window.backingScaleFactor > 0 ? window.backingScaleFactor : 2) + 0.001; }
static int failures, gScrollSets;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)
static void Count_setFrame(NSView *self, SEL _cmd, NSRect frame) { gScrollSets++; DPCallOriginal(Count_setFrame, self, frame); }
static void Turn(void) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }

static DPSpaceNameRow *RowIn(NSView *list) {
    for (NSView *sub in list.subviews) if ([sub isKindOfClass:DPSpaceNameRow.class]) return (DPSpaceNameRow *)sub;
    return nil;
}
static NSUInteger Rows(NSView *list) {
    NSUInteger n = 0;
    for (NSView *sub in list.subviews) n += [sub isKindOfClass:DPSpaceNameRow.class];
    return n;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(-30000, -30000, 800, 1100)
                                                       styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *container = [[_TtC10TabSidebarP33_1737451677CA9CA733FCF78BBDD9DE8A24SidebarContainerRootView alloc] initWithFrame:NSMakeRect(0, 0, 286, 1080)];
        [window.contentView addSubview:container];
        DPHideToolbar.on = YES;
        DPToolbarInSidebar.on = YES;
        DPInstallSidebarSpace();
        DPHookClass(NSMenu.class, @selector(popUpMenuPositioningItem:atLocation:inView:), (IMP)Record_popUp);  // Under the row's own hook.

        // Header: a stack with the toggle-less indicator wrapper and its button.
        NSView *header = [[_TtC10TabSidebar17SidebarHeaderView alloc] initWithFrame:NSMakeRect(0, 0, 286, 50)];
        NSStackView *stack = [NSStackView stackViewWithViews:@[]];
        stack.frame = NSMakeRect(18, 4, 245, 34);
        NSView *wrapper = [[_TtC10TabSidebarP33_A5F3A8A897E2A4EF3CD6E432ADFF7F2727ProfileIndicatorWrapperView alloc] initWithFrame:NSMakeRect(0, 0, 139, 34)];
        NSControl *button = [[_TtC10TabSidebar29SidebarProfileIndicatorButton alloc] initWithFrame:NSMakeRect(0, 0, 43, 34)];
        Clicker *clicker = [Clicker new];
        button.target = clicker;
        button.action = @selector(hit:);
        [wrapper addSubview:button];
        [stack addArrangedSubview:wrapper];
        [header addSubview:stack];
        [container addSubview:header];

        // Footer with the space switcher: three spaces, the second selected.
        NSView *footer = [[_TtC10TabSidebar26SidebarContainerFooterView alloc] initWithFrame:NSMakeRect(0, 1039, 286, 41)];
        _TtC10TabSidebar17SpaceSwitcherView *switcher = [[_TtC10TabSidebar17SpaceSwitcherView alloc] initWithFrame:NSMakeRect(31, 5, 207, 28)];
        NSMutableDictionary *items = [NSMutableDictionary new];
        NSArray *names = @[@"Mew", @"Dev", @"Cartography"];
        for (NSUInteger i = 0; i < 3; i++) {
            SwitcherItem *item = [[SwitcherItem alloc] initWithFrame:NSMakeRect(12 * i, 0, 12, 28)];
            item.accessibilityLabel = names[i];
            item.isSelected = i == 1;
            [switcher addSubview:item];
            items[[NSString stringWithFormat:@"id-%lu", (unsigned long)i]] = item;
        }
        switcher.itemViews = items;
        [footer addSubview:switcher];
        [container addSubview:footer];

        // Tab area: a viewport whose content holds one page per space, the second one in view.
        NSView *tabs = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(0, 50, 286, 989)];
        NSView *viewport = [[_TtC10TabSidebarP33_4A67FA3C8324F2ECAC6E1F157A3ED50018PagingViewportView alloc] initWithFrame:NSMakeRect(0, 0, 286, 989)];
        NSView *content = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(-286, 0, 858, 989)];
        NSMutableArray<NSView *> *lists = [NSMutableArray new], *scrolls = [NSMutableArray new];
        for (NSUInteger i = 0; i < 3; i++) {
            NSView *host = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(286 * i, 0, 286, 989)];
            NSView *root = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:host.bounds];
            NSView *list = [[_TtC7TabList11TabListView alloc] initWithFrame:host.bounds];
            NSView *scroll = [[_TtC7TabListP33_9A67AB465A78F9E1122D59704CA866E621SpacePagingScrollView alloc] initWithFrame:NSMakeRect(0, 91, 286, 898)];
            [list addSubview:scroll];
            NSView *favorites = [[NSView alloc] initWithFrame:NSMakeRect(0, 3, 286, 85)];  // Dia's top favorites over the scroll view.
            favorites.identifier = @"favorites";
            [list addSubview:favorites];
            [root addSubview:list];
            [host addSubview:root];
            [content addSubview:host];
            [lists addObject:list];
            [scrolls addObject:scroll];
        }
        [viewport addSubview:content];
        [tabs addSubview:viewport];
        [container addSubview:tabs];
        NSRect dia = NSMakeRect(0, 91, 286, 898), shifted = NSMakeRect(0, 125, 286, 864);

        DPSidebarToolbarAttach(window);
        for (NSUInteger i = 0; i < 3; i++) {
            CHECK(Rows(lists[i]) == 1, "each space page gets one name row");
            CHECK(NSEqualRects(scrolls[i].frame, shifted), "the scroll view moves down 34 and shrinks 34");
            CHECK(NSEqualRects(RowIn(lists[i]).frame, NSMakeRect(DPSidebarTileGap, 91, 286 - 2 * DPSidebarTileGap, DPSidebarRowHeight)),
                  "the row sits where the scroll view began, as wide and tall as the address field (6 in from each side, 34 tall)");
            CHECK([RowIn(lists[i]).label.stringValue isEqual:names[i]], "each page shows its own space's name");
        }
        DPSpaceNameRow *row = RowIn(lists[1]);
        [row layoutSubtreeIfNeeded];
        // Measured against the address field: the same frame size, text x and trailing button centre.
        DPSidebarFieldView *field = (DPSidebarFieldView *)DPSidebarField(window);
        [field layoutSubtreeIfNeeded];
        CHECK(field && NSWidth(row.frame) == NSWidth(field.frame) && NSHeight(row.frame) == NSHeight(field.frame) &&
              NSMinX([row convertRect:row.bounds toView:nil]) == NSMinX([field convertRect:field.bounds toView:nil]),
              "the row is exactly as wide, tall and far in as the address field");
        CHECK(NSMinX(row.label.frame) == NSMinX(field.label.frame), "the text starts where the field's text does");
        // With nothing of Dia's over the scroll view, the row sits a tile gap under the field, as the field does under the header.
        NSView *favorites = nil;
        for (NSView *sub in lists[1].subviews) if ([sub.identifier isEqual:@"favorites"]) favorites = sub;
        [favorites removeFromSuperview];
        DPSidebarToolbarAttach(window);
        NSRect fieldInWindow = [field convertRect:field.bounds toView:nil], rowInWindow = [row convertRect:row.bounds toView:nil];
        CHECK(fabs(NSMinY(fieldInWindow) - NSMaxY(rowInWindow) - DPSidebarTileGap) < 0.5 && NSMinY(row.frame) <= NSMinY(dia),
              "without favorites the row is a tile gap under the field");
        CHECK(NSEqualRects(scrolls[1].frame, shifted), "and the tab list under it doesn't move");
        [lists[1] addSubview:favorites];
        DPSidebarToolbarAttach(window);
        CHECK(NSMinY(row.frame) == NSMinY(dia), "with them back, the row is under them again");

        // The floating sidebar slides out inside Dia's implicit animation, where Dia frames its scroll view at once. Ours would
        // glide there, and a layout mid-glide would take the in-between frame for Dia's and shift it a row again, for good.
        // (Before the counting hook below: with it on the class, AppKit doesn't animate these frames, as it does Dia's.)
        scrolls[1].frame = dia;
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
            context.duration = 0.3;
            context.allowsImplicitAnimation = YES;
            DPSidebarToolbarAttach(window);
        }];
        CHECK(NSEqualRects(scrolls[1].frame, shifted), "inside an animation the scroll view moves at once");
        lists[1].needsLayout = YES;
        [lists[1] layoutSubtreeIfNeeded];
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.4]];
        CHECK(NSEqualRects(scrolls[1].frame, shifted) && NSMinY(row.frame) == NSMinY(dia),
              "a layout while it slides keeps the scroll view one row down, not two, and the row where Dia's frame starts");
        NSRect title = [row.label.cell titleRectForBounds:row.label.bounds];
        CGFloat capsMid = NSMinY(row.label.frame) + NSMinY(title) + row.label.font.ascender - row.label.font.capHeight / 2;
        CHECK(fabs(capsMid - NSHeight(row.bounds) / 2) <= 0.5, "the text's capitals are centred in the row");
        CHECK(row.label.font.pointSize == 13 && [row.label.textColor isEqual:NSColor.labelColor],
              "with no title in Dia's indicator to copy, 13pt in the label colour");
        CHECK(row.accessibilityElement && [row.accessibilityRole isEqual:NSAccessibilityPopUpButtonRole] &&
              [row.accessibilityLabel isEqual:@"Switch between spaces"] && [row.accessibilityValue isEqual:@"Dev"],
              "accessibility sees a pop-up button that names the space");
        // The chevron: inside the row, centered where the field's trailing button sits, the label truncating before it.
        NSRect chevron = row.chevron.frame;
        CHECK(row.chevron.image && !row.chevron.hidden && NSWidth(chevron) > 0 && NSWidth(chevron) < 20,
              "a small chevron.up.chevron.down shows");
        CHECK(fabs(NSMidX(chevron) - (NSWidth(row.bounds) - DPSidebarFieldTrailing - DPSidebarFieldButtonSize / 2)) < 1 &&
              fabs(NSMidY(chevron) - NSHeight(row.bounds) / 2) <= 0.5, "trailing, where the field's last button sits");
        CHECK(fabs(NSMidX(chevron) - NSMidX(field.siteButton.frame)) <= 0.5 && fabs(NSMidY(chevron) - capsMid) <= 0.5,
              "its centre on Site Settings' centre across, and on the text's capitals down");
        CHECK(NSMaxX(row.label.frame) <= NSMinX(chevron) && row.label.lineBreakMode == NSLineBreakByTruncatingTail, "the label ends before it");
        CHECK([row.chevron.contentTintColor isEqual:row.label.textColor], "in the label's colour");
        // With Dia's tab rows read (a favicon 15 pt in, a close button centred 22 pt from the sidebar's trailing edge), the
        // name starts where a tab's favicon does and the chevron sits on the close button, like the field's text and ⚙︎.
        DPSidebarTheme *rowTheme = DPSidebarThemeFor(window);
        NSView *sidebar = container;
        rowTheme.iconLeading = 15;
        rowTheme.closeTrailing = 22;
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        [row layoutSubtreeIfNeeded];
        [field layoutSubtreeIfNeeded];
        // The ink lines up, not the text origins: each label's first glyph's left side bearing is taken off.
        CGFloat tolerance = InkTolerance(window);
        CGFloat chevronMid = [sidebar convertPoint:NSMakePoint(NSMidX(row.chevron.frame), 0) fromView:row].x;
        CHECK(fabs(InkX(row.label, sidebar) - 15) <= tolerance && fabs(InkX(field.label, sidebar) - 15) <= tolerance,
              "the space name's ink starts where a tab's favicon does, as the field's text's");
        // Dia's "Primary" in its semibold title font over "anthropic.com" in the field's: different letters, weights and bearings,
        // so different origins, one ink edge. A new name or font is laid out again.
        NSString *fieldBefore = field.label.stringValue;
        NSFont *rowFontBefore = row.label.font;
        row.label.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
        [row setName:@"Primary" icon:nil];
        field.label.stringValue = @"anthropic.com";
        field.needsLayout = YES;
        [row layoutSubtreeIfNeeded];
        [field layoutSubtreeIfNeeded];
        CGFloat primaryInk = InkX(row.label, sidebar), hostInk = InkX(field.label, sidebar);
        CHECK(DPSidebarTextInkLeft(row.label) > 0 && DPSidebarTextInkLeft(field.label) > 0 &&
              DPSidebarTextInkLeft(row.label) != DPSidebarTextInkLeft(field.label), "\"P\" semibold and \"a\" regular start their ink apart from their origins, differently");
        CHECK(fabs(primaryInk - 15) <= tolerance && fabs(hostInk - 15) <= tolerance && fabs(primaryInk - hostInk) <= 2 * tolerance,
              "\"Primary\" and \"anthropic.com\" both start their ink on the favicon's edge");
        CGFloat nameInWindow = [row convertPoint:row.label.frame.origin toView:nil].x, scale = window.backingScaleFactor ?: 2;
        CHECK(fabs(nameInWindow * scale - round(nameInWindow * scale)) < 0.001, "the name's frame stays on the backing pixel");
        [row setName:@"Dev" icon:nil];
        row.label.font = rowFontBefore;
        field.label.stringValue = fieldBefore;
        field.needsLayout = YES;
        [row layoutSubtreeIfNeeded];
        [field layoutSubtreeIfNeeded];
        CHECK(fabs(InkX(row.label, sidebar) - 15) <= tolerance, "and a name back to \"Dev\" is aligned by its own letter");
        CHECK(fabs(chevronMid - (NSWidth(sidebar.bounds) - 22)) <= 0.5 && NSMaxX(row.label.frame) <= NSMinX(row.chevron.frame),
              "the chevron is centred on the tab's close button, the name ending before it");
        CHECK(NSMinX(row.frame) == 6, "the row's own frame keeps its 6 pt inset");
        rowTheme.iconLeading = rowTheme.closeTrailing = 0;
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        [row layoutSubtreeIfNeeded];
        [field layoutSubtreeIfNeeded];
        CHECK(NSEqualRects(row.chevron.frame, chevron), "without a tab row read, the field's own insets again");
        // Dia's indicator title ("Primary"): every row takes its font and colour, and follows when Dia restyles it.
        NSView *titleView = [[_TtC16ProfileIndicator25ProfileIndicatorTitleView alloc] initWithFrame:NSMakeRect(9, 8.5, 50, 17)];
        titleView.wantsLayer = YES;
        gTitleLayer = [CATextLayer layer];
        [titleView.layer addSublayer:gTitleLayer];
        NSFont *demi = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
        NSColor *tint = [NSColor colorWithSRGBRed:0.65 green:0.83 blue:0.92 alpha:1];
        SetTitle(demi, tint);
        [button addSubview:titleView];
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        for (NSUInteger i = 0; i < 3; i++)
            CHECK([RowIn(lists[i]).label.font isEqual:demi] && [RowIn(lists[i]).label.textColor isEqual:tint] &&
                  [RowIn(lists[i]).chevron.contentTintColor isEqual:tint], "each row copies the indicator title's font and colour");
        SetTitle(demi, NSColor.systemOrangeColor);  // Another space's colour: Dia restyles the title and lays it out.
        titleView.needsLayout = YES;
        [titleView layoutSubtreeIfNeeded];
        Turn();
        Turn();  // The first hop to the main queue can take a second turn.
        CHECK([row.label.textColor isEqual:NSColor.systemOrangeColor] && [row.chevron.contentTintColor isEqual:NSColor.systemOrangeColor],
              "Dia restyling its title reaches the rows");
        [titleView removeFromSuperview];
        NSTextField *plain = [NSTextField labelWithString:@"Primary"];  // Should Dia draw it with a text field instead.
        plain.font = [NSFont systemFontOfSize:12];
        plain.textColor = NSColor.systemPinkColor;
        [button addSubview:plain];
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        CHECK([row.label.font isEqual:plain.font] && [row.label.textColor isEqual:NSColor.systemPinkColor], "a text field showing text counts too");
        [plain removeFromSuperview];
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        CHECK(row.label.font.pointSize == 13 && [row.label.textColor isEqual:NSColor.labelColor], "and with neither, the fallback again");

        // Each page's own space colour, not the active space's: Dia's dynamic theme colour from that page's tab list, made into its
        // title colour as Dia makes it (40% toward black in light mode, 60% toward white in dark), and still dynamic.
        NSColor *blueLight = [NSColor colorWithSRGBRed:0 green:0.43344 blue:0.631538 alpha:1];
        NSColor *blueDark = [NSColor colorWithSRGBRed:0.130548 green:0.65534 blue:0.833742 alpha:1];
        NSColor *brownLight = [NSColor colorWithSRGBRed:0.55 green:0.27 blue:0.15 alpha:1];
        NSColor *brownDark = [NSColor colorWithSRGBRed:0.75 green:0.45 blue:0.35 alpha:1];
        ((_TtC7TabList11TabListView *)lists[0]).model = [SpaceModel new];
        ((_TtC7TabList11TabListView *)lists[0]).model.color = Dynamic(blueLight, blueDark);
        ((_TtC7TabList11TabListView *)lists[1]).model = [SpaceModel new];
        ((_TtC7TabList11TabListView *)lists[1]).model.color = Dynamic(brownLight, brownDark);
        [button addSubview:titleView];
        SetTitle(demi, NSColor.systemOrangeColor);  // The hidden indicator's (stale) colour: only the fallback now.
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        NSColor *blue = RowIn(lists[0]).label.textColor, *brown = RowIn(lists[1]).label.textColor;
        CHECK(Near(In(blue, NSAppearanceNameAqua), [blueLight blendedColorWithFraction:0.4 ofColor:NSColor.blackColor]),
              "light: the page's space colour darkened as Dia's header title is");
        CHECK(Near(In(blue, NSAppearanceNameDarkAqua), [blueDark blendedColorWithFraction:0.6 ofColor:NSColor.whiteColor]),
              "dark: the same colour resolves to Dia's light tint, with nothing redone on the switch");
        CHECK(!Near(In(blue, NSAppearanceNameAqua), In(blue, NSAppearanceNameDarkAqua)), "so one colour reads differently in aqua and darkAqua");
        CHECK(!Near(In(blue, NSAppearanceNameAqua), In(brown, NSAppearanceNameAqua)) &&
              Near(In(brown, NSAppearanceNameAqua), [brownLight blendedColorWithFraction:0.4 ofColor:NSColor.blackColor]),
              "two pages with different space colours get different colours, each its own");
        CHECK([RowIn(lists[0]).chevron.contentTintColor isEqual:blue] && [RowIn(lists[1]).chevron.contentTintColor isEqual:brown],
              "each chevron takes its row's colour");
        CHECK([RowIn(lists[2]).label.textColor isEqual:NSColor.systemOrangeColor] && [RowIn(lists[2]).label.font isEqual:demi],
              "a page whose space colour can't be read falls back to the indicator's colour");
        [RowIn(lists[0]) applyTheme];
        CHECK(RowIn(lists[0]).label.textColor == blue, "reading the same space colour again keeps the same colour object");
        ((_TtC7TabList11TabListView *)lists[0]).model.color = Dynamic(brownLight, brownDark);  // The space's theme changed.
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        CHECK(Near(In(RowIn(lists[0]).label.textColor, NSAppearanceNameAqua), In(brown, NSAppearanceNameAqua)), "and a new space colour is followed");
        ((_TtC7TabList11TabListView *)lists[0]).model.color = nil;  // A space without a colour: Dia's monochrome text colour.
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        CHECK(Near(In(RowIn(lists[0]).label.textColor, NSAppearanceNameAqua), Blended(NSColor.labelColor, NSAppearanceNameAqua, 0.4, NSColor.blackColor)) &&
              Near(In(RowIn(lists[0]).label.textColor, NSAppearanceNameDarkAqua), Blended(NSColor.labelColor, NSAppearanceNameDarkAqua, 0.6, NSColor.whiteColor)),
              "a space without a colour is near-black in light mode and near-white in dark, not the indicator's stale colour");
        [titleView removeFromSuperview];
        for (NSUInteger i = 0; i < 2; i++) ((_TtC7TabList11TabListView *)lists[i]).model = nil;
        [NSNotificationCenter.defaultCenter postNotificationName:DPSidebarThemeDidChange object:window];
        CHECK([row.label.textColor isEqual:NSColor.labelColor], "with neither, the label colour");
        // No fill at rest; the field's fill and corners under the pointer.
        [row updateLayer];
        CGColorRef rest = row.layer.backgroundColor;
        CHECK(!rest || CGColorGetAlpha(rest) == 0, "no fill at rest");
        row.hovered = YES;
        [row updateLayer];
        CHECK(row.layer.backgroundColor && CGColorGetAlpha(row.layer.backgroundColor) > 0 && row.layer.cornerRadius == DPSidebarStandardRadius(window),
              "hovered, the address field's fill and the standard radius");
        row.hovered = NO;
        [row updateLayer];
        CHECK(!row.layer.backgroundColor || CGColorGetAlpha(row.layer.backgroundColor) == 0, "and none again when the pointer leaves");
        row.menuOpen = YES;
        [row updateLayer];
        CHECK(row.layer.backgroundColor && CGColorGetAlpha(row.layer.backgroundColor) > 0, "the fill stays while the menu is open");
        row.hovered = YES;  // Hovered as the menu opened: its tracking swallows the pointer leaving.
        row.menuOpen = NO;  // Closing it looks again (the pointer isn't over this offscreen row).
        [row updateLayer];
        CHECK(!row.hovered && (!row.layer.backgroundColor || CGColorGetAlpha(row.layer.backgroundColor) == 0),
              "closing the menu with the pointer elsewhere clears the hover and the fill");
        row.hovered = YES;
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResignKeyNotification object:window];
        CHECK(!row.hovered, "so does the window stop being key");
        CHECK([stack visibilityPriorityForView:wrapper] == NSStackViewVisibilityPriorityNotVisible, "attach hides Dia's profile indicator");
        CHECK(stack.arrangedSubviews.count == 0 || wrapper.hidden, "the stack drops the hidden indicator");

        // Attaching again changes nothing and writes nothing.
        DPHookClass(scrolls[0].class, @selector(setFrame:), (IMP)Count_setFrame);
        Turn();
        int sets = gScrollSets;
        NSUInteger subs = lists[1].subviews.count;
        for (int i = 0; i < 3; i++) { DPSidebarToolbarAttach(window); container.needsLayout = YES; [container layoutSubtreeIfNeeded]; }
        CHECK(gScrollSets == sets && lists[1].subviews.count == subs && Rows(lists[1]) == 1 && NSEqualRects(scrolls[1].frame, shifted),
              "attaching twice is idempotent");
        // The names come through Mirror reflection: read once per page, then again only when the switcher lays out (its items or
        // selection may have changed) or the active page changes.
        NSUInteger reads = DPSpaceNameReads;
        for (int i = 0; i < 3; i++) { DPSidebarToolbarAttach(window); container.needsLayout = YES; [container layoutSubtreeIfNeeded]; }
        CHECK(DPSpaceNameReads == reads, "layouts with nothing changed read no space name");
        switcher.needsLayout = YES;
        [switcher layoutSubtreeIfNeeded];
        DPSidebarToolbarAttach(window);
        CHECK(DPSpaceNameReads == reads + 3, "the switcher laying out again re-reads each page's name once");
        DPSidebarToolbarAttach(window);
        CHECK(DPSpaceNameReads == reads + 3, "and only once");

        // Dia laying a page out again puts the frame back, and the row follows.
        scrolls[1].frame = dia;
        lists[1].needsLayout = YES;
        [lists[1] layoutSubtreeIfNeeded];
        CHECK(NSEqualRects(scrolls[1].frame, shifted), "a page Dia lays out again keeps the scroll view shifted");

        // A page that loads later joins.
        NSView *host = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:NSMakeRect(858, 0, 286, 989)];
        NSView *root = [[_TtC5ARCUI11FlippedView alloc] initWithFrame:host.bounds];
        NSView *late = [[_TtC7TabList11TabListView alloc] initWithFrame:host.bounds];
        NSView *lateScroll = [[_TtC7TabListP33_9A67AB465A78F9E1122D59704CA866E621SpacePagingScrollView alloc] initWithFrame:dia];
        [late addSubview:lateScroll];
        [root addSubview:late];
        [host addSubview:root];
        [content addSubview:host];
        container.needsLayout = YES;
        [container layoutSubtreeIfNeeded];
        DPSidebarToolbarAttach(window);
        CHECK(Rows(late) == 1 && NSEqualRects(lateScroll.frame, shifted), "a page that loads later gets its row");
        CHECK([RowIn(late).label.stringValue isEqual:@"Dev"], "an unknown page falls back to the active space's name");
        [host removeFromSuperview];

        // The emoji from Profile Emoji, when it's on.
        [DPSettingsDefaults() setObject:@{@"id-1": @"🧪"} forKey:@"profileEmojis"];
        DPProfileEmoji.on = YES;
        DPSidebarToolbarAttach(window);
        CHECK([RowIn(lists[1]).label.stringValue isEqual:@"🧪  Dev"], "the space's emoji shows before its name");
        DPProfileEmoji.on = NO;
        [DPSettingsDefaults() removeObjectForKey:@"profileEmojis"];
        DPSidebarToolbarAttach(window);
        CHECK([RowIn(lists[1]).label.stringValue isEqual:@"Dev"], "no emoji when Profile Emoji is off");

        // Dia shows another space in the same page on a jump (⌃5 from space 1): the page's own space id names it, wherever it sits.
        SpaceModel *jumped = [SpaceModel new];
        jumped.spaceID = @"id-2";
        ((_TtC7TabList11TabListView *)lists[1]).model = jumped;
        DPSidebarToolbarAttach(window);
        CHECK([RowIn(lists[1]).label.stringValue isEqual:@"Cartography"], "a page names the space its tab list says it shows");
        jumped.spaceID = nil;
        ((_TtC7TabList11TabListView *)lists[1]).model = nil;
        DPSidebarToolbarAttach(window);
        CHECK([row.label.stringValue isEqual:@"Dev"], "without one, its place among the switcher's items again");

        // Dia renames a space or recolours one through its own UI: its switcher item gets the new title, its window tint repaints.
        // The rows follow on the next turn with nothing of ours laid out, the theme is sampled and posted again, once per turn.
        NSView *tintView = [[_TtC15WindowTreatment31WindowBackgroundOverlayTintView alloc] initWithFrame:window.contentView.bounds];
        [window.contentView addSubview:tintView positioned:NSWindowBelow relativeTo:nil];
        SpaceModel *painted = [SpaceModel new];
        painted.color = Dynamic(blueLight, blueDark);
        ((_TtC7TabList11TabListView *)lists[1]).model = painted;
        DPSidebarToolbarAttach(window);
        Turn();
        Turn();
        __block int themePosts = 0;
        id themeObserver = [NSNotificationCenter.defaultCenter addObserverForName:DPSidebarThemeDidChange object:window queue:nil
                                                                       usingBlock:^(NSNotification *note) { themePosts++; }];
        NSUInteger checks = DPSidebarSpaceChecks, refreshes = DPSidebarSpaceRefreshes;
        reads = DPSpaceNameReads;
        SwitcherItem *dev = items[@"id-1"], *mew = items[@"id-0"];
        dev.accessibilityLabel = @"Dev";  // Dia setting the same title again.
        [tintView updateLayer];
        Turn();
        Turn();
        CHECK(DPSidebarSpaceChecks == checks + 1 && DPSidebarSpaceRefreshes == refreshes && DPSpaceNameReads == reads && themePosts == 0,
              "Dia redrawing with nothing renamed or recoloured is looked at once and changes nothing");
        CHECK([row.label.stringValue isEqual:@"Dev"] && Near(In(row.label.textColor, NSAppearanceNameAqua),
              [blueLight blendedColorWithFraction:0.4 ofColor:NSColor.blackColor]), "the row has the space's name and colour");
        checks = DPSidebarSpaceChecks;
        dev.accessibilityLabel = @"Test";
        mew.accessibilityLabel = @"Mew 2";
        dev.accessibilityLabel = @"Test";
        [tintView updateLayer];
        CHECK([row.label.stringValue isEqual:@"Dev"], "nothing changes inside Dia's own update");
        Turn();
        Turn();
        CHECK([row.label.stringValue isEqual:@"Test"] && [RowIn(lists[0]).label.stringValue isEqual:@"Mew 2"] &&
              [RowIn(lists[2]).label.stringValue isEqual:@"Cartography"], "a renamed space's row shows its new name with no other trigger");
        CHECK(DPSidebarSpaceChecks == checks + 1 && DPSidebarSpaceRefreshes == refreshes + 1 && DPSpaceNameReads == reads + 3,
              "several signals in one turn coalesce into one check, one refresh and one read per page");
        CHECK(themePosts == 1, "and the sidebar theme is sampled and posted again, once");
        painted.color = Dynamic(brownLight, brownDark);  // Recoloured: only the window tint repaints.
        [tintView updateLayer];
        [tintView updateLayer];
        Turn();
        Turn();
        CHECK(Near(In(row.label.textColor, NSAppearanceNameAqua), [brownLight blendedColorWithFraction:0.4 ofColor:NSColor.blackColor]) &&
              Near(In(row.label.textColor, NSAppearanceNameDarkAqua), [brownDark blendedColorWithFraction:0.6 ofColor:NSColor.whiteColor]) &&
              [row.chevron.contentTintColor isEqual:row.label.textColor], "a recoloured space's row takes its new colour with no other trigger");
        CHECK(DPSidebarSpaceRefreshes == refreshes + 2 && themePosts == 2, "once, with the theme posted once");
        painted.color = Dynamic(brownLight, brownDark);  // Dia handing back a new object for the same colour.
        [tintView updateLayer];
        Turn();
        Turn();
        CHECK(DPSidebarSpaceRefreshes == refreshes + 2 && themePosts == 2, "the same colour in a new object isn't a change");
        [NSNotificationCenter.defaultCenter removeObserver:themeObserver];
        dev.accessibilityLabel = @"Dev";
        mew.accessibilityLabel = @"Mew";
        ((_TtC7TabList11TabListView *)lists[1]).model = nil;
        Turn();
        Turn();
        CHECK([row.label.stringValue isEqual:@"Dev"] && [row.label.textColor isEqual:NSColor.labelColor], "and back");
        [tintView removeFromSuperview];

        // Clicks go to Dia's button.
        row.onClick();
        CHECK(gTargetClicks == 1, "a click sends the indicator button's action to its target");
        NSPoint at = [row convertPoint:NSMakePoint(40, 17) toView:nil];
        NSEvent *down = [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:at modifierFlags:0 timestamp:0 windowNumber:window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
        [row mouseDown:down];
        CHECK(gTargetClicks == 2, "a press on the row opens it, as a pop-up button does");
        CHECK([row accessibilityPerformShowMenu] && gTargetClicks == 3, "so does accessibility's show menu");

        // Dia's menu opens under the row, not at its hidden button, and the button is dropped again before it does.
        gStack = stack, gWrapper = wrapper;
        button.action = @selector(pop:);
        NSUInteger moved = DPSidebarSpaceMenusMoved;
        row.onClick();
        CHECK(gMenuOpens == 1 && gMenuView == row && !gMenuItem && NSEqualPoints(gMenuAt, NSMakePoint(0, NSHeight(row.bounds) + 4)),
              "the profile menu opens with its top-left 4 pt under the row's bottom-left");
        CHECK(DPSidebarSpaceMenusMoved == moved + 1 && gMenuOpenDuring && !row.menuOpen, "the row shows open while the menu is up");
        CHECK(gIndicatorDroppedDuring, "Dia's indicator is already dropped from the header as the menu opens");
        CHECK([stack visibilityPriorityForView:wrapper] == NSStackViewVisibilityPriorityNotVisible, "and stays dropped");
        [clicker pop:button];
        CHECK(gMenuOpens == 2 && gMenuView == button && gMenuItem, "a menu opened any other time is left where it was asked");
        button.action = @selector(hit:);
        button.target = nil;
        row.onClick();
        CHECK(gDowns == 1 && gUps == 1 && gTargetClicks == 3, "without a target the click is a synthetic mouse-down and mouse-up");
        gAskTrackingArea = YES;
        BOOL escaped = NO;
        @try { row.onClick(); } @catch (NSException *exception) { escaped = YES; }
        CHECK(!escaped && gDowns == 2, "a Dia handler that throws on the synthetic click doesn't throw out of ours");
        gAskTrackingArea = NO;

        // Detach puts everything back (tabs at the top: the container has no footer).
        [footer removeFromSuperview];
        DPSidebarToolbarSync(window);
        for (NSUInteger i = 0; i < 3; i++) {
            CHECK(Rows(lists[i]) == 0 && NSEqualRects(scrolls[i].frame, dia), "detach restores the scroll view exactly and removes the row");
        }
        CHECK([stack visibilityPriorityForView:wrapper] == NSStackViewVisibilityPriorityMustHold && [stack.arrangedSubviews containsObject:wrapper],
              "detach brings the indicator back");
        DPSidebarToolbarSync(window);
        CHECK(NSEqualRects(scrolls[1].frame, dia), "detaching twice changes nothing");
        [container addSubview:footer];
        DPSidebarToolbarSync(window);
        CHECK(Rows(lists[1]) == 1 && NSEqualRects(scrolls[1].frame, shifted), "it comes back when docked again");

        // A header where Dia had dropped the indicator itself gets it back at Dia's priority, not shown.
        DPSidebarToolbarDetach(window);
        [stack setVisibilityPriority:NSStackViewVisibilityPriorityDetachOnlyIfNecessary forView:wrapper];
        DPSidebarToolbarSync(window);
        CHECK([stack visibilityPriorityForView:wrapper] == NSStackViewVisibilityPriorityNotVisible, "attach drops it whatever Dia had");
        DPSidebarToolbarDetach(window);
        CHECK([stack visibilityPriorityForView:wrapper] == NSStackViewVisibilityPriorityDetachOnlyIfNecessary, "detach restores the priority Dia had");

        if (failures) return 1;
        puts("PASS: Toolbar in Sidebar space name row");
    }
    return 0;
}
