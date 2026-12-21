#import "SidebarToolbarPinnedNative.h"
#import <objc/message.h>

// Two of PinnedExtensionsView's Swift stored properties are written in place while the view is ours: isContentHidden, a Bool, and
// renderedExtensionCountOverride, an Optional<Int> (the Int, then a tag byte: 1 is nil). Each is used only when its ivar still has
// that layout: Swift's empty type encoding (or an Objective-C one as long) and that many bytes before the next ivar (DPDiaIvar).
// A Dia that retypes either fails the check, the view isn't taken, and nothing shows instead: never a write into a neighbour.
// There's no @objc setter for the Optional; isContentHidden goes through one when Dia has it, so its didSet runs.
static const size_t DPCapSize = sizeof(NSInteger) + 1;

static uint8_t *DPContentHidden(NSView *dia) { return DPDiaIvar(dia, "isContentHidden", 1); }
static uint8_t *DPCountCap(NSView *dia) { return DPDiaIvar(dia, "renderedExtensionCountOverride", DPCapSize); }

// Checked once per class: the layout can't change while Dia runs.
BOOL DPPinnedNativeHasIvars(NSView *dia) {
    static NSMapTable<Class, NSNumber *> *checked;
    if (!dia) return NO;
    if (!checked) checked = [NSMapTable strongToStrongObjectsMapTable];
    NSNumber *ok = [checked objectForKey:object_getClass(dia)];
    if (!ok) [checked setObject:ok = @(DPContentHidden(dia) && DPCountCap(dia)) forKey:object_getClass(dia)];
    return ok.boolValue;
}

static void DPSetContentHidden(NSView *dia, uint8_t *slot, BOOL hidden) {
    if ([dia respondsToSelector:@selector(setIsContentHidden:)]) ((void (*)(id, SEL, BOOL))objc_msgSend)(dia, @selector(setIsContentHidden:), hidden);
    else *slot = hidden;
}

// Whatever Dia set since is remembered as its value for detach, then overridden: shown, and every pinned extension.
void DPPinnedNativeUncap(NSView *dia, DPPinnedNativeState *state) {
    if (!DPPinnedNativeHasIvars(dia)) return;
    uint8_t *hidden = DPContentHidden(dia), *cap = DPCountCap(dia);
    if (*hidden == 1) { state.contentHidden = YES; DPSetContentHidden(dia, hidden, NO); }
    if (cap[sizeof(NSInteger)] == 0) {
        NSInteger value = 0, none = 0;
        memcpy(&value, cap, sizeof value);
        state.overrideValue = value;
        state.overrideTag = 0;
        memcpy(cap, &none, sizeof none);
        cap[sizeof(NSInteger)] = 1;
    }
}

void DPPinnedNativeRecap(NSView *dia, DPPinnedNativeState *state) {
    if (!DPPinnedNativeHasIvars(dia)) return;
    uint8_t *hidden = DPContentHidden(dia), *cap = DPCountCap(dia);
    if (*hidden != state.contentHidden) DPSetContentHidden(dia, hidden, state.contentHidden);
    NSInteger value = state.overrideValue;
    memcpy(cap, &value, sizeof value);
    cap[sizeof(NSInteger)] = state.overrideTag;
}

// Whatever Dia set since is remembered as its value for detach, then overridden: shown, every pinned extension, our layout.
void DPPinnedNativeEnforce(NSView *dia, DPPinnedNativeState *state) {
    DPPinnedNativeUncap(dia, state);
    if (dia.hidden || dia.alphaValue < 1) {
        DPPinnedNativePlacing(YES);
        if (dia.hidden) dia.hidden = NO;
        if (dia.alphaValue < 1) dia.alphaValue = 1;
        DPPinnedNativePlacing(NO);
    }
    NSCollectionView *collection = state.collection;
    if (collection.hidden) collection.hidden = NO;
    if (collection && collection.alphaValue < 1) collection.alphaValue = 1;
    NSCollectionViewLayout *current = collection.collectionViewLayout;
    if (collection && state.layout && current != state.layout) {
        state.diaLayout = current;  // Dia's, or one it set since.
        collection.collectionViewLayout = state.layout;
    }
}

void DPPinnedNativeRelease(NSView *dia, DPPinnedNativeState *state) {
    DPPinnedNativeRecap(dia, state);
    NSCollectionView *collection = state.collection;
    if (collection && state.diaLayout && collection.collectionViewLayout == state.layout) collection.collectionViewLayout = state.diaLayout;
    collection.hidden = state.collectionHidden;
    if (collection) collection.alphaValue = state.collectionAlpha;
}
