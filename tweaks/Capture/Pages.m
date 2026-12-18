#import "Capture.h"

static const NSInteger DPCapWebContentsVisible = 2;
static NSHashTable *DPCapPages;

static void DPCapPage_setVisibility(id self, SEL _cmd, NSInteger visibility) {
    if ([self respondsToSelector:@selector(nativeView)] && [self respondsToSelector:@selector(visibility)] && [self respondsToSelector:@selector(captureViewport:)])
        [DPCapPages addObject:self];
    DPCallOriginal(DPCapPage_setVisibility, self, visibility);
}

void DPCapInstallPages(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        DPCapPages = [NSHashTable weakObjectsHashTable];
        DPHook(DPDiaWebContents, @selector(setVisibility:), (IMP)DPCapPage_setVisibility);
    });
}

NSView *DPCapPageView(id page) {
    if (![page respondsToSelector:@selector(nativeView)]) return nil;
    id view = ((id (*)(id, SEL))objc_msgSend)(page, @selector(nativeView));
    return [view isKindOfClass:NSView.class] ? view : nil;
}

static BOOL DPCapShowing(id page, NSWindow *window) {
    NSView *view = DPCapPageView(page);
    if (!view || view.window != window || view.hiddenOrHasHiddenAncestor || NSIsEmptyRect(view.visibleRect)) return NO;
    return ((NSInteger (*)(id, SEL))objc_msgSend)(page, @selector(visibility)) == DPCapWebContentsVisible;
}

id DPCapPageAt(NSWindow *window, NSPoint pointInWindow) {
    if (!window) return nil;
    NSView *hit = [window.contentView.superview hitTest:pointInWindow];
    if (!hit) return nil;
    for (id page in DPCapPages)
        if (DPCapShowing(page, window) && [hit isDescendantOf:DPCapPageView(page)]) return page;
    return nil;
}

// The focused page, else the one under the mouse, else the largest one showing (a split's wider side).
id DPCapFrontPage(void) {
    NSWindow *window = NSApp.keyWindow ?: NSApp.mainWindow;
    if (!window) return nil;
    id focused = nil, largest = nil;
    CGFloat largestArea = 0;
    for (id page in DPCapPages) {
        if (!DPCapShowing(page, window)) continue;
        if ([page respondsToSelector:@selector(hasFocus)] && ((BOOL (*)(id, SEL))objc_msgSend)(page, @selector(hasFocus))) focused = page;
        NSRect visible = DPCapPageView(page).visibleRect;
        if (visible.size.width * visible.size.height > largestArea) largest = page, largestArea = visible.size.width * visible.size.height;
    }
    return focused ?: DPCapPageAt(window, window.mouseLocationOutsideOfEventStream) ?: largest;
}

static void DPCapCall(id page, SEL selector, void (^done)(NSImage *image)) {
    if (![page respondsToSelector:selector]) return done(nil);
    ((void (*)(id, SEL, void (^)(NSImage *)))objc_msgSend)(page, selector, ^(NSImage *image) {
        NSImage *result = [image isKindOfClass:NSImage.class] && image.size.width > 0 && image.size.height > 0 ? image : nil;
        if (NSThread.isMainThread) return done(result);
        dispatch_async(dispatch_get_main_queue(), ^{ done(result); });
    });
}

void DPCapCaptureViewport(id page, void (^done)(NSImage *image)) { DPCapCall(page, @selector(captureViewport:), done); }

void DPCapCaptureFullPage(id page, void (^done)(NSImage *image)) { DPCapCall(page, @selector(captureFullPage:), done); }

// Dia hands back the script's value as JSON text; a script that returns JSON.stringify(...) can come back quoted once more.
static id DPCapParse(NSString *text) {
    id value = text;
    for (int pass = 0; pass < 2 && [value isKindOfClass:NSString.class]; pass++) {
        NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
        id parsed = data ? [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingFragmentsAllowed error:nil] : nil;
        if (!parsed) break;
        value = parsed;
    }
    return value;
}

void DPCapRunJavaScript(id page, NSString *script, void (^done)(id result)) {
    SEL selector = @selector(executeJavascript:completion:);
    if (![page respondsToSelector:selector]) return done(nil);
    // The flag's meaning isn't documented, so the value decides: callers only accept the shape they asked for.
    ((void (*)(id, SEL, NSString *, void (^)(NSString *, BOOL)))objc_msgSend)(page, selector, script, ^(NSString *result, BOOL flag) {
        id value = [result isKindOfClass:NSString.class] ? DPCapParse(result) : nil;
        if (NSThread.isMainThread) return done(value);
        dispatch_async(dispatch_get_main_queue(), ^{ done(value); });
    });
}
