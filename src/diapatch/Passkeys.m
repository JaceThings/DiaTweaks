#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <poll.h>
#import <pthread.h>
#import <stdatomic.h>
#import <sys/file.h>
#import <sys/wait.h>
#import "LaunchServices.h"
#import "Passkeys.h"
#import "Disclaim.h"

static const int kSheetWidth = 480, kSheetHeight = 300;
static const uint32_t kMaxMessageLength = 1024 * 1024;
static const NSUInteger kMaxHelperMessageLength = 16 * 1024 * 1024;

typedef NS_ENUM(NSUInteger, DPTLSStatus) {
    DPTLSStatusVerified = 0,
    DPTLSStatusCertError,
    DPTLSStatusTransportError,
};

static NSString *unbracketedHost(NSString *host) {
    if ([host hasPrefix:@"["] && [host hasSuffix:@"]"]) return [host substringWithRange:NSMakeRange(1, host.length - 2)];
    return host;
}

static BOOL matchesTLSOrigin(NSURLComponents *origin, NSString *host, NSInteger port) {
    return host.length && origin.host.length && port == (origin.port ?: @443).integerValue
        && [unbracketedHost(origin.host) caseInsensitiveCompare:unbracketedHost(host)] == NSOrderedSame;
}

static DPTLSStatus transportStatus(NSError *error) {
    if ([error.domain isEqualToString:NSURLErrorDomain]) {
        switch (error.code) {
            case NSURLErrorServerCertificateHasBadDate:
            case NSURLErrorServerCertificateUntrusted:
            case NSURLErrorServerCertificateHasUnknownRoot:
            case NSURLErrorServerCertificateNotYetValid:
                return DPTLSStatusCertError;
        }
    }
    return DPTLSStatusTransportError;
}

@interface DPTLSProbe : NSObject <NSURLSessionDelegate, NSURLSessionTaskDelegate>
@property (nonatomic, copy) NSURLComponents *origin;
@property (nonatomic) DPTLSStatus status;
@property (nonatomic) BOOL sawChallenge;
@property (nonatomic, strong) dispatch_semaphore_t done;
@end

@implementation DPTLSProbe
- (void)URLSession:(NSURLSession *)session
              task:(NSURLSessionTask *)task
didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge
 completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler {
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust]) {
        self.sawChallenge = YES;
        NSURLProtectionSpace *space = challenge.protectionSpace;
        SecTrustRef trust = space.serverTrust;
        BOOL verified = matchesTLSOrigin(self.origin, space.host, space.port) && trust && SecTrustEvaluateWithError(trust, NULL);
        self.status = verified ? DPTLSStatusVerified : DPTLSStatusCertError;
    }
    completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge, nil);
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (!self.sawChallenge) self.status = transportStatus(error);
    dispatch_semaphore_signal(self.done);
}
@end

static DPTLSStatus verifyOriginTLS(NSString *origin) {
    NSURLComponents *parts = [origin isKindOfClass:NSString.class] ? [NSURLComponents componentsWithString:origin] : nil;
    if (![parts.scheme.lowercaseString isEqualToString:@"https"] || !parts.host.length) return DPTLSStatusTransportError;
    NSURL *url = [NSURL URLWithString:[origin stringByAppendingString:@"/"]];
    if (!url) return DPTLSStatusTransportError;

    DPTLSProbe *probe = [DPTLSProbe new];
    probe.origin = parts;
    probe.status = DPTLSStatusTransportError;
    probe.done = dispatch_semaphore_create(0);

    NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.timeoutIntervalForRequest = 5;
    cfg.timeoutIntervalForResource = 5;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg delegate:probe delegateQueue:nil];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"HEAD";
    [[session dataTaskWithRequest:req] resume];
    long timedOut = dispatch_semaphore_wait(probe.done, dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC));
    [session invalidateAndCancel];
    return timedOut ? DPTLSStatusTransportError : probe.status;
}

static FILE *gFromHelper, *gToHelper;
static pthread_mutex_t gHelperLock = PTHREAD_MUTEX_INITIALIZER;
static _Atomic pid_t gHelper;
static _Atomic int gCancelled;

static NSDictionary *asDictionary(id value) { return [value isKindOfClass:NSDictionary.class] ? value : nil; }
static NSArray *asArray(id value) { return [value isKindOfClass:NSArray.class] ? value : nil; }
static NSString *asString(id value) { return [value isKindOfClass:NSString.class] ? value : nil; }

static NSDictionary *readFromHelper(void) {
    if (!gFromHelper) return nil;
    NSMutableData *data = [NSMutableData data];
    char chunk[16 * 1024];
    size_t used = 0;
    for (;;) {
        int c = getc_unlocked(gFromHelper);
        if (c == EOF) {
            if (!ferror(gFromHelper) || errno != EINTR) return nil;
            clearerr(gFromHelper);
            continue;
        }
        if (c) chunk[used++] = (char)c;
        if (c && used < sizeof chunk) continue;
        if (data.length + used > kMaxHelperMessageLength) return nil;
        [data appendBytes:chunk length:used];
        used = 0;
        if (!c) break;
    }
    return asDictionary([NSJSONSerialization JSONObjectWithData:data options:0 error:nil]);
}

