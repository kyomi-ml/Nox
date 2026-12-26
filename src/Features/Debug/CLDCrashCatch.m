// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <signal.h>
#include <execinfo.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <unistd.h>
#include <time.h>
#include <string.h>
#include <sys/sysctl.h>
#include <sys/ucontext.h>
#import "CLDLogger.h"
#import "CLDVersion.h"
#import "CLDServerConfig.h"

void CLDLogTailWrite(int fd);
BOOL CLDModDisabled(void);

static const int kSignals[] = { SIGSEGV, SIGBUS, SIGABRT, SIGILL, SIGTRAP, SIGFPE };
#define CLD_NSIG (sizeof kSignals / sizeof kSignals[0])
static struct sigaction gOld[CLD_NSIG];
static char gDir[900];
static char gHead[300];
static char gFile[1000];
static volatile sig_atomic_t gIn, gReturned;
static volatile time_t gWhen;
static NSUncaughtExceptionHandler *gPrevExc;
static NSString * const kStabilityConsent = @"kyotok.stability.consent.v1";
static NSString * const kStabilityQueue = @"kyotok.stability.pending.v1";
static NSURLSessionDataTask *gStabilityTask;
static NSUInteger gStabilityGeneration;
static BOOL gStabilityLaunchRecorded;

BOOL CLDStabilityEnabled(void) {
    return [[NSUserDefaults.standardUserDefaults objectForKey:kStabilityConsent] isKindOfClass:NSDate.class];
}

static void CLDQueueStability(NSString *event, NSString *release, NSString *tiktok, NSString *ios) {
    if (!CLDStabilityEnabled()) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray *items = [defaults arrayForKey:kStabilityQueue] ?: @[];
    NSDictionary *body = @{@"consent":@YES, @"releaseId":release, @"tiktok":tiktok, @"ios":ios,
                           @"event":event, @"eventId":NSUUID.UUID.UUIDString.lowercaseString};
    NSArray *next = [items arrayByAddingObject:@{@"body":body, @"at":NSDate.date}];
    if (next.count > 12) next = [next subarrayWithRange:NSMakeRange(next.count - 12, 12)];
    [defaults setObject:next forKey:kStabilityQueue];
}

static void CLDSendStability(void) {
    if (gStabilityTask || !CLDStabilityEnabled()) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray *stored = [defaults arrayForKey:kStabilityQueue] ?: @[];
    NSDate *cutoff = [NSDate dateWithTimeIntervalSinceNow:-86400];
    NSArray *items = [stored filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id item, __unused NSDictionary *bindings) {
        return [item isKindOfClass:NSDictionary.class] && [item[@"at"] isKindOfClass:NSDate.class] &&
            [item[@"body"] isKindOfClass:NSDictionary.class] && [item[@"at"] compare:cutoff] != NSOrderedAscending;
    }]];
    if (items.count != stored.count) [defaults setObject:items forKey:kStabilityQueue];
    NSDictionary *body = [items.firstObject objectForKey:@"body"];
    if (!body) return;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(@"/release/stability")]];
    request.HTTPMethod = @"POST";
    request.timeoutInterval = 15;
    request.HTTPShouldHandleCookies = NO;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"KyoTok stability" forHTTPHeaderField:@"User-Agent"];
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    static NSURLSession *session;
    if (!session) {
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.HTTPCookieStorage = nil;
        config.URLCredentialStorage = nil;
        session = [NSURLSession sessionWithConfiguration:config];
    }
    NSUInteger generation = gStabilityGeneration;
    gStabilityTask = [session dataTaskWithRequest:request completionHandler:^(__unused NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != gStabilityGeneration) return;
            gStabilityTask = nil;
            if (!CLDStabilityEnabled() || error || !((status >= 200 && status < 300) || status == 400)) return;
            NSMutableArray *remaining = [[defaults arrayForKey:kStabilityQueue] mutableCopy];
            NSIndexSet *done = [remaining indexesOfObjectsPassingTest:^BOOL(NSDictionary *item, __unused NSUInteger index, __unused BOOL *stop) {
                return [body[@"eventId"] isEqual:item[@"body"][@"eventId"]];
            }];
            if (done.count) [remaining removeObjectsAtIndexes:done];
            [defaults setObject:remaining ?: @[] forKey:kStabilityQueue];
            CLDSendStability();
        });
    }];
    [gStabilityTask resume];
}

static void CLDStabilityActive(void) {
    if (!CLDStabilityEnabled()) return;
    if (!gStabilityLaunchRecorded) {
        NSOperatingSystemVersion version = NSProcessInfo.processInfo.operatingSystemVersion;
        NSString *ios = [NSString stringWithFormat:@"%ld.%ld.%ld", (long)version.majorVersion,
                         (long)version.minorVersion, (long)version.patchVersion];
        CLDQueueStability(@"launch", CLD_RELEASE_ID, CLDActualTikTokVersion(), ios);
        gStabilityLaunchRecorded = YES;
    }
    CLDSendStability();
}

