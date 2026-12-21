#import "StdPatch/HoverShield.m"

static int gEntered, gMoved, gExited;
static BOOL gThrowOnExit;  // A Dia handler that throws on an exit anyway.

// Dia's exits read event.trackingArea, which AppKit throws on for an event that isn't an enter or exit (a mouseMoved:).
static NSTrackingArea *DPExitArea(NSEvent *event) {
    if (gThrowOnExit) [NSException raise:NSInternalInconsistencyException format:@"Dia threw"];
    return event.trackingArea;
}

@interface _TtC5ARCUI16ViewHoverTracker : NSObject {
@public
    BOOL isHovered;
    __weak NSView *view;
    NSTrackingArea *trackingArea;
}
@end
@implementation _TtC5ARCUI16ViewHoverTracker
- (void)mouseEntered:(NSEvent *)event { gEntered++, isHovered = YES; }
- (void)mouseMoved:(NSEvent *)event { gMoved++, isHovered = YES; }
// As Dia's: an exit from another area than its own is not its hover ending.
- (void)mouseExited:(NSEvent *)event {
    if (DPExitArea(event) != trackingArea) return;
    gExited++, isHovered = NO;
}
- (id)safeSwiftValueForKey:(NSString *)key { return [key isEqual:@"view"] ? view : nil; }  // Dia's reflection of its stored properties.
@end

// A Dia whose preview tracker became a plain number: the shield mustn't message it as an object.
@interface _TtC5TabUI14RetypedContent : NSView {
@public
    NSInteger $__lazy_storage_$_hoverTracker;
}
@end
@implementation _TtC5TabUI14RetypedContent
@end

@interface DPFakePreviewTracker : NSObject {
@public
    BOOL isRegionHovered;
}
@end
@implementation DPFakePreviewTracker
@end

@interface _TtC5TabUI14TabContentView : NSView {
@public
    DPFakePreviewTracker *$__lazy_storage_$_hoverTracker;
}
@end
@implementation _TtC5TabUI14TabContentView
- (void)mouseMoved:(NSEvent *)event { gMoved++, $__lazy_storage_$_hoverTracker->isRegionHovered = YES; }
- (void)mouseExited:(NSEvent *)event {
    if (DPExitArea(event) != self.trackingAreas.firstObject) return;
    gExited++, $__lazy_storage_$_hoverTracker->isRegionHovered = NO;
}
@end

@interface _TtC5ARCUI16HoverableControl : NSControl {
@public
    BOOL isHovered;
}
@end
@implementation _TtC5ARCUI16HoverableControl
- (void)mouseEntered:(NSEvent *)event { gEntered++, isHovered = YES; }
- (void)mouseExited:(NSEvent *)event {
    if (DPExitArea(event) != self.trackingAreas.firstObject) return;
    gExited++, isHovered = NO;
}
@end

static int gOrdered;
@interface _TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow : NSWindow
@end
@implementation _TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow
- (void)orderWindow:(NSWindowOrderingMode)place relativeTo:(NSInteger)other { gOrdered += place == NSWindowOut ? 100 : 1; }
@end

@interface DPTestWindow : NSWindow
@end
@implementation DPTestWindow
- (BOOL)isVisible { return YES; }
@end

static int failures;
static void check(const char *what, BOOL ok) {
    if (!ok) printf("FAIL: %s\n", what), failures++;
}

