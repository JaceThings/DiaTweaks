#import "StdPatch/StdPatch.h"

extern DPPatch DPCompactAddressBar, DPHideToolbar;

@interface DPCABWindow : NSObject
@property (weak) NSView *sidebar, *footer;
@property BOOL known;
@end

@interface DPCABToolbar : NSObject
@property (weak) NSView *bar, *pane, *content, *field;
@property BOOL applying, active;
@end

extern char DPCABWindowKey, DPCABToolbarKey;
extern NSHashTable<NSView *> *DPCABBars;

DPCABWindow *DPCABWindowFor(NSWindow *window);
DPCABToolbar *DPCABToolbarFor(NSView *bar);
BOOL DPCompactEnabled(NSWindow *window);
void DPCABRoute(NSView *bar);
void DPCABDetach(DPCABToolbar *state);

NSRect DPCompactOriginalFrame(NSView *view);
void DPCompactAssignFrame(NSView *view, NSRect frame);
void DPCompactSetFrame(NSView *owner, NSView *view, NSRect frame);
void DPCompactCaptureControls(NSView *owner, NSView *content);
void DPCompactPane(NSView *pane, NSView *bar, CGFloat height);
void DPCompactRestorePane(NSView *pane);

void DPCompactNativeLayout(NSView *owner, NSView *content, NSView *field);
NSSize DPCompactExtensionsLayout(NSView *owner, NSView *view, CGFloat available);
void DPCompactRestoreExtensions(NSView *view);
void DPCompactRestoreLabels(NSView *content);
void DPCompactCapsuleLayout(NSView *owner, NSView *view);
CGFloat DPCompactWidthForText(NSTextView *text, CGFloat padding, CGFloat minimum, CGFloat maximum);

void DPCompactTitle(NSView *title, BOOL on);
void DPCompactFieldLayout(NSView *field, BOOL on);
void DPInstallCompactField(void);

void DPCompactEditorLayout(NSView *box);
void DPCompactUpdateEditors(NSWindow *window);
void DPInstallCompactEditor(void);
BOOL DPCompactDismissAddress(NSWindow *window, BOOL repeated);
