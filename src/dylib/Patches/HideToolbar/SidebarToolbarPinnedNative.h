#import "SidebarToolbar.h"

// Dia's own PinnedExtensionsView, moved out of the hidden toolbar (SidebarToolbarPinnedNative*.m): inline in the field under
// DPPinnedGridFrom, in a six-column grid under it from then on. Its collection view, data source, drag-reorder, badges and
// context menus stay Dia's. When the class, its ivars or the view are missing, no pinned extensions show in the sidebar.
extern const char *DPPinnedNativeClass;  // Dia's class name; tests point it at a missing one.
NSView *DPSidebarPinnedNativeHeld(NSView *container);  // Dia's view while the container holds it.
// Bumped when a Dia view arrives in a window or the site card pins one: a container that found none looks again only then.
extern NSUInteger DPSidebarPinnedGeneration;

// SidebarToolbarPinnedNativeLayout.m: the cells' frames (Dia's 30 pt cells, 32 pt apart inline; centred in 34 pt tiles with
// 6 pt gaps in the grid), and the host that holds Dia's view and draws the grid's tiles.
@interface DPPinnedNativeLayout : NSCollectionViewFlowLayout
@property (nonatomic) BOOL grid;
@property (nonatomic) NSInteger count;  // As last laid out; a change calls onCount on a later turn.
@property (nonatomic, copy) void (^onCount)(void);  // Re-places the view; also when Dia moves it out of our host.
+ (CGFloat)inlineWidthForCount:(NSInteger)count;
@end
@interface DPPinnedNativeHost : NSView
@property (nonatomic, weak) NSView *dia;
@property (nonatomic) BOOL grid;
@property (nonatomic) NSInteger count;
- (void)placeDia;  // Dia's view fills the host; the only frame writes it gets while it's ours.
@end
@interface DPPinnedNativeHost (Trailing)
- (CGFloat)trailingItemWidth;  // Its last cell's width (SidebarToolbarPinnedNativeLayout.m), which the field lines up.
@end

// SidebarToolbarPinnedNativeHooks.m: while a view is ours, Dia can't hide it, frame it, empty it or swap its layout.
@interface DPPinnedNativeState : NSObject
@property (nonatomic, weak) NSView *container, *superview;
@property (nonatomic, strong) DPPinnedNativeHost *host;  // The container owns the state; Dia's view points back only weakly.
@property (nonatomic, weak) NSCollectionView *collection;
@property (nonatomic, strong) NSCollectionViewLayout *diaLayout;
@property (nonatomic, strong) DPPinnedNativeLayout *layout;
@property (nonatomic, copy) NSArray *inlineItems, *constraints, *ownConstraints;
@property (nonatomic) NSInteger index, retakes;
@property (nonatomic) DPStackPlace place;  // index NSNotFound unless Dia had it in a stack.
@property (nonatomic) CFTimeInterval retakenAt;
@property (nonatomic) NSRect frame;
@property (nonatomic) NSAutoresizingMaskOptions mask;
@property (nonatomic) BOOL translates, hidden, contentHidden, collectionHidden;
@property (nonatomic) CGFloat alpha, collectionAlpha;
// renderedExtensionCountOverride, an Optional<Int> (the Int, then a tag byte: 1 is nil), as Dia last set it.
@property (nonatomic) NSInteger overrideValue;
@property (nonatomic) uint8_t overrideTag;
@end
DPPinnedNativeState *DPPinnedNativeOf(NSView *dia);  // nil unless the view is ours.
void DPPinnedNativeMark(NSView *dia, DPPinnedNativeState *state);  // nil: not ours any more.
BOOL DPPinnedNativeHasIvars(NSView *dia);
void DPPinnedNativeEnforce(NSView *dia, DPPinnedNativeState *state);  // Not hidden, not capped, our layout; writes only what differs.
void DPPinnedNativeRelease(NSView *dia, DPPinnedNativeState *state);  // Dia's last values back.
// SidebarToolbarPinnedNativeIvars.m: the two Swift stored properties, checked before any write (HasIvars: once per class).
void DPPinnedNativeUncap(NSView *dia, DPPinnedNativeState *state);
void DPPinnedNativeRecap(NSView *dia, DPPinnedNativeState *state);
// SidebarToolbarPinnedNativeMove.m: into our host, remembering all of Dia's placement (nil: no collection view, or held already);
// and back, exactly. The count is what Dia's data source reports.
DPPinnedNativeState *DPPinnedNativeTake(NSView *container, NSView *dia);
void DPPinnedNativeGiveBack(NSView *dia, DPPinnedNativeState *state);
NSInteger DPPinnedNativeCount(NSView *dia, NSCollectionView *collection);
void DPPinnedNativePlacing(BOOL placing);  // Frame and hidden writes pass only inside this.
void DPInstallSidebarPinnedNative(void);  // Once, on the first move.
void DPInstallSidebarPinnedNativePopup(void);  // SidebarToolbarPinnedNativePopup.m
