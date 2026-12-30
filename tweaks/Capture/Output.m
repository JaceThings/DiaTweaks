#import "Capture.h"

// Where a capture goes: the clipboard, Downloads, or a temporary file for Share.

NSData *DPCapPNG(NSImage *image) {
    CGImageRef cg = [image CGImageForProposedRect:NULL context:nil hints:nil];
    if (!cg) return nil;
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:cg];
    // Keep the point size, so a Retina capture pastes at its on-screen size, like a macOS screenshot.
    rep.size = image.size;
    return [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

static NSString *DPCapTitle(id page) {
    NSString *title = [page respondsToSelector:@selector(title)] ? ((NSString * (*)(id, SEL)) objc_msgSend)(page, @selector(title)) : nil;
    if (![title isKindOfClass:NSString.class] || !title.length) {
        NSURL *url = [page respondsToSelector:@selector(url)] ? ((NSURL * (*)(id, SEL)) objc_msgSend)(page, @selector(url)) : nil;
        title = [url isKindOfClass:NSURL.class] ? url.host : nil;
    }
    NSMutableString *clean = [NSMutableString string];
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"/:\\\n\r\t"];
    for (NSString *part in [title ?: @"" componentsSeparatedByCharactersInSet:bad])
        if (part.length) [clean appendFormat:@"%@%@", clean.length ? @" - " : @"", part];
    NSString *trimmed = [clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    while ([trimmed hasPrefix:@"."]) trimmed = [trimmed substringFromIndex:1];
    if (trimmed.length > 80) trimmed = [[trimmed substringToIndex:80] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    return trimmed.length ? trimmed : @"Capture";
}

// "Example Domain 2026-12-18 at 14.03.22.png", in the style of a macOS screenshot.
static NSString *DPCapFileName(id page) {
    NSDateFormatter *format = [NSDateFormatter new];
    format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    format.dateFormat = @"yyyy-MM-dd 'at' HH.mm.ss";
    return [NSString stringWithFormat:@"%@ %@", DPCapTitle(page), [format stringFromDate:NSDate.date]];
}

static NSURL *DPCapUnique(NSURL *folder, NSString *name) {
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *url = [folder URLByAppendingPathComponent:[name stringByAppendingPathExtension:@"png"]];
    for (int n = 2; [files fileExistsAtPath:url.path] && n < 1000; n++)
        url = [folder URLByAppendingPathComponent:[[NSString stringWithFormat:@"%@ %d", name, n] stringByAppendingPathExtension:@"png"]];
    return url;
}

NSURL *DPCapSaveToDownloads(NSImage *image, NSData *png, id page) {
    png = png ?: DPCapPNG(image);
    NSURL *downloads = [NSFileManager.defaultManager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask].firstObject;
    if (!png || !downloads) return nil;
    NSURL *url = DPCapUnique(downloads, DPCapFileName(page));
    if (![png writeToURL:url options:NSDataWritingAtomic error:nil]) return nil;
    // Bounces the Downloads stack in the Dock, as a finished browser download does.
    [NSDistributedNotificationCenter.defaultCenter postNotificationName:@"com.apple.DownloadFileFinished" object:url.path];
    return url;
}

NSURL *DPCapTemporaryFolder(void) {
    return [[NSURL fileURLWithPath:NSTemporaryDirectory()] URLByAppendingPathComponent:@"DiaTweaks Captures" isDirectory:YES];
}

NSURL *DPCapWriteTemporary(NSData *png, id page) {
    if (!png) return nil;
    NSURL *folder = DPCapTemporaryFolder();
    [NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL *url = DPCapUnique(folder, DPCapFileName(page));
    return [png writeToURL:url options:NSDataWritingAtomic error:nil] ? url : nil;
}

void DPCapCopy(NSImage *image, NSData *png) {
    png = png ?: DPCapPNG(image);
    if (!png) return;
    NSPasteboard *pasteboard = NSPasteboard.generalPasteboard;
    [pasteboard clearContents];
    [pasteboard setData:png forType:NSPasteboardTypePNG];
    // TIFF too for older apps, but not for a long page, where it would be hundreds of megabytes.
    NSImageRep *rep = image.representations.firstObject;
    if ((double)rep.pixelsWide * rep.pixelsHigh <= 8e6) {
        NSData *tiff = image.TIFFRepresentation;
        if (tiff) [pasteboard setData:tiff forType:NSPasteboardTypeTIFF];
    }
}
