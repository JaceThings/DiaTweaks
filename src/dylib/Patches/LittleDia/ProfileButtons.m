#import "LittleDia.h"

// Profile Emoji saves each profile's emoji under this key, by space. It's read from here, not asked of that tweak,
// so neither links to the other and a Dia without Profile Emoji just shows the dots.
static NSString *const DPEmojisKey = @"profileEmojis";

NSString *DPLittleDiaProfileEmoji(NSUInteger index) {
    DPPatch *emoji = DPPatchNamed(@"profileEmoji");
    if (!emoji || !emoji->on) return nil;
    NSString *space = DPUUIDsIn([[DPSwiftValue(DPLittleDiaScriptProfile(index), @"spaceID") description] uppercaseString]).firstObject;
    NSString *saved = space ? [DPSettingsDefaults() dictionaryForKey:DPEmojisKey][space] : nil;
    return [saved isKindOfClass:NSString.class] && saved.length ? saved : nil;
}

static void DPApplyProfileButtons(DPPatch *patch) { DPRelayoutLittleDiaBars(); }

static NSString *DPVerifyProfileButtons(DPPatch *patch) {
    NSArray<NSString *> *names = DPLittleDiaProfiles();
    if (names.count < 2) return nil;
    // A profile called Dia would share its label with the Open in Dia button.
    NSString *label = [@"Open in " stringByAppendingString:[names.lastObject isEqual:@"Dia"] ? names.firstObject : names.lastObject];
    BOOL wanted = patch->on && DPLittleDia.on;
    for (NSView *bar in DPFindViews(DPDiaPopupBar)) {
        if (!DPIsLittleDiaWindow(bar.window)) continue;
        NSView *button = DPFindView(bar, ^BOOL(NSView *view) { return DPHasLabel(view, label); });
        if (wanted && !button) return @"profile buttons missing";
        if (!wanted && button) return @"profile buttons still showing";
    }
    return nil;
}

DP_PATCH(DPLittleDiaProfileButtons) {
    .key = @"littleDiaProfileButtons",
    .order = 104,
    .title = @"Profile Buttons",
    .detail = @"Puts a button for each profile in the Open in Dia button, in place of the menu beside it. Click one to open the page in that profile. "
              @"Each shows the profile’s emoji from Profile Emoji, or its dot.",
    .symbol = @"ellipsis.rectangle",
    .tint = @"systemMintColor",
    .requires = @"littleDia",
    .apply = DPApplyProfileButtons,
    .verify = DPVerifyProfileButtons,
};
