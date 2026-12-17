#import "SitePanelLayout.h"

static NSString *DPVerb(DPSiteSetting value) {
    switch (value) {
        case DPSiteSettingAllow: return @"Allow";
        case DPSiteSettingBlock: return @"Block";
        case DPSiteSettingAsk: return @"Ask";
        default: return DPSiteSettingLabel(value);
    }
}

@implementation DPSiteSettingRowView (Choices)

- (void)toggle {
    DPSiteSetting now = self.row.value == DPSiteSettingDefault ? self.row.fallback : self.row.value;
    DPSiteSetting next = now == DPSiteSettingAllow ? DPSiteSettingBlock : DPSiteSettingAllow;
    if (!DPSetSiteSetting(self.context, self.row.type, next)) return;
    self.row.value = next;
    [self refresh];
}

- (NSMenu *)choiceMenu {
    NSMenu *menu = [NSMenu new];
    menu.autoenablesItems = NO;
    for (NSNumber *choice in self.row.choices) {
        NSMenuItem *item = [menu addItemWithTitle:DPVerb((DPSiteSetting)choice.integerValue) action:@selector(choose:) keyEquivalent:@""];
        item.target = self;
        item.representedObject = choice;
        item.state = choice.integerValue == self.row.value ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *reset = [menu addItemWithTitle:@"Reset" action:@selector(choose:) keyEquivalent:@""];
    reset.target = self;
    reset.representedObject = @(DPSiteSettingDefault);
    return menu;
}

- (void)choose:(NSMenuItem *)item {
    DPSiteSetting value = (DPSiteSetting)[item.representedObject integerValue];
    if (!DPSetSiteSetting(self.context, self.row.type, value)) return;
    self.row.value = value;
    [self refresh];
}
@end
