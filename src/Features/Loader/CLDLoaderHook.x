// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDMorphLoader.h"

@interface CLDLoaderPresentation : NSObject
@property (nonatomic) BOOL running;
@property (nonatomic, strong) CLDMorphLoader *artwork;
@property (nonatomic, strong) NSHashTable<CALayer *> *hiddenByLoader;
@end

@implementation CLDLoaderPresentation
@end

static const void *kPresentationKey = &kPresentationKey;
static NSHashTable<UIView *> *gHosts;
static BOOL gInactive;

static CLDLoaderPresentation *CLDPresentation(UIView *host) {
    return NSThread.isMainThread ? objc_getAssociatedObject(host, kPresentationKey) : nil;
}

static void CLDRestoreNative(UIView *host) {
    CLDLoaderPresentation *state = CLDPresentation(host);
    if (!state.hiddenByLoader.count) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CALayer *layer in state.hiddenByLoader.allObjects) layer.hidden = NO;
    [state.hiddenByLoader removeAllObjects];
    [CATransaction commit];
}

static void CLDRemoveArtwork(CLDLoaderPresentation *state) {
    [state.artwork stopAnimating];
    [state.artwork removeFromSuperview];
}

static BOOL CLDHostVisible(UIView *host) {
    if (!host.window || gInactive || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return NO;
    UIWindowScene *scene = host.window.windowScene;
    if (scene && scene.activationState != UISceneActivationStateForegroundActive) return NO;
    for (UIView *part = host; part; part = part.superview)
        if (part.hidden || part.alpha < 0.02) return NO;
    return YES;
}

static NSArray<CALayer *> *CLDNativeSpinnerLayers(UIView *host, CLDMorphLoader *artwork) {
    NSMutableArray<CALayer *> *candidates = [NSMutableArray array];
    BOOL containsMotion = NO;
    CGFloat limit = MIN(46.0, MAX(host.bounds.size.width, host.bounds.size.height) + 2.0);
    for (CALayer *layer in host.layer.sublayers) {
        if (layer == artwork.layer || layer.hidden || layer.opacity < 0.02) continue;
        CGRect frame = layer.frame;
        if (CGRectIsEmpty(frame) || CGRectGetWidth(frame) > limit || CGRectGetHeight(frame) > limit ||
            !CGRectContainsRect(CGRectInset(host.bounds, -2, -2), frame)) return nil;
        id owner = layer.delegate;
        BOOL activity = [owner isKindOfClass:UIActivityIndicatorView.class];
        if ([owner isKindOfClass:UIView.class] && owner != host && !activity) {
            UIView *view = owner;
            BOOL decorative = [view isMemberOfClass:UIView.class] || [view isMemberOfClass:UIImageView.class];
            if (!decorative || view.isAccessibilityElement || view.subviews.count) return nil;
        } else if (!activity && ![layer isMemberOfClass:CALayer.class] && ![layer isKindOfClass:CAShapeLayer.class] &&
                   ![layer isKindOfClass:CAReplicatorLayer.class]) return nil;
        containsMotion |= (activity && [(UIActivityIndicatorView *)owner isAnimating]) || layer.animationKeys.count > 0;
        if (!containsMotion && [layer isKindOfClass:CAReplicatorLayer.class])
            for (CALayer *part in layer.sublayers) if (part.animationKeys.count) { containsMotion = YES; break; }
        [candidates addObject:layer];
        if (candidates.count > 4) return nil;
    }
    return containsMotion ? candidates : nil;
}

static void CLDUpdateLoader(UIView *host) {
    CLDLoaderPresentation *state = CLDPresentation(host);
    if (!state) return;
    CLDRestoreNative(host);
    CGFloat side = MIN(MIN(host.bounds.size.width, host.bounds.size.height), 44.0);
    if (!state.running || !CLDHostVisible(host) || !isfinite(side) || side < 12.0 || ![CLDSettings.shared boolForKey:@"feature.loader"]) {
        CLDRemoveArtwork(state);
        return;
    }
    NSArray<CALayer *> *native = CLDNativeSpinnerLayers(host, state.artwork);
    if (!native.count) { CLDRemoveArtwork(state); return; }
    CLDMorphLoader *art = state.artwork;
    if (!art) art = state.artwork = [[CLDMorphLoader alloc] initWithFrame:CGRectZero];
    art.style = [CLDSettings.shared integerForKey:@"loader.style"];
    art.reduceMotion = [CLDSettings.shared boolForKey:@"cld.reduceMotion"];
    art.frame = CGRectMake(CGRectGetMidX(host.bounds) - side * 0.5, CGRectGetMidY(host.bounds) - side * 0.5, side, side);
    if (art.superview != host) [host addSubview:art];
    [art setNeedsLayout];
    [art layoutIfNeeded];
    if (!art.renderable || !art.window) { CLDRemoveArtwork(state); return; }
    [art startAnimating];
    if (!state.hiddenByLoader) state.hiddenByLoader = [NSHashTable weakObjectsHashTable];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CALayer *layer in native) {
        if (layer.superlayer != host.layer || layer.hidden) continue;
        [state.hiddenByLoader addObject:layer];
        layer.hidden = YES;
    }
    [CATransaction commit];
    if (!state.hiddenByLoader.count) CLDRemoveArtwork(state);
}

