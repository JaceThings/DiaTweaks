#import "LittleDia.h"
#import "Commands/GroupTabs/GroupTabs.h"
#import <objc/message.h>

static id DPNavigation(NSWindow *window) {
    id page = DPLittleDiaPage(window);
    return [page respondsToSelector:@selector(navigationController)] ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(navigationController)) : nil;
}

void DPLittleDiaGo(NSWindow *window, SEL action) {
    id navigation = DPNavigation(window);
    if ([navigation respondsToSelector:action]) ((id (*)(id, SEL))objc_msgSend)(navigation, action);
}

NSString *DPLittleDiaURL(NSWindow *window) {
    id page = DPLittleDiaPage(window);
    NSURL *url = page ? ((id (*)(id, SEL))objc_msgSend)(page, @selector(url)) : nil;
    if (![url isKindOfClass:NSURL.class]) return @"";
    return url.absoluteString ?: @"";
}

void DPLittleDiaNavigateToURL(NSWindow *window, NSURL *url) {
    if (!url || !DPIsLittleDiaWindow(window)) return;
    id navigation = DPNavigation(window);
    if ([navigation respondsToSelector:@selector(load:initiatorOrigin:)]) {
        DPTouchLittleDiaAutoClose(window);
        ((id (*)(id, SEL, NSURL *, id))objc_msgSend)(navigation, @selector(load:initiatorOrigin:), url, nil);
    }
}
