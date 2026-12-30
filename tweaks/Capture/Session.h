#import "Capture.h"

// A selection: a see-through window over the page that dims it and outlines what will be captured, while a local event
// monitor takes the clicks Dia would have had. Points are in the page view, top-left origin.

@interface DPCapOverlayView : NSView
@property (nonatomic) NSRect selection;
@property (nonatomic) BOOL dragging, frozen;
@property (nonatomic) CGFloat selectionRadius, backingScale;
@end

@interface DPCapSession : NSObject
@property (nonatomic, strong) id page;
@property (nonatomic, weak) NSWindow *window;
@property (nonatomic, weak) NSView *pageView;
@property (nonatomic, strong) NSPanel *panel;
@property (nonatomic, strong) DPCapOverlayView *overlay;
@property (nonatomic, strong) id monitor;
@property (nonatomic, strong) NSMutableArray *observers;
@property (nonatomic) BOOL savedMouseMoved, mouseDown, ended, hoverInFlight;
@property (nonatomic) NSPoint anchor, lastPoint, hoverAskedFor;
@property (nonatomic) NSRect hover;
@property (nonatomic) CGFloat hoverRadius;
- (BOOL)beginOn:(id)page;
- (void)end;
- (NSRect)bounds;
- (NSPoint)pointFor:(NSEvent *)event;
- (void)redraw;
@end

// Events.m
@interface DPCapSession (Events)
- (NSEvent *)handle:(NSEvent *)event;
- (void)startDragAt:(NSPoint)anchor;
@end

// Hover.m
@interface DPCapSession (Hover)
- (void)askHoverAt:(NSPoint)point;
@end

// Finish.m
@interface DPCapSession (Finish)
- (void)finish:(NSRect)selection;
@end