static NSMutableData *gPartialFrame;
static char gChunk[16384];
static size_t gOffset, gLength;
static BOOL gHelperClosed;

static NSTimeInterval now(void) {
    return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9;
}

static NSDictionary *readFromHelperTimed(int timeoutMs) {
    int fd = fileno(gFromHelper);
    if (fd < 0) return readFromHelper();
    NSTimeInterval deadline = now() + timeoutMs / 1000.0;
    if (!gPartialFrame) gPartialFrame = [NSMutableData data];
    while (!gHelperClosed) {
        if (gOffset == gLength) {
            double remaining = deadline - now();
            if (remaining <= 0) return nil;
            struct pollfd pipe = { .fd = fd, .events = POLLIN };
            int ready = poll(&pipe, 1, (int)ceil(remaining * 1000));
            if (!ready) return nil;
            ssize_t count = ready < 0 ? -1 : read(fd, gChunk, sizeof gChunk);
            if (count < 0 && errno == EINTR) continue;
            if (count <= 0) {
                gHelperClosed = YES;
                return nil;
            }
            gOffset = 0;
            gLength = (size_t)count;
        }
        const char *start = gChunk + gOffset;
        const char *end = memchr(start, 0, gLength - gOffset);
        size_t length = end ? (size_t)(end - start) : gLength - gOffset;
        if (gPartialFrame.length + length > kMaxHelperMessageLength) {
            gHelperClosed = YES;
            return nil;
        }
        [gPartialFrame appendBytes:start length:length];
        gOffset += length;
        if (!end) continue;
        gOffset++;
        NSDictionary *reply = asDictionary([NSJSONSerialization JSONObjectWithData:gPartialFrame options:0 error:nil]);
        gPartialFrame.length = 0;
        return reply;
    }
    return nil;
}

static int writeCDP(NSString *method, NSDictionary *params, NSString *session) {
    if (!gToHelper || !method) return 0;
    static _Atomic int lastId = 0;
    int id = atomic_fetch_add(&lastId, 1) + 1;
    NSMutableDictionary *message = [@{ @"id" : @(id), @"method" : method, @"params" : params ?: @{} } mutableCopy];
    message[@"sessionId"] = session;
    NSData *data = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
    if (!data) return 0;
    flockfile(gToHelper);
    BOOL sent = fwrite(data.bytes, 1, data.length, gToHelper) == data.length && fputc(0, gToHelper) != EOF && fflush(gToHelper) == 0;
    funlockfile(gToHelper);
    return sent ? id : 0;
}

static BOOL eventIndicatesTargetClosed(NSDictionary *reply, NSString *session, NSString *targetId) {
    if (!session && !targetId) return NO;
    NSString *method = asString(reply[@"method"]);
    if (!method) return NO;
    NSDictionary *params = asDictionary(reply[@"params"]);
    if ([method isEqualToString:@"Inspector.detached"])
        return session && (!reply[@"sessionId"] || [reply[@"sessionId"] isEqual:session]);
    if ([method isEqualToString:@"Target.detachedFromTarget"]) {
        NSString *evSession = asString(params[@"sessionId"]);
        NSString *evTarget = asString(params[@"targetId"]);
        if ((session && [evSession isEqualToString:session]) || (targetId && [evTarget isEqualToString:targetId])) return YES;
    }
    if ([method isEqualToString:@"Target.targetDestroyed"] || [method isEqualToString:@"Target.targetCrashed"]) {
        NSString *evTarget = asString(params[@"targetId"]);
        if (targetId && [evTarget isEqualToString:targetId]) return YES;
    }
    return NO;
}

static NSDictionary *sendWithEventsTimed(NSString *method, NSDictionary *params, NSString *session, NSString *targetId,
                                         int timeoutMs, void (^onEvent)(NSDictionary *event)) {
    if (!gToHelper || !gFromHelper || !method || (gHelperClosed && (session || targetId))) return nil;
    int id = writeCDP(method, params, session);
    if (!id || gHelperClosed) return nil;
    NSTimeInterval deadline = now() + timeoutMs / 1000.0;
    for (;;) {
        double remaining = deadline - now();
        if (remaining <= 0) return nil;
        NSDictionary *reply = readFromHelperTimed((int)ceil(remaining * 1000));
        if (!reply) return nil;
        if ([reply[@"id"] intValue] == id) return reply;
        if (eventIndicatesTargetClosed(reply, session, targetId)) {
            gHelperClosed = YES;
            return nil;
        }
        if (onEvent && reply[@"method"] && (!session || !reply[@"sessionId"] || [reply[@"sessionId"] isEqual:session])) onEvent(reply);
    }
}

static id evaluateTimed(NSString *session, NSString *targetId, NSString *expression, int timeoutMs, void (^onEvent)(NSDictionary *event)) {
    if (!expression) return nil;
    NSDictionary *params = @{ @"expression" : expression, @"awaitPromise" : @YES, @"returnByValue" : @YES, @"userGesture" : @YES };
    NSDictionary *reply = sendWithEventsTimed(@"Runtime.evaluate", params, session, targetId, timeoutMs, onEvent);
    return asDictionary(asDictionary(reply[@"result"])[@"result"])[@"value"];
}

