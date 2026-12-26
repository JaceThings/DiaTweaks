#import "Patches/CompactAddressBar/CompactAddressBar.h"

DPPatch DPHideToolbar, DPEdgeToEdge, DPHideSidebarButton, DPHideTrafficLights, DPWindowControlsInSidebar, DPWindowCorners;
BOOL DPTabsAtTop(NSWindow *window) { return NO; }
BOOL DPTesting;
NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";
static BOOL savedOff;
void DPSetPatch(DPPatch *patch, BOOL on, BOOL save) {
    savedOff = save && !on;
    patch->on = on;
    patch->apply(patch);
}
static CGFloat fakeTrim;
CGFloat DPTrim(NSView *view) { return fakeTrim; }
NSMenuItem *DPMenuItemTitled(NSMenu *menu, NSString *title) { return nil; }

@interface DPCABTestView : NSView
@property BOOL testFlipped;
@end
@implementation DPCABTestView
- (BOOL)isFlipped { return self.testFlipped; }
@end

@interface DPCABText : NSTextView
@property NSUInteger cancellations;
@end
@implementation DPCABText
- (void)doCommandBySelector:(SEL)selector { if (selector == @selector(cancelOperation:)) self.cancellations++; }
@end

@interface DPCABStorageDelegate : NSObject <NSTextStorageDelegate>
@property NSUInteger edits;
@end
@implementation DPCABStorageDelegate
- (void)textStorage:(NSTextStorage *)storage didProcessEditing:(NSTextStorageEditActions)mask range:(NSRange)range changeInLength:(NSInteger)delta { self.edits++; }
@end

@interface DPCABPins : NSObject <NSCollectionViewDataSource>
@property NSInteger count;
@end
@implementation DPCABPins
- (NSInteger)collectionView:(NSCollectionView *)view numberOfItemsInSection:(NSInteger)section { return self.count; }
- (NSCollectionViewItem *)collectionView:(NSCollectionView *)view itemForRepresentedObjectAtIndexPath:(NSIndexPath *)path { return [NSCollectionViewItem new]; }
@end

static unsigned failures;
static void check(const char *what, BOOL result) {
    if (!result) { printf("FAIL: %s\n", what); failures++; }
}

static void registerMockClasses(void) {
    const char *names[] = {
        DPDiaSidebarContainerRoot, DPDiaSidebarFooter, DPDiaTabStrip, DPDiaSidebarHeader, DPDiaSidebarCorner,
        DPDiaContentPane, DPDiaToolbar, DPDiaAddressField,
        DPDiaAssistantBarTitle, DPDiaAssistantBarTitleContainer,
        DPDiaPopover, DPDiaCommandBar, DPDiaCommandBarInput, DPDiaChatHeader,
        DPDiaPinnedExtensions, DPDiaCapsuleButton, DPDiaHoverableControl, DPDiaTouchTransparent,
    };
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
        if (objc_getClass(names[i])) continue;
        Class cls = objc_allocateClassPair(DPCABTestView.class, names[i], 0);
        objc_registerClassPair(cls);
    }
}

static NSView *makeBar(NSView *pane, Class barClass, Class fieldClass) {
    NSView *bar = [[barClass alloc] initWithFrame:NSMakeRect(0, 0, 700, 42)];
    ((DPCABTestView *)bar).testFlipped = YES;
    NSView *content = [[NSView alloc] initWithFrame:bar.bounds];
    NSView *field = [[fieldClass alloc] initWithFrame:NSMakeRect(146, 6, 440, 30)];
    [content addSubview:field]; [bar addSubview:content]; [pane addSubview:bar];
    return bar;
}

