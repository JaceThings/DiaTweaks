#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"
#import <objc/message.h>

static char DPDownloadsKey;

// Dia's own Downloads button, moved rather than copied, so its progress ring, its hidden state and its popover's anchor stay Dia's.
@interface DPDownloadsState : NSObject
@property (nonatomic, weak) NSView *button, *footer;
@property (nonatomic, weak) NSStackView *stack;
@property (nonatomic) DPStackPlace place;  // Its place in the header stack, which detach gives back.
@property (nonatomic) NSAutoresizingMaskOptions mask;
@property (nonatomic) BOOL constraints;  // translatesAutoresizingMaskIntoConstraints as Dia had it.
@property (nonatomic, copy) NSArray<NSLayoutConstraint *> *sized;  // Dia's fixed width and height, off while we frame it.
@end
@implementation DPDownloadsState
@end

static DPDownloadsState *DPDownloadsOf(NSView *container) { return DPGet(container, &DPDownloadsKey); }

BOOL DPSidebarDownloadsHeld(NSView *container) { return DPDownloadsOf(container) != nil; }

// The footer's bottom-left corner, mirroring the trailing button; the footer's layout calls this after Dia's (SidebarToolbarFooter.m).
void DPSidebarDownloadsPlace(NSView *footer) {
    NSView *button = DPDownloadsOf(footer.superview).button;
    DPSidebarFooterArrange(footer, button.superview == footer ? button : nil);
}

// Back to the header stack at its old index, for Dia to lay out again.
static void DPDownloadsReturn(DPDownloadsState *state) {
    NSView *button = state.button;
    NSStackView *stack = state.stack;
    DPSidebarLent(button, nil, nil);
    // firstItem is unretained: once Dia has let the button go, reading it (or activating) crashes, so its saved size is dropped.
    if (button)
        for (NSLayoutConstraint *each in state.sized)  // Dia's own, even when Dia has taken the button back.
            @try { if (each.firstItem == button) each.active = YES; } @catch (NSException *exception) {}
    state.sized = nil;
    if (!button || button.superview != state.footer || !stack) return;  // Dia took it back or let it go; or no header to go back to.
    [button removeFromSuperview];
    button.autoresizingMask = state.mask;
    button.translatesAutoresizingMaskIntoConstraints = state.constraints;
    DPStackPut(stack, button, state.place);
    stack.superview.needsLayout = YES;
}

// Idempotent: moves the button out of the header stack whenever Dia has put it (or a new one) there, then places it.
void DPSidebarDownloadsAttach(NSView *container) {
    NSView *header = DPSubview(container, DPDiaSidebarHeader), *footer = DPSubview(container, DPDiaSidebarFooter);
    NSStackView *stack = DPHeaderRow(header);
    DPDownloadsState *state = DPDownloadsOf(container);
    NSView *found = nil;
    for (NSView *view in stack.arrangedSubviews) if (DPIsKind(view, DPDiaDownloadsButton)) found = view;
    if (found && footer) {
        if (state.button != found) {
            if (state.button.superview == state.footer) [state.button removeFromSuperview];  // Dia replaced it; the old one isn't its any more.
            DPDownloadsReturn(state);  // Only its constraints and mark: it's out of the footer.
            state = [DPDownloadsState new];
            state.button = found;
            state.place = DPStackPlaceOf(stack, found);  // Kept however often Dia re-adds it.
            state.mask = found.autoresizingMask;
            state.constraints = found.translatesAutoresizingMaskIntoConstraints;
            DPSet(container, &DPDownloadsKey, state);
        }
        state.stack = stack;
        state.footer = footer;
        DPSidebarLent(found, nil, nil);
        // removeView: takes it out of the gravity lists too; removeArrangedSubview: alone can leave an entry Dia's sort trips on.
        BOOL out = DPSidebarStackTry("moving Downloads to the footer", ^{ [stack removeView:found]; }) && !DPInStackView(stack, found);
        if (!out) {  // Still the stack's: leave it with Dia.
            DPSet(container, &DPDownloadsKey, nil);
            if (!DPInStackView(stack, found)) DPStackPut(stack, found, state.place);
            return;
        }
        NSMutableArray *sized = [NSMutableArray array];
        for (NSLayoutConstraint *each in found.constraints)  // Dia's fixed size: ours is a frame, and the two would fight.
            if (each.active && each.firstItem == found && !each.secondItem && DPStackMade(each) == NO &&
                (each.firstAttribute == NSLayoutAttributeWidth || each.firstAttribute == NSLayoutAttributeHeight)) [sized addObject:each];
        [NSLayoutConstraint deactivateConstraints:sized];
        state.sized = [state.sized ?: @[] arrayByAddingObjectsFromArray:sized];
        found.translatesAutoresizingMaskIntoConstraints = YES;  // Framed by us in the footer, not by the stack's constraints.
        found.autoresizingMask = NSViewNotSizable;
        [footer addSubview:found];
        DPSidebarLent(found, stack, container);  // Dia asking the stack for it gives it back first.
        header.needsLayout = YES;
    }
    if (state && footer) DPSidebarDownloadsPlace(footer);
}

void DPSidebarDownloadsDetach(NSView *container) {
    DPDownloadsState *state = DPDownloadsOf(container);
    if (!state) return;
    DPSet(container, &DPDownloadsKey, nil);
    DPDownloadsReturn(state);
    DPSidebarFooterArrange(state.footer, nil);
    state.footer.needsLayout = YES;
}

// Dia's downloads list is a popover on its button.
static void DPDownloadsPopover_show(NSPopover *self, SEL _cmd, NSRect rect, NSView *anchor, NSRectEdge edge) {
    static Class menu;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ menu = objc_getClass(DPDiaDownloadsMenu); });
    if (!menu || ![self.contentViewController isKindOfClass:menu]) return DPCallOriginal(DPDownloadsPopover_show, self, rect, anchor, edge);
    // The button sits in the window's corner, so a centred popover's arrow would land on the bubble's corner.
    NSView *button = anchor;
    while (button && !DPIsKind(button, DPDiaDownloadsButton)) button = button.superview;
    BOOL moved = button && DPIsKind(button.superview, DPDiaSidebarFooter) && DPSidebarDownloadsHeld(button.superview.superview);
    SEL hide = NSSelectorFromString(@"setShouldHideAnchor:");
    if ([self respondsToSelector:hide]) ((void (*)(id, SEL, BOOL))objc_msgSend)(self, hide, moved);  // Dia may reuse this popover once the button is back in the header.
    if (!moved) return DPCallOriginal(DPDownloadsPopover_show, self, rect, anchor, edge);
    // A card above the button, its left edge on the button's.
    CGFloat width = self.contentSize.width;
    if (width <= 0) width = self.contentViewController.preferredContentSize.width;
    if (width <= 0) width = self.contentViewController.view.fittingSize.width;
    NSRect bounds = button.bounds;
    DPCallOriginal(DPDownloadsPopover_show, self, NSMakeRect(0, 0, MAX(NSWidth(bounds), width), NSHeight(bounds)), button,
                   button.isFlipped ? NSRectEdgeMinY : NSRectEdgeMaxY);
}

void DPInstallSidebarDownloads(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ DPHookClass(NSPopover.class, @selector(showRelativeToRect:ofView:preferredEdge:), (IMP)DPDownloadsPopover_show); });
    DPInstallSidebarFooter();
}
