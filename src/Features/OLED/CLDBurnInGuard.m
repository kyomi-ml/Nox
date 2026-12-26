// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDBurnInGuard.h"
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static NSString *const kOLEDSetting = @"feature.oledShift";
static NSString *const kOLEDMotionKey = @"cld.oled.feedShift";

BOOL CLDSystemSheetUp(void);

static NSInteger CLDOLEDIntensity(void) {
    NSInteger points = [CLDSettings.shared integerForKey:@"oled.intensity"];
    return points >= 1 && points <= 4 ? points : 2;
}

static NSTimeInterval CLDOLEDInterval(void) {
    switch ([CLDSettings.shared integerForKey:@"oled.interval"]) {
        case 1: return 45;
        case 2: return 90;
        default: return 20;
    }
}

static UIWindow *CLDOLEDForegroundWindow(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow || window.hidden || window.alpha < 0.05 || window.windowLevel != UIWindowLevelNormal) continue;
            NSString *name = NSStringFromClass(window.class);
            if ([name containsString:@"Keyboard"] || [name containsString:@"TextEffects"] || [name containsString:@"Remote"]) continue;
            if (window.rootViewController.viewIfLoaded.window == window) return window;
        }
    }
    return nil;
}

static UIViewController *CLDOLEDVisibleController(UIViewController *controller) {
    while (controller) {
        if (controller.presentedViewController) return nil;
        UIViewController *child = nil;
        if ([controller isKindOfClass:UITabBarController.class]) child = ((UITabBarController *)controller).selectedViewController;
        else if ([controller isKindOfClass:UINavigationController.class]) child = ((UINavigationController *)controller).visibleViewController;
        if (!child || child == controller) break;
        controller = child;
    }
    return controller;
}

static BOOL CLDOLEDHasModalPanel(UIWindow *window) {
    for (UIView *view in window.subviews) {
        if (!view.hidden && view.alpha >= 0.05 && [NSStringFromClass(view.class) isEqualToString:@"CLDPanelView"])
            return YES;
    }
    return NO;
}

static BOOL CLDOLEDIsFeedContext(UIScrollView *table) {
    Class feedController = NSClassFromString(@"AWENewFeedTableViewController");
    if (!feedController) return NO;
    BOOL isFeed = NO;
    for (UIResponder *node = table; node; node = node.nextResponder) {
        if (![node isKindOfClass:UIViewController.class]) continue;
        UIViewController *controller = (UIViewController *)node;
        if (controller.presentedViewController) return NO;
        NSString *name = NSStringFromClass(controller.class);
        if ([name containsString:@"Profile"] || [name containsString:@"Search"] || [name containsString:@"Inbox"] ||
            [name containsString:@"Detail"] || [name containsString:@"Comment"] || [name containsString:@"Live"] ||
            [name containsString:@"Story"] || [name containsString:@"Music"] || [name containsString:@"Settings"]) return NO;
        if ([controller isKindOfClass:feedController]) {
            id nativeTable = CLDSafeKV(controller, @"tableView");
            if (nativeTable == table && (table == controller.viewIfLoaded || [table isDescendantOfView:controller.viewIfLoaded]))
                isFeed = YES;
        }
    }
    return isFeed;
}

static BOOL CLDOLEDHasForeignTransform(CALayer *layer) {
    if (!CATransform3DIsIdentity(layer.transform)) return YES;
    for (NSString *key in layer.animationKeys) {
        if ([key isEqualToString:kOLEDMotionKey]) continue;
        CAAnimation *animation = [layer animationForKey:key];
        if ([animation isKindOfClass:CAAnimationGroup.class]) return YES;
        if ([animation isKindOfClass:CAPropertyAnimation.class] &&
            [((CAPropertyAnimation *)animation).keyPath hasPrefix:@"transform"]) return YES;
    }
    return NO;
}

static CGRect CLDOLEDVisibleFeedRect(UIScrollView *table, UIWindow *window) {
    if (!table || table.window != window || table.dragging || table.tracking || table.decelerating ||
        !CLDOLEDIsFeedContext(table) || CLDOLEDHasForeignTransform(table.layer)) return CGRectNull;
    CGRect frame = [table convertRect:table.bounds toView:window];
    if (CGRectIsEmpty(frame) || !isfinite(frame.size.width) || !isfinite(frame.size.height)) return CGRectNull;
    CGRect visible = CGRectIntersection(frame, window.bounds);
    for (UIView *node = table; node && node != window; node = node.superview) {
        if (node.hidden || node.alpha < 0.05) return CGRectNull;
        if (node != table && node.clipsToBounds)
            visible = CGRectIntersection(visible, [node convertRect:node.bounds toView:window]);
        if (CGRectIsEmpty(visible)) return CGRectNull;
    }
    if (visible.size.width < window.bounds.size.width * 0.7 ||
        visible.size.height < window.bounds.size.height * 0.55 ||
        visible.size.width < frame.size.width * 0.9 ||
        visible.size.height < frame.size.height * 0.8) return CGRectNull;
    return visible;
}

