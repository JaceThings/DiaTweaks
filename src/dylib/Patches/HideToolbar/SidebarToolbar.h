#import "HideToolbar.h"

extern DPPatch DPToolbarInSidebar;

// The rows' sizes: Dia's tile height, its gap between tile rows (also their inset from the sidebar's edges), and a tile's corner
// radius until a live one is read.
extern const CGFloat DPSidebarRowHeight, DPSidebarTileGap, DPSidebarTileRadius, DPSidebarFieldTopGap;

// The host to show for a page's URL: no "www.", port kept, the file name for file: URLs. nil for no URL.
NSString *DPSidebarToolbarHost(NSString *urlString);
// The one rule for whether a container should hold the row: the option and Hide Toolbar on, the container in a window and shown,
// tabs in the sidebar (the footer is its child) and, with closedWalk, the docked sidebar not under the page (a walk). The floating
// sidebar keeps the row while it slides out of sight, so a reveal doesn't move everything again.
BOOL DPSidebarToolbarWants(NSView *container, BOOL closedWalk);
// What shows: a container in the window holds the row and is in sight. No walk. Hide Toolbar's reveals act only while it's NO.
BOOL DPSidebarToolbarShowing(NSWindow *window);
// After the rows came, went or slid out of sight: lays the panes out again a turn later if that changed what shows (SidebarToolbar.m).
void DPSidebarToolbarNoteShowing(NSWindow *window);
BOOL DPSidebarRedockPending(void);  // A redock, which lays every pane out, is queued (SidebarToolbarRedock.m).
NSView *DPSidebarContainer(NSWindow *window);  // The window's container that wants the row (a walk), or nil.
void DPSidebarToolbarAttach(NSWindow *window);
void DPSidebarToolbarDetach(NSWindow *window);
NSString *DPVerifySidebarToolbar(DPPatch *patch);  // SidebarToolbarVerify.m

// Row 2: the address field, one tile gap under the header's stack row, and the tab area one gap under it.
CGFloat DPSidebarFieldTop(NSView *container);
CGFloat DPSidebarRowsBottom(NSView *container);  // Where the rows end; the tab area starts one gap below.
// Shows the host of the window's active tab, a placeholder when there's none. Accessibility label "Address".
@interface DPSidebarFieldView : NSView
@property (nonatomic, readonly) NSTextField *label;
@property (nonatomic, readonly) NSButton *linkButton, *siteButton;
@property (nonatomic, copy) NSArray<NSView *> *pinnedTiles;  // Dia's pinned extensions, right-aligned before the buttons.
@property (nonatomic, readonly) BOOL hovered, pressed;
@property (nonatomic, readonly) BOOL buttonsShown;  // The pointer is over the field, or the site panel is open.
@property (nonatomic, readonly) BOOL barOpenAtMouseDown;  // A command bar was up as the last click came in.
@end
// Its layout, look and text (SidebarToolbarFieldLayout.m); with no page, the placeholder.
extern NSString *const DPSidebarFieldPlaceholder;
extern const CGFloat DPSidebarFieldTextInset, DPSidebarFieldButtonSize, DPSidebarFieldTrailing;  // Its text's inset; its buttons.
@interface DPSidebarFieldView (Look)
- (void)refresh;
@end
// Whether a command bar is up, read while the pointer is over the field (SidebarToolbarFieldBar.m).
@interface DPSidebarBarWatch : NSObject
@property (nonatomic, readonly) BOOL seenOpen;
- (void)watch:(NSWindow *)window;  // nil stops.
- (void)forget;
- (void)checkSoon;  // After the field's own click opened or closed one.
@end
NSString *DPSidebarFieldHostForText(NSString *text);
// The window's active tab URL: from Dia's web contents (kept current by hooks), or DPSidebarToolbarURLSource when set (tests).
NSString *DPSidebarToolbarURL(NSWindow *window);
extern NSString *(*DPSidebarToolbarURLSource)(NSWindow *window);
// The window's active page (ArcWebContents): of its visible pages outside Peek, the focused one, else the one shown last.
id DPSidebarActivePage(NSWindow *window);
extern NSString *const DPSidebarToolbarURLDidChange;  // Posted, once per turn, when a tab switch or navigation may have changed a URL.
void DPSidebarToolbarURLChanged(void);
void DPInstallSidebarToolbarURL(void);
void DPSidebarFieldOpenAddress(void);
// The command bar open in the window: DiaTweaks' overlay (Open New Tabs in Command Bar) or Dia's own ⌘L popover. nil for none.
NSView *DPSidebarOpenCommandBar(NSWindow *window);
void DPSidebarCloseCommandBar(NSView *bar);  // As Escape would.
// The address field in window coordinates while the sidebar toolbar shows, else NSZeroRect: where a click on it opens the card.
NSRect DPSidebarFieldWindowRect(NSWindow *window);
NSImage *DPSidebarFieldFavicon(NSWindow *window);
// Presses Dia's own copy-link control; without one, writes the URL to DPSidebarFieldPasteboard (nil: the general one) with our toast.
void DPSidebarFieldCopyLink(NSWindow *window);
extern NSPasteboard *DPSidebarFieldPasteboard;
void DPSidebarFieldUseDiaIcons(NSButton *link, NSButton *site, NSWindow *window);
NSButton *DPSidebarFieldButton(NSString *symbol, NSString *tip, id target, SEL action);
NSView *DPSidebarField(NSWindow *window);
// The focused main pane's toolbar controller (SidebarToolbarMainPane.m): never Peek's, and only this window's, so never Little
// Dia's. With focus in no main pane, `current` while it's still one of them, else the leftmost. Hide Toolbar's panes; no tree walk.
NSViewController *DPSidebarToolbarController(NSWindow *window, id current);
NSView *DPSidebarAddressBar(NSWindow *window);  // That toolbar's AssistantBarView, which has Dia's copy-link control.

