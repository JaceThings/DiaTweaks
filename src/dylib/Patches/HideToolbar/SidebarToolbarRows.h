// The rows Toolbar in Sidebar adds around Dia's own views; imported by SidebarToolbar.h.

// Row 1: Dia's own back, forward and reload/stop, moved from its hidden toolbar into the sidebar header (SidebarToolbarNavNative.m).
// When they can't be moved there's no group: Hide Toolbar's reveal still gives Dia's toolbar.
// Which of back, forward and reload fit in `available` points at `size`, `spacing` apart; reload goes first, then forward, then back.
NSArray<NSString *> *DPSidebarNavFittingSized(CGFloat available, CGFloat size, CGFloat spacing);
// Dia's back, forward and reload/stop held in our group, with what's needed to give them back exactly.
@interface DPNavNative : NSObject
@property (nonatomic, readonly, weak) id controller;  // Dia's NavigationBarViewController.
@property (nonatomic, readonly) NSArray<NSControl *> *controls;
@property (nonatomic, readonly) CGFloat size;  // Their own height in Dia's toolbar.
@property (nonatomic, readonly, weak) NSView *into;  // Our group that holds them.
+ (instancetype)take:(NSArray<NSControl *> *)controls of:(id)controller into:(NSView *)into;  // nil if they can't be moved.
- (void)placeFrames:(NSArray<NSValue *> *)frames;  // One per control, in `into`; an empty rect hides one that doesn't fit.
- (void)keep;  // Re-places after Dia's viewWillLayout; writes nothing when nothing changed.
- (void)giveBackFrom:(NSView *)into;
@end
// Each control's place in Dia's toolbar, taken as it moves into `into`, kept framed there and given back (SidebarToolbarNavSlot.m).
NSArray *DPNavSlotsTake(NSArray<NSControl *> *controls, NSView *into);  // nil if one has no superview or is already there.
CGFloat DPNavSlotsSize(NSArray *slots);
void DPNavSlotsKeep(NSArray *slots, NSArray<NSValue *> *frames, NSView *into);
void DPNavSlotsGiveBack(NSArray *slots, NSView *into);
NSControl *DPNavControlOf(id controller, NSInteger index);  // 0 back, 1 forward, 2 reload, from the controller's ivars.
NSArray<NSControl *> *DPNavControlsOf(id controller);       // All three, or nil.
@interface DPSidebarNavView : NSView
@property (nonatomic, readonly) NSArray<NSControl *> *nativeControls;  // Dia's, while moved in; else nil.
@property (nonatomic, readonly) BOOL room;  // At least one fits.
- (void)placeIn:(NSView *)header;  // Right-aligned in the header, dropping controls that don't fit.
- (void)refresh;  // Re-pick the focused main pane's controls and move them in; also the field's host signal.
- (void)giveBack;  // Dia's controls back to its toolbar.
- (void)lend;      // The same, until the next placeIn: takes them again.
@end
NSArray<NSView *> *DPSidebarNavButtons(NSWindow *window);  // The visible ones.
void DPSidebarNavRefresh(NSWindow *window);
// The room between the header's leading and trailing controls, and the middle of their row.
void DPNavSpan(NSView *header, NSView *corner, CGFloat *low, CGFloat *high, CGFloat *midY);
BOOL DPSidebarNavHeld(NSView *container);
void DPSidebarNavAttach(NSView *container);
void DPSidebarNavDetach(NSView *container);
void DPSidebarNavLend(NSView *container);  // Dia's controls back; the group stays and takes them again on the next attach.
// The rows follow the header row's frame, and the header's layout re-places them and moves Downloads out again (SidebarToolbarHeader.m).
void DPSidebarRowWatch(NSView *container, NSView *row);  // nil stops watching.
void DPInstallSidebarHeaderHooks(void);
// Dia's Downloads button, moved from the header stack to the footer's bottom-left corner while a sidebar shows; the footer's
// items that started there move right to make room.
BOOL DPSidebarDownloadsHeld(NSView *container);
void DPSidebarDownloadsAttach(NSView *container);
void DPSidebarDownloadsPlace(NSView *footer);
void DPSidebarDownloadsDetach(NSView *container);
void DPInstallSidebarDownloads(void);
// The footer laid out around Downloads (nil: Dia's frames back), and its hooks (SidebarToolbarFooter.m).
void DPSidebarFooterArrange(NSView *footer, NSView *downloads);
void DPInstallSidebarFooter(void);
// In the floating sidebar, Dia's sidebar toggle moves from the header row's trailing end to right after the lights, as the docked
// corner shows it; NO puts it back (SidebarToolbarToggle.m).
void DPSidebarToggleLead(NSView *container, BOOL lead);  // YES moves it before the turn's commit (DPSidebarToggleLeadNow).
void DPSidebarToggleLeadNow(NSView *container);
extern const CGFloat DPSidebarToggleGap;
NSView *DPSidebarToggleOf(NSView *header);                // The header's toggle, from Dia's ivar; nil without one.
BOOL DPSidebarIsToggle(NSView *item, NSView *toggle);    // The row item is the toggle, or holds it.

