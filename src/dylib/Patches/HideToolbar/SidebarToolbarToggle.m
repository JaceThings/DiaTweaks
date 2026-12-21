#import "SidebarToolbar.h"
#import "Patches/WindowControlsInSidebar/CornerGap.h"

static char DPToggleKey;
const CGFloat DPSidebarToggleGap = 10;  // After the lights, as in the window corner's row: lights 0–60, toggle at 70.

// Dia's sidebar toggle in a container's header, which the floating sidebar shows at the row's trailing end. While the floating
// sidebar holds our row it sits right after the lights, where the docked corner shows it; the stack lays it out there, so Dia
// laying the row out again keeps it. Where it was, and the spacing after the lights, come back on docking or detach.
@interface DPToggleState : NSObject
@property (nonatomic, weak) NSView *toggle, *lights;
@property (nonatomic, weak) NSStackView *stack;
@property (nonatomic) NSStackViewGravity gravity;
@property (nonatomic) NSUInteger index;
@property (nonatomic) CGFloat spacing;  // Dia's custom spacing after the lights.
@end
@implementation DPToggleState
@end

static const NSStackViewGravity DPGravities[] = {NSStackViewGravityLeading, NSStackViewGravityCenter, NSStackViewGravityTrailing};

static NSView *DPRowItem(NSStackView *row, BOOL (^match)(NSView *view), NSStackViewGravity *gravity, NSUInteger *index) {
    for (int g = 0; g < 3; g++) {
        NSArray<NSView *> *views = [row viewsInGravity:DPGravities[g]];
        for (NSUInteger i = 0; i < views.count; i++) {
            if (!match(views[i])) continue;
            if (gravity) *gravity = DPGravities[g];
            if (index) *index = i;
            return views[i];
        }
    }
    return nil;
}

// From the header's own ivar, not its label, which a localized Dia translates.
NSView *DPSidebarToggleOf(NSView *header) {
    id toggle = DPDiaObject(header, DPDiaSidebarToggleIvar);
    return [toggle isKindOfClass:NSView.class] ? toggle : nil;
}
BOOL DPSidebarIsToggle(NSView *item, NSView *toggle) { return toggle && (item == toggle || [toggle isDescendantOf:item]); }
static BOOL DPIsLights(NSView *view) { return DPIsKind(view, DPDiaTrafficLights); }

static void DPToggleRestore(NSView *container) {
    DPToggleState *state = DPGet(container, &DPToggleKey);
    if (!state) return;
    DPSet(container, &DPToggleKey, nil);
    NSStackView *row = state.stack;
    NSView *toggle = state.toggle, *lights = state.lights;
    DPSidebarLent(toggle, nil, nil);
    DPSidebarStackTry("putting the sidebar toggle back", ^{
        if (lights && [row.views containsObject:lights]) [row setCustomSpacing:state.spacing afterView:lights];
        if (toggle && DPRowItem(row, ^BOOL(NSView *v) { return v == toggle; }, NULL, NULL)) {  // Else Dia already took it.
            [row removeView:toggle];
            [row insertView:toggle atIndex:MIN(state.index, [row viewsInGravity:state.gravity].count) inGravity:state.gravity];
            row.superview.needsLayout = YES;
        }
    });
}

// move NO: only whether the toggle already sits after the lights, as ours, with nothing written.
static BOOL DPToggleLeads(NSView *container, BOOL move) {
    NSView *header = DPSubview(container, DPDiaSidebarHeader), *dia = DPSidebarToggleOf(header);
    NSStackView *row = DPHeaderRow(header);
    NSStackViewGravity at = NSStackViewGravityLeading, lightsAt = NSStackViewGravityLeading;
    NSUInteger index = 0, lightsIndex = 0;
    NSView *toggle = DPRowItem(row, ^BOOL(NSView *v) { return DPSidebarIsToggle(v, dia); }, &at, &index);
    NSView *lights = DPRowItem(row, ^BOOL(NSView *v) { return DPIsLights(v); }, &lightsAt, &lightsIndex);
    DPToggleState *state = DPGet(container, &DPToggleKey);
    BOOL stale = state && (state.toggle != toggle || state.stack != row);
    if (!toggle || !lights) {
        if (stale && move) DPToggleRestore(container);
        return !stale;  // Nothing to move.
    }
    BOOL placed = state && !stale && at == lightsAt && index == lightsIndex + 1 && [row customSpacingAfterView:lights] == DPSidebarToggleGap;
    if (placed || !move) return placed;
    if (stale) DPToggleRestore(container), state = nil;
    if (!state) {
        state = [DPToggleState new];
        state.toggle = toggle, state.lights = lights, state.stack = row, state.gravity = at, state.index = index;
        state.spacing = [row customSpacingAfterView:lights];
        DPSet(container, &DPToggleKey, state);
    }
    DPSidebarLent(toggle, nil, nil);  // Let go while we reorder it, so our own calls don't give it back.
    DPSidebarStackTry("moving the sidebar toggle", ^{
        if ([row customSpacingAfterView:lights] != DPSidebarToggleGap) [row setCustomSpacing:DPSidebarToggleGap afterView:lights];
        if (at == lightsAt && index == lightsIndex + 1) return;
        [row removeView:toggle];
        [row insertView:toggle atIndex:[[row viewsInGravity:lightsAt] indexOfObject:lights] + 1 inGravity:lightsAt];
    });
    DPSidebarLent(toggle, row, container);  // Reordered, not moved out: Dia's own calls still give it back first, at Dia's index.
    return YES;
}

// Never inside Dia's header layout, which would put it back by its order and fight us: before the turn's commit instead.
void DPSidebarToggleLead(NSView *container, BOOL lead) {
    if (!lead) return DPToggleRestore(container);
    if (!DPToggleLeads(container, NO)) DPSidebarToggleSoon(container);
}

// Outside any layout pass, so laying the row out here is the commit's own pass, early: the nav group then has the toggle's frame.
void DPSidebarToggleLeadNow(NSView *container) {
    if (!DPSidebarNavHeld(container) || !DPInFloatingSidebar(container) || !DPSidebarToolbarWants(container, NO)) return;
    if (DPToggleLeads(container, NO) || !DPToggleLeads(container, YES)) return;
    NSStackView *row = DPHeaderRow(DPSubview(container, DPDiaSidebarHeader));
    if (DPMayAdjust(row)) [row layoutSubtreeIfNeeded];
    DPSidebarNavAttach(container);
}
