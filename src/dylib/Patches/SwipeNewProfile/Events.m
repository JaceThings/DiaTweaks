#import "Patches/SwipeNewProfile/SwipeNewProfile.h"

static NSMenuItem *DPNewProfileItem(NSMenu *menu) {
    for (NSMenuItem *item in menu.itemArray) {
        if ([item.title isEqualToString:@"New Profile…"] && item.action) return item;
        NSMenuItem *found = item.submenu ? DPNewProfileItem(item.submenu) : nil;
        if (found) return found;
    }
    return nil;
}

BOOL DPHasNewProfileItem(void) { return DPNewProfileItem(NSApp.mainMenu) != nil; }

// Dia opens New Profile for the key window, so make the swiped one key first.
void DPOpenNewProfile(NSWindow *window) {
    NSMenuItem *item = DPNewProfileItem(NSApp.mainMenu);
    if (!item || !window.isVisible || window.attachedSheet) return;  // Its dialog, or another, is already up.
    [item.menu update];
    if (!item.isEnabled) return;  // Dia is already showing New Profile, or can't right now.
    if (!window.isKeyWindow) [window makeKeyAndOrderFront:nil];
    [item.menu performActionForItemAtIndex:[item.menu indexOfItem:item]];
}
