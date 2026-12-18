#import "SidebarToolbar.h"
#import <objc/message.h>

// Dia's tab area is an ARCUI.FlippedView, a class found all over Dia (the command bar, cards, pages), so its frame writes are
// watched on that one view, not its class: the view moves to a subclass of its own class whose setFrame: tells us, as KVO does,
// and back on detach. A view something else already moved that way (KVO) is left alone; the container's layout re-shifts it.
static const char DPPrefix[] = "DPSidebarTabArea_";

static BOOL DPIsOurs(Class cls) { return cls && !strncmp(class_getName(cls), DPPrefix, sizeof DPPrefix - 1); }

static Class DPOurs(id view) {  // Ours, wherever it is under any later subclass (KVO's).
    Class cls = object_getClass(view);
    while (cls && !DPIsOurs(cls)) cls = class_getSuperclass(cls);
    return cls;
}

static void DPWatched_setFrame(NSView *self, SEL _cmd, NSRect frame) {
    struct objc_super up = {self, class_getSuperclass(DPOurs(self))};
    ((void (*)(struct objc_super *, SEL, NSRect))objc_msgSendSuper)(&up, _cmd, frame);
    DPSidebarTabAreaFramed(self);
}

static Class DPWatched_class(id self, SEL _cmd) { return class_getSuperclass(DPOurs(self)); }

static Class DPSubclassOf(Class cls) {
    NSString *name = [NSString stringWithFormat:@"%s%s", DPPrefix, class_getName(cls)];
    Class sub = objc_getClass(name.UTF8String);
    if (sub || !(sub = objc_allocateClassPair(cls, name.UTF8String, 0))) return sub;
    Method setFrame = class_getInstanceMethod(cls, @selector(setFrame:));
    class_addMethod(sub, @selector(setFrame:), (IMP)DPWatched_setFrame, method_getTypeEncoding(setFrame));
    class_addMethod(sub, @selector(class), (IMP)DPWatched_class, "#@:");
    objc_registerClassPair(sub);
    return sub;
}

void DPSidebarTabAreaWatch(NSView *tab, BOOL watch) {
    Class now = tab ? object_getClass(tab) : Nil;
    if (watch && now && !DPIsOurs(now) && now == tab.class) {
        Class sub = DPSubclassOf(now);
        if (sub) object_setClass(tab, sub);
    } else if (!watch && DPIsOurs(now)) {
        object_setClass(tab, class_getSuperclass(now));
    }
}
