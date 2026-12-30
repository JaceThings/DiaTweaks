#import "Capture.h"

// Capture's toast, drawn like Dia's copy toast (and DiaTweaks' copy of it in Hide Toolbar): a capsule at the top middle of
// the page with a checkmark and a line of text, dropping in as it fades. Arc's capture toast added a Save button, so one with
// buttons is taller, holds longer, and waits while the mouse is over it or a share menu is open.

static const CGFloat DPCapPlainHeight = 30, DPCapActionHeight = 40, DPCapButtonHeight = 24, DPCapTopInset = 10, DPCapDrop = 8;
static const NSTimeInterval DPCapFade = 0.2, DPCapPlainHold = 1.4, DPCapActionHold = 6;

// Button.m: a capsule button, filled with the accent color when it's the main action.
@interface DPCapPillButton : NSControl
@property (nonatomic, copy) NSString *title;
@property (nonatomic) BOOL primary, hovering, pressing;
- (instancetype)initWithTitle:(NSString *)title primary:(BOOL)primary target:(id)target action:(SEL)action;
@end

// Toast.m: one toast on screen at a time, and what its buttons do.
@interface DPCapToaster : NSObject <NSSharingServicePickerDelegate>
@property (nonatomic, strong) NSPanel *panel;
@property (nonatomic, strong) NSStackView *stack, *buttons;
@property (nonatomic, strong) NSTextField *label;
@property (nonatomic, strong) NSImage *image;
@property (nonatomic, strong) NSData *png;
@property (nonatomic, strong) id page;
@property (nonatomic, strong) NSURL *saved;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) NSSharingServicePicker *picker;
@property (nonatomic) BOOL holding, dismissed;
+ (DPCapToaster *)current;
+ (void)setCurrent:(DPCapToaster *)toast;
- (void)fadeAfter:(NSTimeInterval)delay;
- (void)dismissNow;
- (void)save:(id)sender;
- (void)share:(NSView *)sender;
- (void)reveal:(id)sender;
@end
