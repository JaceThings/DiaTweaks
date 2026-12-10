#import "CompactAddressBar.h"

@implementation DPCABWindow @end
@implementation DPCABToolbar @end

char DPCABWindowKey;
NSHashTable<NSView *> *DPCABBars;

DPCABWindow *DPCABWindowFor(NSWindow *window) {
    if (!window) return nil;
    DPCABWindow *state = DPGet(window, &DPCABWindowKey);
    if (!state) DPSet(window, &DPCABWindowKey, state = [DPCABWindow new]);
    if (!state.known) {
        state.sidebar = DPFindView(window.contentView, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaSidebarContainerRoot); });
        state.footer = DPFindView(window.contentView, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaSidebarFooter); });
        state.known = YES;
    }
    return state;
}

BOOL DPCompactEnabled(NSWindow *window) {
    DPCABWindow *state = DPCABWindowFor(window);
    return window && DPCompactAddressBar.on && !DPCompactAddressBar.unavailable && !DPHideToolbar.on
        && DPHideToolbar.progress <= 0 && state.sidebar.window == window && (!state.footer || state.footer.window == window);
}

DPCABToolbar *DPCABToolbarFor(NSView *bar) {
    DPCABToolbar *state = DPGet(bar, &DPCABToolbarKey);
    if (state && (!state.field || !state.content)) {
        DPCABDetach(state);
        if (state.content) DPSet(state.content, &DPCABToolbarKey, nil);
        DPSet(bar, &DPCABToolbarKey, nil);
        state = nil;
    }
    if (state) {
        if (state.pane != bar.superview) { DPCABDetach(state); state.pane = bar.superview; }
        return state.pane && state.field && state.content ? state : nil;
    }
    NSView *field = DPFindView(bar, ^BOOL(NSView *v) { return DPIsKind(v, DPDiaAddressField); });
    NSView *content = field.superview;
    if (!field || content.superview != bar) return nil;
    state = [DPCABToolbar new];
    state.bar = bar; state.pane = bar.superview; state.content = content; state.field = field;
    DPSet(bar, &DPCABToolbarKey, state);
    DPSet(content, &DPCABToolbarKey, state);
    [DPCABBars addObject:bar];
    return state;
}

void DPCABDetach(DPCABToolbar *state) {
    if (!state.active) return;
    DPCompactRestorePane(state.pane);
    DPCompactFieldLayout(state.field, NO);
    DPCompactRestoreLabels(state.content);
    state.active = NO;
}

void DPCABRoute(NSView *bar) {
    if (!DPCompactAddressBar.on && !DPGet(bar, &DPCABToolbarKey)) return;
    DPCABToolbar *state = DPCABToolbarFor(bar);
    if (!state || state.applying) return;
    BOOL on = DPCompactEnabled(bar.window);
    if (!on && !state.active) return;
    state.applying = YES;
    if (!on) {
        DPCABDetach(state);
        [state.bar invalidateIntrinsicContentSize];
        state.bar.needsLayout = state.content.needsLayout = state.field.needsLayout = state.pane.needsLayout = YES;
        state.applying = NO;
        return;
    }
    state.active = YES;
    DPCompactCaptureControls(state.pane, state.content);
    DPCompactPane(state.pane, bar, 32);
    DPCompactSetFrame(state.pane, state.content, NSMakeRect(0, 0, NSWidth(bar.bounds), 32));
    DPCompactNativeLayout(state.pane, state.content, state.field);
    state.applying = NO;
}
