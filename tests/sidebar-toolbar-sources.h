// Every source of Toolbar in Sidebar, for the tests that build it, with stubs for what it reaches outside its files. Hide
// Toolbar's toast and the window corner's helpers each test stubs itself.
#import "Patches/HideToolbar/SidebarToolbar.m"
#import "Patches/HideToolbar/SidebarToolbarAssets.m"
#import "Patches/HideToolbar/SidebarToolbarCard.m"
#import "Patches/HideToolbar/SidebarToolbarDownloads.m"
#import "Patches/HideToolbar/SidebarToolbarField.m"
#import "Patches/HideToolbar/SidebarToolbarFieldBar.m"
#import "Patches/HideToolbar/SidebarToolbarFieldButton.m"
#import "Patches/HideToolbar/SidebarToolbarFieldLayout.m"
#import "Patches/HideToolbar/SidebarToolbarFooter.m"
#import "Patches/HideToolbar/SidebarToolbarHeader.m"
#import "Patches/HideToolbar/SidebarToolbarLayout.m"
#import "Patches/HideToolbar/SidebarToolbarLend.m"
#import "Patches/HideToolbar/SidebarToolbarMainPane.m"
#import "Patches/HideToolbar/SidebarToolbarNav.m"
#import "Patches/HideToolbar/SidebarToolbarNavHost.m"
#import "Patches/HideToolbar/SidebarToolbarNavNative.m"
#import "Patches/HideToolbar/SidebarToolbarNavSlot.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNative.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNativeHooks.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNativeHost.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNativeIvars.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNativeLayout.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNativeMove.m"
#import "Patches/HideToolbar/SidebarToolbarPinnedNativePopup.m"
#import "Patches/HideToolbar/SidebarToolbarRecheck.m"
#import "Patches/HideToolbar/SidebarToolbarRedock.m"
#import "Patches/HideToolbar/SidebarToolbarSignals.m"
#import "Patches/HideToolbar/SidebarToolbarSpace.m"
#import "Patches/HideToolbar/SidebarToolbarSpaceHooks.m"
#import "Patches/HideToolbar/SidebarToolbarSpaceIndicator.m"
#import "Patches/HideToolbar/SidebarToolbarSpaceMenu.m"
#import "Patches/HideToolbar/SidebarToolbarSpaceName.m"
#import "Patches/HideToolbar/SidebarToolbarSpaceRow.m"
#import "Patches/HideToolbar/SidebarToolbarSupport.m"
#import "Patches/HideToolbar/SidebarToolbarSync.m"
#import "Patches/HideToolbar/SidebarToolbarTabHook.m"
#import "Patches/HideToolbar/SidebarToolbarTabs.m"
#import "Patches/HideToolbar/SidebarToolbarTheme.m"
#import "Patches/HideToolbar/SidebarToolbarToggle.m"
#import "Patches/HideToolbar/SidebarToolbarURL.m"
#import "Patches/HideToolbar/SidebarToolbarVerify.m"
#import "Patches/CommandBar/Tabs.m"

// Command Bar's overlay, as the field finds and closes it (CommandBarOverlay.h).
char DPOverlayKey;
@implementation DPCommandBarOverlay
- (NSView *)viewUnder:(NSPoint)point { return nil; }
@end
static int gBarCancels;
void DPCancelCommandBar(DPCommandBarOverlay *overlay) {
    gBarCancels++;
    DPSet(overlay.window, &DPOverlayKey, nil);
    [overlay removeFromSuperview];
}
NSRect (*DPCardFieldRect)(NSWindow *window);  // Where Command Bar opens the field's card.
NSWindow *gCardAsk;                            // The window a field click asked for the card in.
void DPAskForCard(NSWindow *window) { gCardAsk = window; }
CGFloat (*DPCardRadius)(NSWindow *window);     // And its corners.
NSString *(*DPCardURL)(NSWindow *window);       // And what it shows there.
NSImage *(*DPCardFavicon)(NSWindow *window);
NSString *(*DPCardSearchTemplate)(NSWindow *window);
NSFont *(*DPCardTextFont)(NSWindow *window);     // And its text size.
NSString *DPEngineURLForWindow(NSWindow *window) { return nil; }  // Search Engine Name in Chat Toggle's.

// Hide Toolbar's split and stand-in hooks (Layout.m), which Toolbar in Sidebar installs itself on.
BOOL (*DPToolbarStandInHook)(NSWindow *window);
void (*DPToolbarPaneHook)(NSWindow *window);
static BOOL gWindowSplit;  // Whether a test has its window's pages side by side.
BOOL DPWindowSplit(NSWindow *window) { return gWindowSplit; }

NSHashTable<NSView *> *DPPanes;  // Hide Toolbar's content panes, which a test adds its panes to.
DPPatch DPProfileEmoji;          // Space names read its emojis.

// The site card (SitePanel.h).
static BOOL gStubPanelUp;  // Whether a test has it open.
static int gPanelCloses;   // How often it was asked to close.
BOOL DPSitePanelShownIn(NSWindow *window) { return gStubPanelUp; }
NSNotificationName const DPSitePanelDidChangeNotification = @"DPSitePanelDidChange";
void DPInstallSitePanel(NSRect (*fieldRect)(NSWindow *window)) {}
void DPCloseSitePanel(void) { gPanelCloses++; gStubPanelUp = NO; }
void DPToggleSitePanel(NSView *anchor) {}
static NSHashTable<NSWindow *> *gOwnCards;  // Windows a test tags as the site card's (HoverShield.m's tag).
BOOL DPHoverShieldIsOwnCard(NSWindow *window) { return [gOwnCards containsObject:window]; }
