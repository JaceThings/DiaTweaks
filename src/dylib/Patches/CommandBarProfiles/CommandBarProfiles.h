#import "Patches/CommandBar/CommandBarOverlay.h"
#import "Patches/CommandBar/Tabs.h"

extern DPPatch DPCommandBarProfiles;

@interface DPProfileRow : NSObject
@property(copy) NSString *title, *profile;
@property NSUInteger index;  // Among the window's profiles: two can share a name.
@property(copy) NSString *moves;  // The id of the tab to move, or nil to switch.
@end

extern NSString *const DPProfileRowNote;

NSView *DPProfileBar(NSWindow *window, NSString *typed);
NSTextView *DPProfileBarText(NSView *bar);
NSArray<DPProfileRow *> *DPProfileRows(NSWindow *window, NSString *typed);
BOOL DPProfileNameMatches(NSString *name, NSString *typed);
id DPProfileResult(id result, NSArray<DPProfileRow *> *rows, NSString *typed);

void DPRunProfileRow(NSWindow *window, NSView *bar, DPProfileRow *row);
void DPWatchProfilePicks(BOOL on);
BOOL DPWatchingProfilePicks(void);
