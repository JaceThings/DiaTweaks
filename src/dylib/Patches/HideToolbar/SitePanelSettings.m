#import "SitePanelLayout.h"

@interface DPSiteSettingsSection : NSView
@end
@implementation DPSiteSettingsSection
- (BOOL)isFlipped { return YES; }
@end

// The header, then the rows 2 pt apart, by frame from the top.
NSView *DPSitePanelSettings(DPSiteContext *ctx) {
    if (!ctx.origin) return nil;
    NSArray<DPSiteSettingRow *> *rows = DPSiteSettingRowsFor(DPChangedSiteSettings(ctx), ctx.hasVideo, ^DPSiteSetting(NSInteger type) {
        return DPGetSiteSetting(ctx, type);
    });
    if (!rows.count) return nil;

    DPSiteSettingsSection *section = [[DPSiteSettingsSection alloc] initWithFrame:NSZeroRect];
    [section addSubview:DPSitePanelHeader(@"Settings")];
    CGFloat y = DPPanelHeaderHeight;
    for (DPSiteSettingRow *row in rows) {
        DPSiteSettingRowView *view = [[DPSiteSettingRowView alloc] initWithContext:ctx row:row];
        view.frame = NSMakeRect(0, y, DPPanelContentWidth, DPSettingRowHeight);
        [section addSubview:view];
        y += DPSettingRowHeight + 2;
    }
    section.frame = NSMakeRect(0, 0, DPPanelContentWidth, y - 2);
    return section;
}