static void testViewportLayout(void) {
    for (NSUInteger flipped = 0; flipped < 2; flipped++) {
        DPCABTestView *pane = [[DPCABTestView alloc] initWithFrame:NSMakeRect(0, 0, 1000, 800)];
        pane.testFlipped = flipped;
        NSView *bar = [[NSView alloc] initWithFrame:NSMakeRect(0, flipped ? 0 : 752, 1000, 48)];
        NSView *page = [[NSView alloc] initWithFrame:NSMakeRect(0, flipped ? 48 : 0, 1000, 752)];
        NSView *web = [[NSView alloc] initWithFrame:page.bounds];
        [page addSubview:web]; [pane addSubview:bar]; [pane addSubview:page];
        NSRect oldBar = bar.frame, oldPage = page.frame;
        DPCompactPane(pane, bar, 32);
        check("compact toolbar is 32pt high", NSHeight(bar.frame) == 32);
        check("page reclaims 16pt of real viewport", NSHeight(page.frame) == 768 && NSMinY(page.frame) == (flipped ? 32 : 0));
        check("web view fills reclaimed viewport", NSEqualRects(web.frame, page.bounds));
        DPCompactPane(pane, bar, 32);
        check("repeated layouts do not accumulate trim", NSHeight(page.frame) == 768);
        DPCompactRestorePane(pane);
        check("disabling or horizontal layout restores native geometry", NSEqualRects(bar.frame, oldBar) && NSEqualRects(page.frame, oldPage));
        check("restoring page restores web child", NSEqualRects(web.frame, page.bounds));
        pane.frame = NSMakeRect(0, 0, 1200, 900);
        bar.frame = NSMakeRect(0, flipped ? 0 : 852, 1200, 48);
        page.frame = NSMakeRect(0, flipped ? 48 : 0, 1200, 852);
        web.frame = page.bounds;
        DPCompactPane(pane, bar, 32);
        check("resize uses new native geometry", NSWidth(page.frame) == 1200 && NSHeight(page.frame) == 868);
        DPCompactRestorePane(pane);
        check("resize restores to new native baseline", NSHeight(page.frame) == 852 && NSWidth(bar.frame) == 1200);
    }
}

static void testTitle(void) {
    NSView *title = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 400, 28)];
    NSTextView *text = [[NSTextView alloc] initWithFrame:title.bounds];
    [title addSubview:text]; text.string = @"example.com / A long page title"; text.alignment = NSTextAlignmentLeft;
    DPCompactTitle(title, YES);
    check("native address text shows centered domain", [text.string isEqual:@"example.com"] && text.alignment == NSTextAlignmentCenter);
    DPCABStorageDelegate *counter = [DPCABStorageDelegate new]; text.textStorage.delegate = counter;
    DPCompactTitle(title, YES);
    check("steady layout does not rewrite native text storage", counter.edits == 0);
    text.textStorage.delegate = nil;
    DPCompactTitle(title, NO);
    check("full native title and alignment restored", [text.string isEqual:@"example.com / A long page title"] && text.alignment == NSTextAlignmentLeft);
    text.string = @"other.test / Another page";
    DPCompactTitle(title, YES); DPCompactTitle(title, NO);
    check("navigation keeps fresh title", [text.string isEqual:@"other.test / Another page"]);
    text.string = @"New Tab"; DPCompactTitle(title, YES);
    check("New Tab title stays intact", [text.string isEqual:@"New Tab"]);
    for (NSString *address in @[@"https://docs.google.com/document/d/abc?foo=bar#section", @"docs.google.com/document/d/abc"]) {
        text.string = address; DPCompactTitle(title, YES);
        check("URL host extracted", [text.string isEqual:@"docs.google.com"]);
        DPCompactTitle(title, NO);
        check("URL restored on disable", [text.string isEqual:address]);
    }
}

