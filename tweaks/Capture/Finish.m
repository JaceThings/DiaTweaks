#import "Session.h"

// Ending a selection: the page's viewport, cut to what was picked, then Arc's Capture menu of Copy, Save, Share and Retake.

static NSSharingServicePicker *DPCapPicker;  // Lives until the next capture, so a share still running keeps its picker.

static NSImage *DPCapCrop(NSImage *shot, NSRect selection, NSSize viewSize) {
    CGImageRef cg = [shot CGImageForProposedRect:NULL context:nil hints:nil];
    if (!cg || viewSize.width <= 0 || viewSize.height <= 0) return nil;
    CGFloat width = CGImageGetWidth(cg), height = CGImageGetHeight(cg);
    CGFloat sx = width / viewSize.width, sy = height / viewSize.height;
    CGRect pixels = CGRectIntegral(CGRectMake(selection.origin.x * sx, selection.origin.y * sy, selection.size.width * sx, selection.size.height * sy));
    pixels = CGRectIntersection(pixels, CGRectMake(0, 0, width, height));
    if (CGRectIsEmpty(pixels)) return nil;
    CGImageRef cut = CGImageCreateWithImageInRect(cg, pixels);
    if (!cut) return nil;
    NSImage *image = [[NSImage alloc] initWithCGImage:cut size:NSMakeSize(pixels.size.width / sx, pixels.size.height / sy)];
    CGImageRelease(cut);
    return image;
}

static NSMenuItem *DPCapMenuItem(NSString *title, NSString *symbol, void (^action)(void)) {
    NSMenuItem *item = DPMenuItem(title, action);
    item.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    return item;
}

@implementation DPCapSession (Finish)

- (void)finish:(NSRect)selection {
    DPCapOverlayView *overlay = self.overlay;
    selection = NSIntersectionRect(selection, self.bounds);
    if (selection.size.width < 2 || selection.size.height < 2) {
        overlay.dragging = NO;
        return [self redraw];
    }
    if (!overlay.dragging) overlay.selectionRadius = self.hoverRadius;
    overlay.frozen = YES;
    overlay.dragging = NO;
    overlay.selection = selection;
    overlay.needsDisplay = YES;
    [NSCursor.arrowCursor set];

    NSSize viewSize = self.bounds.size;
    __weak DPCapSession *weakSelf = self;
    // The viewport comes from Dia's compositor, so the overlay isn't in it, and cropping here keeps the selection exact.
    DPCapCaptureViewport(self.page, ^(NSImage *shot) {
        DPCapSession *session = weakSelf;
        if (!session || session.ended) return;
        NSImage *image = shot ? DPCapCrop(shot, selection, viewSize) : nil;
        if (image) return [session showMenuFor:image];
        NSWindow *window = session.window;
        NSView *view = session.pageView;
        [session end];
        DPCapToast(window, view, @"Couldn’t capture this page");
    });
}

- (void)showMenuFor:(NSImage *)image {
    NSData *png = DPCapPNG(image);
    id page = self.page;
    NSWindow *window = self.window;
    NSView *view = self.pageView;
    __weak DPCapSession *weakSelf = self;

    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Capture"];
    menu.autoenablesItems = NO;
    [menu addItem:DPCapMenuItem(@"Copy", @"doc.on.doc", ^{
        [weakSelf end];
        DPCapCopy(image, png);
        DPCapCopiedToast(window, view, @"Screenshot copied to clipboard", image, png, page);
    })];
    [menu addItem:DPCapMenuItem(@"Save to Downloads", @"square.and.arrow.down", ^{
        [weakSelf end];
        NSURL *url = DPCapSaveToDownloads(image, png, page);
        if (url) DPCapSavedToast(window, view, @"Saved to Downloads", url);
        else DPCapToast(window, view, @"Couldn’t save to Downloads");
    })];
    NSURL *shared = DPCapWriteTemporary(png, page);
    DPCapPicker = shared ? [[NSSharingServicePicker alloc] initWithItems:@[ shared ]] : nil;
    if (DPCapPicker.standardShareMenuItem) [menu addItem:DPCapPicker.standardShareMenuItem];
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItem:DPCapMenuItem(@"Retake", @"arrow.counterclockwise", ^{
        [weakSelf end];
        DPCapStart(page);
    })];

    NSRect selection = self.overlay.selection;
    NSPoint at = NSMakePoint(NSMinX(selection), MIN(NSMaxY(selection) + 6, NSMaxY(self.overlay.bounds) - 6));
    // Wait for this event to finish before tracking the menu, so the mouse-up that ended the drag isn't the menu's.
    dispatch_async(dispatch_get_main_queue(), ^{
        DPCapSession *session = weakSelf;
        if (!session || session.ended) return;
        if (![menu popUpMenuPositioningItem:nil atLocation:at inView:session.overlay]) return [session end];
        // A share service doesn't come back through our items, so close up once it has taken over.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weakSelf end]; });
    });
}

@end