void CLDSetStabilityEnabled(BOOL enabled) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (enabled && !CLDStabilityEnabled()) {
        [defaults setObject:NSDate.date forKey:kStabilityConsent];
        CLDStabilityActive();
    } else if (!enabled) {
        [defaults removeObjectForKey:kStabilityConsent];
        [defaults removeObjectForKey:kStabilityQueue];
        gStabilityGeneration++;
        [gStabilityTask cancel];
        gStabilityTask = nil;
    }
}

static void CLDStabilityPreviousCrash(NSString *header, NSDate *when) {
    id consent = [NSUserDefaults.standardUserDefaults objectForKey:kStabilityConsent];
    if (![consent isKindOfClass:NSDate.class] || [when compare:consent] == NSOrderedAscending || !header.length) return;
    NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:
        @"^KyoTok .+ \\(([1-9][0-9]{0,8})\\) · TikTok ([0-9.]+) · iOS [^0-9]*([0-9]+\\.[0-9]+(?:\\.[0-9]+)?)" options:0 error:nil];
    NSTextCheckingResult *match = [pattern firstMatchInString:header options:0 range:NSMakeRange(0, header.length)];
    if (!match) return;
    NSString *release = [@"cc-" stringByAppendingString:[header substringWithRange:[match rangeAtIndex:1]]];
    NSString *tiktok = [header substringWithRange:[match rangeAtIndex:2]];
    NSString *ios = [header substringWithRange:[match rangeAtIndex:3]];
    if ([ios componentsSeparatedByString:@"."].count == 2) ios = [ios stringByAppendingString:@".0"];
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([consent isEqual:[NSUserDefaults.standardUserDefaults objectForKey:kStabilityConsent]])
            CLDQueueStability(@"crash", release, tiktok, ios);
    });
}

#pragma mark - writing without Objective-C (signal context)

static void CLDPut(int fd, const char *s) { if (s) write(fd, s, strlen(s)); }
static void CLDHex(int fd, uintptr_t v) {
    char b[20]; int i = 19; b[i] = 0;
    do { b[--i] = "0123456789abcdef"[v & 15]; v >>= 4; } while (v && i > 2);
    b[--i] = 'x'; b[--i] = '0';
    CLDPut(fd, b + i);
}
static void CLDDec(int fd, long v) {
    char b[24]; int i = 23; b[i] = 0; BOOL neg = v < 0; unsigned long u = neg ? (unsigned long)-v : (unsigned long)v;
    do { b[--i] = (char)('0' + u % 10); u /= 10; } while (u && i > 1);
    if (neg) b[--i] = '-';
    CLDPut(fd, b + i);
}
static void CLDCat(char *dst, size_t cap, const char *src) {
    size_t n = strlen(dst);
    while (*src && n + 1 < cap) dst[n++] = *src++;
    dst[n] = 0;
}
static void CLDFrame(int fd, uintptr_t addr) {
    Dl_info info;
    CLDHex(fd, addr);
    if (addr && dladdr((void *)addr, &info) && info.dli_fname) {
        const char *base = strrchr(info.dli_fname, '/');
        CLDPut(fd, " "); CLDPut(fd, base ? base + 1 : info.dli_fname);
        CLDPut(fd, " + "); CLDHex(fd, addr - (uintptr_t)info.dli_fbase);
        if (info.dli_sname) { CLDPut(fd, " ("); CLDPut(fd, info.dli_sname); CLDPut(fd, ")"); }
    }
    CLDPut(fd, "\n");
}
static int CLDOpenNew(const char *kind) {
    if (!gDir[0]) return -1;
    char name[64] = "crash-";
    char num[24]; int i = 23; num[i] = 0; unsigned long t = (unsigned long)time(NULL);
    do { num[--i] = (char)('0' + t % 10); t /= 10; } while (t && i > 0);
    CLDCat(name, sizeof name, num + i);
    CLDCat(name, sizeof name, "-");
    CLDCat(name, sizeof name, kind);
    CLDCat(name, sizeof name, ".txt");
    gFile[0] = 0;
    CLDCat(gFile, sizeof gFile, gDir);
    CLDCat(gFile, sizeof gFile, "/");
    CLDCat(gFile, sizeof gFile, name);
    return open(gFile, O_WRONLY | O_CREAT | O_TRUNC, 0644);
}
static void CLDWriteTail(int fd) {
    CLDPut(fd, "\n---- last lines of the mod's log ----\n");
    CLDLogTailWrite(fd);
}

