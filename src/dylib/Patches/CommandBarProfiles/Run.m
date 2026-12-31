#import "CommandBarProfiles.h"

// Dia's Move to Profile reads its destination from the script command, and finishes after returning.
@interface DPMoveCommand : NSScriptCommand
@property(strong) id destination;
@end

@implementation DPMoveCommand
- (NSDictionary<NSString *, id> *)evaluatedArguments { return self.destination ? @{ @"destination" : self.destination } : @{}; }
- (void)suspendExecution { CFRetain((__bridge CFTypeRef)self); }
- (void)resumeExecutionWithResult:(id)result {
    if (self.scriptErrorNumber) NSLog(@"DiaPatches: couldn't move the tab: %@", self.scriptErrorString);
    CFAutorelease((__bridge CFTypeRef)self);
}
@end

static id DPProfileFor(NSWindow *window, DPProfileRow *row) {
    NSArray *profiles = DPValueForKey(DPScriptWindow(window), @"appleScriptProfiles");
    id profile = [profiles isKindOfClass:NSArray.class] && row.index < profiles.count ? profiles[row.index] : nil;
    return [DPValueForKey(profile, @"name") isEqual:row.profile] ? profile : nil;
}

static void DPAct(NSWindow *window, DPProfileRow *row) {
    id profile = DPProfileFor(window, row);
    if (!row.moves) {
        if ([profile respondsToSelector:@selector(focus:)]) [profile performSelector:@selector(focus:) withObject:nil];
        return;
    }
    id tab = DPScriptTabInAnyProfile(DPScriptWindow(window), row.moves);
    if (!profile || ![tab respondsToSelector:@selector(moveToProfile:)]) return;
    DPMoveCommand *command = [DPMoveCommand new];
    command.destination = profile;
    [tab performSelector:@selector(moveToProfile:) withObject:command];
}

void DPRunProfileRow(NSWindow *window, NSView *bar, DPProfileRow *row) {
    DPCommandBarOverlay *overlay = DPGet(window, &DPOverlayKey);
    NSTextView *text = DPProfileBarText(bar);
    NSString *opened = overlay.inPlace ? nil : DPTabID(overlay.openedTab), *back = DPTabID(overlay.returnTab);
    if (overlay) {
        text.string = @"";  // Or Remember What You Typed would bring the profile's name back.
        DPCancelCommandBar(overlay);
    } else {
        [text doCommandBySelector:@selector(cancelOperation:)];
    }
    if (!opened) return dispatch_async(dispatch_get_main_queue(), ^{ DPAct(window, row); });
    // Closing ⌘T's bar goes back to the tab behind it, which would undo a switch made before it lands.
    CFTimeInterval start = CACurrentMediaTime();
    NSTimer *wait = [NSTimer timerWithTimeInterval:1.0 / 60 repeats:YES block:^(NSTimer *timer) {
        NSString *front = DPActiveTabID(window);
        BOOL landed = back ? [front isEqual:back] : ![front isEqual:opened];
        if (!landed && CACurrentMediaTime() - start < 0.5) return;
        [timer invalidate];
        DPAct(window, row);
    }];
    [NSRunLoop.mainRunLoop addTimer:wait forMode:NSRunLoopCommonModes];
}
