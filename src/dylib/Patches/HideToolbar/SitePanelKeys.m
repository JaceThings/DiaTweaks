#import "SitePanelCard.h"

// A row, tile or button the highlight can rest on: it highlights through `hovered` and acts through `activate`.
static BOOL DPIsItem(NSView *view) {
    return [view respondsToSelector:@selector(activate)] && [view respondsToSelector:@selector(setHovered:)] && [view respondsToSelector:@selector(hovered)];
}

// Depth first in subview order, which is reading order: a stack's views and the grid's tiles are added that way.
static void DPCollect(NSView *view, NSMutableArray<NSView *> *items) {
    for (NSView *sub in view.subviews) {
        if (sub.hidden) continue;
        if (!DPIsItem(sub)) { DPCollect(sub, items); continue; }
        if (![sub isKindOfClass:NSControl.class] || ((NSControl *)sub).enabled) [items addObject:sub];
    }
}

NSArray<NSView *> *DPSitePanelItems(NSView *root) {
    NSMutableArray<NSView *> *items = [NSMutableArray array];
    if (root) DPCollect(root, items);
    return items;
}

NSView *DPSitePanelHighlighted(NSView *root) {
    for (NSView *item in DPSitePanelItems(root))
        if ([(id)item hovered]) return item;
    return nil;
}

// The first step lands on the first (or, going back, the last) item; later steps stop at the ends, as the command bar's list does.
NSView *DPSitePanelMove(NSView *root, NSInteger step) {
    NSArray<NSView *> *items = DPSitePanelItems(root);
    if (!items.count) return nil;
    NSView *now = DPSitePanelHighlighted(root);
    NSInteger index = now ? (NSInteger)[items indexOfObject:now] + step : (step > 0 ? 0 : (NSInteger)items.count - 1);
    index = MAX(0, MIN(index, (NSInteger)items.count - 1));
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) [(id)items[i] setHovered:i == index];
    [items[index] scrollRectToVisible:items[index].bounds];  // Through the grid's scroll view, then the card's.
    return items[index];
}

BOOL DPSitePanelKey(NSView *root, NSEvent *event) {
    if (event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption)) return NO;
    switch (event.keyCode) {
        case 125: case 124: DPSitePanelMove(root, 1); return YES;   // Down, and right along the action row and the grid
        case 126: case 123: DPSitePanelMove(root, -1); return YES;  // Up, and left
        case 36: case 76: {                                          // Return, Enter
            NSView *item = DPSitePanelHighlighted(root);
            if (!item) return NO;
            [(id)item activate];
            return YES;
        }
        default: return NO;
    }
}