static NSEvent *DPMove(NSPoint point) {
    return [NSEvent mouseEventWithType:NSEventTypeMouseMoved location:point modifierFlags:0 timestamp:0 windowNumber:0 context:nil eventNumber:0 clickCount:0 pressure:0];
}
static NSEvent *DPEnter(NSPoint point) {
    return [NSEvent enterExitEventWithType:NSEventTypeMouseEntered location:point modifierFlags:0 timestamp:0 windowNumber:0 context:nil eventNumber:0 trackingNumber:0 userData:NULL];
}
static void DPReset(void) { gEntered = gMoved = gExited = 0; }
static NSTrackingArea *DPTrack(NSView *view, id owner) {
    NSTrackingArea *area = [[NSTrackingArea alloc] initWithRect:view.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways
                                                          owner:owner userInfo:nil];
    [view addTrackingArea:area];
    return area;
}
static BOOL DPThrows(void (^block)(void)) {
    @try { block(); } @catch (NSException *exception) { return YES; }
    return NO;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSWindow *window = [[DPTestWindow alloc] initWithContentRect:NSMakeRect(0, 0, 800, 600) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSView *row = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 200, 600)];
        NSView *shield = [[NSView alloc] initWithFrame:NSMakeRect(100, 100, 300, 200)];
        NSView *inside = [[NSView alloc] initWithFrame:NSMakeRect(10, 10, 50, 50)];
        [window.contentView addSubview:row];
        [window.contentView addSubview:shield];
        [shield addSubview:inside];
        _TtC5ARCUI16ViewHoverTracker *tracker = [_TtC5ARCUI16ViewHoverTracker new], *own = [_TtC5ARCUI16ViewHoverTracker new];
        tracker->view = row;
        [row addTrackingArea:[[NSTrackingArea alloc] initWithRect:row.bounds options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways
                                                             owner:row userInfo:nil]];  // Someone else's first: the exit isn't from it.
        tracker->trackingArea = DPTrack(row, tracker);
        own->view = inside;
        NSPoint covered = [window convertPointToScreen:NSMakePoint(150, 150)], open = [window convertPointToScreen:NSMakePoint(50, 50)];

        // Before any shield the hooks aren't even installed; after the last goes, they call straight through.
        [tracker mouseMoved:DPMove(covered)];
        check("no shield: the original runs", gMoved == 1 && gExited == 0 && !DPShields);

        DPHoverShieldAdd(shield);
        check("the shield is up", DPHoverShielded(shield) && DPHoverShieldOver(covered, row) == shield && !DPHoverShieldOver(open, row));
        DPReset();
        check("Dia's exit can't read a mouseMoved:'s tracking area", DPThrows(^{ [DPMove(covered) trackingArea]; }));
        check("a hover in progress under the shield gets an exit from the tracker's own area, and nothing throws",
              !DPThrows(^{ [tracker mouseMoved:DPMove(covered)]; }) && gMoved == 0 && gExited == 1 && !tracker->isHovered);
        DPReset();
        tracker->isHovered = YES;
        [tracker mouseEntered:DPEnter(covered)];
        check("an enter under the shield ends a hover in progress too", gEntered == 0 && gExited == 1 && !tracker->isHovered);
        DPReset();
        tracker->isHovered = YES, gThrowOnExit = YES;
        check("a Dia exit that throws anyway stays inside the shield", !DPThrows(^{ [tracker mouseMoved:DPMove(covered)]; }) && gMoved == 0);
        gThrowOnExit = NO, tracker->isHovered = NO;
        DPReset();
        [tracker mouseEntered:DPEnter(covered)];
        [tracker mouseMoved:DPMove(covered)];
        check("entered and moved under the shield are swallowed", gEntered == 0 && gMoved == 0 && gExited == 0);
        DPReset();
        [tracker mouseEntered:DPEnter(open)];
        [tracker mouseMoved:DPMove(open)];
        check("outside the shield hover passes through", gEntered == 1 && gMoved == 1 && tracker->isHovered);
        DPReset();
        [own mouseEntered:DPEnter(covered)];
        [own mouseMoved:DPMove(covered)];
        check("a tracker inside the shield is unaffected", gEntered == 1 && gMoved == 1 && gExited == 0);

        _TtC5TabUI14TabContentView *tab = [[_TtC5TabUI14TabContentView alloc] initWithFrame:NSMakeRect(0, 0, 200, 600)];
        tab->$__lazy_storage_$_hoverTracker = [DPFakePreviewTracker new];
        [window.contentView addSubview:tab positioned:NSWindowBelow relativeTo:shield];
        DPTrack(tab, tab);
        DPReset();
        [tab mouseMoved:DPMove(open)];
        check("a tab's preview starts outside the shield", gMoved == 1 && tab->$__lazy_storage_$_hoverTracker->isRegionHovered);
        DPReset();
        check("and ends once the pointer is under it, with nothing thrown", !DPThrows(^{ [tab mouseMoved:DPMove(covered)]; }) &&
              gMoved == 0 && gExited == 1 && !tab->$__lazy_storage_$_hoverTracker->isRegionHovered);
        [tab mouseMoved:DPMove(covered)];
        check("with nothing left to end, no more exits", gExited == 1);

        _TtC5ARCUI16HoverableControl *button = [[_TtC5ARCUI16HoverableControl alloc] initWithFrame:NSMakeRect(0, 0, 200, 600)];
        [window.contentView addSubview:button positioned:NSWindowBelow relativeTo:shield];
        DPTrack(button, button);
        DPReset();
        [button mouseEntered:DPEnter(open)];
        check("a sidebar button hovers outside the shield", gEntered == 1 && button->isHovered);
        DPReset();
        check("an enter under the shield ends its hover with a real exit",
              !DPThrows(^{ [button mouseEntered:DPEnter(covered)]; }) && gEntered == 0 && gExited == 1 && !button->isHovered);
        _TtC5TabUI14RetypedContent *retyped = [_TtC5TabUI14RetypedContent new];
        retyped->$__lazy_storage_$_hoverTracker = 0x1234;
        check("a retyped tracker ivar reads as nothing", !DPDiaObject(retyped, "$__lazy_storage_$_hoverTracker"));
        check("a flag read is sized: a missing one is NO", !DPFlag(retyped, "isRegionHovered"));

        shield.hidden = YES;
        check("a hidden shield blocks nothing", !DPHoverShieldOver(covered, row));
        shield.hidden = NO;
        DPHoverShieldRemove(shield);
        DPReset();
        [tracker mouseMoved:DPMove(covered)];
        check("removed: the original runs again", gMoved == 1 && !DPHoverShielded(shield) && !DPShields);

        @autoreleasepool {
            NSView *gone = [[NSView alloc] initWithFrame:shield.frame];
            [window.contentView addSubview:gone];
            DPHoverShieldAdd(gone);
            [gone removeFromSuperview];
        }
        DPReset();
        [tracker mouseMoved:DPMove(covered)];
        check("a deallocated shield drops out", gMoved == 1 && !DPHoverShieldOver(covered, row));

        // Dia's hover card: an untagged one is kept out under a shield, and everywhere while cards are blocked; a tagged one (ours)
        // always orders in; ordering out always goes through.
        Class cardClass = NSClassFromString(@"_TtC12TabPreviewUIP33_0170D9E3E5C7E28EB9CF80A3A0FFD69325TabHoverMenuPopoverWindow");
        NSWindow *dia = [[cardClass alloc] initWithContentRect:NSMakeRect(0, 0, 10, 10) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        NSWindow *ours = [[cardClass alloc] initWithContentRect:NSMakeRect(0, 0, 10, 10) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        DPHoverShieldTagCard(ours);
        check("only ours is tagged", DPHoverShieldIsOwnCard(ours) && !DPHoverShieldIsOwnCard(dia) && !DPHoverShieldIsOwnCard(nil));
        NSPoint mouse = NSEvent.mouseLocation;
        NSWindow *cover = [[DPTestWindow alloc] initWithContentRect:NSMakeRect(mouse.x - 50, mouse.y - 50, 100, 100) styleMask:NSWindowStyleMaskBorderless
                                                            backing:NSBackingStoreBuffered defer:NO];
        DPHoverShieldAdd(cover.contentView);
        gOrdered = 0;
        [dia orderWindow:NSWindowAbove relativeTo:0];
        [ours orderWindow:NSWindowAbove relativeTo:0];
        check("under a shield: Dia's card stays out, ours orders in", gOrdered == 1);
        [dia orderWindow:NSWindowOut relativeTo:0];
        check("ordering out is never blocked", gOrdered == 101);
        DPHoverShieldRemove(cover.contentView);
        gOrdered = 0;
        DPHoverShieldBlockCards(YES);
        [dia orderWindow:NSWindowAbove relativeTo:0];
        check("blocked: Dia's card stays out with no shield up", gOrdered == 0 && DPHoverShieldBlocksCards() && !DPShields);
        [ours orderWindow:NSWindowAbove relativeTo:0];
        check("but ours orders in", gOrdered == 1);
        DPHoverShieldBlockCards(NO);
        [dia orderWindow:NSWindowAbove relativeTo:0];
        check("unblocked, Dia's card orders in again", gOrdered == 2 && !DPHoverShieldBlocksCards());
    }
    if (failures) return printf("%d failure(s)\n", failures), 1;
    printf("hover-shield: ok\n");
    return 0;
}
