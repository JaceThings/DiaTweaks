// Dia's toolbar in the page's pane, with its own back, forward and reload, for the tests that need Dia's controls to move.
@interface _TtC13NavigationBar17NavigationBarView : NSView
@end
@implementation _TtC13NavigationBar17NavigationBarView
@end
@interface _TtC13NavigationBar27NavigationBarViewController : NSViewController {
@public
    NSControl *$__lazy_storage_$_backButton, *$__lazy_storage_$_forwardButton, *$__lazy_storage_$_reloadOrStopLoadingButton;
}
@end
@implementation _TtC13NavigationBar27NavigationBarViewController
- (void)loadView { self.view = [[_TtC13NavigationBar17NavigationBarView alloc] initWithFrame:NSMakeRect(0, 0, 400, 42)]; }
@end
@interface _TtC11ContentPane15ContentPaneView : NSView
@end
@implementation _TtC11ContentPane15ContentPaneView
@end

// A pane at the window's right with a toolbar whose three controls are `size` tall.
static _TtC13NavigationBar27NavigationBarViewController *DiaBar(NSWindow *window, CGFloat size) {
    _TtC13NavigationBar27NavigationBarViewController *controller = [_TtC13NavigationBar27NavigationBarViewController new];
    NSView *pane = [[_TtC11ContentPane15ContentPaneView alloc] initWithFrame:NSMakeRect(300, 0, 500, 600)];
    NSControl *controls[3];
    for (int i = 0; i < 3; i++) [controller.view addSubview:controls[i] = [[NSControl alloc] initWithFrame:NSMakeRect(8 + 30 * i, 7, size, size)]];
    controller->$__lazy_storage_$_backButton = controls[0];
    controller->$__lazy_storage_$_forwardButton = controls[1];
    controller->$__lazy_storage_$_reloadOrStopLoadingButton = controls[2];
    [pane addSubview:controller.view];
    [window.contentView addSubview:pane];
    return controller;
}
