// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDStreak.h"
#import "CLDLogger.h"

@interface CLDStreak (Wake)
- (void)evaluateScheduleTriggerWithReason:(NSString *)reason;
@end

static void CLDStreakWakeRun(NSString *why, void (^done)(void)) {
    __block BOOL finished = NO;
    __block UIBackgroundTaskIdentifier task = UIBackgroundTaskInvalid;
    void (^finish)(void) = ^{
        if (finished) return;
        finished = YES;
        if (done) done();
        if (task != UIBackgroundTaskInvalid) { [UIApplication.sharedApplication endBackgroundTask:task]; task = UIBackgroundTaskInvalid; }
    };
    if (!CLDStreak.shared.isEnabled) { finish(); return; }
    task = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"kyotok.streak" expirationHandler:^{ finish(); }];
    static int said;
    if (said++ < 6) CLDLog(@"streak wake: %@ (app %ld)", why, (long)UIApplication.sharedApplication.applicationState);
    @try { [CLDStreak.shared evaluateScheduleTriggerWithReason:why]; } @catch (__unused NSException *e) {}
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(25 * NSEC_PER_SEC)), dispatch_get_main_queue(), finish);
}

%group WakeFetch
%hook AppDelegate
- (void)application:(UIApplication *)app performFetchWithCompletionHandler:(void (^)(UIBackgroundFetchResult))completion {
    __block UIBackgroundFetchResult theirs = UIBackgroundFetchResultNoData;
    __block BOOL theirsDone = NO, oursDone = NO, passed = NO;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    void (^maybe)(void) = ^{ if (theirsDone && oursDone && !passed) { passed = YES; if (completion) completion(theirs); } };
    %orig(app, ^(UIBackgroundFetchResult r) { dispatch_async(dispatch_get_main_queue(), ^{ theirs = r; theirsDone = YES; maybe(); }); });
    CLDStreakWakeRun(@"фоновое обновление iOS", ^{ oursDone = YES; maybe(); });
}
%end
%end

%group WakePush
%hook HTSBootAppDelegate
- (void)application:(UIApplication *)app didReceiveRemoteNotification:(NSDictionary *)info fetchCompletionHandler:(void (^)(UIBackgroundFetchResult))completion {
    if (app.applicationState != UIApplicationStateBackground) { %orig; return; }
    __block UIBackgroundFetchResult theirs = UIBackgroundFetchResultNoData;
    __block BOOL theirsDone = NO, oursDone = NO, passed = NO;
    void (^maybe)(void) = ^{ if (theirsDone && oursDone && !passed) { passed = YES; if (completion) completion(theirs); } };
    %orig(app, info, ^(UIBackgroundFetchResult r) { dispatch_async(dispatch_get_main_queue(), ^{ theirs = r; theirsDone = YES; maybe(); }); });
    CLDStreakWakeRun(@"пуш в фоне", ^{ oursDone = YES; maybe(); });
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class ad = objc_getClass("AppDelegate"), boot = objc_getClass("HTSBootAppDelegate");
    if (ad && class_getInstanceMethod(ad, @selector(application:performFetchWithCompletionHandler:))) %init(WakeFetch);
    if (boot && class_getInstanceMethod(boot, @selector(application:didReceiveRemoteNotification:fetchCompletionHandler:))) %init(WakePush);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) CLDStreakWakeRun(@"запуск в фоне", nil);
        if (CLDStreak.shared.isEnabled) [UIApplication.sharedApplication setMinimumBackgroundFetchInterval:UIApplicationBackgroundFetchIntervalMinimum];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
