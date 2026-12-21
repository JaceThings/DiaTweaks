#import "SidebarToolbar.h"

static char DPNativeKey;  // On Dia's toolbar controller: the DPNavNative that holds its controls.

static void DPNavKeep_viewWillLayout(NSViewController *self, SEL _cmd) {
    DPCallOriginal(DPNavKeep_viewWillLayout, self);
    [(DPNavNative *)DPGet(self, &DPNativeKey) keep];  // One lookup when nothing is moved.
}

// The toolbar leaving its window (a split pane or Peek closing, a tab torn off): once it has settled, controls still held from a
// toolbar that isn't in our window go back to it, and the group looks again at the focused pane.
static void DPNavBar_viewWillMoveToWindow(NSView *self, SEL _cmd, NSWindow *window) {
    DPNavNative *native = window != self.window ? DPGet(self.nextResponder, &DPNativeKey) : nil;
    if (native) {
        __weak NSView *bar = self;
        __weak DPNavNative *weakNative = native;
        dispatch_async(dispatch_get_main_queue(), ^{
            DPNavNative *held = weakNative;
            DPSidebarNavView *into = (DPSidebarNavView *)held.into;
            if (!into || (bar.window && bar.window == into.window) || ![into isKindOfClass:DPSidebarNavView.class]) return;
            NSWindow *in = into.window;
            [into lend];
            DPSidebarNavRefresh(in);
        });
    }
    DPCallOriginal(DPNavBar_viewWillMoveToWindow, self, window);
}

@implementation DPNavNative {
    NSArray *_slots;  // Where each control came from (SidebarToolbarNavSlot.m).
    NSArray<NSValue *> *_frames;
    __weak NSView *_into;
}

+ (instancetype)take:(NSArray<NSControl *> *)controls of:(id)controller into:(NSView *)into {
    DPNavNative *held = DPGet(controller, &DPNativeKey);
    if (controls.count != 3 || !into || (held && held->_into && held->_into != into)) return nil;  // Another sidebar has them.
    NSArray *slots = DPNavSlotsTake(controls, into);
    if (!slots) return nil;
    DPNavNative *native = [self new];
    native->_controller = controller, native->_controls = controls.copy, native->_slots = slots, native->_into = into;
    CGFloat size = DPNavSlotsSize(slots);
    native->_size = size >= 16 && size <= 44 ? size : 30;
    DPSet(controller, &DPNativeKey, native);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPHook(DPDiaToolbarController, @selector(viewWillLayout), (IMP)DPNavKeep_viewWillLayout);
        DPHook(DPDiaToolbar, @selector(viewWillMoveToWindow:), (IMP)DPNavBar_viewWillMoveToWindow);
    });
    return native;
}

- (NSView *)into { return _into; }

- (void)placeFrames:(NSArray<NSValue *> *)frames { _frames = frames.copy; [self keep]; }

// Back in our group at our frames, if Dia re-added or re-framed them; nothing is written when nothing changed.
- (void)keep {
    NSView *into = _into;
    if (into) DPNavSlotsKeep(_slots, _frames, into);
}

- (void)giveBackFrom:(NSView *)into {
    if (DPGet(_controller, &DPNativeKey) == self) DPSet(_controller, &DPNativeKey, nil);
    DPNavSlotsGiveBack(_slots, into);
    _slots = @[];
}
@end
