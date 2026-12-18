#import "SitePanel.h"
#import <objc/message.h>

static id DPSiteBrowserContext(DPSiteContext *ctx) {
    id context = [ctx.browser respondsToSelector:@selector(context)] ? [ctx.browser performSelector:@selector(context)] : nil;
    return ctx.origin ? context : nil;
}

DPSiteSetting DPGetSiteSetting(DPSiteContext *ctx, NSInteger type) {
    id context = DPSiteBrowserContext(ctx);
    SEL sel = @selector(getContentSettingForOrigin:withContentSettingType:);
    if (![context respondsToSelector:sel]) return DPSiteSettingDefault;
    id info = ((id (*)(id, SEL, NSURL *, NSUInteger))objc_msgSend)(context, sel, ctx.origin, (NSUInteger)type);
    id value = [info respondsToSelector:@selector(siteSetting)] ? DPValueForKey(info, @"siteSetting") : nil;
    return [value respondsToSelector:@selector(integerValue)] ? (DPSiteSetting)[value integerValue] : DPSiteSettingDefault;
}

BOOL DPSetSiteSetting(DPSiteContext *ctx, NSInteger type, DPSiteSetting value) {
    id context = DPSiteBrowserContext(ctx);
    SEL sel = @selector(setContentSettingsForOrigin:withContentSettingTypes:withSiteSetting:);
    if (type < 0 || ![context respondsToSelector:sel]) return NO;
    ((void (*)(id, SEL, NSURL *, NSIndexSet *, NSInteger))objc_msgSend)(context, sel, ctx.origin, [NSIndexSet indexSetWithIndex:(NSUInteger)type], value);
    return YES;
}

NSIndexSet *DPChangedSiteSettings(DPSiteContext *ctx) {
    NSMutableIndexSet *changed = [NSMutableIndexSet indexSet];
    id context = DPSiteBrowserContext(ctx);
    SEL sel = @selector(getChangedContentSettingsForOrigin:);
    if (![context respondsToSelector:sel]) return changed;
    NSArray *infos = ((id (*)(id, SEL, NSURL *))objc_msgSend)(context, sel, ctx.origin);
    for (id info in [infos isKindOfClass:NSArray.class] ? infos : @[]) {
        id type = DPValueForKey(info, @"contentSettingsType"), setting = DPValueForKey(info, @"siteSetting");
        if ([type respondsToSelector:@selector(integerValue)] && [type integerValue] >= 0 && [setting integerValue] != DPSiteSettingDefault)
            [changed addIndex:(NSUInteger)[type integerValue]];
    }
    return changed;
}

@implementation DPSiteSettingRow
@end

NSArray<DPSiteSettingRow *> *DPSiteSettingRowsFor(NSIndexSet *changed, BOOL hasVideo, DPSiteSetting (^value)(NSInteger type)) {
    // `fallback` is Chromium's built-in default for the type: what a Default value means, since Dia can't be asked.
    static const struct { NSString *name, *title, *symbol; BOOL asks, always; DPSiteSetting fallback; } table[] = {
        { @"MediastreamCamera", @"Camera", @"video.fill", YES, NO, DPSiteSettingAsk },
        { @"MediastreamMic", @"Microphone", @"mic.fill", YES, NO, DPSiteSettingAsk },
        { @"Geolocation", @"Location", @"location.fill", YES, NO, DPSiteSettingAsk },
        { @"Notifications", @"Notifications", @"bell.fill", YES, NO, DPSiteSettingAsk },
        { @"Popups", @"Pop-ups", @"macwindow.on.rectangle", NO, NO, DPSiteSettingBlock },
        { @"Sound", @"Sound", @"speaker.wave.2.fill", NO, NO, DPSiteSettingAllow },
        { @"AutoPictureInPicture", @"Automatic Picture-in-Picture", @"pip.fill", NO, YES, DPSiteSettingAllow },
        { @"ClipboardReadWrite", @"Clipboard", @"doc.on.clipboard.fill", YES, NO, DPSiteSettingAsk },
        { @"AutomaticDownloads", @"Automatic Downloads", @"arrow.down.circle.fill", NO, NO, DPSiteSettingAsk },
        { @"Javascript", @"JavaScript", @"curlybraces", NO, NO, DPSiteSettingAllow }, { @"Images", @"Images", @"photo.fill", NO, NO, DPSiteSettingAllow },
    };
    NSMutableArray *rows = [NSMutableArray array];
    for (size_t i = 0; i < sizeof table / sizeof *table; i++) {
        NSInteger type = DPContentSettingType(table[i].name);
        if (type < 0 || (![changed containsIndex:(NSUInteger)type] && !table[i].always)) continue;  // Unknown: no row to act on.
        DPSiteSettingRow *row = [DPSiteSettingRow new];
        row.type = type;
        row.title = table[i].title;
        row.symbol = table[i].symbol;
        row.value = value ? value(type) : DPSiteSettingDefault;
        row.fallback = table[i].fallback;
        row.choices = table[i].asks ? @[ @(DPSiteSettingAllow), @(DPSiteSettingBlock), @(DPSiteSettingAsk) ]
                                    : @[ @(DPSiteSettingAllow), @(DPSiteSettingBlock) ];
        [rows addObject:row];
    }
    return rows;
}

NSString *DPSiteSettingRowLabel(DPSiteSettingRow *row) {
    return DPSiteSettingLabel(row.value == DPSiteSettingDefault ? row.fallback : row.value);
}

NSString *DPSiteSettingLabel(DPSiteSetting value) {
    switch (value) {
        case DPSiteSettingAllow: return @"Allowed";
        case DPSiteSettingBlock: return @"Blocked";
        case DPSiteSettingAsk: return @"Ask";
        case DPSiteSettingSessionOnly: return @"This Session";
        default: return @"Default";
    }
}