// Dia's frame for a view we move is whatever it has that isn't ours, so ours must land at once: inside Dia's implicit animations
// (the floating sidebar sliding out), AppKit would glide it there, and a layout mid-glide would take the in-between frame for
// Dia's and move it down again, for good.
static inline void DPSidebarSetFrameNow(NSView *view, NSRect frame) {
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0;
        context.allowsImplicitAnimation = NO;
        view.frame = frame;
    }];
}

// The tab area: the container's tall FlippedView between header and footer; Dia's frame for it, and one row lower is ours.
NSView *DPSidebarTabArea(NSView *container);
NSRect DPSidebarTabAreaDiaFrame(NSView *tab);
void DPSidebarTabAreaShift(NSView *tab);
void DPSidebarTabAreaRestore(NSView *container);
// That one view's own frame writes come to DPSidebarTabAreaFramed while watched (SidebarToolbarTabHook.m); not its class's.
void DPSidebarTabAreaWatch(NSView *tab, BOOL watch);
void DPSidebarTabAreaFramed(NSView *tab);

// The container's own steps; the window-level calls above and the hooks are built from them. None walks the view tree.
BOOL DPSidebarToolbarHolds(NSView *container);
void DPSidebarToolbarNote(NSView *container);          // Remember a container so a relayout can re-check it.
NSArray<NSView *> *DPSidebarToolbarNoted(void);
void DPSidebarToolbarAttachContainer(NSView *container);  // Add the row, or keep it as it should be; idempotent.
extern NSUInteger DPSidebarToolbarAttaches;               // How many attaches ran, for tests.
// The header row moved outside the container's layout: attach again, once, only if it really moved (SidebarToolbarLayout.m).
void DPSidebarToolbarFollowRow(NSView *container);
extern __unsafe_unretained NSView *DPSidebarLayingOut;  // The container whose own layout is running, if any.
void DPSidebarToolbarDetachContainer(NSView *container);
// The first attach in a window, or after a detach, lays everything out again a turn later, as the apply does (SidebarToolbarRedock.m).
void DPSidebarToolbarDocking(NSView *container, BOOL fresh);  // fresh: the container held nothing before this attach.
void DPSidebarToolbarUndocking(NSView *container);
// Attach or detach according to DPSidebarToolbarWants; cheap and idempotent.
void DPSidebarToolbarSync(NSWindow *window);
void DPSidebarToolbarSyncAll(void);
void DPSidebarToolbarCheck(NSView *container);    // The full check for one container, with the closed walk.
BOOL DPSidebarToolbarLaidOut(NSView *container);  // YES unless its frame changed in the last layout.
// Asks for DPSidebarToolbarCheck: now if allowed, else on a later turn; at most once per DPSidebarRecheckGap (0.1 s), and once more
// after the gap while the container doesn't hold the row (SidebarToolbarRecheck.m).
extern NSTimeInterval DPSidebarRecheckGap;
void DPSidebarToolbarRecheck(NSView *container, BOOL now);
// The same for the window's noted containers; held: those holding the row too, for signals their own layout doesn't give.
void DPSidebarToolbarRecheckWindow(NSWindow *window, BOOL held);
void DPInstallSidebarToolbarRecheck(void);  // The page, the floating sidebar, the container's moves, the window (SidebarToolbarSignals.m).
void DPInstallSidebarToolbarLayout(void);

// Dia's views we moved out of (or within) its stacks are marked, so that Dia's own calls to that stack (remove, replace, insert,
// spacing, priority) give back everything we moved, at Dia's index, gravity and constraints, before AppKit sees the call; one
// run-loop observer moves what's left again before Core Animation commits, so nothing shows the hop (SidebarToolbarLend.m).
void DPSidebarLent(NSView *view, NSStackView *stack, NSView *container);  // nil stack: given back, no longer marked.
void DPSidebarOwnMoves(BOOL moving);  // Around our own stack calls, which skip the whole-stack give-back; nests.
BOOL DPSidebarStackTry(const char *what, void (^block)(void));  // Our stack calls, as own moves, inside @try; NO if AppKit threw.
void DPSidebarToolbarGiveBackContainer(NSView *container);  // Every Dia view the container moved goes back; the rows stay.
void DPSidebarToolbarGiveBack(NSWindow *window);  // The one entry point for a window (nil: containers with none): hooks and detach.
void DPSidebarToolbarRetakeSoon(NSView *container);  // Before this turn's commit, once however often it's asked.
void DPSidebarToggleSoon(NSView *container);         // The same for the floating toggle's move, after any retake.
void DPInstallSidebarLend(void);  // On the first move; once.
// A view's place in a stack: its gravity and index in it (NSNotFound: not in the stack), so it goes back in the same gravity.
typedef struct { NSStackViewGravity gravity; NSUInteger index; } DPStackPlace;
DPStackPlace DPStackPlaceOf(NSStackView *stack, NSView *view);
void DPStackPut(NSStackView *stack, NSView *view, DPStackPlace place);  // At that place, or the gravity's end if it's shorter now.
BOOL DPInStackView(NSStackView *stack, NSView *view);  // In its gravity views, arranged views or detached views.
// One of the stack's own constraints, which it makes again when the view goes back: never kept to restore.
static inline BOOL DPStackMade(NSLayoutConstraint *constraint) { return [constraint.identifier hasPrefix:@"NSStackView"]; }
extern NSUInteger DPSidebarGiveBacks;  // How many give-backs Dia's calls caused, for tests.
extern BOOL DPSidebarLendOff;          // Tests: the hooks let every call through, as before them.

#import "SidebarToolbarRows.h"