static void CLDGuardedRefresh(UIView *host) {
    @try { CLDUpdateLoader(host); } @catch (__unused NSException *exception) {
        CLDRestoreNative(host);
        CLDRemoveArtwork(CLDPresentation(host));
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

static void CLDLoaderStart(UIView *host) {
    if (!NSThread.isMainThread) return;
    CLDLoaderPresentation *state = CLDPresentation(host);
    if (!state) {
        state = [CLDLoaderPresentation new];
        objc_setAssociatedObject(host, kPresentationKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gHosts) gHosts = [NSHashTable weakObjectsHashTable];
        [gHosts addObject:host];
    }
    state.running = YES;
    CLDGuardedRefresh(host);
}

static void CLDLoaderStop(UIView *host) {
    CLDLoaderPresentation *state = CLDPresentation(host);
    state.running = NO;
    CLDRestoreNative(host);
    CLDRemoveArtwork(state);
}

static void CLDLoaderWindowChanged(UIView *host) {
    if (!NSThread.isMainThread) return;
    if (host.window) CLDGuardedRefresh(host);
    else CLDLoaderStop(host);
}

static BOOL CLDSupportsLoader(Class candidate) {
    if (!candidate || ![candidate isSubclassOfClass:UIView.class]) return NO;
    for (NSString *name in @[@"startLoading", @"stopLoading"]) {
        Method method = class_getInstanceMethod(candidate, NSSelectorFromString(name));
        if (!method || method_getNumberOfArguments(method) != 2) return NO;
        char result[8] = {0};
        method_getReturnType(method, result, sizeof result);
        if (result[0] != 'v') return NO;
    }
    return YES;
}

%group DualBallLoading
%hook TUXDualBallLoadingIndicator
- (void)layoutSubviews {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDGuardedRefresh((UIView *)self);
}
- (void)startLoading {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDLoaderStart((UIView *)self);
}
- (void)stopLoading {
    CLDLoaderStop((UIView *)self);
    %orig;
}
- (void)didMoveToWindow {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDLoaderWindowChanged((UIView *)self);
}
- (void)setHidden:(BOOL)hidden {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDGuardedRefresh((UIView *)self);
}
%end
%end

%group SpinnerLoading
%hook TUXSpinner
- (void)layoutSubviews {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDGuardedRefresh((UIView *)self);
}
- (void)startLoading {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDLoaderStart((UIView *)self);
}
- (void)stopLoading {
    CLDLoaderStop((UIView *)self);
    %orig;
}
- (void)didMoveToWindow {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDLoaderWindowChanged((UIView *)self);
}
- (void)setHidden:(BOOL)hidden {
    CLDRestoreNative((UIView *)self);
    %orig;
    CLDGuardedRefresh((UIView *)self);
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    if (CLDSupportsLoader(NSClassFromString(@"TUXDualBallLoadingIndicator"))) { %init(DualBallLoading); }
    if (CLDSupportsLoader(NSClassFromString(@"TUXSpinner"))) { %init(SpinnerLoading); }
    NSNotificationCenter *events = NSNotificationCenter.defaultCenter;
    for (NSString *name in @[CLDSettingsDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                              UIApplicationDidBecomeActiveNotification, UIApplicationWillResignActiveNotification]) {
        [events addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *event) {
            if ([event.name isEqualToString:UIApplicationWillResignActiveNotification]) gInactive = YES;
            else if ([event.name isEqualToString:UIApplicationDidBecomeActiveNotification]) gInactive = NO;
            for (UIView *host in gHosts.allObjects) CLDGuardedRefresh(host);
        }];
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
