// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <stdbool.h>
#import <stdatomic.h>
#import "CLDSettings.h"

static char kSpeedSession;
static atomic_bool gForeground;
static __thread NSUInteger gForwarding;

@interface CLDSpeedSession : NSObject
@property (nonatomic) CFTimeInterval startedAt;
@property (nonatomic) NSUInteger revision;
@end

@implementation CLDSpeedSession
@end

static BOOL CLDSpeedValid(double rate) {
    return isfinite(rate) && rate >= 0.25 && rate <= 4.0;
}

static NSInteger CLDSpeedMode(void) {
    return [CLDSettings.shared integerForKey:@"speed.startMode"];
}

static double CLDSpeedWanted(void) {
    static const double presets[] = {1, 0.75, 1, 1.25, 1.5, 2};
    NSInteger mode = CLDSpeedMode();
    if (mode > 0 && mode < (NSInteger)(sizeof presets / sizeof *presets)) return presets[mode];
    id value = [CLDSettings.shared objectForKey:@"speed.last"];
    double rate = [value respondsToSelector:@selector(doubleValue)] ? [value doubleValue] : 1;
    return CLDSpeedValid(rate) ? rate : 1;
}

static BOOL CLDSpeedEnabled(void) {
    return atomic_load_explicit(&gForeground, memory_order_relaxed) && [CLDSettings.shared boolForKey:@"speed.remember"];
}

static void CLDNoteRate(id player, double rate) {
    if (!CLDSpeedEnabled() || CLDSpeedMode() != 0 || !CLDSpeedValid(rate)) return;
    CFTimeInterval now = CACurrentMediaTime();
    CLDSpeedSession *session;
    NSUInteger revision;
    @synchronized (player) {
        session = objc_getAssociatedObject(player, &kSpeedSession);
        if (!session || now - session.startedAt < 0.75) return;
        revision = ++session.revision;
    }
    __weak id weakPlayer = player;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.85 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id activePlayer = weakPlayer;
        if (!activePlayer || !CLDSpeedEnabled() || CLDSpeedMode() != 0) return;
        @synchronized (activePlayer) {
            CLDSpeedSession *current = objc_getAssociatedObject(activePlayer, &kSpeedSession);
            if (current != session || current.revision != revision) return;
        }
        if (fabs(rate - CLDSpeedWanted()) >= 0.001)
            [CLDSettings.shared setObject:@(rate) forKey:@"speed.last"];
    });
}

static void CLDApplyNativeSpeed(IMP implementation, char type, id player, SEL selector, double rate) {
    if (type == 'f') ((void (*)(id, SEL, float))implementation)(player, selector, (float)rate);
    else ((void (*)(id, SEL, double))implementation)(player, selector, rate);
}

static void CLDHookSpeedPlayer(Class cls, NSString *setterName) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (!cls) return;
    SEL setter = NSSelectorFromString(setterName), play = @selector(play);
    Method setMethod = class_getInstanceMethod(cls, setter), playMethod = class_getInstanceMethod(cls, play);
    if (!setMethod || !playMethod || method_getNumberOfArguments(setMethod) != 3 ||
        method_getNumberOfArguments(playMethod) != 2) return;

    char arg[8] = {0}, setResult[8] = {0}, playResult[8] = {0};
    method_getArgumentType(setMethod, 2, arg, sizeof arg);
    method_getReturnType(setMethod, setResult, sizeof setResult);
    method_getReturnType(playMethod, playResult, sizeof playResult);
    char type = arg[0];
    if ((type != 'f' && type != 'd') || setResult[0] != 'v' || playResult[0] != 'v') return;

    IMP nativeSet = method_getImplementation(setMethod), nativePlay = method_getImplementation(playMethod);

    void (^forward)(id, double) = ^(id player, double rate) {
        BOOL outermost = gForwarding++ == 0;
        @try {
            CLDApplyNativeSpeed(nativeSet, type, player, setter, rate);
        } @finally {
            gForwarding--;
        }
        if (outermost) CLDNoteRate(player, rate);
    };
    IMP hookSet = type == 'f'
        ? imp_implementationWithBlock(^(id player, float rate) { forward(player, rate); })
        : imp_implementationWithBlock(^(id player, double rate) { forward(player, rate); });
    IMP hookPlay = imp_implementationWithBlock(^(id player) {
        BOOL outermost = gForwarding++ == 0;
        @try {
            ((void (*)(id, SEL))nativePlay)(player, play);
            if (outermost && CLDSpeedEnabled()) {
                CLDSpeedSession *session = [CLDSpeedSession new];
                session.startedAt = CACurrentMediaTime();
                @synchronized (player) {
                    objc_setAssociatedObject(player, &kSpeedSession, session, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
                double rate = CLDSpeedWanted();
                if (CLDSpeedMode() > 0 || fabs(rate - 1) >= 0.001) {
                    @try {
                        CLDApplyNativeSpeed(nativeSet, type, player, setter, rate);
                    } @catch (__unused NSException *exception) {}
                }
            }
        } @finally {
            gForwarding--;
        }
    });

    class_replaceMethod(cls, setter, hookSet, method_getTypeEncoding(setMethod));
    class_replaceMethod(cls, play, hookPlay, method_getTypeEncoding(playMethod));
}
BOOL CLDModDisabled(void);
__attribute__((constructor)) static void CLDRememberSpeedInit(void) {
    if (CLDModDisabled()) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        atomic_store(&gForeground, UIApplication.sharedApplication.applicationState == UIApplicationStateActive);
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) { atomic_store(&gForeground, false); }];
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) { atomic_store(&gForeground, true); }];

        CLDHookSpeedPlayer(NSClassFromString(@"TTVideoEngine"), @"setPlaybackSpeed:");
        CLDHookSpeedPlayer(NSClassFromString(@"TTVideoEnginePlayer"), @"setPlaybackSpeed:");
        CLDHookSpeedPlayer(NSClassFromString(@"IESOwnPlayerWrapper"), @"setPlaybackRate:");
        CLDHookSpeedPlayer(NSClassFromString(@"AWEVideoPlayerController"), @"setPlaybackRate:");
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
