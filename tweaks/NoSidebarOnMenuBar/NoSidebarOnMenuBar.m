#import "StdPatch/StdPatch.h"
#import <objc/runtime.h>
#import <mach/mach.h>
#import <mach/mach_vm.h>
#import <mach-o/dyld.h>
#import <mach-o/getsect.h>
#import <libkern/OSCacheControl.h>

extern DPPatch DPNoSidebarOnMenuBar;

// In full screen, WindowController takes a tab surface visibility lock while the menu bar is revealed, and a held lock
// shows the hidden sidebar or top tab bar. Its method loads the lock ivar, then `tbz w0, #0, release` skips taking it
// when the menu bar hides. Making that `tbz` a plain `b` means the menu bar never takes the lock; edge hover is untouched.
static const struct { uint32_t value, mask; } DPMenuBarPattern[] = {
    {0x90000008, 0x9f00001f},  // adrp x8, …               ; the lock ivar's offset
    {0xf9400115, 0xffc003ff},  // ldr  x21, [x8, #…]
    {0xf8756a94, 0xffffffff},  // ldr  x20, [x20, x21]     ; the lock held now
    {0x36000000, 0xfff8001f},  // tbz  w0, #0, release     ; menu bar hidden: let it go
    {0xb5000014, 0xff00001f},  // cbnz x20, done           ; menu bar shown: take it unless held
    {0x52800020, 0xffffffff},  // mov  w0, #1
    {0x52800001, 0xffffffff},  // mov  w1, #0
};
static const NSUInteger DPMenuBarPatternCount = sizeof DPMenuBarPattern / sizeof *DPMenuBarPattern, DPMenuBarBranchIndex = 3;
static const char *const DPMenuBarClass = "_TtC6Window16WindowController", *const DPMenuBarIvar = "fullscreenMenuBarTabSurfaceVisibilityLockToken";
static uint32_t *DPMenuBarSite, DPMenuBarOriginal, DPMenuBarPatched;
static BOOL DPMenuBarSearched;

static int64_t DPMenuBarSigned(uint64_t value, unsigned bits) { return (int64_t)(value << (64 - bits)) >> (64 - bits); }

// Finds the `tbz` in `text`, `words` long and running at `address`, and the `b` that replaces it. Returns its index or -1,
// and where the `adrp` + `ldr` before it load the ivar offset from.
static int64_t DPMenuBarFindIn(const uint32_t *text, NSUInteger words, uint64_t address, uint32_t *patched, uint64_t *ivarOffset) {
    int64_t found = -1;
    for (NSUInteger i = 0; text && i + DPMenuBarPatternCount <= words; i++) {
        BOOL match = YES;
        for (NSUInteger k = 0; k < DPMenuBarPatternCount && match; k++) match = (text[i + k] & DPMenuBarPattern[k].mask) == DPMenuBarPattern[k].value;
        if (!match) continue;
        if (found >= 0) return -1;
        found = (int64_t)i;
    }
    if (found < 0) return -1;
    int64_t branch = found + (int64_t)DPMenuBarBranchIndex, offset = DPMenuBarSigned((text[branch] >> 5) & 0x3fff, 14), release = branch + offset;
    if (release < 0 || release >= (int64_t)words || (text[release] & 0xff00001f) != 0xb4000014) return -1;  // cbz x20, done
    uint64_t at = address + 4 * (uint64_t)found, page = ((uint64_t)((text[found] >> 5) & 0x7ffff) << 2) | ((text[found] >> 29) & 3);
    *ivarOffset = (at & ~(uint64_t)0xfff) + ((uint64_t)DPMenuBarSigned(page, 21) << 12) + ((text[found + 1] >> 10) & 0xfff) * 8;
    *patched = 0x14000000 | (uint32_t)((uint64_t)offset & 0x3ffffff);
    return branch;
}

// True when the offset stored at `ivarOffset` is WindowController's fullscreenMenuBarTabSurfaceVisibilityLockToken's.
static BOOL DPMenuBarLoadsLockIvar(uint64_t ivarOffset) {
    Class controller = objc_getClass(DPMenuBarClass);
    Ivar ivar = controller ? class_getInstanceVariable(controller, DPMenuBarIvar) : NULL;
    return ivar && *(const int64_t *)(uintptr_t)ivarOffset == (int64_t)ivar_getOffset(ivar);
}

