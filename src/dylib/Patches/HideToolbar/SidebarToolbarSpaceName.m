#import "SidebarToolbarSpace.h"

extern DPPatch DPProfileEmoji;

static NSString *DPText(id value) { return [value isKindOfClass:NSString.class] && [value length] ? value : nil; }

// The page's own space: its tab list's space id (spaceID), or its model's id or name when Dia exposes one, else its place among
// the switcher's items counted from the active page (the one most in view), else the active space.
NSUInteger DPSpaceNameReads;

void DPSpaceNameFor(NSView *switcher, NSView *page, NSView *active, NSString *spaceID, NSString **name, NSString **icon) {
    DPSpaceNameReads++;
    NSDictionary *byID = DPSwiftValue(switcher, @"itemViews");
    if (![byID isKindOfClass:NSDictionary.class]) byID = nil;
    NSArray<NSView *> *ordered = [byID.allValues sortedArrayUsingComparator:^NSComparisonResult(NSView *a, NSView *b) {
        return [@(NSMinX(a.frame)) compare:@(NSMinX(b.frame))];
    }];
    NSView *item = nil;
    for (id candidate in byID) if (spaceID && [[candidate description] isEqualToString:spaceID]) item = byID[candidate];
    NSString *own = nil;
    NSInteger count = 0;
    for (NSView *holder = page; holder && count < 3; holder = holder.superview, count++) {
        for (NSString *key in @[@"spaceName", @"spaceTitle", @"profileName"]) own = own ?: DPText(DPSwiftValue(holder, key));
        for (NSString *key in @[@"spaceID", @"profileID"]) {
            id identifier = item ? nil : DPSwiftValue(holder, key);
            for (id candidate in byID) if (identifier && [[candidate description] isEqualToString:[identifier description]]) item = byID[candidate];
        }
    }
    NSInteger selected = NSNotFound;
    for (NSUInteger i = 0; i < ordered.count; i++) if ([DPSwiftValue(ordered[i], @"isSelected") boolValue]) { selected = (NSInteger)i; break; }
    if (!item && selected != NSNotFound) {
        NSRect here = [page convertRect:page.bounds toView:nil], there = [active convertRect:active.bounds toView:nil];
        NSInteger index = selected + (NSWidth(here) > 0 ? lround((NSMinX(here) - NSMinX(there)) / NSWidth(here)) : 0);
        item = ordered[index >= 0 && index < (NSInteger)ordered.count ? (NSUInteger)index : (NSUInteger)selected];
    }
    *name = own ?: DPText(item.accessibilityLabel);
    spaceID = nil;
    for (id key in byID) if (byID[key] == item) spaceID = [key description];
    *icon = DPProfileEmoji.on && spaceID ? DPText([DPSettingsDefaults() dictionaryForKey:@"profileEmojis"][spaceID]) : nil;
}

// Each page's tab list holds its space's palette colour for its section headers: Dia's own dynamic catalog colour
// ("#3A88C4-tritone-assistantActionColor"), the one its header indicator's title is made from. A space without a colour has
// none there, and Dia makes its title from its monochrome text colour: the indicator palette's textColor, the same for every
// space (so never stale), else the label colour.
NSColor *DPSpaceThemeColorOf(NSView *list, NSView *indicator) {
    if (!DPIsKind(list, DPDiaTabList)) return nil;
    id state = DPSwiftValue(DPSwiftValue(DPSwiftValue(list, @"viewModel"), @"stateSubject"), @"currentValue");
    if (!state) return nil;
    id color = DPSwiftValue(state, @"sectionHeaderThemeColor");
    if ([color isKindOfClass:NSColor.class]) return color;
    id palette = DPSwiftValue(DPSwiftValue(DPSwiftValue(DPSwiftValue(indicator, @"viewModel"), @"stateSubject"), @"currentValue"), @"colorPalette");
    id text = DPSwiftValue(palette, @"textColor");
    return [text isKindOfClass:NSColor.class] ? text : NSColor.labelColor;
}

// Dia's indicator title: that colour blended 40% toward black in light mode and 60% toward white in dark (as Dia blends it,
// watched live), resolved for whichever appearance draws it.
NSColor *DPSpaceTitleColorFor(NSColor *theme) {
    if (!theme) return nil;
    return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance) {
        BOOL dark = [[appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]]
                     isEqualToString:NSAppearanceNameDarkAqua];
        __block NSColor *title = nil;
        [appearance performAsCurrentDrawingAppearance:^{
            title = [theme blendedColorWithFraction:dark ? 0.6 : 0.4 ofColor:dark ? NSColor.whiteColor : NSColor.blackColor];
        }];
        return title ?: theme;
    }];
}