static const char *CLDSignalName(int sig) {
    switch (sig) {
        case SIGSEGV: return "SIGSEGV"; case SIGBUS: return "SIGBUS"; case SIGABRT: return "SIGABRT";
        case SIGILL: return "SIGILL"; case SIGTRAP: return "SIGTRAP"; case SIGFPE: return "SIGFPE";
    }
    return "signal";
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

static void CLDRestoreOld(void) {
    for (size_t i = 0; i < CLD_NSIG; i++) sigaction(kSignals[i], &gOld[i], NULL);
}

static void CLDOnSignal(int sig, siginfo_t *si, void *ucv) {
    if (gIn) {
        signal(sig, SIG_DFL);
        return;
    }
    gIn = 1;
    gReturned = 0;
    gWhen = time(NULL);
    int fd = CLDOpenNew("signal");
    if (fd >= 0) {
        CLDPut(fd, gHead);
        CLDPut(fd, "signal "); CLDPut(fd, CLDSignalName(sig)); CLDPut(fd, " ("); CLDDec(fd, sig);
        CLDPut(fd, "), code "); CLDDec(fd, si ? si->si_code : 0);
        CLDPut(fd, ", address "); CLDHex(fd, si ? (uintptr_t)si->si_addr : 0); CLDPut(fd, "\n");
#if defined(__arm64__)
        ucontext_t *uc = (ucontext_t *)ucv;
        if (uc && uc->uc_mcontext) {
            CLDPut(fd, "pc: "); CLDFrame(fd, (uintptr_t)__darwin_arm_thread_state64_get_pc(uc->uc_mcontext->__ss));
            CLDPut(fd, "lr: "); CLDFrame(fd, (uintptr_t)__darwin_arm_thread_state64_get_lr(uc->uc_mcontext->__ss));
        }
#endif
        CLDPut(fd, "---- stack ----\n");
        void *frames[64];
        int n = backtrace(frames, 64);
        for (int i = 0; i < n; i++) CLDFrame(fd, (uintptr_t)frames[i]);
        CLDWriteTail(fd);
        close(fd);
    }
    size_t k = 0;
    while (k < CLD_NSIG && kSignals[k] != sig) k++;
    CLDRestoreOld();
    if (k < CLD_NSIG) {
        struct sigaction *o = &gOld[k];
        if ((o->sa_flags & SA_SIGINFO) && o->sa_sigaction) o->sa_sigaction(sig, si, ucv);
        else if (!(o->sa_flags & SA_SIGINFO) && o->sa_handler != SIG_DFL && o->sa_handler != SIG_IGN) o->sa_handler(sig);
        else if (sig == SIGABRT) { signal(SIGABRT, SIG_DFL); raise(SIGABRT); }
    }
    gReturned = 1;
}

static void CLDInstallSignals(BOOL replaceOld) {
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_sigaction = CLDOnSignal;
    sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
    sigemptyset(&sa.sa_mask);
    for (size_t i = 0; i < CLD_NSIG; i++) {
        struct sigaction cur;
        if (sigaction(kSignals[i], NULL, &cur) != 0) continue;
        if ((cur.sa_flags & SA_SIGINFO) && cur.sa_sigaction == CLDOnSignal) continue;
        if (replaceOld || !gOld[i].sa_handler) gOld[i] = cur;
        sigaction(kSignals[i], &sa, NULL);
    }
}

static void CLDAltStack(void) {
    static char *stack;
    if (stack) return;
    stack = malloc(64 * 1024);
    if (!stack) return;
    stack_t ss = { .ss_sp = stack, .ss_size = 64 * 1024, .ss_flags = 0 };
    sigaltstack(&ss, NULL);
}

#pragma mark - uncaught Objective-C exceptions

static void CLDOnException(NSException *e) {
    static volatile int depth;
    if (depth++ == 0) {
        @try {
            int fd = CLDOpenNew("exception");
            if (fd >= 0) {
                NSMutableString *s = [NSMutableString stringWithUTF8String:gHead];
                [s appendFormat:@"exception %@: %@\n---- stack ----\n", e.name, e.reason];
                NSArray<NSNumber *> *addrs = e.callStackReturnAddresses;
                NSArray<NSString *> *syms = e.callStackSymbols;
                write(fd, s.UTF8String, strlen(s.UTF8String));
                for (NSUInteger i = 0; i < addrs.count && i < 64; i++) CLDFrame(fd, addrs[i].unsignedLongValue);
                if (!addrs.count) for (NSString *l in syms) { CLDPut(fd, l.UTF8String); CLDPut(fd, "\n"); }
                CLDWriteTail(fd);
                close(fd);
            }
        } @catch (__unused NSException *x) {}
        gIn = 1;
        gWhen = time(NULL);
        gReturned = 0;
    }
    if (gPrevExc && gPrevExc != CLDOnException) gPrevExc(e);
}

static void CLDInstallException(void) {
    NSUncaughtExceptionHandler *cur = NSGetUncaughtExceptionHandler();
    if (cur == CLDOnException) return;
    gPrevExc = cur;
    NSSetUncaughtExceptionHandler(CLDOnException);
}

#pragma mark - reading them back

static NSString *CLDCrashDir(void) {
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    return caches ? [caches stringByAppendingPathComponent:@"kyotok-crashes"] : nil;
}
static NSArray<NSString *> *CLDCrashFiles(void) {
    NSString *dir = CLDCrashDir();
    NSArray *names = dir ? [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil] : nil;
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *n in names) if ([n hasPrefix:@"crash-"] && [n hasSuffix:@".txt"]) [out addObject:[dir stringByAppendingPathComponent:n]];
    [out sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) { return [b.lastPathComponent compare:a.lastPathComponent options:NSNumericSearch]; }];
    return out;
}

