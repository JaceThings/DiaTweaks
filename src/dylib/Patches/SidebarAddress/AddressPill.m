#import "AddressPill.h"
#import "SidebarHold.h"
#import <Carbon/Carbon.h>
#import "Patches/CommandBar/CommandBarOverlay.h"
#import "Patches/CommandBar/Tabs.h"

@implementation DPSidebarAddressPill

+ (Class)cellClass { return DPSidebarAddressCell.class; }

- (instancetype)initWithFrame:(NSRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.bordered = NO;
    self.alignment = NSTextAlignmentLeft;
    self.lineBreakMode = NSLineBreakByTruncatingTail;
    self.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
    self.image = [NSImage imageWithSystemSymbolName:@"magnifyingglass" accessibilityDescription:nil];
    self.imagePosition = NSImageLeft;
    self.imageHugsTitle = YES;
    self.target = self;
    self.action = @selector(openAddress:);
    self.title = @"Search or enter URL";
    [self setAccessibilityLabel:@"Open Command Bar"];
    return self;
}

- (void)refreshAddress {
    id tab = DPValueForKey(DPScriptWindow(self.window), @"activeTab");
    id value = DPValueForKey(tab, @"URL");
    NSString *address = [value isKindOfClass:NSURL.class] ? [value absoluteString] :
        [value isKindOfClass:NSString.class] ? value : nil;
    if (self.toolTip == address || [self.toolTip isEqualToString:address]) return;
    NSURLComponents *url = address.length ? [NSURLComponents componentsWithString:address] : nil;
    NSString *host = url.host;
    if (host.length > 4 && [host.lowercaseString hasPrefix:@"www."]) host = [host substringFromIndex:4];
    NSString *label = host.length ? host : address;
    if (!label.length) label = @"Search or enter URL";
    if (![self.title isEqualToString:label]) self.title = label;
    self.toolTip = address;
    [self setAccessibilityValue:address];
}

- (void)openAddress:(id)sender {
    NSWindow *window = self.window;
    if (!window.isKeyWindow || window.attachedSheet || DPAnchorCommandBar(self, DPHoldFloatingSidebar(self))) return;
    NSMenuItem *item = DPMenuItemTitled(NSApp.mainMenu, @"Open Command Bar");
    if (!item) return;
    NSString *key = item.keyEquivalent;
    if (key.length) {
        // Use the same event path as the keyboard shortcut, including Floating Command Bar's local monitor.
        unsigned short keyCode = [key.lowercaseString isEqualToString:@"l"] ? kVK_ANSI_L : 0;
        NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint
            modifierFlags:item.keyEquivalentModifierMask timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:window.windowNumber context:nil characters:key charactersIgnoringModifiers:key
            isARepeat:NO keyCode:keyCode];
        if (event) {
            [NSApp postEvent:event atStart:YES];
            return;
        }
    }
    [item.menu update];
    if (item.isEnabled) [NSApp sendAction:item.action to:item.target from:item];
}

@end