static NSDictionary *readMessageFrom(FILE *stream) {
    uint32_t length = 0;
    if (!stream || fread(&length, sizeof length, 1, stream) != 1 || !length || length > kMaxMessageLength) return nil;
    NSMutableData *data = [NSMutableData dataWithLength:length];
    if (!data || fread(data.mutableBytes, 1, length, stream) != length) return nil;
    return asDictionary([NSJSONSerialization JSONObjectWithData:data options:0 error:nil]);
}

static BOOL validRequest(NSDictionary *request) {
    if (![request isKindOfClass:NSDictionary.class]) return NO;
    id kind = request[@"kind"], options = request[@"options"];
    return ([kind isEqual:@"create"] || [kind isEqual:@"get"])
        && [asString(request[@"origin"]) length] > 0
        && [options isKindOfClass:NSDictionary.class]
        && [NSJSONSerialization isValidJSONObject:options];
}

static void writeMessage(NSDictionary *message) {
    if (!message) return;
    NSData *data = [NSJSONSerialization dataWithJSONObject:message options:0 error:nil];
    if (!data) return;
    uint32_t length = (uint32_t)data.length;
    fwrite(&length, 4, 1, stdout);
    fwrite(data.bytes, 1, length, stdout);
    fflush(stdout);
}

static NSDictionary *failure(NSString *message) { return @{ @"error" : @{ @"name" : @"NotAllowedError", @"message" : message } }; }

static int bail(NSString *message, int status) {
    writeMessage(failure(message));
    return status;
}

// The extension holds our stdin open until it has the answer, so EOF means the page gave up.
static void *watchForCancel(void *_) {
    char byte;
    for (ssize_t n;;) {
        n = read(STDIN_FILENO, &byte, 1);
        if (n > 0 || (n < 0 && errno == EINTR)) continue;
        break;
    }
    gCancelled = 1;
    pthread_mutex_lock(&gHelperLock);
    pid_t helper = gHelper;
    if (helper > 0) kill(helper, SIGTERM);
    pthread_mutex_unlock(&gHelperLock);
    if (helper <= 0) return NULL;
    for (int i = 0; i < 30 && gHelper == helper; i++) usleep(100000);
    pthread_mutex_lock(&gHelperLock);
    if (gHelper == helper) kill(helper, SIGKILL);
    pthread_mutex_unlock(&gHelperLock);
    return NULL;
}

static NSArray<NSString *> *const kAccountStore = @[ @"global_key_value_store.db", @"global_key_value_store.db-wal", @"global_key_value_store.db-shm" ];

static NSArray *accountStoreSignatures(NSString *folder) {
    NSMutableArray *signatures = [NSMutableArray array];
    for (NSString *name in kAccountStore) {
        NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:[folder stringByAppendingPathComponent:name] error:nil];
        [signatures addObject:attrs ? @[ @(attrs.fileSize), attrs.fileModificationDate ?: NSNull.null ] : NSNull.null];
    }
    return signatures;
}

// Dia may be writing its account store: copy until the files hold still.
static void signInAsDia(NSString *dia, NSString *userData) {
    NSFileManager *files = NSFileManager.defaultManager;
    [files createDirectoryAtPath:userData withIntermediateDirectories:YES attributes:nil error:nil];
    for (int tries = 0; tries < 5; tries++) {
        NSArray *before = accountStoreSignatures(dia);
        if (!tries && [accountStoreSignatures(userData) isEqual:before]) return;
        for (NSString *name in kAccountStore) {
            [files removeItemAtPath:[userData stringByAppendingPathComponent:name] error:nil];
            [files copyItemAtPath:[dia stringByAppendingPathComponent:name] toPath:[userData stringByAppendingPathComponent:name] error:nil];
        }
        if ([accountStoreSignatures(dia) isEqual:before]) return;
    }
}

