// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDSettings.h"

static UIImpactFeedbackGenerator *gGenerator;
static CFTimeInterval gLastImpact;
static NSUInteger gSession;
static NSInteger gStyle = -1;
static BOOL gRunning;
static BOOL gSuspended;

static NSInteger CLDBeatStyle(void) {
    NSInteger style = [CLDSettings.shared integerForKey:@"vibe.intensity"];
    return style >= 0 && style < 3 ? style : 0;
}

static BOOL CLDBeatPermitted(void) {
    if (gSuspended || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return NO;
    return !NSProcessInfo.processInfo.lowPowerModeEnabled || [CLDSettings.shared boolForKey:@"vibe.allowLowPower"];
}

static void CLDBeatImpact(double power, BOOL preview) {
    if (!isfinite(power) || gSuspended || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    if (!preview && !CLDBeatPermitted()) return;
    NSInteger style = CLDBeatStyle();
    const CFTimeInterval interval[] = {0.21, 0.28, 0.18};
    CFTimeInterval now = CACurrentMediaTime();
    if (!preview && now - gLastImpact < interval[style]) return;
    gLastImpact = now;
    if (!gGenerator || style != gStyle) {
        const UIImpactFeedbackStyle kinds[] = {
            UIImpactFeedbackStyleMedium, UIImpactFeedbackStyleLight, UIImpactFeedbackStyleRigid
        };
        gStyle = style;
        gGenerator = [[UIImpactFeedbackGenerator alloc] initWithStyle:kinds[style]];
    }
    const CGFloat gains[] = {0.75, 0.44, 1};
    CGFloat intensity = MAX(0.18, MIN(1, power * gains[style]));
    [gGenerator impactOccurredWithIntensity:intensity];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (gRunning) [gGenerator prepare];
}

void CLDBeatPreview(void) {
    if (NSThread.isMainThread) CLDBeatImpact(0.8, YES);
}

void CLDBeatAudioRun(BOOL on, void (^onBeat)(double power));

static void CLDBeatSync(void) {
    BOOL on = CLDBeatPermitted() && [CLDSettings.shared boolForKey:@"vibe.beat"];
    if (on == gRunning) return;
    gRunning = on;
    NSUInteger generation = ++gSession;
    gLastImpact = 0;
    if (!on) {
        gGenerator = nil;
        CLDBeatAudioRun(NO, nil);
        return;
    }
    CLDBeatAudioRun(YES, ^(double power) {
        if (gRunning && generation == gSession) CLDBeatImpact(power, NO);
    });
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSNotificationName name in @[CLDSettingsDidChangeNotification, NSProcessInfoPowerStateDidChangeNotification])
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                            usingBlock:^(__unused NSNotification *note) { CLDBeatSync(); }];
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                        usingBlock:^(__unused NSNotification *note) { gSuspended = YES; CLDBeatSync(); }];
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                        usingBlock:^(__unused NSNotification *note) { gSuspended = NO; CLDBeatSync(); }];
        CLDBeatSync();
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
