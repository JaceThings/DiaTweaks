// The Settings section end to end: the real rows, labels and row views, with a browser that has no site settings changed.
#import <AppKit/AppKit.h>
#import "Patches/HideToolbar/SitePanelLayout.h"
#import "site-panel-types.h"

NSColor *DPSitePanelThemeColor(NSWindow *window) { return NSColor.brownColor; }

static NSURL *gOrigin;
static BOOL gVideo;
@implementation DPSiteContext
+ (instancetype)contextForWindow:(NSWindow *)window { return [self new]; }
- (NSWindow *)window { return nil; }
- (id)browser { return nil; }
- (id)webContents { return nil; }
- (NSURL *)url { return gOrigin; }
- (NSURL *)origin { return gOrigin; }
- (BOOL)hasVideo { return gVideo; }
- (NSInteger)security { return 1; }
@end

static int failures;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static void Rows(NSView *view, NSMutableArray *rows) {
    if ([view isKindOfClass:DPSiteSettingRowView.class]) [rows addObject:view];
    for (NSView *sub in view.subviews) Rows(sub, rows);
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        DPContentSettingsHeader = DPTestTypesHeader;  // What ArcCore ships, which a test process has no ArcCore for.
        DPSiteContext *ctx = [DPSiteContext new];
        gOrigin = [NSURL URLWithString:@"https://github.com"];
        NSView *section = DPSitePanelSettings(ctx);
        CHECK(section != nil, "the section shows on a site without video");
        NSMutableArray<DPSiteSettingRowView *> *rows = [NSMutableArray array];
        Rows(section, rows);
        CHECK(rows.count == 1 && [rows[0].row.title isEqualToString:@"Automatic Picture-in-Picture"], "with only Automatic Picture-in-Picture");
        CHECK([rows[0].subtitle.stringValue isEqualToString:@"Enabled"], "its Default reads as Chromium's default, on");
        CHECK([rows[0].accessibilityLabel isEqualToString:@"Automatic Picture-in-Picture, Enabled"], "and says so to VoiceOver");
        [section layoutSubtreeIfNeeded];
        NSRect circle = [section convertRect:rows[0].circle.frame fromView:rows[0]];
        CHECK(fabs(NSWidth(circle) - 26) < 0.5 && fabs(NSHeight(circle) - 26) < 0.5, "a 26pt icon circle");
        CHECK(CGColorEqualToColor(rows[0].circle.layer.backgroundColor, NSColor.brownColor.CGColor), "filled with the theme colour");
        CHECK(rows[0].titleLabel.font.pointSize == 13 && rows[0].subtitle.font.pointSize == 11, "13pt title, 11pt subtitle");
        CHECK(rows[0].titleLabel.lineBreakMode == NSLineBreakByTruncatingTail, "the title truncates with an ellipsis");
        NSRect frame = [section convertRect:rows[0].bounds fromView:rows[0]];
        CHECK(fabs(NSMinX(frame)) < 0.5 && fabs(NSWidth(frame) - 216) < 0.5, "the row spans the content width");
        CHECK(fabs(NSMinX(circle) - 6) < 0.5, "the icon sits 6pt into the row, 14pt from the card like the header's text");
        NSRect title = [section convertRect:rows[0].titleLabel.bounds fromView:rows[0].titleLabel];
        CHECK(NSMaxX(title) <= 216.5, "the title stays inside the row");

        gVideo = YES;
        Rows(DPSitePanelSettings(ctx), rows = [NSMutableArray array]);
        CHECK(rows.count == 1, "video adds no second row");

        gOrigin = nil;
        CHECK(DPSitePanelSettings(ctx) == nil, "no origin (a new tab) hides the section");
    }
    if (failures) return 1;
    puts("site-panel-section: ok");
    return 0;
}