// Through cfprefsd as `defaults write` did; macOS may map this path to Dia's own domain, so only write when unset.
static void skipIntro(NSString *data) {
    NSString *folder = [data stringByAppendingPathComponent:@"Library/Preferences"];
    CFStringRef preferences = (__bridge CFStringRef)[folder stringByAppendingPathComponent:@"company.thebrowser.dia"];
    Boolean valid = false;
    if (CFPreferencesGetAppBooleanValue(CFSTR("hasPresentedOnboardingIntro"), preferences, &valid) && valid) return;
    [NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
    CFPreferencesSetAppValue(CFSTR("hasPresentedOnboardingIntro"), kCFBooleanTrue, preferences);
    CFPreferencesAppSynchronize(preferences);
}

static void pruneHelperProfiles(NSString *userData) {
    NSFileManager *files = NSFileManager.defaultManager;
    NSArray *components = @[ @"WasmTtsEngine", @"WidevineCdm", @"component_crx_cache", @"Webstore Downloads",
                             @"CertificateRevocation", @"OnDeviceHeadSuggestModel", @"ActorSafetyLists", @"ZxcvbnData", @"OptimizationHints" ];
    NSArray *caches = @[ @"Extensions", @"Extension State", @"Service Worker", @"Cache", @"Code Cache" ];
    for (NSString *name in [files contentsOfDirectoryAtPath:userData error:nil]) {
        NSString *path = [userData stringByAppendingPathComponent:name];
        if ([components containsObject:name] || [name hasPrefix:@"BrowserMetrics"])
            [files removeItemAtPath:path error:nil];
        if (![name isEqual:@"Default"] && ![name hasPrefix:@"Profile "]) continue;
        if (![[files attributesOfItemAtPath:path error:nil].fileType isEqual:NSFileTypeDirectory]) continue;
        for (NSString *item in [files contentsOfDirectoryAtPath:path error:nil])
            if ([item hasPrefix:@"Sessions"] || [item hasPrefix:@"tabs.db"] || [caches containsObject:item])
                [files removeItemAtPath:[path stringByAppendingPathComponent:item] error:nil];
    }
}

// Fetch.fulfillRequest creates a response without SSLInfo, so Chromium rejects WebAuthn on it unless this pref is set.
static void setAllowSyntheticOriginInProfile(NSString *profileDir, BOOL createIfMissing) {
    NSFileManager *files = NSFileManager.defaultManager;
    NSString *path = [profileDir stringByAppendingPathComponent:@"Preferences"];
    NSMutableDictionary *prefs;
    if ([files fileExistsAtPath:path]) {
        NSData *raw = [NSData dataWithContentsOfFile:path];
        id parsed = raw ? [NSJSONSerialization JSONObjectWithData:raw options:NSJSONReadingMutableContainers error:nil] : nil;
        if (![parsed isKindOfClass:NSMutableDictionary.class]) return;
        prefs = parsed;
    } else if (createIfMissing) {
        [files createDirectoryAtPath:profileDir withIntermediateDirectories:YES attributes:nil error:nil];
        prefs = [NSMutableDictionary dictionary];
    } else {
        return;
    }
    NSMutableDictionary *webauthn = [prefs[@"webauthn"] isKindOfClass:NSDictionary.class]
        ? [prefs[@"webauthn"] mutableCopy]
        : [NSMutableDictionary dictionary];
    if ([webauthn[@"allow_with_broken_certs"] isEqual:@YES]) return;
    webauthn[@"allow_with_broken_certs"] = @YES;
    prefs[@"webauthn"] = webauthn;
    NSData *data = [NSJSONSerialization dataWithJSONObject:prefs options:0 error:nil];
    if (data) [data writeToFile:path options:NSDataWritingAtomic error:nil];
}

static void allowSyntheticOrigin(NSString *userData) {
    setAllowSyntheticOriginInProfile([userData stringByAppendingPathComponent:@"Default"], YES);
    for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:userData error:nil])
        if ([name hasPrefix:@"Profile "]) setAllowSyntheticOriginInProfile([userData stringByAppendingPathComponent:name], NO);
}

static NSDictionary *sheetBounds(void) {
    CGRect screen = CGDisplayBounds(CGMainDisplayID());
    return @{
        @"left" : @((int)(CGRectGetMidX(screen) - kSheetWidth / 2)), @"top" : @((int)(CGRectGetMidY(screen) - kSheetHeight / 2 - 100)),
        @"width" : @(kSheetWidth), @"height" : @(kSheetHeight),
    };
}

static pid_t launchHelper(NSString *home, int toHelper[2], int fromHelper[2]) {
    NSString *data = [home stringByAppendingPathComponent:@"passkey-helper"];
    NSString *userData = [data stringByAppendingPathComponent:@"ud/User Data"];
    NSString *dia = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/Dia/User Data"];
    signInAsDia(dia, userData);
    skipIntro(data);
    pruneHelperProfiles(userData);
    allowSyntheticOrigin(userData);

    NSString *app = [home stringByAppendingPathComponent:@"pristine/Dia.app/Contents/MacOS/Dia"];
    NSString *profile = [@"--user-data-dir=" stringByAppendingString:[data stringByAppendingPathComponent:@"ud"]];
    NSDictionary *bounds = sheetBounds();
    NSString *size = [NSString stringWithFormat:@"--window-size=%@,%@", bounds[@"width"], bounds[@"height"]];
    NSString *position = [NSString stringWithFormat:@"--window-position=%@,%@", bounds[@"left"], bounds[@"top"]];
    // Disable sync so the helper's empty profile doesn't wipe the user's synced tabs, favorites, and extensions.
    const char *argv[] = {
        app.fileSystemRepresentation,
        profile.UTF8String,
        size.UTF8String,
        position.UTF8String,
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-extensions",
        "--disable-component-extensions-with-background-pages",
        "--disable-background-networking",
        "--disable-software-updater",
        "--disable-component-update",
        "--remote-debugging-pipe",
        "--mute-audio",
        "-transientFeatureFlagOverrides", "sync-enabled=false",
        NULL,
    };

    // adddup2 onto 3 and 4 would clobber a pipe end already sitting there.
    int childIn = toHelper[0] <= 4 ? fcntl(toHelper[0], F_DUPFD_CLOEXEC, 5) : toHelper[0];
    int childOut = fromHelper[1] <= 4 ? fcntl(fromHelper[1], F_DUPFD_CLOEXEC, 5) : fromHelper[1];
    pid_t pid = 0;
    if (childIn >= 0 && childOut >= 0) {
        posix_spawn_file_actions_t files;
        posix_spawn_file_actions_init(&files);
        posix_spawn_file_actions_adddup2(&files, childIn, 3);
        posix_spawn_file_actions_adddup2(&files, childOut, 4);
        for (int fd = 0; fd < 3; fd++) posix_spawn_file_actions_addopen(&files, fd, "/dev/null", fd ? O_WRONLY : O_RDONLY, 0);
        pid = DPSpawnDisclaimed(argv, @[ [@"CFFIXED_USER_HOME=" stringByAppendingString:data] ], &files);
        posix_spawn_file_actions_destroy(&files);
    }
    if (childIn >= 0 && childIn != toHelper[0]) close(childIn);
    if (childOut >= 0 && childOut != fromHelper[1]) close(childOut);
    return pid;
}

