#import <AppKit/AppKit.h>

// Dia 1.61 keeps a corner header (lights, sidebar toggle) over the toolbar's left end and reserves the toolbar's leading
// space for it. Window Controls in Sidebar and Hide Window Controls take the lights out of that corner with the sidebar closed.
BOOL DPIsCornerHeader(NSView *header);
BOOL DPSidebarClosed(NSView *corner);
BOOL DPSidebarFloating(NSWindow *window);
// The corner header's row changed what it shows: let Dia size the corner again, and the toolbar follow it.
void DPRelayoutCorner(NSView *header);
// Lays every toolbar out again, so the leading space follows a tweak turning on or off.
void DPRelayoutToolbars(void);
void DPInstallCornerGap(void);
NSString *DPVerifyCornerGap(void);
