#import <AppKit/AppKit.h>

// A shield is a view of ours floating over Dia's sidebar: hover at a point inside its screen rect doesn't reach the
// rows, buttons and tab previews below it. Views are held weakly, so a deallocated one drops out by itself.
void DPHoverShieldAdd(NSView *view);
void DPHoverShieldRemove(NSView *view);
BOOL DPHoverShielded(NSView *view);
// The shield whose rect holds the screen `point` and lies over `view`, or nil. A nil view asks about the point alone.
NSView *DPHoverShieldOver(NSPoint point, NSView *view);