static void testNativeToolbar(void) {
    Class extensionClass = objc_getClass(DPDiaPinnedExtensions), capsuleClass = objc_getClass(DPDiaCapsuleButton);
    Class containerClass = objc_getClass(DPDiaAssistantBarTitleContainer);
    NSView *owner = [NSView new], *content = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1322, 32)];
    NSView *field = [[NSView alloc] initWithFrame:NSMakeRect(146, 6, 1058, 30)];
    [content addSubview:field];
    for (int i = 0; i < 4; i++) [content addSubview:[[NSView alloc] initWithFrame:NSMakeRect(6 + 35 * i, 6, 30, 30)]];
    DPCompactNativeLayout(owner, content, field);
    check("native field centered in compact top toolbar", fabs(NSMidX(field.frame) - 661) <= 0.5 && NSHeight(field.frame) == 30);
    NSTextView *domain = [NSTextView new]; domain.font = [NSFont systemFontOfSize:13]; domain.string = @"a.co"; [field addSubview:domain];
    DPCompactNativeLayout(owner, content, field); CGFloat shortWidth = NSWidth(field.frame);
    domain.string = @"ardia.dev"; DPCompactNativeLayout(owner, content, field); CGFloat ardiaTop = NSWidth(field.frame);
    domain.string = @"docs.a-much-longer-domain.example"; DPCompactNativeLayout(owner, content, field);
    check("address width follows domain within bounds", NSWidth(field.frame) > shortWidth && shortWidth < 280 && ardiaTop < 140 && NSWidth(field.frame) <= 760);
    [domain removeFromSuperview];

    NSView *hoverField = [[NSView alloc] initWithFrame:NSMakeRect(146, 6, 1058, 30)];
    NSStackView *hoverActions = [NSStackView new]; hoverActions.spacing = 4; [hoverField addSubview:hoverActions];
    NSTextView *hoverDomain = [NSTextView new]; hoverDomain.font = [NSFont systemFontOfSize:13]; hoverDomain.string = @"ardia.dev";
    [hoverActions addArrangedSubview:hoverDomain];
    NSMutableArray *hoverButtons = [NSMutableArray new];
    for (NSString *name in @[@"Copy link", @"Bookmark this page", @"Split tabs", @"Site menu"]) {
        NSButton *action = [[NSButton alloc] initWithFrame:NSMakeRect(0, 0, 22, 22)]; action.accessibilityLabel = name;
        [hoverActions addArrangedSubview:action]; action.hidden = YES; [hoverButtons addObject:action];
    }
    NSView *hoverContent = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1322, 32)]; [hoverContent addSubview:hoverField];
    DPCompactNativeLayout(owner, hoverContent, hoverField); CGFloat restingWidth = NSWidth(hoverField.frame);
    for (NSView *action in hoverButtons) action.hidden = NO;
    DPCompactNativeLayout(owner, hoverContent, hoverField);
    check("domain reserves native controls before hover without changing width", restingWidth >= 160 && NSWidth(hoverField.frame) == restingWidth);
    DPCompactRestorePane(owner);
    check("restore pane restores field frame", NSEqualRects(field.frame, NSMakeRect(146, 6, 1058, 30)));

    content.frame = NSMakeRect(0, 0, 400, 32);
    field.frame = NSMakeRect(210, 0, 140, 30);
    for (NSView *v in content.subviews.copy) if (v != field) [v removeFromSuperview];
    NSView *leading = [[NSView alloc] initWithFrame:NSMakeRect(175, 0, 30, 30)], *trailing = [[NSView alloc] initWithFrame:NSMakeRect(355, 0, 30, 30)];
    [content addSubview:leading]; [content addSubview:trailing];
    DPCompactNativeLayout(owner, content, field);
    check("keeps the space Dia reserves for the separate window controls", NSMinX(leading.frame) == 175);
    check("narrow toolbar keeps field between leading and trailing controls", NSWidth(field.frame) >= 100 && NSMinX(field.frame) >= NSMaxX(leading.frame) && NSMaxX(field.frame) <= NSMinX(trailing.frame));

    NSView *extensions = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 30, 42)];
    NSCollectionView *collection = [[NSCollectionView alloc] initWithFrame:extensions.bounds];
    NSCollectionViewFlowLayout *flow = [NSCollectionViewFlowLayout new]; flow.itemSize = NSMakeSize(28, 28);
    flow.scrollDirection = NSCollectionViewScrollDirectionHorizontal; collection.collectionViewLayout = flow;
    DPCABPins *pins = [DPCABPins new]; pins.count = 1; collection.dataSource = pins; [extensions addSubview:collection];
    NSSize size = DPCompactExtensionsLayout(owner, extensions, 178);
    check("single extension keeps natural width", size.width == 30 && size.height == 42);
    pins.count = 8; [collection reloadData]; size = DPCompactExtensionsLayout(owner, extensions, 100);
    check("overflowing extensions wrap in horizontal scroll view", size.width == 100 && collection.enclosingScrollView && NSWidth(collection.frame) == 240);
    DPCompactRestoreExtensions(extensions);
    check("restoring extensions removes scroll wrapper", collection.superview == extensions && !collection.enclosingScrollView);
    pins.count = 0; [collection reloadData]; size = DPCompactExtensionsLayout(owner, extensions, 178);
    check("zero extensions collapse to 0 width", size.width == 0);

    NSView *row = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1322, 32)], *address = [[NSView alloc] initWithFrame:NSMakeRect(146, 6, 1058, 30)];
    [row addSubview:address];
    for (int i = 0; i < 4; i++) [row addSubview:[[NSView alloc] initWithFrame:NSMakeRect(6 + 35 * i, 6, 30, 30)]];
    NSView *many = [[extensionClass alloc] initWithFrame:NSMakeRect(1100, 0, 180, 42)], *chat = [[capsuleClass alloc] initWithFrame:NSMakeRect(1284, 7, 72, 28)];
    NSTextField *label = [NSTextField labelWithString:@"Chat"]; NSView *icon = [[NSView alloc] initWithFrame:NSMakeRect(10, 6, 16, 16)];
    [chat addSubview:label]; [chat addSubview:icon]; [row addSubview:many]; [row addSubview:chat];
    DPCompactNativeLayout(owner, row, address);
    check("capsule icon compaction hides label and centers icon", label.hidden && NSMinX(icon.frame) == 5);
    DPCompactRestoreLabels(row); DPCompactRestorePane(owner);
    check("capsule restoration restores label and icon", !label.hidden && NSMinX(icon.frame) == 10 && NSWidth(chat.frame) == 72);

    NSView *edit = [NSView new], *title = [NSView new]; NSStackView *actions = [NSStackView new]; [edit addSubview:actions];
    NSMutableArray<NSView *> *original = [NSMutableArray arrayWithObject:title];
    for (NSString *name in @[@"Bookmark this page", @"Split tabs", @"Copy link", @"Site menu"]) {
        NSButton *button = [NSButton new]; button.accessibilityLabel = name; [original addObject:button];
    }
    for (NSView *v in original) [actions addArrangedSubview:v];
    DPCompactFieldLayout(edit, YES);
    check("field layout puts Copy link and Bookmark first", actions.arrangedSubviews[0] == original[3] && actions.arrangedSubviews[1] == original[1]);
    DPCompactFieldLayout(edit, NO);
    check("field layout restores button order", [actions.arrangedSubviews isEqual:original] && !original[1].hidden && !original[2].hidden);

    DPCompactFieldLayout(edit, YES);
    [original[2] removeFromSuperview];
    [actions removeArrangedSubview:original[4]];
    NSView *added = [NSButton new];
    [actions addArrangedSubview:added];
    DPCompactFieldLayout(edit, NO);
    check("restoring field layout ignores removed and non-arranged views while keeping new ones",
          [actions.arrangedSubviews isEqual:@[original[0], original[1], original[3], added]]);
    [actions removeArrangedSubview:original[1]];
    [actions removeArrangedSubview:original[3]];
    DPCompactFieldLayout(edit, YES);
    check("loose Copy and Bookmark buttons stay out of the stack", [actions.arrangedSubviews isEqual:@[original[0], added]]);

    NSView *pill = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 196, 30)], *stack = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 194, 30)];
    NSView *tc = [[containerClass alloc] initWithFrame:NSMakeRect(52, 0, 90, 30)];
    [stack addSubview:tc]; [pill addSubview:stack];
    DPCompactFieldLayout(pill, YES);
    check("title container stays symmetric in stack superview", NSEqualRects(tc.frame, NSMakeRect(52, 0, 90, 30)));
}

