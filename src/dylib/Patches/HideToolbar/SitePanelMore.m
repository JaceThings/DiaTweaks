#import "SitePanelLayout.h"
#import "HideToolbar.h"
#import <objc/message.h>

@interface DPSiteMoreTarget : NSObject
@property(strong) DPSiteContext *ctx;
@end

// The card's browser window is made key first, so the new tab opens there rather than in another window or profile.
void DPSiteOpen(NSWindow *window, NSString *url) {
    NSURL *target = [NSURL URLWithString:url];
    DPCloseSitePanel();
    if (!target) return;
    [window makeKeyAndOrderFront:nil];
    [NSWorkspace.sharedWorkspace openURLs:@[ target ] withApplicationAtURL:NSBundle.mainBundle.bundleURL
                            configuration:[NSWorkspaceOpenConfiguration configuration] completionHandler:nil];
}

@implementation DPSiteMoreTarget
- (void)open:(NSString *)url { DPSiteOpen(self.ctx.window, url); }
- (void)showCertificate:(id)sender {
    id web = self.ctx.webContents;
    DPCloseSitePanel();
    if ([web respondsToSelector:@selector(showCertificateDialog)]) ((void (*)(id, SEL))objc_msgSend)(web, @selector(showCertificateDialog));
}
- (void)allSettings:(id)sender {
    NSMutableCharacterSet *allowed = [NSMutableCharacterSet alphanumericCharacterSet];
    [allowed addCharactersInString:@"-._~"];
    NSString *origin = [self.ctx.origin.absoluteString stringByAddingPercentEncodingWithAllowedCharacters:allowed];
    [self open:origin ? [@"dia://settings/content/siteDetails?site=" stringByAppendingString:origin] : @"dia://settings/content"];
}
- (void)manageExtensions:(id)sender { [self open:@"dia://extensions"]; }
- (void)more:(NSButton *)sender {
    NSMenu *menu = [NSMenu new];
    for (NSArray *entry in @[ @[ @"All Site Settings…", @"allSettings:" ], @[ @"Manage Extensions…", @"manageExtensions:" ] ]) {
        NSMenuItem *item = [menu addItemWithTitle:entry[0] action:NSSelectorFromString(entry[1]) keyEquivalent:@""];
        item.target = self;
    }
    [menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(0, sender.isFlipped ? NSHeight(sender.bounds) + 4 : -4) inView:sender];
}
@end

static DPSiteMoreTarget *DPMoreTarget(DPSiteContext *ctx, NSButton *button) {
    DPSiteMoreTarget *target = [DPSiteMoreTarget new];
    target.ctx = ctx;
    DPSet(button, &DPMoreTarget, target);  // Buttons hold their target weakly.
    button.target = target;
    return target;
}

// The action row's last button, in the grid's fourth column.
NSButton *DPSitePanelMoreButton(DPSiteContext *ctx) {
    DPSiteTile *more = [[DPSiteTile alloc] initWithSymbol:@"ellipsis" label:@"More"];
    more.layer.cornerRadius = DPPanelItemRadius(ctx.window);
    more.identifier = @"DPSiteMore";
    DPMoreTarget(ctx, more);
    more.action = @selector(more:);
    return more;
}

// What Dia reported, never guessed from the scheme: nothing while unknown. A click shows the certificate, as Arc's lock did.
NSButton *DPSitePanelLockButton(DPSiteContext *ctx) {
    NSInteger security = ctx.security;
    if (security != 1 && security != 2) return nil;
    NSString *label = security == 1 ? @"Secure" : @"Not Secure";
    NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:10 weight:NSFontWeightMedium];
    NSImage *image = [NSImage imageWithSystemSymbolName:security == 1 ? @"lock" : @"lock.open" accessibilityDescription:label];
    NSButton *lock = [NSButton buttonWithImage:[image imageWithSymbolConfiguration:size] target:nil action:@selector(showCertificate:)];
    lock.bordered = NO;
    lock.imagePosition = NSImageOnly;
    lock.contentTintColor = DPPanelColor(DPPanelToneSecondary);
    lock.identifier = @"DPSiteLock";
    lock.accessibilityLabel = label;
    lock.toolTip = label;
    DPMoreTarget(ctx, lock);
    return lock;
}