// Dia's own pinned extensions, in Dia's pinned order: under DPPinnedGridFrom in the field, from it on in a grid under it
// (SidebarToolbarPinnedNative*.m). Nothing shows when Dia's view can't be moved.
extern const NSInteger DPPinnedGridFrom, DPPinnedColumns;
CGFloat DPPinnedGridHeight(NSInteger count);
void DPSidebarPinnedSync(NSView *container, DPSidebarFieldView *field);  // Cheap when nothing changed.
void DPSidebarPinnedDetach(NSView *container);
NSView *DPSidebarPinnedNativeGrid(NSView *container);  // Our grid host, while it sits under the field; else nil.
void DPSidebarPinnedRefresh(NSWindow *window);  // Look again now, as after the site card pinned one; nil: all windows.
void DPInstallSidebarPinned(void);

// Dia's own look for our rows (SidebarToolbarTheme.m, SidebarToolbarAssets.m): its named colours and images, and what a live pinned
// tile, section header and tab title show, read once per window and then whenever Dia redraws one; DPSidebarThemeDidChange follows.
@interface DPSidebarTheme : NSObject
@property (nonatomic, weak) NSView *tile, *header;  // The ones last read.
// A resting pinned tile's fill, as Dia drew it for the current theme: dynamic, the one read under the appearance it resolves in.
@property (nonatomic, strong) NSColor *tileFill;
@property (nonatomic, strong) NSColor *tileHoverFill;  // A hovered one's, the same way; nil until Dia draws one hovered.
@property (nonatomic) CGFloat tileRadius;           // Its itemCornerRadius; DPSidebarTileRadius until one is read.
@property (nonatomic, strong) NSFont *titleFont, *headerFont;  // A sidebar tab's title; a section header's ("Pinned").
@property (nonatomic, strong) NSColor *headerColor;
// A tab row's edges, in the sidebar's own coordinates (SidebarContainerRootView): its favicon's leading edge, from the sidebar's
// leading edge (the smallest a laid-out row shows), and its close button's centre, from the sidebar's trailing edge. 0 until a
// row is read; the close button only lays out on a hovered row.
@property (nonatomic) CGFloat iconLeading, closeTrailing;
@property (nonatomic, weak) NSView *iconRow;  // The row iconLeading came from.
@end
extern NSString *const DPSidebarThemeDidChange;
extern NSString *DPDiaResourcesPath;  // nil: Dia's Resources folder, where the *.bundle asset catalogs are.
extern NSColor *(*DPDiaColorLoader)(NSBundle *bundle, NSString *name);  // nil: +[NSColor colorNamed:bundle:]. For tests.
NSColor *DPDiaColor(NSString *bundle, NSString *name, NSColor *fallback);
NSImage *DPDiaImage(NSString *bundle, NSString *name);
DPSidebarTheme *DPSidebarThemeFor(NSWindow *window);  // nil only without a window.
NSColor *DPSidebarTileColor(DPSidebarTheme *theme, BOOL hovered, BOOL pressed);
// A view's layer fill, eased from what it shows over DPHoverFade (rest ↔ hover); at once under Reduce Motion (tests replace it).
extern BOOL (*DPSidebarReduceMotion)(void);
void DPSidebarSetFill(NSView *view, NSColor *color);
// The sidebar's standard corner radius: a live pinned tile's, else DPSidebarTileRadius. What sits inset in one takes
// DPSidebarInnerRadius, concentric with it (at least 4).
CGFloat DPSidebarStandardRadius(NSWindow *window);
CGFloat DPSidebarInnerRadius(NSWindow *window, CGFloat inset);
BOOL DPSidebarTitleStyle(NSTextField *label, DPSidebarTheme *theme, BOOL page);  // YES if the font changed.
void DPSidebarThemeSample(NSView *view);    // A pinned tile, section header, tab title or tab row Dia just drew or laid out.
// Our rows line up with Dia's tab rows: the x (in view) to give label's frame so its text's ink starts where a tab's favicon does, and
// the x (in view) a trailing button's centre takes, at the tab's close button's. fallback until a tab row is read, or when what
// was read doesn't fit view.
CGFloat DPSidebarTextLeading(NSView *view, NSTextField *label, CGFloat fallback);
CGFloat DPSidebarTextInset(NSTextField *label);  // Where its text starts inside its frame.
CGFloat DPSidebarTextInkLeft(NSTextField *label);  // Where its first glyph's ink starts, right of that.
CGFloat DPSidebarTrailingCentre(NSView *view, CGFloat fallback);
void DPSidebarThemeRefresh(NSWindow *window);
void DPInstallSidebarTheme(void);           // Idempotent.
