#import <objc/runtime.h>
#import "StdPatch/StdPatch.h"

BOOL DPTesting = YES;
NSNotificationName const DPPatchesDidChangeNotification = @"DPPatchesDidChange";
static int setPatchCalls;
static BOOL lastSetOn;
void DPSetPatch(DPPatch *patch, BOOL on, BOOL persist) {
    setPatchCalls++;
    lastSetOn = on;
    patch->on = on;
    (void)persist;
}

#import "NoSidebarOnMenuBar/NoSidebarOnMenuBar.m"

// Executable ARM64 mirror of WindowController's full screen menu bar lock (1.62.2 @ 0x1077c60b0), from the ivar load
// to the release path, with taking and letting go of the lock replaced by return values:
//   w0 = menu bar shown (0/1), x1 = controller. Returns 1 when it takes the lock, 2 when it lets go, 0 when neither.
typedef uint32_t (*DPMenuBarLockFn)(uint32_t menuBarShown, void *controller);
static const NSUInteger DPStubTbz = 5, DPStubIvarOffset = 0x800;

static void DPBuildMenuBarStub(uint32_t *buf) {
    NSUInteger n = 0;
    buf[n++] = 0xa9bf57f4;  //  0: stp  x20, x21, [sp, #-0x10]!
    buf[n++] = 0xaa0103f4;  //  1: mov  x20, x1               ; self
    buf[n++] = 0x90000008;  //  2: adrp x8, this page
    buf[n++] = 0xf9440115;  //  3: ldr  x21, [x8, #0x800]     ; the lock ivar's offset
    buf[n++] = 0xf8756a94;  //  4: ldr  x20, [x20, x21]       ; the lock held now
    buf[n++] = 0x360000c0;  //  5: tbz  w0, #0, +6 -> 11      ; menu bar hidden: release
    buf[n++] = 0xb5000114;  //  6: cbnz x20, +8 -> 14         ; already held: done
    buf[n++] = 0x52800020;  //  7: mov  w0, #1
    buf[n++] = 0x52800001;  //  8: mov  w1, #0
    buf[n++] = 0x52800020;  //  9: mov  w0, #1                ; (Dia takes the lock here)
    buf[n++] = 0x14000005;  // 10: b    +5 -> 15
    buf[n++] = 0xb4000074;  // 11: cbz  x20, +3 -> 14         ; release: nothing held
    buf[n++] = 0x52800040;  // 12: mov  w0, #2                ; (Dia lets go of the lock here)
    buf[n++] = 0x14000002;  // 13: b    +2 -> 15
    buf[n++] = 0x52800000;  // 14: mov  w0, #0                ; done
    buf[n++] = 0xa8c157f4;  // 15: ldp  x20, x21, [sp], #0x10
    buf[n++] = 0xd65f03c0;  // 16: ret
}

static int failures;

static void check(const char *what, BOOL ok) {
    if (!ok) printf("FAIL: %s\n", what), failures++;
}

