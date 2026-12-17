#import "SidebarToolbar.h"

// Dia's own asset catalogs (the *.bundle folders in its Resources), for the colours and images our rows share with its sidebar.
NSString *DPDiaResourcesPath;
NSColor *(*DPDiaColorLoader)(NSBundle *bundle, NSString *name);

static NSBundle *DPDiaBundle(NSString *name) {
    static NSMutableDictionary<NSString *, id> *bundles;
    NSString *path = [[DPDiaResourcesPath ?: NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:name] stringByAppendingPathExtension:@"bundle"];
    if (!bundles) bundles = [NSMutableDictionary dictionary];
    if (!bundles[path]) bundles[path] = [NSBundle bundleWithPath:path] ?: NSNull.null;
    return [bundles[path] isKindOfClass:NSBundle.class] ? bundles[path] : nil;
}

// A colour from Dia's asset catalogs. It resolves against the drawing appearance, which Dia sets on the sidebar per theme.
NSColor *DPDiaColor(NSString *bundle, NSString *name, NSColor *fallback) {
    static NSMutableDictionary<NSString *, id> *colors;  // One object per name, so isEqual: keeps unchanged labels untouched.
    NSBundle *found = DPDiaBundle(bundle);
    NSString *key = [NSString stringWithFormat:@"%@|%@|%p", found.bundlePath, name, (void *)DPDiaColorLoader];
    if (!colors) colors = [NSMutableDictionary dictionary];
    if (found && !colors[key]) colors[key] = (DPDiaColorLoader ? DPDiaColorLoader(found, name) : [NSColor colorNamed:name bundle:found]) ?: NSNull.null;
    return [colors[key] isKindOfClass:NSColor.class] ? colors[key] : fallback;
}

NSImage *DPDiaImage(NSString *bundle, NSString *name) { return [DPDiaBundle(bundle) imageForResource:name]; }

// The field's fill: a resting pinned tile's as Dia drew it for this theme (else the asset it starts from), Dia's sidebar hover and press.
NSColor *DPSidebarTileColor(DPSidebarTheme *theme, BOOL hovered, BOOL pressed) {
    if (!hovered && !pressed && theme.tileFill) return theme.tileFill;
    if (hovered && !pressed && theme.tileHoverFill) return theme.tileHoverFill;  // Lighter than rest in light and dark, as Dia's.
    NSString *name = pressed ? @"TabBackgroundPressed" : hovered ? @"TabBackgroundHovered" : @"TabDockItemRestingBackground";
    return DPDiaColor(@"BoostBrowser_TabUI", name, [NSColor.labelColor colorWithAlphaComponent:pressed ? 0.14 : hovered ? 0.1 : 0.06]);
}

// A sidebar tab title's font, and Dia's tab title colours: selected for a page, unselected for the placeholder. YES if the font changed.
BOOL DPSidebarTitleStyle(NSTextField *label, DPSidebarTheme *theme, BOOL page) {
    NSFont *font = theme.titleFont ?: [NSFont systemFontOfSize:13];
    NSColor *color = DPDiaColor(@"BoostBrowser_TabUI", page ? @"TabTitleSelected" : @"TabTitleUnselected",
                                page ? NSColor.labelColor : NSColor.secondaryLabelColor);
    if (![label.textColor isEqual:color]) label.textColor = color;
    if ([label.font isEqual:font]) return NO;
    label.font = font;
    return YES;
}
