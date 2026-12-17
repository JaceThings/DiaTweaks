#import "SidebarToolbarPinnedNative.h"

const char *DPPinnedNativeClass = DPDiaPinnedExtensionsView;
static char DPOursKey;
static BOOL DPPlacing;

@implementation DPPinnedNativeState
@end

// Dia's view points back at its state only weakly: the state holds our host, which holds Dia's view, so a strong link would keep
// the view, its collection view and data source alive after the window closed. The container owns the state.
@interface DPPinnedNativeMarker : NSObject
@property (nonatomic, weak) DPPinnedNativeState *state;
@end
@implementation DPPinnedNativeMarker
@end

DPPinnedNativeState *DPPinnedNativeOf(NSView *dia) { return dia ? ((DPPinnedNativeMarker *)DPGet(dia, &DPOursKey)).state : nil; }
void DPPinnedNativeMark(NSView *dia, DPPinnedNativeState *state) {
    DPPinnedNativeMarker *marker = state ? [DPPinnedNativeMarker new] : nil;
    marker.state = state;
    DPSet(dia, &DPOursKey, marker);
}
void DPPinnedNativePlacing(BOOL placing) { DPPlacing = placing; }

// While ours, Dia's toolbar can't hide or frame the view; only our host does, inside DPPinnedNativePlacing.
static void DPNative_setHidden(NSView *self, SEL _cmd, BOOL hidden) {
    if (hidden && !DPPlacing && DPPinnedNativeOf(self)) return;
    DPCallOriginal(DPNative_setHidden, self, hidden);
}
static void DPNative_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    if (!DPPlacing && DPPinnedNativeOf(self)) return;
    DPCallOriginal(DPNative_setFrame, self, frame);
}
static void DPNative_setFrameOrigin(NSView *self, SEL _cmd, NSPoint origin) {
    if (!DPPlacing && DPPinnedNativeOf(self)) return;
    DPCallOriginal(DPNative_setFrameOrigin, self, origin);
}
static void DPNative_setFrameSize(NSView *self, SEL _cmd, NSSize size) {
    if (!DPPlacing && DPPinnedNativeOf(self)) return;
    DPCallOriginal(DPNative_setFrameSize, self, size);
}
// Dia's layout frames its collection view to the view's bounds; around it, what Dia changed is overridden again, and a new
// count (Dia reloaded) re-places the view, inline or in the grid.
static void DPNative_layout(NSView *self, SEL _cmd) {
    DPPinnedNativeState *state = DPPinnedNativeOf(self);
    if (state) DPPinnedNativeEnforce(self, state);
    DPCallOriginal(DPNative_layout, self);
    if (!state) return;
    DPPinnedNativeEnforce(self, state);
    if (DPPinnedNativeCount(self, state.collection) != state.host.count && state.layout.onCount)
        dispatch_async(dispatch_get_main_queue(), state.layout.onCount);
}

// Dia adding it back to its toolbar: the container takes it again on a later turn.
static void DPNative_viewDidMoveToSuperview(NSView *self, SEL _cmd) {
    DPCallOriginal(DPNative_viewDidMoveToSuperview, self);
    DPPinnedNativeState *state = DPPinnedNativeOf(self);
    if (state && !DPPlacing && self.superview != state.host && state.layout.onCount) dispatch_async(dispatch_get_main_queue(), state.layout.onCount);
}

// One of Dia's views arriving in a window (a new window, or Dia rebuilt its toolbar): a container that found none looks again.
static void DPNative_viewDidMoveToWindow(NSView *self, SEL _cmd) {
    DPCallOriginal(DPNative_viewDidMoveToWindow, self);
    if (self.window && !DPPinnedNativeOf(self)) DPSidebarPinnedGeneration++;
}

void DPInstallSidebarPinned(void) {
    Class cls = objc_getClass(DPPinnedNativeClass);
    if (cls) DPHookClass(cls, @selector(viewDidMoveToWindow), (IMP)DPNative_viewDidMoveToWindow);
}

void DPInstallSidebarPinnedNative(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class cls = objc_getClass(DPPinnedNativeClass);
        DPHookClass(cls, @selector(setHidden:), (IMP)DPNative_setHidden);
        DPHookClass(cls, @selector(setFrame:), (IMP)DPNative_setFrame);
        DPHookClass(cls, @selector(setFrameOrigin:), (IMP)DPNative_setFrameOrigin);
        DPHookClass(cls, @selector(setFrameSize:), (IMP)DPNative_setFrameSize);
        DPHookClass(cls, @selector(layout), (IMP)DPNative_layout);
        DPHookClass(cls, @selector(viewDidMoveToSuperview), (IMP)DPNative_viewDidMoveToSuperview);
        DPInstallSidebarPinnedNativePopup();
    });
}