static BOOL hasWindowOnScreen(pid_t pid) {
    NSArray *windows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
    for (NSDictionary *window in windows)
        if ([window[(id)kCGWindowOwnerPID] intValue] == pid && [window[(id)kCGWindowLayer] intValue] == 0) return YES;
    return NO;
}

typedef NS_ENUM(int, DPStartup) { DPStartupReady, DPStartupSignedOut, DPStartupFailed };

static DPStartup waitForStartupTab(pid_t pid, int seconds, NSString **targetId, NSNumber **windowId) {
    int maxTries = seconds * 50;
    for (int tries = 0, tablessWindow = 0; tries < maxTries; tries++, usleep(20000)) {
        NSDictionary *targets = sendWithEventsTimed(@"Target.getTargets", nil, nil, nil, 15000, nil);
        if (!targets) return DPStartupFailed;
        for (NSDictionary *target in asArray(asDictionary(targets[@"result"])[@"targetInfos"])) {
            if (![target isKindOfClass:NSDictionary.class] || ![target[@"type"] isEqual:@"page"]) continue;
            NSString *tid = asString(target[@"targetId"]);
            if (!tid) continue;
            NSDictionary *window = asDictionary(sendWithEventsTimed(@"Browser.getWindowForTarget", @{ @"targetId" : tid }, nil, nil, 2000, nil)[@"result"]);
            if (![asDictionary(window[@"bounds"])[@"width"] intValue] || !window[@"windowId"]) continue;
            *targetId = tid;
            *windowId = window[@"windowId"];
            return DPStartupReady;
        }
        tablessWindow = hasWindowOnScreen(pid) ? tablessWindow + 1 : 0;
        if (tablessWindow == 100) return DPStartupSignedOut;
    }
    return DPStartupFailed;
}

static NSString *pageHTML(NSString *title, NSString *detail, NSString *site) {
    NSString *html = [NSString stringWithFormat:
        @"<!doctype html><meta name=color-scheme content='light dark'><title>Passkey</title>"
         "<style>html,body{height:100%%;margin:0}body{display:grid;place-items:center;text-align:center;font:13px -apple-system,sans-serif;"
         "background:Canvas;color:CanvasText}b{display:block;font-size:15px;margin-bottom:6px}p{margin:0;opacity:.6}</style>"
         "<div><b>%@</b><p>%@</p></div>", title, detail];
    return site ? [html stringByReplacingOccurrencesOfString:@"{site}" withString:site] : html;
}

static NSString *pageScript(NSString *title, NSString *detail) {
    NSData *json = [NSJSONSerialization dataWithJSONObject:@[ pageHTML(title, detail, nil) ] options:0 error:nil];
    return [NSString stringWithFormat:@"(() => { const h = %@[0].replace('{site}', location.host);"
                                       " try { document.open(); document.write(h); document.close(); }"
                                       " catch { document.documentElement.replaceWith(document.importNode(new DOMParser().parseFromString(h, 'text/html').documentElement, true)); } })()",
                                      [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding]];
}

static NSString *originOfURL(NSString *url) {
    if (![url isKindOfClass:NSString.class]) return nil;
    NSURLComponents *parts = [NSURLComponents componentsWithString:url];
    NSString *scheme = parts.scheme.lowercaseString, *host = parts.host.lowercaseString;
    if (!scheme.length || !host.length) return nil;
    NSNumber *port = parts.port;
    if (port && (([scheme isEqualToString:@"https"] && port.intValue == 443) || ([scheme isEqualToString:@"http"] && port.intValue == 80)))
        port = nil;
    if ([host containsString:@":"] && ![host hasPrefix:@"["]) host = [NSString stringWithFormat:@"[%@]", host];
    return port ? [NSString stringWithFormat:@"%@://%@:%@", scheme, host, port]
                : [NSString stringWithFormat:@"%@://%@", scheme, host];
}

static NSArray<NSString *> *candidatePaths(NSString *pagePath) {
    NSMutableArray<NSString *> *paths = [NSMutableArray arrayWithObjects:@"/robots.txt", @"/.well-known/webauthn", @"/", nil];
    if ([pagePath isKindOfClass:NSString.class] && [pagePath hasPrefix:@"/"]
        && ![pagePath containsString:@"?"] && ![pagePath containsString:@"#"] && ![paths containsObject:pagePath])
        [paths addObject:pagePath];
    return paths;
}

