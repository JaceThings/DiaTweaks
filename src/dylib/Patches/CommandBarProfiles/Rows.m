#import "CommandBarProfiles.h"

@implementation DPProfileRow
@end

static const NSStringCompareOptions DPLoose = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch;

// Dia can ask for suggestions while the window itself has the focus, so the bar is found by what's typed in it.
NSView *DPProfileBar(NSWindow *window, NSString *typed) {
    return DPFindView(window.contentView.superview, ^BOOL(NSView *view) {
        if (!DPIsKind(view, DPDiaCommandBar) || view.hiddenOrHasHiddenAncestor) return NO;
        return [DPProfileBarText(view).string hasPrefix:typed];
    });
}

NSTextView *DPProfileBarText(NSView *bar) {
    return (NSTextView *)DPFindView(bar, ^BOOL(NSView *view) { return [view isKindOfClass:NSTextView.class]; });
}

// "per" finds Personal and Client Personal. One letter would show up in nearly every search.
BOOL DPProfileNameMatches(NSString *name, NSString *typed) {
    if ([name compare:typed options:DPLoose] == NSOrderedSame) return YES;
    if (typed.length < 2) return NO;
    NSRange rest = NSMakeRange(0, name.length);
    while (rest.length) {
        NSRange found = [name rangeOfString:typed options:DPLoose range:rest];
        if (found.location == NSNotFound) return NO;
        if (!found.location || ![NSCharacterSet.alphanumericCharacterSet characterIsMember:[name characterAtIndex:found.location - 1]]) return YES;
        rest = NSMakeRange(NSMaxRange(found), name.length - NSMaxRange(found));
    }
    return NO;
}

// With ⌘T's bar the front tab is the bar's own, so the tab to move is the one behind it.
static NSString *DPTabToMove(NSWindow *window, id scriptWindow) {
    DPCommandBarOverlay *overlay = DPGet(window, &DPOverlayKey);
    id tab = overlay.openedTab && !overlay.inPlace ? overlay.returnTab : DPValueForKey(scriptWindow, @"activeTab");
    id url = DPValueForKey(tab, @"URL");
    if ([url isKindOfClass:NSString.class]) url = [NSURL URLWithString:url];
    return [url isKindOfClass:NSURL.class] && DPIsWebURL(url) ? DPTabID(tab) : nil;
}

NSArray<DPProfileRow *> *DPProfileRows(NSWindow *window, NSString *typed) {
    typed = [typed stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    id scriptWindow = typed.length ? DPScriptWindow(window) : nil;
    NSArray *profiles = DPValueForKey(scriptWindow, @"appleScriptProfiles");
    if (![profiles isKindOfClass:NSArray.class] || profiles.count < 2) return @[];
    id current = DPValueForKey(DPValueForKey(scriptWindow, @"activeProfile"), @"orderedIndex");
    NSString *tab = DPTabToMove(window, scriptWindow);
    NSMutableArray<DPProfileRow *> *switches = [NSMutableArray array], *moves = [NSMutableArray array];
    [profiles enumerateObjectsUsingBlock:^(id profile, NSUInteger i, BOOL *stop) {
        NSString *name = DPValueForKey(profile, @"name");
        if (![name isKindOfClass:NSString.class] || !DPProfileNameMatches(name, typed)) return;
        if ([DPValueForKey(profile, @"orderedIndex") isEqual:current]) return;
        for (NSString *moved in tab ? @[ @"", tab ] : @[ @"" ]) {
            DPProfileRow *row = [DPProfileRow new];
            row.title = [moved.length ? @"Move tab to " : @"Switch to " stringByAppendingString:name];
            row.profile = name;
            row.index = i;
            row.moves = moved.length ? moved : nil;
            [moved.length ? moves : switches addObject:row];
        }
    }];
    return [switches arrayByAddingObjectsFromArray:moves];
}
