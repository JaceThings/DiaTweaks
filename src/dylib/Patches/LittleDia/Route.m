#import "LittleDia.h"
#import "Patches/HideToolbar/HideToolbar.h"
#import <Carbon/Carbon.h>

NSRect DPLittleDiaFrame(void) {
    NSArray<NSScreen *> *screens = NSScreen.screens;
    NSMutableArray<NSValue *> *screenFrames = [NSMutableArray arrayWithCapacity:screens.count];
    NSMutableArray<NSValue *> *visibleFrames = [NSMutableArray arrayWithCapacity:screens.count];
    for (NSScreen *screen in screens) {
        [screenFrames addObject:[NSValue valueWithRect:screen.frame]];
        [visibleFrames addObject:[NSValue valueWithRect:screen.visibleFrame]];
    }
    // Include visible NSPanels (such as overlay fullscreen popups) that macOS omits from NSApp.orderedWindows.
    NSMutableOrderedSet *candidates = [NSMutableOrderedSet orderedSetWithArray:NSApp.orderedWindows];
    [candidates addObjectsFromArray:NSApp.windows];
    NSMutableArray<NSValue *> *openFrames = [NSMutableArray array];
    for (NSWindow *window in candidates) {
        if (DPIsLittleDiaWindow(window) && window.visible && window.isOnActiveSpace
            && !window.miniaturized && !DPLittleDiaWindowIsPromoted(window) && !DPLittleDiaWindowIsMediaFullScreen(window)) {
            [openFrames addObject:[NSValue valueWithRect:window.frame]];
        }
    }
    return DPLittleDiaComputeFrame(screenFrames, visibleFrames, NSEvent.mouseLocation, openFrames);
}

static NSURL *DPWebURLFromString(NSString *string) {
    NSString *trimmed = [string stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length) return nil;
    NSURL *url = [NSURL URLWithString:trimmed encodingInvalidCharacters:YES];
    return DPIsWebURL(url) ? url : nil;
}

static BOOL DPIsFromSelf(NSAppleEventDescriptor *event) {
    return event && [event attributeDescriptorForKeyword:keySenderPIDAttr].int32Value == getpid();
}

static NSArray<NSURL *> *DPLittleDiaLinks(NSAppleEventDescriptor *event) {
    if (event.eventClass != kInternetEventClass || event.eventID != kAEGetURL) return nil;
    if (DPIsFromSelf(event) || (NSEvent.modifierFlags & NSEventModifierFlagOption)) return nil;
    NSAppleEventDescriptor *direct = [event paramDescriptorForKeyword:keyDirectObject];
    if (!direct) return nil;
    NSMutableArray<NSURL *> *urls = [NSMutableArray array];
    if (direct.descriptorType == typeAEList) {
        for (NSInteger i = 1, count = direct.numberOfItems; i <= count; i++) {
            NSURL *url = DPWebURLFromString([direct descriptorAtIndex:i].stringValue);
            if (!url) return nil;  // Let Dia handle a mixed event intact.
            [urls addObject:url];
        }
    } else {
        NSURL *url = DPWebURLFromString(direct.stringValue);
        if (url) [urls addObject:url];
    }
    return urls.count ? urls : nil;
}

static NSRect DPPageArea(NSWindow *window) {
    NSRect area = NSZeroRect;
    for (NSView *pane in DPFindViews(DPDiaContentPane))
        if (pane.window == window && !pane.hiddenOrHasHiddenAncestor)
            area = NSUnionRect(area, [window convertRectToScreen:[pane convertRect:pane.bounds toView:nil]]);
    return NSIsEmptyRect(area) ? window.frame : area;
}

static NSRect DPOverWindowFrame(NSWindow *source) {
    if (!source.visible) return DPLittleDiaFrame();
    // macOS keeps windows below the menu bar, which would take the margin from the bottom.
    NSRect page = DPPageArea(source), window = NSIntersectionRect(source.frame, (source.screen ?: NSScreen.mainScreen).visibleFrame);
    if (NSIsEmptyRect(window)) window = source.frame;
    if (DPTabsAtTop(source)) window.size.height = MIN(NSMaxY(window), NSMaxY(page)) - NSMinY(window);
    CGFloat width = MAX(round(NSWidth(page) * DPTabLinkWidth), 480), height = MAX(NSHeight(window) - 2 * DPTabLinkEdge, 360);
    return NSMakeRect(round(NSMidX(page) - width / 2), round(NSMidY(window) - height / 2), width, height);
}

// The stack is noted once, when the link arrives: noted again later it would find Dia in front.
static void DPOpenWhenReady(NSURL *url, NSDictionary *noted, BOOL respectRules, void (^claimed)(NSWindow *), void (^fallback)(void), int tries) {
    if (!DPLittleDia.on || (respectRules && DPLittleDiaFollowRules.on)) return fallback();
    if (DPOpenDirectLittleDia(url, DPLittleDiaFrame(), noted, claimed)) return;
    if (tries <= 0 || !DPLittleDiaStarting()) return fallback();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ DPOpenWhenReady(url, noted, respectRules, claimed, fallback, tries - 1); });
}

