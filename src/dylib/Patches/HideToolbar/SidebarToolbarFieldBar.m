#import "SidebarToolbar.h"

// A command bar's own event monitors see a click before the field does, and may shut the bar on the way in, so the field needs
// what was up before the click. That's read as the pointer comes over the field, and a turn after each key while it's there,
// since keys (⌘L, Escape, Return) are what open and close a bar under a pointer that stays put. Nothing polls.
@implementation DPSidebarBarWatch {
    id _monitor;
    __weak NSWindow *_window;
    BOOL _pending;
}

- (void)forget { _seenOpen = NO; }

- (void)check {
    _pending = NO;
    _seenOpen = _window && DPSidebarOpenCommandBar(_window);
}

// A turn later, and again once a bar that animates in has had time to arrive.
- (void)checkSoon {
    if (_pending || !_window) return;
    _pending = YES;
    __weak DPSidebarBarWatch *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf check]; });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DPSidebarBarWatch *strong = weakSelf;
        if (strong && !strong->_pending) [strong check];
    });
}

- (void)watch:(NSWindow *)window {
    _window = window;
    if (window && !_monitor) {
        __weak DPSidebarBarWatch *weakSelf = self;
        NSEventMask keys = NSEventMaskKeyDown | NSEventMaskKeyUp;
        _monitor = [NSEvent addLocalMonitorForEventsMatchingMask:keys handler:^NSEvent *(NSEvent *event) {
            [weakSelf checkSoon];
            return event;
        }];
    } else if (!window && _monitor) {
        [NSEvent removeMonitor:_monitor];
        _monitor = nil;
    }
    [self check];
}

- (void)dealloc { if (_monitor) [NSEvent removeMonitor:_monitor]; }
@end
