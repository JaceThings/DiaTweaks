#import "Patches/HideToolbar/SitePanelData.m"
#import "Patches/HideToolbar/SitePanelTypes.m"
#import "site-panel-types.h"

@implementation DPSiteContext
+ (instancetype)contextForWindow:(NSWindow *)window { return [self new]; }
- (NSWindow *)window { return nil; }
- (id)browser { return nil; }
- (id)webContents { return nil; }
- (NSURL *)url { return [NSURL URLWithString:@"https://a.com"]; }
- (NSURL *)origin { return [NSURL URLWithString:@"https://a.com"]; }
- (BOOL)hasVideo { return NO; }
- (NSInteger)security { return 0; }
@end

static NSString *NoHeader(void) { return nil; }

static int failures;
static void check(const char *what, BOOL ok) {
    if (!ok) printf("FAIL: %s\n", what), failures++;
}

static NSArray *Titles(NSArray<DPSiteSettingRow *> *rows) { return [rows valueForKey:@"title"]; }

int main(void) {
    @autoreleasepool {
        // Without the header Dia ships (no ArcCore here), no type is known: no row, and no write can land on a wrong one.
        check("no ArcCore: nothing known", DPContentSettingType(@"AutoPictureInPicture") == -1);
        DPContentSettingsHeader = NoHeader;
        check("unknown types give no rows, not even Auto PiP", DPSiteSettingRowsFor([NSIndexSet indexSetWithIndex:29], YES, nil).count == 0);
        check("an unknown type is never written", !DPSetSiteSetting([DPSiteContext new], DPContentSettingType(@"Sound"), DPSiteSettingBlock));
        check("headers that can't be trusted give nothing", !DPContentSettingTypesIn(nil) && !DPContentSettingTypesIn(@"enum {}")
              && !DPContentSettingTypesIn(@"ArcContentSettingsType) { ArcContentSettingsTypeA = 3, ArcContentSettingsTypeB, };")
              && !DPContentSettingTypesIn(@"ArcContentSettingsType) { ArcContentSettingsTypeA, SOME_MACRO(B), };")
              && !DPContentSettingTypesIn(@"ArcContentSettingsType) { ArcContentSettingsTypeA, "));
        NSDictionary *moved = DPContentSettingTypesIn(@"ArcContentSettingsType) {\n  ArcContentSettingsTypeSound,\n  ArcContentSettingsTypeGeolocation,\n};");
        check("a reordered header moves the values with it", [moved isEqual:(@{ @"Sound" : @0, @"Geolocation" : @1 })]);
        DPContentSettingsHeader = DPTestTypesHeader;
        check("37 types in Dia 1.62's header", DPContentSettingTypesIn(DPTestTypesHeader()).count == 37);
        NSArray *plain = DPSiteSettingRowsFor([NSIndexSet indexSet], NO, nil);
        check("no changes and no video still give Automatic Picture-in-Picture", plain.count == 1 && [Titles(plain) isEqual:@[ @"Automatic Picture-in-Picture" ]]);
        NSArray *video = DPSiteSettingRowsFor([NSIndexSet indexSet], YES, nil);
        check("video gives the same one row", video.count == 1 && [Titles(video) isEqual:Titles(plain)]);
        check("Auto PiP symbol and type", [((DPSiteSettingRow *)video[0]).symbol isEqual:@"pip.fill"] && ((DPSiteSettingRow *)video[0]).type == 29);
        check("Auto PiP's Default reads Allowed", ((DPSiteSettingRow *)video[0]).fallback == DPSiteSettingAllow && [DPSiteSettingRowLabel(video[0]) isEqual:@"Allowed"]);

        NSMutableIndexSet *all = [NSMutableIndexSet indexSet];
        for (NSString *name in @[ @"Images", @"Javascript", @"Geolocation", @"MediastreamCamera", @"MediastreamMic", @"Notifications", @"Popups", @"Sound",
                                  @"ClipboardReadWrite", @"AutomaticDownloads" ])
            [all addIndex:(NSUInteger)DPContentSettingType(name)];
        NSArray *rows = DPSiteSettingRowsFor(all, NO, ^DPSiteSetting(NSInteger type) { return type == 2 ? DPSiteSettingBlock : DPSiteSettingDefault; });
        NSArray *order = @[ @"Camera", @"Microphone", @"Location", @"Notifications", @"Pop-ups", @"Sound", @"Automatic Picture-in-Picture", @"Clipboard",
                            @"Automatic Downloads", @"JavaScript", @"Images" ];
        check("rows come in the specified order", [Titles(rows) isEqual:order]);
        check("row value comes from the callback", ((DPSiteSettingRow *)rows[0]).value == DPSiteSettingBlock && ((DPSiteSettingRow *)rows[1]).value == DPSiteSettingDefault);
        NSArray *threeWay = @[ @1, @2, @3 ], *twoWay = @[ @1, @2 ];
        check("permission rows offer Allow, Block, Ask", [[rows[0] choices] isEqual:threeWay] && [[rows[1] choices] isEqual:threeWay]
              && [[rows[2] choices] isEqual:threeWay] && [[rows[3] choices] isEqual:threeWay] && [[rows[7] choices] isEqual:threeWay]);
        check("other rows offer Allow, Block", [[rows[4] choices] isEqual:twoWay] && [[rows[5] choices] isEqual:twoWay] && [[rows[6] choices] isEqual:twoWay]
              && [[rows[8] choices] isEqual:twoWay] && [[rows[9] choices] isEqual:twoWay] && [[rows[10] choices] isEqual:twoWay]);
        NSArray *symbols = [rows valueForKey:@"symbol"];
        check("symbols", [symbols isEqual:@[ @"video.fill", @"mic.fill", @"location.fill", @"bell.fill", @"macwindow.on.rectangle", @"speaker.wave.2.fill", @"pip.fill",
                                             @"doc.on.clipboard.fill", @"arrow.down.circle.fill", @"curlybraces", @"photo.fill" ]]);
        NSArray *sound = DPSiteSettingRowsFor([NSIndexSet indexSetWithIndex:13], NO, nil);
        check("unrequested types are left out, Auto PiP kept in order", [Titles(sound) isEqual:(@[ @"Sound", @"Automatic Picture-in-Picture" ])]);
        NSArray *fallbacks = [rows valueForKey:@"fallback"];
        check("Default resolves to Chromium's defaults", [fallbacks isEqual:(@[ @3, @3, @3, @3, @2, @1, @1, @3, @3, @1, @1 ])]);
        check("row labels show the effective state", [DPSiteSettingRowLabel(rows[0]) isEqual:@"Blocked"] && [DPSiteSettingRowLabel(rows[1]) isEqual:@"Ask"]
              && [DPSiteSettingRowLabel(rows[4]) isEqual:@"Blocked"] && [DPSiteSettingRowLabel(rows[6]) isEqual:@"Allowed"]);

        check("labels", [DPSiteSettingLabel(DPSiteSettingAllow) isEqual:@"Allowed"] && [DPSiteSettingLabel(DPSiteSettingBlock) isEqual:@"Blocked"]
              && [DPSiteSettingLabel(DPSiteSettingAsk) isEqual:@"Ask"] && [DPSiteSettingLabel(DPSiteSettingDefault) isEqual:@"Default"]
              && [DPSiteSettingLabel(DPSiteSettingSessionOnly) isEqual:@"This Session"]);

        NSDictionary *map = @{ @"Geolocation" : @0, @"MediastreamCamera" : @2, @"MediastreamMic" : @4, @"Notifications" : @6, @"Javascript" : @7,
                               @"Images" : @8, @"Popups" : @9, @"Sound" : @13, @"AutomaticDownloads" : @14, @"ClipboardReadWrite" : @16,
                               @"AutoPictureInPicture" : @29 };
        BOOL mapped = YES;
        for (NSString *name in map) mapped = mapped && DPContentSettingType(name) == [map[name] integerValue];
        check("name-to-type mapping", mapped);
        check("unknown name is -1", DPContentSettingType(@"Nope") == -1 && DPContentSettingType(nil) == -1);

    }
    if (failures) return 1;
    puts("PASS: site panel data checks");
    return 0;
}