static NSAppleEventDescriptor *DPGetURLEvent(NSURL *url) {
    NSAppleEventDescriptor *event = [NSAppleEventDescriptor appleEventWithEventClass:kInternetEventClass eventID:kAEGetURL
                                                                    targetDescriptor:NSAppleEventDescriptor.nullDescriptor
                                                                            returnID:kAutoGenerateReturnID transactionID:kAnyTransactionID];
    [event setParamDescriptor:[NSAppleEventDescriptor descriptorWithString:url.absoluteString] forKeyword:keyDirectObject];
    return event;
}

static void DPOpenURLEvents_handle(id self, SEL _cmd, NSAppleEventDescriptor *event, NSAppleEventDescriptor *reply) {
    NSArray<NSURL *> *urls = DPLittleDia.on ? DPLittleDiaLinks(event) : nil;
    if (urls.count && DPLittleDiaFollowRules.on) DPTrackRuleLinks(urls);
    if (!urls.count || DPLittleDiaFollowRules.on) return DPCallOriginal(DPOpenURLEvents_handle, self, event, reply);
    DPLinkArrived();
    NSDictionary *noted = DPNoteStackForLink();
    NSAppleEventDescriptor *kept = urls.count == 1 ? [event copy] : nil;  // The event is the system's and is gone once this returns.
    for (NSURL *url in urls) {
        NSAppleEventDescriptor *fallback = kept ?: DPGetURLEvent(url);
        DPOpenWhenReady(url, noted, YES, nil, ^{
            DPBringBackPutAway(nil);
            DPCallOriginal(DPOpenURLEvents_handle, self, fallback, [NSAppleEventDescriptor nullDescriptor]);
        }, 40);
    }
}

// Cold-launch or direct LaunchServices URL opens can reach AppDelegate before OpenURLEventManager registers.
static void DPAppDelegate_openURLs(id self, SEL _cmd, NSApplication *app, NSArray<NSURL *> *urls) {
    if (!DPLittleDia.on || (NSEvent.modifierFlags & NSEventModifierFlagOption)
        || DPIsFromSelf(NSAppleEventManager.sharedAppleEventManager.currentAppleEvent))
        return DPCallOriginal(DPAppDelegate_openURLs, self, app, urls);
    NSMutableArray<NSURL *> *web = [NSMutableArray array], *other = [NSMutableArray array];
    for (NSURL *url in urls) [(DPIsWebURL(url) ? web : other) addObject:url];
    if (web.count && DPLittleDiaFollowRules.on && !other.count) DPTrackRuleLinks(web);
    if (!web.count || DPLittleDiaFollowRules.on) return DPCallOriginal(DPAppDelegate_openURLs, self, app, urls);
    if (other.count) DPCallOriginal(DPAppDelegate_openURLs, self, app, other);
    else DPLinkArrived();
    NSDictionary *noted = DPNoteStackForLink();
    for (NSURL *url in web) {
        DPOpenWhenReady(url, noted, YES, nil, ^{
            DPBringBackPutAway(nil);
            DPCallOriginal(DPAppDelegate_openURLs, self, app, @[ url ]);
        }, 40);
    }
}

void DPOpenLinkInLittleDiaFrom(NSURL *url, NSDictionary *noted) {
    NSDictionary *captured = noted ?: DPNoteStackForLink();
    DPOpenWhenReady(url, captured, NO, nil, ^{ DPBringBackPutAway(nil); NSBeep(); }, 40);
}

void DPOpenLinkInLittleDia(NSURL *url) {
    DPOpenLinkInLittleDiaFrom(url, nil);
}

// Handed back to Dia as a link from Dia itself, which DPIsFromSelf leaves to open as a tab.
void DPOpenTabLinkInLittleDia(NSURL *url, NSWindow *source) {
    NSRect frame = DPOverWindowFrame(source);
    __weak NSWindow *over = source.visible ? source : nil;
    void (^asTab)(void) = ^{
        [NSWorkspace.sharedWorkspace openURLs:@[ url ] withApplicationAtURL:NSBundle.mainBundle.bundleURL
                                configuration:[NSWorkspaceOpenConfiguration configuration] completionHandler:nil];
    };
    NSMutableDictionary *noted = [NSMutableDictionary dictionaryWithObject:@YES forKey:@"overWindow"];
    if (source.styleMask & NSWindowStyleMaskFullScreen) noted[@"overFullScreen"] = @YES;
    if (!DPOpenDirectLittleDia(url, frame, noted, ^(NSWindow *little) { DPPutLittleDiaOver(DPActiveLittleDiaWindow(little), over); })) asTab();
}

void DPOpenBlankLittleDia(void) {
    DPOpenWhenReady([NSURL URLWithString:@"about:blank"], DPNoteStackForLink(), NO,
                    ^(NSWindow *window) { DPEditLittleDiaAddress(window); },
                    ^{ if (DPLittleDia.on) NSBeep(); }, 40);
}

void DPInstallLittleDiaRoute(void) {
    DPHook(DPDiaOpenURLEvents, @selector(handleEvent:withReplyEvent:), (IMP)DPOpenURLEvents_handle);
    DPHook(DPDiaAppDelegate, @selector(application:openURLs:), (IMP)DPAppDelegate_openURLs);
}