static BOOL isTLSError(NSString *errorText) {
    return [errorText isKindOfClass:NSString.class]
        && ([errorText containsString:@"ERR_CERT_"] || [errorText containsString:@"ERR_SSL_"]);
}

static NSString *navigationError(NSDictionary *navigation) { return asString(asDictionary(navigation[@"result"])[@"errorText"]); }

static BOOL atOrigin(NSString *session, NSString *targetId, NSString *origin, void (^onEvent)(NSDictionary *event)) {
    NSTimeInterval deadline = now() + 5;
    for (; now() < deadline; usleep(20000)) {
        NSArray *state = evaluateTimed(session, targetId, @"[location.origin, document.readyState]", 5000, onEvent);
        if (!state) {
            if (!gFromHelper || gHelperClosed) return NO;
            continue;
        }
        if (![state isKindOfClass:NSArray.class] || state.count < 2) return NO;
        if (![originOfURL(state.firstObject) isEqualToString:origin]) return NO;
        if ([state.lastObject isEqual:@"complete"]) return YES;
    }
    return NO;
}

static BOOL navigateOrigin(NSString *session, NSString *targetId, NSString *origin, NSString *pagePath, BOOL verified) {
    NSString *expectedOrigin = originOfURL(origin);
    if (!expectedOrigin || (![expectedOrigin hasPrefix:@"https://"] && ![expectedOrigin hasPrefix:@"http://"])) return NO;

    sendWithEventsTimed(@"Page.setBypassCSP", @{ @"enabled" : @YES }, session, targetId, 5000, nil);
    sendWithEventsTimed(@"Emulation.setScriptExecutionDisabled", @{ @"value" : @YES }, session, targetId, 5000, nil);
    sendWithEventsTimed(@"Fetch.enable", @{ @"patterns" : @[ @{ @"urlPattern" : @"*", @"requestStage" : @"Request" } ] }, session, targetId, 5000, nil);

    __block BOOL sawCrossOriginRedirect = NO;
    __block BOOL sawServerResponse = NO;
    __block BOOL synthetic = NO;
    NSMutableSet<NSString *> *originRequestIds = [NSMutableSet set];
    NSRange schemeEnd = [expectedOrigin rangeOfString:@"://"];
    NSString *site = schemeEnd.location != NSNotFound ? [expectedOrigin substringFromIndex:NSMaxRange(schemeEnd)] : expectedOrigin;
    NSString *syntheticBody = [[pageHTML(@"Use your passkey for {site}",
                                         @"DiaTweaks opened this window to reach Apple Passwords. It closes by itself.",
                                         site) dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];

    void (^onEvent)(NSDictionary *) = ^(NSDictionary *event) {
        if (![event[@"method"] isEqualToString:@"Fetch.requestPaused"]) return;
        NSDictionary *params = asDictionary(event[@"params"]);
        NSString *requestId = asString(params[@"requestId"]);
        NSString *url = asString(asDictionary(params[@"request"])[@"url"]);
        NSString *type = asString(params[@"resourceType"]);
        if (!requestId) return;
        if ([type isEqualToString:@"Document"] && [originOfURL(url) isEqualToString:expectedOrigin]) {
            if (synthetic) {
                writeCDP(@"Fetch.fulfillRequest", @{
                    @"requestId" : requestId,
                    @"responseCode" : @200,
                    @"responseHeaders" : @[ @{ @"name" : @"Content-Type", @"value" : @"text/html; charset=utf-8" } ],
                    @"body" : syntheticBody,
                }, session);
            } else {
                [originRequestIds addObject:requestId];
                writeCDP(@"Fetch.continueRequest", @{ @"requestId" : requestId }, session);
            }
            return;
        }
        NSString *fromId = asString(params[@"redirectedRequestId"]);
        if ([type isEqualToString:@"Document"] && fromId && [originRequestIds containsObject:fromId])
            sawCrossOriginRedirect = YES;
        writeCDP(@"Fetch.failRequest", @{ @"requestId" : requestId, @"errorReason" : @"Aborted" }, session);
    };

    BOOL landed = NO;
    BOOL sawTLSError = NO;
    for (NSString *path in verified ? @[] : candidatePaths(pagePath)) {
        NSDictionary *nav = sendWithEventsTimed(@"Page.navigate", @{ @"url" : [expectedOrigin stringByAppendingString:path] }, session, targetId, 5000, onEvent);
        if (!nav) break;
        NSString *errorText = navigationError(nav);
        if (isTLSError(errorText)) {
            sawTLSError = YES;
            break;
        }
        if (!errorText.length || [errorText isEqualToString:@"net::ERR_HTTP_RESPONSE_CODE_FAILURE"])
            sawServerResponse = YES;
        if (!errorText.length && atOrigin(session, targetId, expectedOrigin, onEvent)) {
            landed = YES;
            break;
        }
    }

    if (!landed && !sawTLSError && (verified || sawCrossOriginRedirect || sawServerResponse)) {
        synthetic = YES;
        NSDictionary *nav = sendWithEventsTimed(@"Page.navigate", @{ @"url" : [expectedOrigin stringByAppendingString:@"/"] }, session, targetId, 5000, onEvent);
        if (nav && !navigationError(nav).length) landed = atOrigin(session, targetId, expectedOrigin, onEvent);
    }

    if (landed && !synthetic)
        evaluateTimed(session, targetId, pageScript(@"Use your passkey for {site}",
                                               @"DiaTweaks opened this window to reach Apple Passwords. It closes by itself."), 5000, onEvent);

    sendWithEventsTimed(@"Fetch.disable", nil, session, targetId, 5000, nil);
    sendWithEventsTimed(@"Emulation.setScriptExecutionDisabled", @{ @"value" : @NO }, session, targetId, 5000, nil);
    return landed;
}

static BOOL openOrigin(NSString *session, NSString *targetId, NSString *origin, NSString *pagePath) {
    return navigateOrigin(session, targetId, origin, pagePath, NO);
}

static BOOL openOriginSynthetic(NSString *session, NSString *targetId, NSString *origin) {
    return navigateOrigin(session, targetId, origin, nil, YES);
}

// Only the frontmost app can bring another forward, and that's Dia.
static void tellDia(NSString *what, pid_t helper) {
    [NSDistributedNotificationCenter.defaultCenter postNotificationName:[@"com.diapatches.passkeys." stringByAppendingString:what]
                                                                 object:@(helper).stringValue
                                                               userInfo:nil
                                                     deliverImmediately:YES];
}

static NSDictionary *runInHelper(pid_t pid, NSString *kind, NSString *origin, NSString *path, id options) {
    if (![kind isKindOfClass:NSString.class] || ![origin isKindOfClass:NSString.class] || ![options isKindOfClass:NSDictionary.class])
        return failure(@"Invalid passkey request.");
    __block DPTLSStatus probeStatus = DPTLSStatusTransportError;
    dispatch_group_t tlsGroup = dispatch_group_create();
    dispatch_group_async(tlsGroup, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        probeStatus = verifyOriginTLS(origin);
    });

    NSString *targetId = nil;
    NSNumber *windowId = nil;
    NSDictionary *bounds = sheetBounds();

    // A new CDP target can lack an NSWindow, so ASAuthorizationController omits Apple Passwords there.
    DPStartup startup = waitForStartupTab(pid, 60, &targetId, &windowId);
    if (startup == DPStartupSignedOut) {
        tellDia(@"signIn", pid);
        startup = waitForStartupTab(pid, 600, &targetId, &windowId);
    }
    if (startup != DPStartupReady || !targetId || !windowId) return failure(@"The passkey copy of Dia didn't open.");
    sendWithEventsTimed(@"Browser.setWindowBounds", @{ @"windowId" : windowId, @"bounds" : bounds }, nil, nil, 2000, nil);

    NSDictionary *attached = sendWithEventsTimed(@"Target.attachToTarget", @{ @"targetId" : targetId, @"flatten" : @YES }, nil, targetId, 5000, nil);
    NSString *session = asString(asDictionary(attached[@"result"])[@"sessionId"]);
    if (!session) return failure(@"Couldn't connect to the passkey copy of Dia.");
    BOOL tlsDone = dispatch_group_wait(tlsGroup, dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC)) == 0;
    DPTLSStatus tlsStatus = tlsDone ? probeStatus : DPTLSStatusTransportError;
    if (tlsStatus == DPTLSStatusCertError) return failure(@"The site's TLS certificate isn't trusted.");

    BOOL opened = tlsStatus == DPTLSStatusVerified && openOriginSynthetic(session, targetId, origin);
    if (!opened && !gHelperClosed) opened = openOrigin(session, targetId, origin, path);
    if (!opened) return failure(@"Couldn't open the site in the passkey copy of Dia.");

    sendWithEventsTimed(@"Page.bringToFront", nil, session, targetId, 2000, nil);
    tellDia(@"show", pid);
    // WebAuthn refuses an unfocused page, and focus comes once Dia has brought the copy forward.
    NSTimeInterval focusDeadline = now() + 3;
    while (now() < focusDeadline) {
        id focused = evaluateTimed(session, targetId, @"document.hasFocus()", 2000, nil);
        if ([focused boolValue]) break;
        if (!gFromHelper || gHelperClosed) break;
        usleep(20000);
    }

    NSData *json = [NSJSONSerialization dataWithJSONObject:@{ @"kind" : kind, @"options" : options, @"origin" : origin } options:0 error:nil];
    if (!json) return failure(@"Invalid passkey request.");
    // A redirect after atOrigin can change the relying party. Check again in the same task as the credential call.
    NSString *script = [NSString stringWithFormat:@"(async ({ kind, options, origin }) => {"
                                                    "  if (location.origin !== origin) return { error: { name: 'NotAllowedError', message: 'The site left before the passkey request.' } };"
                                                    "  const signal = AbortSignal.timeout(Math.min(options.timeout || 300000, 600000));"
                                                    "  try {"
                                                    "    const credential = kind === 'create'"
                                                    "      ? await navigator.credentials.create({ publicKey: PublicKeyCredential.parseCreationOptionsFromJSON(options), signal })"
                                                    "      : await navigator.credentials.get({ publicKey: PublicKeyCredential.parseRequestOptionsFromJSON(options), signal });"
                                                    "    return { credential: credential.toJSON() };"
                                                    "  } catch (e) { return { error: { name: e.name === 'TimeoutError' ? 'NotAllowedError' : e.name, message: e.message } }; }"
                                                    "})(%@)",
                                                   [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding]];
    int requestedMs = 300000;
    id rawTimeout = options[@"timeout"];
    if ([rawTimeout isKindOfClass:NSNumber.class]) {
        long long t = [rawTimeout longLongValue];
        if (t > 0 && t < 600000) requestedMs = (int)t;
        else if (t >= 600000) requestedMs = 600000;
    }
    id result = evaluateTimed(session, targetId, script, requestedMs + 15000, nil);
    if (![result isKindOfClass:NSDictionary.class]) return failure(@"The passkey copy of Dia quit before answering.");
    if (result[@"credential"]) evaluateTimed(session, targetId, pageScript(@"Done", @"This window closes in a moment. Thanks for waiting."), 1500, nil);
    return result;
}

