#import "CommandBarProfiles.h"
#import <objc/message.h>

NSString *const DPProfileRowNote = @"profile";
static char DPValuesKey;

static id DPMatchValue(id self, SEL _cmd) {
    id value = [DPGet(self, &DPValuesKey) objectForKey:NSStringFromSelector(_cmd)];
    return value == NSNull.null ? nil : value;
}
static BOOL DPMatchFlag(id self, SEL _cmd) { return [[DPGet(self, &DPValuesKey) objectForKey:NSStringFromSelector(_cmd)] boolValue]; }
static int32_t DPMatchRelevance(id self, SEL _cmd) { return [[DPGet(self, &DPValuesKey) objectForKey:@"relevance"] intValue]; }

// Dia's rows only take its own match class, whose getters read a Chromium match we can't fill in.
static Class DPProfileMatchClass(void) {
    static Class cls;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class base = objc_getClass(DPDiaAutocompleteMatch);
        cls = base ? objc_allocateClassPair(base, "DPProfileMatch", 0) : Nil;
        if (!cls) return;
        for (NSString *name in @[ @"destinationUrl", @"destinationUrlSpec", @"imageUrl", @"imageUrlSpec", @"contents", @"description", @"matchType", @"providerType",
                                  @"inlineAutocompleteText", @"additionalData", @"keyword", @"associatedKeyword", @"fillIntoEdit", @"fillIntoEditAdditionalText", @"transition", @"duplicates" ])
            class_addMethod(cls, NSSelectorFromString(name), (IMP)DPMatchValue, "@@:");
        for (NSString *name in @[ @"hasTabMatch", @"allowedToBeDefaultMatch", @"deletable", @"swapContentsAndDescription", @"isFromPrevious", @"isFromKeyword" ])
            class_addMethod(cls, NSSelectorFromString(name), (IMP)DPMatchFlag, "B@:");
        class_addMethod(cls, @selector(relevance), (IMP)DPMatchRelevance, "i@:");
        objc_registerClassPair(cls);
    });
    return cls;
}

// Dia shows the address after the title and drops a second row with the same one. It hides the slashes.
static id DPProfileMatch(DPProfileRow *row, NSUInteger place, int relevance) {
    id match = [DPProfileMatchClass() alloc];
    NSString *url = [DPProfileRowNote stringByPaddingToLength:DPProfileRowNote.length + place withString:@"/" startingAtIndex:0];
    DPSet(match, &DPValuesKey, @{
        @"description" : row.title, @"contents" : DPProfileRowNote, @"fillIntoEdit" : row.profile,
        @"destinationUrl" : [NSURL URLWithString:url], @"destinationUrlSpec" : url,
        @"matchType" : @"bookmark-title", @"providerType" : @"Bookmark", @"transition" : @"typed",
        @"additionalData" : @[], @"duplicates" : @[], @"relevance" : @(relevance),
    });
    return match;
}

// Dia lifts a search made before, or one for exactly what's typed, above everything else. It adds its own row for what's typed.
static BOOL DPOutranks(id match, NSString *typed) {
    if ([DPValueForKey(match, @"matchType") isEqual:@"search-history"]) return YES;
    NSString *contents = DPValueForKey(match, @"contents");
    return [DPValueForKey(match, @"providerType") isEqual:@"Search"] && [contents isKindOfClass:NSString.class] && [contents localizedCaseInsensitiveCompare:typed] == NSOrderedSame;
}

// A whole name puts its rows first, so Return switches. Part of one leaves Dia's first result where it is.
id DPProfileResult(id result, NSArray<DPProfileRow *> *rows, NSString *typed) {
    SEL make = @selector(init:perProviderMatches:);
    NSArray *combined = DPValueForKey(result, @"combinedMatches");
    NSDictionary *perProvider = DPValueForKey(result, @"perProviderMatches");
    if (!rows.count || !DPProfileMatchClass() || ![[result class] instancesRespondToSelector:make]) return result;
    if ((combined && ![combined isKindOfClass:NSArray.class]) || (perProvider && ![perProvider isKindOfClass:NSDictionary.class])) return result;
    typed = [typed stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    BOOL whole = [rows[0].profile localizedCaseInsensitiveCompare:typed] == NSOrderedSame;
    NSUInteger at = whole ? 0 : MIN(combined.count, 1);
    int relevance = at ? [DPValueForKey(combined[0], @"relevance") intValue] : 2000;
    NSMutableArray *matches = [NSMutableArray array];
    for (DPProfileRow *row in rows) [matches addObject:DPProfileMatch(row, matches.count, --relevance)];
    NSMutableArray *all = [NSMutableArray array];
    for (id match in combined)
        if (!whole || !DPOutranks(match, typed)) [all addObject:match];
    [all insertObjects:matches atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(at, matches.count)]];
    NSMutableDictionary *providers = [NSMutableDictionary dictionaryWithDictionary:perProvider ?: @{}];
    providers[@"Bookmark"] = [matches arrayByAddingObjectsFromArray:providers[@"Bookmark"] ?: @[]];
    return ((id (*)(id, SEL, id, id))objc_msgSend)([[result class] alloc], make, all, providers);
}
