#import "StdPatch/StdPatch.h"

@interface DPSidebarAddressCell : NSButtonCell
@end

@interface DPSidebarAddressPill : NSButton
- (void)refreshAddress;
@end

@interface DPSidebarAddressRow : NSView
@property(nonatomic, readonly) DPSidebarAddressPill *address;
@end