static void closePair(int fds[2]) {
    for (int i = 0; i < 2; i++) {
        if (fds[i] >= 0) close(fds[i]);
        fds[i] = -1;
    }
}

static void closeHelperStreams(void) {
    gPartialFrame = nil;
    gOffset = gLength = 0;
    gHelperClosed = NO;
    if (gFromHelper) fclose(gFromHelper);
    if (gToHelper) fclose(gToHelper);
    gFromHelper = gToHelper = NULL;
}

static void killHelper(pid_t pid) {
    pthread_mutex_lock(&gHelperLock);
    gHelper = 0;
    kill(pid, SIGKILL);
    pthread_mutex_unlock(&gHelperLock);
    while (waitpid(pid, NULL, 0) < 0 && errno == EINTR) {}
}

static int openPasskeyLock(NSString *home) {
    if (!home.length) return -1;
    if (![NSFileManager.defaultManager createDirectoryAtPath:home withIntermediateDirectories:YES attributes:nil error:nil]) return -1;
    return open([home stringByAppendingPathComponent:@"passkey-helper.lock"].fileSystemRepresentation, O_CREAT | O_RDWR | O_CLOEXEC, 0600);
}

static BOOL lockPasskeyHelper(int lock) {
    while (flock(lock, LOCK_EX | LOCK_NB) != 0) {
        if (errno == EINTR) continue;
        if (errno != EWOULDBLOCK || gCancelled) return NO;
        usleep(50000);
    }
    return !gCancelled;
}

