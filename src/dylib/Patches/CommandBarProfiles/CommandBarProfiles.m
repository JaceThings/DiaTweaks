#import "CommandBarProfiles.h"

static BOOL DPBrowser_autocomplete(id self, SEL _cmd, NSString *text, int cursor, BOOL prevent, BOOL fresh, id keyword, id *error, void (^completion)(id, BOOL)) {
    NSWindow *window = NSApp.keyWindow;
    NSView *bar = DPCommandBarProfiles.on && completion && text.length && ![keyword length] ? DPProfileBar(window, text) : nil;
    if (!bar) return DPCallOriginal(DPBrowser_autocomplete, self, text, cursor, prevent, fresh, keyword, error, completion);
    NSString *typed = [text copy];
    NSArray<DPProfileRow *> *rows = DPProfileRows(window, typed);
    DPSet(bar, &DPCommandBarProfiles, rows);
    if (!rows.count) return DPCallOriginal(DPBrowser_autocomplete, self, text, cursor, prevent, fresh, keyword, error, completion);
    return DPCallOriginal(DPBrowser_autocomplete, self, text, cursor, prevent, fresh, keyword, error, ^(id result, BOOL done) {
        completion(result && DPCommandBarProfiles.on ? DPProfileResult(result, rows, typed) : result, done);
    });
}

static void DPApplyCommandBarProfiles(DPPatch *patch) { DPWatchProfilePicks(patch->on); }

static void DPInstallCommandBarProfiles(void) {
    DPHook(DPDiaBrowser, @selector(autocomplete:cursorPosition:preventInlineAutocomplete:startFresh:keyword:error:completion:), (IMP)DPBrowser_autocomplete);
    DPApplyCommandBarProfiles(&DPCommandBarProfiles);
}

static NSString *DPVerifyCommandBarProfiles(DPPatch *patch) {
    if (DPWatchingProfilePicks() != patch->on) return patch->on ? @"picking a profile isn't watched for" : @"picking a profile is still watched for";
    return nil;
}

DP_PATCH(DPCommandBarProfiles) {
    .key = @"commandBarProfiles",
    .order = 85,
    .title = @"Switch Profiles from Command Bar",
    .detail = @"Type a profile’s name in the command bar to switch to it or move the current tab there.",
    .symbol = @"person.2.fill",
    .tint = @"systemRedColor",
    .section = @"Profiles",
    .classes = DPClasses(DPDiaBrowser, DPDiaAutocompleteMatch, DPDiaCommandBar, DPDiaSuggestionsTable, DPDiaSuggestionCell),
    .install = DPInstallCommandBarProfiles,
    .apply = DPApplyCommandBarProfiles,
    .verify = DPVerifyCommandBarProfiles,
};