NSString *CLDCrashReportText(NSUInteger maxFiles) {
    NSArray *files = CLDCrashFiles();
    if (!files.count) return nil;
    NSMutableString *r = [NSMutableString string];
    for (NSUInteger i = 0; i < files.count && i < maxFiles; i++) {
        NSString *t = [NSString stringWithContentsOfFile:files[i] encoding:NSUTF8StringEncoding error:nil];
        if (!t) {
            NSData *d = [NSData dataWithContentsOfFile:files[i]];
            t = d ? [[NSString alloc] initWithData:d encoding:NSISOLatin1StringEncoding] : nil;
        }
        if (t.length) [r appendFormat:@"== %@ ==\n%@\n", [files[i] lastPathComponent], t];
    }
    return r.length ? r : nil;
}

static void CLDWatchSurvivors(void) {
    static dispatch_source_t timer;
    timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC), 10 * NSEC_PER_SEC, 2 * NSEC_PER_SEC);
    dispatch_source_set_event_handler(timer, ^{
        if (!gIn) return;
        long ago = (long)(time(NULL) - gWhen);
        if (!(gReturned && ago >= 8) && ago < 40) return;
        if (gFile[0]) unlink(gFile);
        gFile[0] = 0;
        CLDLog(@"crash: a signal was handled by TikTok itself, the app lives on (not a crash)");
        gIn = 0;
        gReturned = 0;
        CLDInstallSignals(YES);
    });
    dispatch_resume(timer);
}

__attribute__((constructor)) static void CLDCrashCatchInit(void) {
    if (CLDModDisabled()) return;
    @autoreleasepool {
        NSString *dir = CLDCrashDir();
        if (!dir) return;
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        strlcpy(gDir, dir.fileSystemRepresentation, sizeof gDir);
        NSArray *files = CLDCrashFiles();
        for (NSUInteger i = 5; i < files.count; i++) [NSFileManager.defaultManager removeItemAtPath:files[i] error:nil];

        char model[64] = "?"; size_t len = sizeof model;
        sysctlbyname("hw.machine", model, &len, NULL, 0);
        NSDictionary *info = NSBundle.mainBundle.infoDictionary;
        NSString *head = [NSString stringWithFormat:@"KyoTok %@ (%d) · TikTok %@ · iOS %@ · %s\n", CLD_VERSION, CLD_BUILD,
                          info[@"CFBundleShortVersionString"] ?: @"?", NSProcessInfo.processInfo.operatingSystemVersionString, model];
        strlcpy(gHead, head.UTF8String ?: "KyoTok\n", sizeof gHead);

        NSString *last = files.firstObject;
        NSDictionary *attrs = last ? [NSFileManager.defaultManager attributesOfItemAtPath:last error:nil] : nil;
        NSDate *when = attrs.fileModificationDate;
        NSDate *mark = [NSUserDefaults.standardUserDefaults objectForKey:@"cld.crash.seen"];
        if (when && (![mark isKindOfClass:NSDate.class] || [when compare:mark] == NSOrderedDescending)) {
            NSArray *lines = [[NSString stringWithContentsOfFile:last encoding:NSUTF8StringEncoding error:nil] componentsSeparatedByString:@"\n"];
            CLDLog(@"crash: the last run ended in a crash (%@): %@", last.lastPathComponent, lines.count > 1 ? lines[1] : @"?");
            CLDStabilityPreviousCrash(lines.firstObject, when);
            [NSUserDefaults.standardUserDefaults setObject:when forKey:@"cld.crash.seen"];
        }
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
            queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) { CLDStabilityActive(); }];
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) CLDStabilityActive();
    });
    CLDAltStack();
    CLDInstallSignals(NO);
    CLDInstallException();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gIn) return;
        CLDInstallSignals(YES);
        CLDInstallException();
        CLDWatchSurvivors();
        CLDLog(@"crash: catcher ready");
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
