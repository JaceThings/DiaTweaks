#import "SitePanel.h"
#import <objc/runtime.h>

// `typedef NS_CLOSED_ENUM(NSUInteger, ArcContentSettingsType) { ArcContentSettingsTypeGeolocation, … };`, counting from 0 as
// C does. Anything else in the body (an explicit value, a macro) means it can't be trusted, so nothing is known.
NSDictionary<NSString *, NSNumber *> *DPContentSettingTypesIn(NSString *header) {
    NSRange open = [header rangeOfString:@"ArcContentSettingsType) {"];
    NSRange close = open.length ? [header rangeOfString:@"};" options:0 range:NSMakeRange(NSMaxRange(open), header.length - NSMaxRange(open))] : open;
    if (!close.length) return nil;
    NSMutableDictionary *types = [NSMutableDictionary dictionary];
    NSString *body = [header substringWithRange:NSMakeRange(NSMaxRange(open), close.location - NSMaxRange(open))];
    for (NSString *entry in [body componentsSeparatedByString:@","]) {
        NSString *name = [entry stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!name.length) continue;
        BOOL plain = ![name rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet.invertedSet].length;
        if (![name hasPrefix:@"ArcContentSettingsType"] || !plain) return nil;
        types[[name substringFromIndex:22]] = @(types.count);
    }
    return types.count ? types : nil;
}

static NSString *DPShippedHeader(void) {
    Class cls = objc_getClass(DPDiaBrowserContext);
    NSString *root = cls ? [NSBundle bundleForClass:cls].bundlePath : nil;
    NSString *path = [root stringByAppendingPathComponent:@"Headers/arc/browser/objcpp/ArcContentSettingsType.h"];
    return path ? [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL] : nil;
}
NSString *(*DPContentSettingsHeader)(void) = DPShippedHeader;

// Read once, the first time the panel asks, again only if the source changes (tests).
NSInteger DPContentSettingType(NSString *name) {
    static NSDictionary *types;
    static NSString *(*readFrom)(void);
    if (readFrom != DPContentSettingsHeader) types = DPContentSettingTypesIn((readFrom = DPContentSettingsHeader) ? readFrom() : nil);
    NSNumber *type = name ? types[name] : nil;
    return type ? type.integerValue : -1;
}