static uint32_t *DPMenuBarLocate(void) {
    if (DPMenuBarSearched) return DPMenuBarSite;
    DPMenuBarSearched = YES;
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const struct mach_header *image = _dyld_get_image_header(i);
        if (!image || image->filetype != MH_EXECUTE) continue;
        unsigned long size = 0;
        uint32_t *text = (uint32_t *)getsectiondata((const struct mach_header_64 *)image, "__TEXT", "__text", &size);
        uint64_t ivarOffset = 0;
        int64_t index = DPMenuBarFindIn(text, size / 4, (uint64_t)(uintptr_t)text, &DPMenuBarPatched, &ivarOffset);
        if (index < 0 || !DPMenuBarLoadsLockIvar(ivarOffset)) return NULL;
        DPMenuBarOriginal = text[index];
        return DPMenuBarSite = text + index;
    }
    return NULL;
}

static BOOL DPMenuBarWrite(uint32_t from, uint32_t to) {
    if (!DPMenuBarSite || *DPMenuBarSite != from) return NO;
    mach_vm_address_t start = (mach_vm_address_t)DPMenuBarSite & ~((mach_vm_address_t)vm_page_size - 1);
    if (mach_vm_protect(mach_task_self(), start, vm_page_size, FALSE, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) return NO;
    *DPMenuBarSite = to;
    sys_icache_invalidate(DPMenuBarSite, sizeof *DPMenuBarSite);
    if (mach_vm_protect(mach_task_self(), start, vm_page_size, FALSE, VM_PROT_READ | VM_PROT_EXECUTE) == KERN_SUCCESS) return YES;
    *DPMenuBarSite = from;
    sys_icache_invalidate(DPMenuBarSite, sizeof *DPMenuBarSite);
    mach_vm_protect(mach_task_self(), start, vm_page_size, FALSE, VM_PROT_READ | VM_PROT_EXECUTE);
    return NO;
}

static void DPApplyNoSidebarOnMenuBar(DPPatch *patch) {
    if (!patch->on) return (void)DPMenuBarWrite(DPMenuBarPatched, DPMenuBarOriginal);
    if (DPMenuBarLocate()) return (void)DPMenuBarWrite(DPMenuBarOriginal, DPMenuBarPatched);
    patch->unavailable = YES;
    DPSetPatch(patch, NO, !DPTesting);
    dispatch_async(dispatch_get_main_queue(), ^{ [NSNotificationCenter.defaultCenter postNotificationName:DPPatchesDidChangeNotification object:nil]; });
}

static void DPInstallNoSidebarOnMenuBar(void) {
    if (!DPNoSidebarOnMenuBar.on) return;
    if (DPMenuBarLocate()) return DPApplyNoSidebarOnMenuBar(&DPNoSidebarOnMenuBar);
    DPNoSidebarOnMenuBar.unavailable = YES;
    DPNoSidebarOnMenuBar.on = NO;
    NSLog(@"DiaPatches: Don't Show Sidebar with Menu Bar doesn't know this Dia's full screen code, so it stays off");
}

static NSString *DPVerifyNoSidebarOnMenuBar(DPPatch *patch) {
    if (!DPMenuBarSite) return patch->on ? @"the full screen menu bar code isn't where it was" : nil;
    if (patch->on) return *DPMenuBarSite == DPMenuBarPatched ? nil : @"the menu bar can still open the sidebar";
    return *DPMenuBarSite == DPMenuBarOriginal ? nil : @"the menu bar still can't open the sidebar";
}

DP_PATCH(DPNoSidebarOnMenuBar) {
    .key = @"noSidebarOnMenuBar",
    .order = 117,
    .title = @"Don’t Show Sidebar with Menu Bar",
    .detail = @"In full screen, keep a hidden sidebar hidden when you point at the top of the screen to see the menu bar. Pointing at the left edge still opens it. May need an update after some Dia releases.",
    .symbol = @"menubar.rectangle",
    .tint = @"systemTealColor",
    .section = @"Sidebar & Tab Bar",
    .install = DPInstallNoSidebarOnMenuBar,
    .apply = DPApplyNoSidebarOnMenuBar,
    .verify = DPVerifyNoSidebarOnMenuBar,
};
