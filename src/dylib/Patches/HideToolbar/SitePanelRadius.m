#import "SitePanelCard.h"

// Dia's chrome draws its 12 pt hover-card corners on its own layers (cornerRadius, maskedCorners, and a shadow path for its
// shadow). The site card matches the sidebar instead: every rounded layer of the chrome gets the sidebar's radius, keeping its
// offset from the outermost (the inner hairline stays a pixel in), with continuous corners and shadow paths that follow. What
// Dia had is kept on the chrome, so DPSitePanelUnroundDia hands its window back as it was.
static char DPSavedKey;

static void DPLayersOf(CALayer *layer, CALayer *skip, NSMutableArray<CALayer *> *out, int depth) {
    if (!layer || layer == skip) return;
    [out addObject:layer];
    if (depth < 3) for (CALayer *sub in layer.sublayers) DPLayersOf(sub, skip, out, depth + 1);
}

static void DPSetShadowPath(CALayer *layer, CGFloat radius) {
    CGPathRef path = CGPathCreateWithRoundedRect(layer.bounds, MIN(radius, NSWidth(layer.bounds) / 2), MIN(radius, NSHeight(layer.bounds) / 2), NULL);
    layer.shadowPath = path;
    CGPathRelease(path);
}

void DPSitePanelRoundDia(NSView *chrome, NSView *material, CGFloat radius) {
    if (!chrome.layer) return;
    NSMapTable<CALayer *, NSArray *> *saved = DPGet(chrome, &DPSavedKey);
    if (!saved) DPSet(chrome, &DPSavedKey, saved = [NSMapTable weakToStrongObjectsMapTable]);
    NSMutableArray<CALayer *> *layers = [NSMutableArray array];
    DPLayersOf(chrome.layer, material.layer, layers, 0);
    CGFloat outer = 0;
    for (CALayer *layer in layers) {
        if (![saved objectForKey:layer])
            [saved setObject:@[ @(layer.cornerRadius), layer.cornerCurve ?: kCACornerCurveCircular, layer.shadowPath ? (__bridge id)layer.shadowPath : NSNull.null ]
                      forKey:layer];
        outer = MAX(outer, [[saved objectForKey:layer][0] doubleValue]);
    }
    for (CALayer *layer in layers) {
        NSArray *was = [saved objectForKey:layer];
        CGFloat original = [was[0] doubleValue];
        BOOL shadow = was[2] != NSNull.null;
        if (original <= 0 && !shadow && layer != chrome.layer) continue;
        CGFloat mine = layer == chrome.layer ? radius : MAX(0, radius - (outer - original));
        layer.cornerRadius = mine;
        layer.cornerCurve = kCACornerCurveContinuous;
        if (shadow) DPSetShadowPath(layer, mine);
    }
    material.wantsLayer = YES;
    material.layer.cornerRadius = radius;
    material.layer.cornerCurve = kCACornerCurveContinuous;
    material.layer.masksToBounds = YES;
}

void DPSitePanelUnroundDia(NSView *chrome) {
    NSMapTable<CALayer *, NSArray *> *saved = DPGet(chrome, &DPSavedKey);
    for (CALayer *layer in saved.keyEnumerator.allObjects) {
        NSArray *was = [saved objectForKey:layer];
        layer.cornerRadius = [was[0] doubleValue];
        layer.cornerCurve = was[1];
        if (was[2] != NSNull.null) layer.shadowPath = (__bridge CGPathRef)was[2];
    }
    if (chrome) DPSet(chrome, &DPSavedKey, nil);
}