int main(void) {
    @autoreleasepool {
        uint32_t patched = 0;
        uint64_t ivarOffset = 0;
        check("DPMenuBarLoadsLockIvar is NO without WindowController", !DPMenuBarLoadsLockIvar((uint64_t)(uintptr_t)&ivarOffset));

        Class controllerClass = objc_allocateClassPair(NSObject.class, DPMenuBarClass, 0);
        class_addIvar(controllerClass, DPMenuBarIvar, sizeof(void *), 3, "^v");
        objc_registerClassPair(controllerClass);
        ptrdiff_t lockOffset = ivar_getOffset(class_getInstanceVariable(controllerClass, DPMenuBarIvar));

        mach_vm_address_t page = 0;
        kern_return_t kr = mach_vm_allocate(mach_task_self(), &page, vm_page_size, VM_FLAGS_ANYWHERE);
        check("allocate executable test page", kr == KERN_SUCCESS);
        uint32_t *code = (uint32_t *)(uintptr_t)page;
        DPBuildMenuBarStub(code);
        *(int64_t *)(uintptr_t)(page + DPStubIvarOffset) = lockOffset;
        *(int64_t *)(uintptr_t)(page + DPStubIvarOffset + 8) = lockOffset + 8;
        kr = mach_vm_protect(mach_task_self(), page, vm_page_size, FALSE, VM_PROT_READ | VM_PROT_EXECUTE);
        check("protect test page RX", kr == KERN_SUCCESS);
        sys_icache_invalidate(code, vm_page_size);

        NSUInteger words = DPStubIvarOffset / 4;
        int64_t index = DPMenuBarFindIn(code, words, page, &patched, &ivarOffset);
        check("DPMenuBarFindIn finds the tbz", index == (int64_t)DPStubTbz);
        check("DPMenuBarFindIn replaces it with b to the release path", patched == 0x14000006);
        check("DPMenuBarFindIn reports where the ivar offset is loaded from", ivarOffset == page + DPStubIvarOffset);
        check("DPMenuBarLoadsLockIvar accepts the lock ivar's offset", DPMenuBarLoadsLockIvar(ivarOffset));
        check("DPMenuBarLoadsLockIvar rejects another offset", !DPMenuBarLoadsLockIvar(page + DPStubIvarOffset + 8));
        check("DPMenuBarFindIn rejects NULL text", DPMenuBarFindIn(NULL, 64, 0, &patched, &ivarOffset) < 0);
        check("DPMenuBarFindIn rejects a buffer that ends inside the pattern", DPMenuBarFindIn(code, DPStubTbz + 2, page, &patched, &ivarOffset) < 0);

        uint32_t twice[64] = {0};
        memcpy(twice, code, 17 * sizeof *code);
        memcpy(twice + 32, code, 17 * sizeof *code);
        check("DPMenuBarFindIn rejects two matches", DPMenuBarFindIn(twice, 64, 0, &patched, &ivarOffset) < 0);
        twice[32 + 2] = 0;
        check("DPMenuBarFindIn finds one match in a copy", DPMenuBarFindIn(twice, 64, 0, &patched, &ivarOffset) == (int64_t)DPStubTbz);
        twice[11] = 0xd503201f;  // nop where the release path's cbz x20 belongs
        check("DPMenuBarFindIn rejects a tbz that doesn't jump to cbz x20", DPMenuBarFindIn(twice, 64, 0, &patched, &ivarOffset) < 0);

        DPMenuBarLockFn lock = (DPMenuBarLockFn)(void *)code;
        uint8_t *controller = calloc(1, (size_t)lockOffset + 16);
        void **token = (void **)(controller + lockOffset);
        void *held = (void *)0x1;

        *token = NULL;
        check("off: menu bar shown takes the lock", lock(1, controller) == 1);
        *token = held;
        check("off: menu bar shown with the lock held does nothing", lock(1, controller) == 0);
        check("off: menu bar hidden lets go of the lock", lock(0, controller) == 2);
        *token = NULL;
        check("off: menu bar hidden with no lock does nothing", lock(0, controller) == 0);

        DPMenuBarSearched = NO;
        DPMenuBarSite = NULL;
        DPNoSidebarOnMenuBar.on = NO;
        DPInstallNoSidebarOnMenuBar();
        check("install when off doesn't search", !DPMenuBarSearched && !DPMenuBarSite);
        check("verify off before locate returns nil", DPVerifyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar) == nil);

        DPMenuBarSite = code + index;
        DPMenuBarOriginal = code[index];
        DPMenuBarPatched = patched = 0x14000006;
        DPMenuBarSearched = YES;
        DPNoSidebarOnMenuBar.on = YES;
        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
        check("on: verify succeeds", DPVerifyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar) == nil);
        check("on: only the tbz changed", code[index] == 0x14000006 && code[index - 1] == 0xf8756a94 && code[index + 1] == 0xb5000114);
        *token = NULL;
        check("on: menu bar shown doesn't take the lock", lock(1, controller) == 0);
        *token = held;
        check("on: menu bar shown lets go of a lock taken before", lock(1, controller) == 2);
        check("on: menu bar hidden still lets go of the lock", lock(0, controller) == 2);
        *token = NULL;
        check("on: menu bar hidden with no lock does nothing", lock(0, controller) == 0);
        check("on: the pattern no longer matches, so it isn't patched twice", DPMenuBarFindIn(code, words, page, &patched, &ivarOffset) < 0);

        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
        check("on: repeated apply is idempotent", code[index] == 0x14000006 && DPVerifyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar) == nil);

        DPNoSidebarOnMenuBar.on = NO;
        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
        check("off: restores the tbz", code[index] == 0x360000c0 && DPVerifyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar) == nil);
        check("off: menu bar shown takes the lock again", lock(1, controller) == 1);
        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
        check("off: repeated apply is idempotent", code[index] == 0x360000c0);

        DPNoSidebarOnMenuBar.on = YES;
        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
        check("back on: menu bar shown doesn't take the lock", lock(1, controller) == 0);
        DPNoSidebarOnMenuBar.on = NO;
        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);

        DPMenuBarSite = NULL;
        DPMenuBarSearched = YES;
        DPNoSidebarOnMenuBar.unavailable = NO;
        DPNoSidebarOnMenuBar.on = YES;
        setPatchCalls = 0;
        DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
        check("missing site marks unavailable and turns off", DPNoSidebarOnMenuBar.unavailable && !DPNoSidebarOnMenuBar.on && setPatchCalls == 1 && !lastSetOn);
        check("missing site: verify off returns nil", DPVerifyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar) == nil);

        free(controller);
        mach_vm_deallocate(mach_task_self(), page, vm_page_size);
        printf("%s\n", failures ? "FAIL" : "PASS");
        return failures ? 1 : 0;
    }
}
