#import "SidebarToolbar.h"

// Row 3: the space's name under the pinned sites on each page, with Dia's header indicator hidden. A pop-up button as wide and
// tall as the address field, in the indicator's own text style with a chevron; a press opens Dia's profile menu under it.
@interface DPSpaceNameRow : NSView
@property (nonatomic, readonly) NSTextField *label;
@property (nonatomic, readonly) NSImageView *chevron;
@property (nonatomic, weak) NSView *indicator;  // Dia's indicator button, whose text style the label copies.
@property (nonatomic) BOOL hovered, menuOpen;    // Either shows the field's fill.
@property (nonatomic, copy) void (^onClick)(void);
- (void)setName:(NSString *)name icon:(NSString *)icon;
- (void)applyTheme;
- (BOOL)themeIsStale;  // The page's space colour isn't the one last applied (Mirror reads; for the once-per-turn check only).
- (void)forgetTheme;   // The next applyTheme makes the title colour afresh.
- (void)updateHover;  // From where the pointer is now.
@end
CGFloat DPSpaceLabelTop(NSTextField *label, CGFloat labelHeight, CGFloat rowHeight);  // Its capitals centred in the row.
// The font and colour of the indicator's title ("Primary"); each left nil when it can't be read (…SpaceMenu.m). Posted when Dia
// restyles it. Only the active space's, and as Dia last drew it: the colour is the fallback for a page whose own can't be read.
void DPSpaceIndicatorStyle(NSView *button, NSFont **font, NSColor **color);
// A page's own space colour: the dynamic theme colour its tab list holds for its section headers (nil when it can't be read), and
// the title colour Dia derives from it for its header indicator, still dynamic so it follows light/dark (…SpaceName.m).
NSColor *DPSpaceThemeColorOf(NSView *list, NSView *indicator);
NSColor *DPSpaceTitleColorFor(NSColor *theme);
extern NSString *const DPSpaceIndicatorStyleDidChange;
void DPInstallSpaceIndicatorStyle(void);
NSFont *DPSpaceIndicatorFallbackFont(void);
NSColor *DPSpaceIndicatorFallbackColor(void);
void DPSidebarSpaceAttach(NSView *container);  // Idempotent and cheap once pages are known; no tree walk unless the pages changed.
void DPSidebarSpaceDetach(NSView *container);
// Forwards to Dia's (hidden) profile indicator button; the menu that opens is anchored under `row` (nil: wherever Dia puts it).
void DPSidebarSpaceClick(NSView *container, DPSpaceNameRow *row);
NSView *DPSidebarSpaceIndicatorButton(NSView *container);
// While `click` runs (or just after, for a menu Dia opens a turn later), Dia's menu or popover opens under `row` instead of at its
// hidden button, and `opening` runs first so the header can drop the button again before anything draws.
void DPSidebarSpaceMenuUnder(DPSpaceNameRow *row, void (^opening)(void), void (^click)(void));
extern NSUInteger DPSidebarSpaceMenusMoved;  // For tests.
void DPInstallSidebarSpace(void);
// The header's profile indicator: dropped from its stack while the row shows, then given back at Dia's priority (…SpaceIndicator.m).
@class DPSpaceState;
void DPSidebarSpaceIndicator(NSView *container, DPSpaceState *state, BOOL hidden);
// The name and emoji for a page, from the switcher's items (Mirror reflection, so cached per page); see the file for where each comes from.
// spaceID: the page's own space, when its tab list says (DPSidebarSpaceIDOf); Dia reuses a page for another space on a jump.
void DPSpaceNameFor(NSView *switcher, NSView *page, NSView *active, NSString *spaceID, NSString **name, NSString **icon);
extern NSUInteger DPSpaceNameReads;  // For tests.

// Per container: what the steady state needs without a tree walk. Everything Dia owns is weak.
@interface DPSpaceState : NSObject
@property (nonatomic, weak) NSView *viewport, *switcher, *wrapper;
@property (nonatomic, weak) NSStackView *stack;
@property (nonatomic, strong) NSNumber *diaPriority;  // The indicator's visibility priority before we dropped it.
@property (nonatomic) NSUInteger signature;
@property (nonatomic, strong) NSHashTable<NSView *> *pages;
@property (nonatomic, copy) NSString *labels;  // The switcher's item titles, as the rows were last named from.
@end
DPSpaceState *DPSidebarSpaceStateOf(NSView *container);

// Per space page: Dia's frame for its scroll view, ours one row lower, the row, and the name it shows with what it was read for.
@interface DPSpacePage : NSObject
@property (nonatomic, weak) NSView *scroll, *container;
@property (nonatomic) NSRect dia, ours;
@property (nonatomic, strong) DPSpaceNameRow *row;
@property (nonatomic, copy) NSArray *nameKey;
@property (nonatomic, weak) id controller;  // Its tab list's controller, which knows the list's space.
@end
NSString *DPSidebarSpaceIDOf(NSView *list, DPSpacePage *page);  // nil when Dia doesn't say.
DPSpacePage *DPSidebarSpacePageOf(NSView *list);
void DPSidebarSpaceDropPage(NSView *list);
void DPSidebarSpaceForget(NSView *container);
void DPSidebarSpaceSyncPage(NSView *container, DPSpaceState *state, NSView *list);
// Bumped by the switcher's layout (its items or their selection may have changed) and by each attach (SidebarToolbarSpaceHooks.m).
extern NSUInteger DPSidebarSwitcherGeneration, DPSidebarAttachGeneration;
// Something Dia redraws when a space is renamed or recoloured did (SidebarToolbarSpaceHooks.m). Looked at once, on the next turn:
// only a switcher title or a page's space colour that really changed has every row read its name and colour again, the sidebar
// theme sampled again and DPSidebarThemeDidChange posted.
void DPSidebarSpaceMayHaveChanged(void);
extern NSUInteger DPSidebarSpaceChecks, DPSidebarSpaceRefreshes;  // For tests.