static UIScrollView *CLDOLEDVisibleFeed(UIWindow *window) {
    Class feedTable = NSClassFromString(@"AWENewFeedTableView");
    if (!feedTable || ![feedTable isSubclassOfClass:UIScrollView.class]) return nil;
    UIView *root = CLDOLEDVisibleController(window.rootViewController).viewIfLoaded;
    if (!root || root.window != window) return nil;
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:root];
    UIScrollView *best = nil;
    CGFloat greatest = 0;
    for (NSUInteger index = 0; index < views.count && index < 360; index++) {
        UIView *view = views[index];
        if (view.hidden || view.alpha < 0.05 || view.window != window) continue;
        if ([view isKindOfClass:feedTable]) {
            CGRect frame = CLDOLEDVisibleFeedRect((UIScrollView *)view, window);
            CGFloat area = CGRectIsNull(frame) ? 0 : frame.size.width * frame.size.height;
            if (area > greatest) { best = (UIScrollView *)view; greatest = area; }
            continue;
        }
        [views addObjectsFromArray:view.subviews];
    }
    return best;
}

static BOOL CLDOLEDShiftTransform(CALayer *layer, CGPoint delta, CATransform3D *result) {
    CGSize size = layer.bounds.size;
    CGPoint anchor = layer.anchorPoint;
    if (size.width <= 0 || size.height <= 0 ||
        anchor.x < 0.25 || anchor.x > 0.75 || anchor.y < 0.25 || anchor.y > 0.75) return NO;
    CGFloat xDistance = size.width * (delta.x < 0 ? 1 - anchor.x : anchor.x);
    CGFloat yDistance = size.height * (delta.y < 0 ? 1 - anchor.y : anchor.y);
    CGFloat scale = 1 + MAX(fabs(delta.x) / xDistance, fabs(delta.y) / yDistance);
    if (!isfinite(scale) || scale > 1.04) return NO;
    CATransform3D movement = CATransform3DMakeScale(scale, scale, 1);
    movement.m41 = delta.x;
    movement.m42 = delta.y;
    *result = movement;
    return YES;
}

@implementation CLDBurnInGuard {
    NSTimer *_timer;
    __weak UIScrollView *_shiftedFeed;
    __weak UIWindow *_shiftedWindow;
    CATransform3D _lastShift;
    NSValue *_shiftBounds;
    CFTimeInterval _nextShift;
    CFTimeInterval _sheetHoldUntil;
    NSTimeInterval _interval;
    NSInteger _intensity;
    NSUInteger _step;
    BOOL _suspended;
    BOOL _keyboardShown;
}

+ (instancetype)shared {
    static CLDBurnInGuard *guard;
    static dispatch_once_t once;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    dispatch_once(&once, ^{ guard = [CLDBurnInGuard new]; });
    return guard;
}

- (instancetype)init {
    if ((self = [super init])) {
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserver:self selector:@selector(settingChanged:) name:CLDSettingsDidChangeNotification object:nil];
        [center addObserver:self selector:@selector(settingChanged:) name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
        [center addObserver:self selector:@selector(appBecameActive:) name:UIApplicationDidBecomeActiveNotification object:nil];
        [center addObserver:self selector:@selector(appWillSuspend:) name:UIApplicationWillResignActiveNotification object:nil];
        [center addObserver:self selector:@selector(appWillSuspend:) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [center addObserver:self selector:@selector(sceneDidActivate:) name:UISceneDidActivateNotification object:nil];
        [center addObserver:self selector:@selector(sceneWillDeactivate:) name:UISceneWillDeactivateNotification object:nil];
        [center addObserver:self selector:@selector(windowLeftFront:) name:UIWindowDidResignKeyNotification object:nil];
        [center addObserver:self selector:@selector(windowLeftFront:) name:UIWindowDidBecomeHiddenNotification object:nil];
        [center addObserver:self selector:@selector(keyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
        [center addObserver:self selector:@selector(keyboardDidHide:) name:UIKeyboardDidHideNotification object:nil];
        _lastShift = CATransform3DIdentity;
    }
    return self;
}

- (void)resetShift {
    UIScrollView *feed = _shiftedFeed;
    [feed.layer removeAnimationForKey:kOLEDMotionKey];
    [feed.panGestureRecognizer removeTarget:self action:@selector(feedPan:)];
    _shiftedFeed = nil;
    _shiftedWindow = nil;
    _shiftBounds = nil;
    _lastShift = CATransform3DIdentity;
}

- (void)postponeShift {
    [self resetShift];
    _nextShift = CACurrentMediaTime() + _interval;
}

- (void)refresh {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refresh]; });
        return;
    }
    BOOL enabled = [CLDSettings.shared boolForKey:kOLEDSetting] && !_suspended &&
        UIApplication.sharedApplication.applicationState == UIApplicationStateActive && !UIAccessibilityIsReduceMotionEnabled();
    if (!enabled) {
        [_timer invalidate];
        _timer = nil;
        [self resetShift];
        return;
    }
    NSInteger strength = CLDOLEDIntensity();
    NSTimeInterval interval = CLDOLEDInterval();
    if (!_timer || _intensity != strength || interval != _interval) {
        _intensity = strength;
        _interval = interval;
        _step = 0;
        [self postponeShift];
    }
    if (_timer) return;
    __weak typeof(self) weakSelf = self;
    _timer = [NSTimer timerWithTimeInterval:0.8 repeats:YES block:^(__unused NSTimer *tick) { [weakSelf tick]; }];
    _timer.tolerance = 0.15;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
}

