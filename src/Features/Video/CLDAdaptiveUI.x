// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDSettings.h"
#import "CLDTheme.h"

NSString * const CLDAdaptiveDidChangeNotification = @"CLDAdaptiveDidChangeNotification";
const NSTimeInterval CLDAdaptiveFlowDuration = .32;
void CLDReadMediaAccent(UIImage *poster, void (^reply)(UIColor *));
BOOL CLDFeedWantsSample(void);
void CLDFeedUpdateSample(UIColor *sample);

static BOOL gOn, gBusy, gContrast;
static UIColor *gCurrent;
static NSTimer *gTimer;
static __weak UIImageView *gPoster;
static __weak UIImage *gLastPhoto;
static NSUInteger gGeneration;
static CFTimeInterval gLastMedia;

UIColor *CLDAdaptiveColor(void) { return gOn ? gCurrent : nil; }
BOOL CLDAdaptiveIsOn(void) { return gOn; }
void CLDAdaptiveTrackPoster(UIImageView *view) { if (view.image) gPoster = view; }

static void CLDPublishAccent(UIColor *next) {
    if (gCurrent == next && CLDThemeLiveAccent() == next) return;
    if (next && gCurrent && CLDThemeLiveAccent()) {
        CGFloat r=0,g=0,b=0,x=0,y=0,z=0;
        [next getRed:&r green:&g blue:&b alpha:NULL];
        [gCurrent getRed:&x green:&y blue:&z alpha:NULL];
        if (fabs(r-x)+fabs(g-y)+fabs(b-z) < .105) return;
    }
    gCurrent = next;
    CLDThemeSetLiveAccent(next);
    [NSNotificationCenter.defaultCenter postNotificationName:CLDAdaptiveDidChangeNotification object:nil];
}

static void CLDSampleAccent(void) {
    if (gBusy || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        (!gOn && (!gContrast || !CLDFeedWantsSample()))) return;
    UIImageView *poster = gPoster;
    UIWindow *window = poster.window;
    UIImage *photo = nil;
    if (window.isKeyWindow && !poster.hidden && poster.alpha > .1) {
        CGRect area = [poster convertRect:poster.bounds toView:window];
        if (CGRectIntersectsRect(area, window.bounds)) {
            UIView *hit = [window hitTest:CGPointMake(CGRectGetMidX(area), CGRectGetMidY(area)) withEvent:nil];
            if (hit && [hit isDescendantOfView:poster.superview.superview ?: poster.superview]) photo = poster.image;
        }
    }
    if (photo && gLastPhoto == photo && (!gOn || (gCurrent && CLDThemeLiveAccent()))) return;
    gLastPhoto = photo;
    gBusy = YES;
    NSUInteger generation = gGeneration;
    @try {
        CLDReadMediaAccent(photo, ^(UIColor *sample) {
            gBusy = NO;
            if (generation != gGeneration || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
            if (gContrast) CLDFeedUpdateSample(sample);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            if (!gOn) return;
            if (!sample) {
                if (CACurrentMediaTime() - gLastMedia > 1.65) CLDPublishAccent(nil);
                return;
            }
            gLastMedia = CACurrentMediaTime();
            if (CLDTheme.shared.hub) {
                // Feed the actual lightness into the silver theme, including
                // unsaturated white/black scenes. Do not normalize it to .99.
                CGFloat r=0,g=0,b=0;
                if ([sample getRed:&r green:&g blue:&b alpha:NULL]) {
                    CGFloat y = MIN(1, (.2126*r + .7152*g + .0722*b) / .78);
                    CLDPublishAccent([UIColor colorWithRed:y green:y blue:y alpha:1]);
                    return;
                }
            }
            CGFloat h=0,s=0,b=0;
            [sample getHue:&h saturation:&s brightness:&b alpha:NULL];
            if (s < .09 || b < .075) { CLDPublishAccent(nil); return; }
            // Keep the foreground bright even for midnight blue or dark red.
            UIColor *color = [UIColor colorWithHue:h saturation:MIN(.43, MAX(.26, s*.78)) brightness:.99 alpha:1];
            CLDPublishAccent(color);
        });
    } @catch (__unused NSException *e) { gBusy = NO; }
}

static void CLDConfigureAccent(void) {
    BOOL available = ![CLDSettings.shared boolForKey:@"perf.mode"] && UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    BOOL enabled = available && CLDTheme.shared.hub && [CLDSettings.shared boolForKey:@"appearance.mediaAccent"];
    BOOL contrast = available && [CLDSettings.shared boolForKey:@"feed.autoContrast"];
    if (enabled == gOn && contrast == gContrast) return;
    gOn = enabled;
    gContrast = contrast;
    gGeneration++;
    gLastPhoto = nil;
    [gTimer invalidate];
    gTimer = nil;
    if (!enabled) CLDPublishAccent(nil);
    if (!contrast) CLDFeedUpdateSample(nil);
    if (!enabled && !contrast) return;
    gTimer = [NSTimer scheduledTimerWithTimeInterval:enabled ? .55 : 1.15 repeats:YES block:^(__unused NSTimer *timer) { CLDSampleAccent(); }];
    gTimer.tolerance = .07;
    CLDSampleAccent();
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        for (NSString *name in @[CLDSettingsDidChangeNotification, CLDDesignDidChangeNotification,
                                  UIApplicationDidBecomeActiveNotification, UIApplicationDidEnterBackgroundNotification]) {
            [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                                                      usingBlock:^(__unused NSNotification *note) { CLDConfigureAccent(); }];
        }
        CLDConfigureAccent();
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
