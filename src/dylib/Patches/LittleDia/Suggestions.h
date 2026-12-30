#import "LittleDia.h"

static inline void DPTrackLittleDiaHover(NSView *view) {
    NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect;
    [view addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:view userInfo:nil]];
}

@interface DPLittleDiaBackground : NSView
@property (nonatomic) NSColor *surfaceColor;
- (instancetype)initWithFrame:(NSRect)frame radius:(CGFloat)radius;
@end

@interface DPLittleDiaSuggestion : NSObject
@property (nonatomic, strong) NSURL *destinationURL;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy) NSString *inlineSuffix;
@property (nonatomic, copy) NSString *fillIntoEdit;
@property (nonatomic) BOOL isSearch;
@property (nonatomic) BOOL allowedToBeDefault;
@property (nonatomic) BOOL deletable;
@property (nonatomic, strong) id nativeMatch;
@end

@interface DPLittleDiaSuggestionsView : NSView
@property (nonatomic, copy) NSArray<DPLittleDiaSuggestion *> *items;
@property (nonatomic) NSInteger selectedIndex;
@property (nonatomic, copy) void (^onPick)(NSInteger index);
@property (nonatomic, copy) void (^onDelete)(NSInteger index);
- (CGFloat)preferredHeight;
@end

@interface DPLittleDiaSuggestionsController : NSObject
@property (nonatomic, weak) NSTextField *field;
@property (nonatomic, strong, readonly) DPLittleDiaSuggestionsView *view;
@property (nonatomic, copy, readonly) NSArray<DPLittleDiaSuggestion *> *items;
@property (nonatomic, readonly) NSInteger selectedIndex;
@property (nonatomic, copy, readonly) NSString *userInput;
@property (nonatomic, copy, readonly) NSString *inlineSuffix;
@property (nonatomic, readonly) BOOL hasInlineCompletion;
@property (nonatomic, copy) id (^browserProvider)(void);
@property (nonatomic, copy) void (^onLayoutChange)(void);
@property (nonatomic, copy) void (^onSubmitURL)(NSURL *url);

- (void)beginSession;
- (void)endSession;
- (void)textDidChange;
- (BOOL)handleCommand:(SEL)command;
- (NSURL *)resolveSubmission;
- (BOOL)deleteSelectedMatch;
- (void)pickItemAtIndex:(NSInteger)index;
@end

NSURL *DPLittleDiaSuggestionURL(NSString *raw);
NSString *DPLittleDiaInlineSuffix(NSString *typed, NSString *nativeInline, NSURL *destinationURL, NSString *fillIntoEdit);
NSArray<DPLittleDiaSuggestion *> *DPLittleDiaConvertMatches(NSArray *rawMatches, NSString *typed, BOOL suppressInline, NSUInteger limit);