int DPRunPasskeyHost(NSString *home) {
    NSDictionary *request = readMessageFrom(stdin);
    if (!validRequest(request)) return 1;
    pthread_t watcher;
    if (pthread_create(&watcher, NULL, watchForCancel, NULL) == 0) pthread_detach(watcher);

    int lock = openPasskeyLock(home);
    if (lock < 0) return bail(@"Couldn't open the passkey lock file.", 1);
    if (!lockPasskeyHelper(lock)) {
        close(lock);
        if (gCancelled) return bail(@"The passkey request was cancelled.", 0);
        return bail(@"Couldn't lock the passkey helper.", 1);
    }

    int toHelper[2] = { -1, -1 }, fromHelper[2] = { -1, -1 };
    pid_t pid = 0;
    if (pipe(toHelper) != 0 || pipe(fromHelper) != 0 || !(pid = launchHelper(home, toHelper, fromHelper))) {
        closePair(toHelper);
        closePair(fromHelper);
        close(lock);
        return bail(@"Couldn't start the passkey copy of Dia.", 1);
    }
    pthread_mutex_lock(&gHelperLock);
    gHelper = pid;
    if (gCancelled) kill(pid, SIGTERM);
    pthread_mutex_unlock(&gHelperLock);
    close(toHelper[0]);
    toHelper[0] = -1;
    close(fromHelper[1]);
    fromHelper[1] = -1;

    gFromHelper = fdopen(fromHelper[0], "r");
    if (gFromHelper) fromHelper[0] = -1;
    gToHelper = fdopen(toHelper[1], "w");
    if (gToHelper) toHelper[1] = -1;
    if (!gFromHelper || !gToHelper) {
        closeHelperStreams();
        closePair(toHelper);
        closePair(fromHelper);
        killHelper(pid);
        close(lock);
        return bail(@"Couldn't connect to the passkey copy of Dia.", 1);
    }

    NSDictionary *result = runInHelper(pid, request[@"kind"], request[@"origin"], request[@"path"], request[@"options"]);
    // Dia kills this process once it has the answer, so the copy has to quit before then.
    sendWithEventsTimed(@"Browser.close", nil, nil, nil, 1500, nil);
    BOOL exited = NO;
    for (int i = 0; i < 80 && !exited; i++) {
        pthread_mutex_lock(&gHelperLock);
        pid_t w = waitpid(pid, NULL, WNOHANG);
        exited = w == pid || (w < 0 && errno == ECHILD);
        if (exited) gHelper = 0;
        pthread_mutex_unlock(&gHelperLock);
        if (!exited) usleep(25000);
    }
    if (!exited) killHelper(pid);
    closeHelperStreams();
    close(lock);
    DPForgetApp([home stringByAppendingPathComponent:@"pristine/Dia.app"]);
    writeMessage(result);
    return 0;
}