static void testRoutingEditorAndKeys(void) {
    Class root = objc_getClass(DPDiaSidebarContainerRoot), footerClass = objc_getClass(DPDiaSidebarFooter);
    Class barClass = objc_getClass(DPDiaToolbar), fieldClass = objc_getClass(DPDiaAddressField);
    Class popoverClass = objc_getClass(DPDiaPopover), cmdClass = objc_getClass(DPDiaCommandBar);
    Class inputClass = objc_getClass(DPDiaCommandBarInput), chatClass = objc_getClass(DPDiaChatHeader);

    NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1600, 900) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    NSView *sidebar = [[root alloc] initWithFrame:NSMakeRect(0, 0, 190, 900)];
    NSView *footer = [footerClass new]; [sidebar addSubview:footer];
    [w.contentView addSubview:sidebar];
    NSView *a = [[DPCABTestView alloc] initWithFrame:NSMakeRect(190, 0, 700, 900)], *b = [[DPCABTestView alloc] initWithFrame:NSMakeRect(890, 0, 700, 900)];
    ((DPCABTestView *)a).testFlipped = ((DPCABTestView *)b).testFlipped = YES;
    [w.contentView addSubview:a]; [w.contentView addSubview:b];
    NSView *barA = makeBar(a, barClass, fieldClass), *barB = makeBar(b, barClass, fieldClass);

    DPCompactAddressBar.on = YES;
    DPCompactAddressBar.install();
    DPCABRoute(barA); DPCABRoute(barB);
    DPCABToolbar *sb = DPGet(barB, &DPCABToolbarKey);
    check("compacts toolbar in vertical tabs", sb.active && NSHeight(barB.frame) == 32);
    NSView *header = [[objc_getClass(DPDiaSidebarHeader) alloc] initWithFrame:NSMakeRect(0, 850, 128, 50)];
    NSStackView *row = [[NSStackView alloc] initWithFrame:NSMakeRect(18, 7, 104, 34)];
    [header addSubview:row];
    NSView *corner = [[objc_getClass(DPDiaSidebarCorner) alloc] initWithFrame:header.frame];
    [w.contentView addSubview:corner];
    header.frame = corner.bounds;
    [corner addSubview:header];
    [header layout];
    check("docked controls stay level with the sidebar header", NSMinY(row.frame) == 7);
    [a setFrameOrigin:NSZeroPoint];
    [header layout];
    check("Dia 1.61 header follows the compact toolbar", NSMidY([row convertRect:row.bounds toView:nil]) == NSMidY([barA convertRect:barA.bounds toView:nil]));
    [a setFrameOrigin:NSMakePoint(190, 0)];
    [header layout];
    check("redocking restores the native row", NSMinY(row.frame) == 7);
    [a setFrameOrigin:NSZeroPoint];
    [header layout];
    NSView *toggle = [[objc_getClass(DPDiaHoverableControl) alloc] initWithFrame:NSZeroRect];
    toggle.hidden = YES;
    [sb.content addSubview:toggle];
    DPCABRoute(barB);
    toggle.frame = NSMakeRect(6, 1, 30, 30);
    toggle.hidden = NO;
    check("unhiding sidebar toggle after initial zero frame reroutes controls without overlap",
          NSMinX(toggle.frame) == 6 && NSHeight(toggle.frame) == 26 && NSMinX(sb.field.frame) > NSMaxX(toggle.frame));
    [toggle removeFromSuperview];
    DPCompactAddressBar.on = NO; DPCompactAddressBar.apply(&DPCompactAddressBar);
    [header layout];
    check("disabling restores Dia's header", NSMinY(row.frame) == 7);
    check("disabling restores native toolbar height", !sb.active && NSHeight(barB.frame) == 42);
    DPCompactAddressBar.on = YES; DPHideToolbar.on = YES; DPCompactAddressBar.apply(&DPCompactAddressBar);
    check("Hide Toolbar takes precedence", !DPCompactEnabled(w) && !sb.active && NSHeight(barB.frame) == 42);
    [NSNotificationCenter.defaultCenter postNotificationName:DPPatchesDidChangeNotification object:nil];
    check("Hide Toolbar saves Compact Toolbar as off", savedOff && !DPCompactAddressBar.on);
    DPHideToolbar.on = NO; DPCompactAddressBar.on = YES; DPCompactAddressBar.apply(&DPCompactAddressBar);

    DPCABTestView *replacement = [[DPCABTestView alloc] initWithFrame:b.frame]; replacement.testFlipped = YES;
    [w.contentView addSubview:replacement];
    [barB removeFromSuperview]; [b removeFromSuperview]; b = nil;
    [replacement addSubview:barB]; DPCABRoute(barB);
    check("reused toolbar follows its replacement pane after tab closes", sb.pane == replacement && sb.active && NSHeight(barB.frame) == 32);
    [barB removeFromSuperview]; DPCABRoute(barB);
    check("detached toolbar is inactive", !sb.active);

    NSView *panel = [popoverClass new], *cmdRoot = [cmdClass new];
    DPCABText *keyText = [[DPCABText alloc] initWithFrame:NSMakeRect(0, 0, 100, 30)];
    [w.contentView addSubview:panel]; [panel addSubview:cmdRoot]; [cmdRoot addSubview:keyText];
    [w makeFirstResponder:keyText];
    check("second shortcut dismisses native address editor", DPCompactDismissAddress(w, NO) && keyText.cancellations == 1);
    check("holding shortcut consumes repeat without dismissing", DPCompactDismissAddress(w, YES) && keyText.cancellations == 1);
    DPCompactAddressBar.on = NO;
    check("disabled tweak preserves native shortcut", !DPCompactDismissAddress(w, NO) && keyText.cancellations == 1);
    DPCompactAddressBar.on = YES;
    [cmdRoot removeFromSuperview]; [w.contentView addSubview:cmdRoot];
    check("new tab composer is never canceled", !DPCompactDismissAddress(w, NO));
    [panel addSubview:cmdRoot]; [panel addSubview:[chatClass new]];
    check("floating AI chat is never canceled", !DPCompactDismissAddress(w, NO));
    [panel removeFromSuperview];

    NSView *parent = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 1000, 800)];
    NSView *box = [[popoverClass alloc] initWithFrame:NSMakeRect(310, 0, 380, 122)]; [parent addSubview:box];
    NSView *wrapper = [[NSView alloc] initWithFrame:NSMakeRect(10, 10, 244, 102)]; [box addSubview:wrapper];
    NSView *bar = [[cmdClass alloc] initWithFrame:NSMakeRect(0, 0, 244, 102)], *input = [inputClass new];
    [wrapper addSubview:bar]; [bar addSubview:input];
    NSTextView *text = [NSTextView new]; text.font = [NSFont systemFontOfSize:13]; [input addSubview:text];
    [w.contentView addSubview:parent];
    text.string = @"github.com/ardia-browser/ardia"; DPCompactEditorLayout(box); CGFloat shortWidth = NSWidth(box.frame);
    text.string = @"thelongestlistofthelongeststuffatthelongestdomainnameatlonglast.co/a/long/path"; DPCompactEditorLayout(box);
    check("editor grows with text and centers wrapper/bar", NSWidth(box.frame) > shortWidth && NSWidth(box.frame) <= 780 && NSHeight(box.frame) == 122 && NSMidX(box.frame) == 500 && NSWidth(bar.frame) == NSWidth(box.frame) - 20 && NSWidth(wrapper.frame) == NSWidth(bar.frame));
    text.string = [@"https://example.com/" stringByPaddingToLength:500 withString:@"long-path/" startingAtIndex:0]; DPCompactEditorLayout(box);
    check("editor width caps at 780", NSWidth(box.frame) == 780);
    parent.frame = NSMakeRect(0, 0, 600, 800); DPCompactEditorLayout(box);
    check("narrow parent clamps editor within 48pt margins", NSMinX(box.frame) >= 48 && NSMaxX(box.frame) <= 552);
    DPCompactAddressBar.on = NO; DPCompactEditorLayout(box);
    check("editor restores native width on disable", NSWidth(box.frame) == 380 && NSMidX(box.frame) == 500 && NSHeight(box.frame) == 122 && NSWidth(bar.frame) == 244 && NSWidth(wrapper.frame) == 244);

    parent.frame = NSMakeRect(0, 0, 1000, 800); DPCompactAddressBar.on = YES;
    text.string = @"thelongestlistofthelongeststuffatthelongestdomainnameatlonglast.co/a/long/path";
    DPCompactEditorLayout(box);
    CGFloat widenedBox = NSWidth(box.frame), widenedBar = NSWidth(bar.frame);
    [box setFrameSize:NSMakeSize(widenedBox, 370)];
    [wrapper setFrameSize:NSMakeSize(NSWidth(wrapper.frame), 350)];
    [bar setFrameSize:NSMakeSize(widenedBar, 350)];
    DPCompactEditorLayout(box);
    DPCompactAddressBar.on = NO; DPCompactEditorLayout(box);
    check("suggestions height change preserves height on restore", NSWidth(box.frame) == 380 && NSMidX(box.frame) == 500 && NSHeight(box.frame) == 370 && NSWidth(wrapper.frame) == 244 && NSHeight(wrapper.frame) == 350 && NSWidth(bar.frame) == 244 && NSHeight(bar.frame) == 350);

    DPCompactAddressBar.on = NO;
    [box setFrameSize:NSMakeSize(380, 82)];
    fakeTrim = 40; DPCompactAddressBar.on = YES;
    DPCompactEditorLayout(box);
    check("Compact Command Bar trim height is supplied untrimmed", fabs(NSHeight(box.frame) - 122) <= 0.5 && NSWidth(box.frame) > 380);
    fakeTrim = 0;
    [parent removeFromSuperview];

    NSView *pop = [[popoverClass alloc] initWithFrame:NSMakeRect(400, 0, 200, 120)];
    NSView *cmd = [[cmdClass alloc] initWithFrame:NSMakeRect(10, 10, 180, 100)];
    NSView *inp = [[inputClass alloc] initWithFrame:NSMakeRect(0, 0, 180, 20)];
    NSTextView *txt = [NSTextView new]; txt.font = [NSFont systemFontOfSize:13];
    txt.string = @"https://example.com/a/very/long/path/that/widens/editor";
    [inp addSubview:txt]; [cmd addSubview:inp]; [pop addSubview:cmd]; [w.contentView addSubview:pop];
    DPCompactAddressBar.on = YES;
    DPCompactEditorLayout(pop);
    check("editor widens in vertical layout", NSWidth(pop.frame) > 360);
    [sidebar removeFromSuperview]; [footer removeFromSuperview];
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    check("switching to horizontal layout restores open editor width", NSWidth(pop.frame) == 200);

    [cmd addSubview:keyText];
    [w makeFirstResponder:keyText];
    check("horizontal tabs keep the native shortcut", !DPCompactDismissAddress(w, NO) && keyText.cancellations == 1);

    __weak NSWindow *departed;
    @autoreleasepool {
        NSWindow *closing = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 400, 300) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        closing.releasedWhenClosed = NO;
        NSView *departingFooter = [footerClass new]; [closing.contentView addSubview:departingFooter];
        [departingFooter removeFromSuperview]; [closing close]; departed = closing;
    }
    check("queued layout reconciliation never retains a departing window", departed == nil);
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

int main(void) { @autoreleasepool {
    [NSApplication sharedApplication];
    registerMockClasses();
    testViewportLayout();
    testTitle();
    testNativeToolbar();
    testRoutingEditorAndKeys();
    if (failures) return 1;
    puts("PASS: compact toolbar layout, title, controls, editor, keys and routing");
} return 0; }
