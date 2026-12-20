// The site panel's extension grid with a stub browser: shared by its grid and pin tests.
#import "Patches/HideToolbar/SitePanelExtensions.m"
#import "Patches/HideToolbar/SitePanelExtGrid.m"
#import "Patches/HideToolbar/SitePanelExtTile.m"
#import "Patches/HideToolbar/SitePanelPin.m"

static int failures, gClosed;
#define CHECK(cond, msg) do { if (!(cond)) { printf("FAIL: %s\n", msg); failures++; } } while (0)

static int gRefreshed;
void DPCloseSitePanel(void) { gClosed++; }
void DPSidebarPinnedRefresh(NSWindow *window) { gRefreshed++; }
void DPSiteOpen(NSWindow *window, NSString *url) { DPCloseSitePanel(); }
void DPShowSitePanel(NSView *anchor) {}
void DPToggleSitePanel(NSView *anchor) { DPShowSitePanel(anchor); }

@implementation DPSiteContext
@dynamic window, browser, webContents, url, origin, hasVideo, security;
+ (instancetype)contextForWindow:(NSWindow *)window { return nil; }
@end

@interface FakeInfo : NSObject
@property NSString *name, *id;
@property BOOL enabled, hasAction;
@property id icon;
@end
@implementation FakeInfo
@end
@interface FakeExtensions : NSObject
@property NSArray *list, *order;
- (NSArray *)listExtensions;
@end
@implementation FakeExtensions
- (NSArray *)listExtensions { return self.list; }
@end
// Dia's own pinned order: read with its getter; the tweak never writes it, so a write is counted.
@interface FakeOrderedExtensions : FakeExtensions
@property int rewrites;
@end
@implementation FakeOrderedExtensions
- (NSArray *)getPinnedExtensionOrder { return self.order; }
- (void)setPinnedExtensionOrder:(NSArray *)ids { self.rewrites++; self.order = ids; }
@end
@interface FakeContext : NSObject
@property FakeExtensions *extensions;
@end
@implementation FakeContext
@end
@interface FakeBrowser : NSObject
@property FakeContext *context;
@property NSString *executed;
- (void)executeExtensionAction:(NSString *)extensionId;
@end
@implementation FakeBrowser
- (void)executeExtensionAction:(NSString *)extensionId { self.executed = extensionId; }
@end
// A browser that pins directly, as ArcBrowser does: Dia keeps the order itself.
@interface FakePinningBrowser : FakeBrowser
@property NSMutableArray<NSString *> *calls;
@end
@implementation FakePinningBrowser
- (void)pinExtension:(NSString *)extensionId {
    [self.calls addObject:[@"pin " stringByAppendingString:extensionId]];
    FakeExtensions *service = self.context.extensions;
    service.order = [(service.order ?: @[]) arrayByAddingObject:extensionId];
}
- (void)unpinExtension:(NSString *)extensionId {
    [self.calls addObject:[@"unpin " stringByAppendingString:extensionId]];
    NSMutableArray *order = [self.context.extensions.order mutableCopy];
    [order removeObject:extensionId];
    self.context.extensions.order = order;
}
@end
@interface FakeCtx : DPSiteContext
@property(strong) id fakeBrowser;
@end
@implementation FakeCtx
- (id)browser { return self.fakeBrowser; }
- (NSWindow *)window { return nil; }
@end

static FakeInfo *Info(NSString *name, NSString *identifier, BOOL enabled) {
    FakeInfo *info = [FakeInfo new];
    info.name = name; info.id = identifier; info.enabled = enabled; info.hasAction = YES;
    return info;
}

static void Collect(NSView *root, NSMutableArray *tiles) {
    for (NSView *view in root.subviews) [view isKindOfClass:DPSiteExtTile.class] ? [tiles addObject:view] : Collect(view, tiles);
}
// Every tile in the section, in the grid or its scroll view, in order.
static NSArray<DPSiteExtTile *> *Tiles(NSView *root) {
    NSMutableArray *tiles = [NSMutableArray array];
    Collect(root, tiles);
    return tiles;
}

// Five extensions, the second disabled; a context on that browser.
static FakeBrowser *Browser(void) {
    FakeBrowser *browser = [FakeBrowser new];
    browser.context = [FakeContext new];
    browser.context.extensions = [FakeExtensions new];
    browser.context.extensions.list = @[ Info(@"One", @"aaa", YES), Info(@"Two", @"bbb", NO), Info(@"Three", @"ccc", YES), Info(@"Four", @"ddd", YES), Info(@"Five", @"eee", YES) ];
    return browser;
}
