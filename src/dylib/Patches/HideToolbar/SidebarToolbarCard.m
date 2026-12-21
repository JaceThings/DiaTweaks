#import "SidebarToolbar.h"
#import <objc/message.h>

// Where Command Bar opens the field's click as a card (CommandBar/AnchoredBar.m); Toolbar in Sidebar's .install hands it this function.
NSRect DPSidebarFieldWindowRect(NSWindow *window) {
    NSView *field = DPSidebarToolbarShowing(window) ? DPSidebarField(window) : nil;
    if (!field.window || field.isHiddenOrHasHiddenAncestor || NSIsEmptyRect(field.bounds)) return NSZeroRect;
    return [field convertRect:field.bounds toView:nil];
}

// The favicon of the tab the field shows, for the card's icon; nil until the page has one.
NSImage *DPSidebarFieldFavicon(NSWindow *window) {
    id page = DPSidebarActivePage(window);
    id icon = [page respondsToSelector:@selector(favicon)] ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(favicon)) : nil;
    return [icon isKindOfClass:NSImage.class] && [(NSImage *)icon size].width > 0 ? icon : nil;
}
