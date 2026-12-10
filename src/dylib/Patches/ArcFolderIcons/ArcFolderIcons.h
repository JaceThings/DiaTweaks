#import "StdPatch/StdPatch.h"

typedef enum { DPArcCollapsed, DPArcExpanded, DPArcPeeked } DPArcFolderState;

extern DPPatch DPArcFolderIcons;

// Icon.m: Arc's two-panel folder as layers, in a flipped 16-point box.
CALayer *DPArcFolderMakeIcon(CGFloat scale);
void DPArcFolderShow(CALayer *icon, DPArcFolderState state, BOOL animated);
// Colors.m: paints the icon in the colours of the window's space.
void DPArcFolderPaint(CALayer *icon, NSWindow *window);
// Folder.m: draws, or puts back, one folder row's icon.
void DPArcFolderStyle(NSView *row);
NSArray<NSView *> *DPArcFolderRows(void);
NSString *DPArcFolderCheck(NSView *row, BOOL on);