- (void)settingChanged:(__unused NSNotification *)note { [self refresh]; }

- (void)appBecameActive:(__unused NSNotification *)note {
    _suspended = NO;
    [self refresh];
}

- (void)appWillSuspend:(__unused NSNotification *)note {
    _suspended = YES;
    _keyboardShown = NO;
    [self refresh];
}

- (void)sceneDidActivate:(__unused NSNotification *)note { [self refresh]; }

- (void)sceneWillDeactivate:(NSNotification *)note {
    if (_shiftedWindow.windowScene == note.object) [self postponeShift];
}

- (void)windowLeftFront:(NSNotification *)note {
    if (_shiftedWindow == note.object) [self postponeShift];
}

- (void)keyboardWillShow:(NSNotification *)note {
    NSNumber *local = note.userInfo[UIKeyboardIsLocalUserInfoKey];
    if (local && !local.boolValue) return;
    _keyboardShown = YES;
    [self postponeShift];
}

- (void)keyboardDidHide:(NSNotification *)note {
    NSNumber *local = note.userInfo[UIKeyboardIsLocalUserInfoKey];
    if (local && !local.boolValue) return;
    _keyboardShown = NO;
    [self postponeShift];
}

- (void)feedPan:(UIPanGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan || gesture.state == UIGestureRecognizerStateChanged) [self postponeShift];
}

- (void)holdForSheet {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self holdForSheet]; });
        return;
    }
    _sheetHoldUntil = CACurrentMediaTime() + 0.85;
    [self postponeShift];
}

- (void)tick {
    if (_suspended || UIApplication.sharedApplication.applicationState != UIApplicationStateActive || UIAccessibilityIsReduceMotionEnabled()) {
        [self refresh];
        return;
    }
    CFTimeInterval now = CACurrentMediaTime();
    UIWindow *window = CLDOLEDForegroundWindow();
    if (!window || _keyboardShown || now < _sheetHoldUntil || CLDSystemSheetUp() || CLDOLEDHasModalPanel(window) ||
        !CLDOLEDVisibleController(window.rootViewController)) {
        [self postponeShift];
        return;
    }
    UIScrollView *previous = _shiftedFeed;
    if (previous && (window != _shiftedWindow || CGRectIsNull(CLDOLEDVisibleFeedRect(previous, window)) ||
                     !CGRectEqualToRect(previous.layer.bounds, _shiftBounds.CGRectValue))) {
        [self postponeShift];
        return;
    }
    if (now < _nextShift) return;
    _nextShift = now + _interval;
    UIScrollView *feed = CLDOLEDVisibleFeed(window);
    if (previous != feed) [self resetShift];
    if (!feed) return;

    static const CGPoint directions[] = {{-1, 0}, {0, 1}, {1, 0}, {0, -1}};
    CGPoint direction = directions[_step % (sizeof directions / sizeof directions[0])];
    CGPoint delta = CGPointMake(direction.x * _intensity, direction.y * _intensity);
    CATransform3D next;
    if (!CLDOLEDShiftTransform(feed.layer, delta, &next)) return;

    if (_shiftedFeed != feed) {
        _shiftedFeed = feed;
        _shiftedWindow = window;
        [feed.panGestureRecognizer addTarget:self action:@selector(feedPan:)];
    }
    _shiftBounds = [NSValue valueWithCGRect:feed.layer.bounds];
    CATransform3D from = [feed.layer animationForKey:kOLEDMotionKey] ? _lastShift : CATransform3DIdentity;
    CABasicAnimation *shift = [CABasicAnimation animationWithKeyPath:@"transform"];
    shift.fromValue = [NSValue valueWithCATransform3D:from];
    shift.toValue = [NSValue valueWithCATransform3D:next];
    shift.additive = YES;
    shift.duration = 0.8;
    shift.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    shift.fillMode = kCAFillModeForwards;
    shift.removedOnCompletion = NO;
    [feed.layer addAnimation:shift forKey:kOLEDMotionKey];
    _lastShift = next;
    _step++;
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
