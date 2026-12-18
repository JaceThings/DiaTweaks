#import "Patches/AutoUnloadTabs/AutoUnloadTabs.h"

static dispatch_source_t DPPressure;
static BOOL DPLow;

BOOL DPMemoryIsLow(void) { return DPLow && DPEffectiveOn(&DPAutoUnloadOnLowMemory); }

static void DPApplyLowMemory(DPPatch *patch) {
    if (!patch->on) {
        if (DPPressure) dispatch_source_cancel(DPPressure);
        DPPressure = nil;
        DPLow = NO;
        return;
    }
    if (DPPressure) return;
    DPPressure = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
        DISPATCH_MEMORYPRESSURE_NORMAL | DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL, dispatch_get_main_queue());
    dispatch_source_t source = DPPressure;
    dispatch_source_set_event_handler(source, ^{
        DPLow = dispatch_source_get_data(source) & (DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL);
        if (DPLow) DPAutoUnloadScan();
    });
    dispatch_resume(source);
}

static void DPInstallLowMemory(void) { DPApplyLowMemory(&DPAutoUnloadOnLowMemory); }

static NSString *DPVerifyLowMemory(DPPatch *patch) {
    if (patch->on && !DPPressure) return @"memory pressure isn't watched";
    return !patch->on && DPPressure ? @"memory pressure is still watched" : nil;
}

DP_PATCH(DPAutoUnloadOnLowMemory) {
    .key = @"autoUnloadOnLowMemory",
    .order = 88,
    .title = @"Unload Sooner When Memory Is Low",
    .detail = @"When macOS says memory is running low, unload the tab you haven’t looked at for the longest, one at a time, once it has sat for a minute, instead of waiting out the idle time.",
    .symbol = @"memorychip",
    .tint = @"systemPinkColor",
    .requires = @"autoUnloadTabs",
    .classes = DPClasses(DPDiaWebContents),
    .install = DPInstallLowMemory,
    .apply = DPApplyLowMemory,
    .verify = DPVerifyLowMemory,
};
