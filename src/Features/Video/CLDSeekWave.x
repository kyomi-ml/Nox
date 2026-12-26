// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDRate.h"

typedef NS_ENUM(NSInteger, CLDSeekStyle) {
    CLDSeekFlowing,
    CLDSeekStill,
    CLDSeekJade,
};

static const CGFloat kSeekWavelength = 32;
static const void *kSeekWaveKey = &kSeekWaveKey;
static const void *kSeekClockKey = &kSeekClockKey;
static NSHashTable<UISlider *> *gSeekSliders;
static NSMapTable<UIWindow *, UISlider *> *gSeekSelected;
static BOOL gSeekSuspended;

static UIColor *CLDSeekInk(void) {
    return [CLDTheme colorFromHex:CLDTheme.shared.hub ? 0x79CDB2 : 0x47A76A];
}

static CLDSeekStyle CLDSeekSelectedStyle(void) {
    NSInteger style = [CLDSettings.shared integerForKey:@"seekWave.style"];
    return style >= CLDSeekFlowing && style <= CLDSeekJade ? (CLDSeekStyle)style : CLDSeekFlowing;
}

static BOOL CLDSeekMayAnimate(void) {
    return !UIAccessibilityIsReduceMotionEnabled() && ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] &&
           !NSProcessInfo.processInfo.isLowPowerModeEnabled;
}

static BOOL CLDSeekEnabled(void) {
    return !gSeekSuspended && UIApplication.sharedApplication.applicationState == UIApplicationStateActive &&
           [CLDSettings.shared boolForKey:@"feature.accentTint"] && [CLDSettings.shared boolForKey:@"feature.seekWave"];
}

static double CLDSeekFraction(double value, double minimum, double maximum) {
    double span = maximum - minimum;
    if (!isfinite(value) || !isfinite(span) || span <= 0) return 0;
    return MAX(0, MIN(1, (value - minimum) / span));
}

@interface CLDSeekWaveView : UIView
- (void)drawTrackForSlider:(UISlider *)slider;
- (void)stopMotion;
@end

@implementation CLDSeekWaveView {
    CALayer *_backing;
    CAShapeLayer *_baseline, *_wave, *_ticks, *_thumbMask;
    CALayer *_played;
    CGSize _drawnSize;
    CLDSeekStyle _drawnStyle;
    BOOL _drawnReverse;
    BOOL _drawnTicks;
    CGRect _lastCutout;
    CGFloat _lastFraction;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.isAccessibilityElement = NO;
        self.accessibilityElementsHidden = YES;
        self.clipsToBounds = YES;
        _backing = [CALayer layer];
        _backing.backgroundColor = [UIColor colorWithWhite:0 alpha:0.87].CGColor;
        _baseline = [CAShapeLayer layer];
        _wave = [CAShapeLayer layer];
        _ticks = [CAShapeLayer layer];
        for (CAShapeLayer *line in @[_baseline, _wave, _ticks]) {
            line.fillColor = UIColor.clearColor.CGColor;
            line.lineCap = kCALineCapRound;
        }
        _thumbMask = [CAShapeLayer layer];
        _thumbMask.fillColor = UIColor.blackColor.CGColor;
        _thumbMask.fillRule = kCAFillRuleEvenOdd;
        _played = [CALayer layer];
        _played.masksToBounds = YES;
        [_played addSublayer:_wave];
        [self.layer addSublayer:_backing];
        [self.layer addSublayer:_baseline];
        [self.layer addSublayer:_ticks];
        [self.layer addSublayer:_played];
        self.layer.mask = _thumbMask;
        _lastCutout = CGRectNull;
        _lastFraction = -1;
    }
    return self;
}

- (void)stopMotion {
    [_wave removeAnimationForKey:@"seekFlow"];
}

- (void)prepareTrack:(CGSize)size style:(CLDSeekStyle)style reverse:(BOOL)reverse ticks:(BOOL)ticks {
    CGFloat width = size.width, height = size.height, mid = height / 2;
    BOOL straight = style == CLDSeekJade;
    CGFloat extra = straight ? 0 : kSeekWavelength;
    CGFloat amplitude = MIN(1.7, MAX(0.7, mid - 1.65));
    _backing.frame = CGRectMake(0, 0, width, height);
    _backing.cornerRadius = mid;

    UIBezierPath *track = [UIBezierPath bezierPath];
    [track moveToPoint:CGPointMake(1, mid)];
    [track addLineToPoint:CGPointMake(width - 1, mid)];
    _baseline.path = track.CGPath;
    _baseline.lineWidth = 1.5;

    UIBezierPath *progress = [UIBezierPath bezierPath];
    [progress moveToPoint:CGPointMake(0, mid)];
    if (straight) {
        [progress addLineToPoint:CGPointMake(width, mid)];
    } else {
        for (CGFloat x = 1.5; x < width + extra; x += 1.5) {
            [progress addLineToPoint:CGPointMake(x, mid + amplitude * sin(x / kSeekWavelength * 2 * M_PI))];
        }
        CGFloat x = width + extra;
        [progress addLineToPoint:CGPointMake(x, mid + amplitude * sin(x / kSeekWavelength * 2 * M_PI))];
    }
    _wave.frame = CGRectMake(0, 0, width + extra, height);
    _wave.path = progress.CGPath;
    _wave.lineWidth = straight ? 2.4 : 1.9;

    UIBezierPath *markers = [UIBezierPath bezierPath];
    if (ticks) {
        for (NSInteger index = 1; index < 4; index++) {
            CGFloat x = width * index / 4.0;
            [markers moveToPoint:CGPointMake(x, mid - 2.25)];
            [markers addLineToPoint:CGPointMake(x, mid + 2.25)];
        }
    }
    _ticks.path = markers.CGPath;
    _ticks.lineWidth = 0.75;
    _drawnSize = size;
    _drawnStyle = style;
    _drawnReverse = reverse;
    _drawnTicks = ticks;
    _lastFraction = -1;
    _lastCutout = CGRectNull;
    [self stopMotion];
}

- (void)drawTrackForSlider:(UISlider *)slider {
    CGRect bounds = slider.bounds;
    CGRect track = [slider trackRectForBounds:bounds];
    CGRect start = [slider thumbRectForBounds:bounds trackRect:track value:slider.minimumValue];
    CGRect finish = [slider thumbRectForBounds:bounds trackRect:track value:slider.maximumValue];
    CGRect thumb = [slider thumbRectForBounds:bounds trackRect:track value:slider.value];
    CGFloat first = CGRectGetMidX(start), last = CGRectGetMidX(finish);
    if (!isfinite(first) || !isfinite(last) || !isfinite(CGRectGetMidY(track))) { self.hidden = YES; [self stopMotion]; return; }
    BOOL reverse = last < first;
    if (fabs(last - first) < 1) {
        reverse = slider.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        first = CGRectGetMinX(track);
        last = CGRectGetMaxX(track);
    }
    CGFloat left = MAX(CGRectGetMinX(bounds), MIN(first, last));
    CGFloat right = MIN(CGRectGetMaxX(bounds), MAX(first, last));
    CGFloat height = MIN(9, MAX(5, CGRectGetHeight(track) + 3));
    if (!isfinite(left) || !isfinite(right) || right <= left || !isfinite(height)) {
        self.hidden = YES;
        [self stopMotion];
        return;
    }
    CGRect box = CGRectIntersection(bounds, CGRectMake(left, CGRectGetMidY(track) - height / 2, right - left, height));
    if (CGRectIsNull(box) || !isfinite(box.size.width) || box.size.width < 18 || box.size.height < 3) {
        self.hidden = YES;
        [self stopMotion];
        return;
    }
    self.hidden = NO;
    if (!CGRectEqualToRect(self.frame, box)) self.frame = box;
    CGSize size = box.size;
    CLDSeekStyle style = CLDSeekSelectedStyle();
    BOOL ticks = [CLDSettings.shared boolForKey:@"seekWave.ticks"];
    BOOL flowing = style == CLDSeekFlowing && CLDSeekMayAnimate() && !slider.isTracking;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!CGSizeEqualToSize(_drawnSize, size) || _drawnStyle != style || _drawnReverse != reverse || _drawnTicks != ticks) {
        [self prepareTrack:size style:style reverse:reverse ticks:ticks];
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    UIColor *color = style == CLDSeekJade ? CLDSeekInk() : CLDTheme.shared.accentBright;
    if (!_wave.strokeColor || !CGColorEqualToColor(_wave.strokeColor, color.CGColor)) {
        _wave.strokeColor = color.CGColor;
        _baseline.strokeColor = [color colorWithAlphaComponent:0.36].CGColor;
        _ticks.strokeColor = [color colorWithAlphaComponent:0.7].CGColor;
    }

    CGFloat fraction = CLDSeekFraction(slider.value, slider.minimumValue, slider.maximumValue);
    if (fabs(fraction - _lastFraction) > 0.0002) {
        CGFloat playedWidth = size.width * fraction;
        CGFloat offset = reverse ? size.width - playedWidth : 0;
        _played.frame = CGRectMake(offset, 0, playedWidth, size.height);
        _played.bounds = CGRectMake(offset, 0, playedWidth, size.height);
        _lastFraction = fraction;
    }

    CGRect cutout = CGRectNull;
    if (!CGRectIsEmpty(thumb) && isfinite(CGRectGetWidth(thumb)) && isfinite(CGRectGetHeight(thumb))) {
        CGRect local = CGRectOffset(CGRectInset(thumb, -0.75, -0.4), -box.origin.x, -box.origin.y);
        cutout = CGRectIntersection(local, self.bounds);
    }
    if (!_thumbMask.path || !CGRectEqualToRect(_lastCutout, cutout)) {
        UIBezierPath *mask = [UIBezierPath bezierPathWithRect:self.bounds];
        if (!CGRectIsEmpty(cutout)) [mask appendPath:[UIBezierPath bezierPathWithRect:cutout]];
        _thumbMask.frame = self.bounds;
        _thumbMask.path = mask.CGPath;
        _lastCutout = cutout;
    }
    if (!flowing) {
        [self stopMotion];
    } else if (![_wave animationForKey:@"seekFlow"]) {
        CABasicAnimation *motion = [CABasicAnimation animationWithKeyPath:@"position.x"];
        motion.fromValue = @(_wave.position.x);
        motion.toValue = @(_wave.position.x - kSeekWavelength);
        motion.duration = 2.2;
        motion.repeatCount = HUGE_VALF;
        CLDCapRate(motion, 60);
        [_wave addAnimation:motion forKey:@"seekFlow"];
    }
    [CATransaction commit];
}
@end

static double CLDSeekVisibleScore(UISlider *slider, UIWindow *window) {
    if (!slider || !window.isKeyWindow || slider.window != window ||
        window.windowScene.activationState != UISceneActivationStateForegroundActive || !slider.userInteractionEnabled) return 0;
    for (UIView *view = slider; view && view != window; view = view.superview) {
        if (view.hidden || view.alpha < 0.08) return 0;
    }
    CGRect rect = [slider convertRect:slider.bounds toView:window];
    if (CGRectIsEmpty(rect)) return 0;
    CGRect visible = CGRectIntersection(rect, window.bounds);
    for (UIView *parent = slider.superview; parent && parent != window && !CGRectIsEmpty(visible); parent = parent.superview) {
        if (parent.clipsToBounds) visible = CGRectIntersection(visible, [parent convertRect:parent.bounds toView:window]);
    }
    if (CGRectIsEmpty(visible) || CGRectGetWidth(visible) < CGRectGetWidth(rect) * 0.75 ||
        CGRectGetHeight(visible) < CGRectGetHeight(rect) * 0.65) return 0;
    UIView *hit = [window hitTest:CGPointMake(CGRectGetMidX(visible), CGRectGetMidY(visible)) withEvent:nil];
    if (!hit || (![hit isDescendantOfView:slider] && ![slider isDescendantOfView:hit])) return 0;
    double score = CGRectGetWidth(visible) * CGRectGetHeight(visible) / (CGRectGetWidth(rect) * CGRectGetHeight(rect));
    return slider.isTracking ? score + 2 : score;
}

static void CLDSeekRemove(UISlider *slider) {
    CLDSeekWaveView *overlay = objc_getAssociatedObject(slider, kSeekWaveKey);
    if (!overlay) return;
    [overlay stopMotion];
    [overlay removeFromSuperview];
    objc_setAssociatedObject(slider, kSeekWaveKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDSeekDraw(UISlider *slider) {
    CLDSeekWaveView *overlay = objc_getAssociatedObject(slider, kSeekWaveKey);
    if (!overlay) {
        overlay = [CLDSeekWaveView new];
        objc_setAssociatedObject(slider, kSeekWaveKey, overlay, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (overlay.superview != slider) {
        [slider addSubview:overlay];
    } else if (slider.subviews.lastObject != overlay) {
        [slider bringSubviewToFront:overlay];
    }
    [overlay drawTrackForSlider:slider];
}

static void CLDSeekElect(UIWindow *window) {
    if (!window) return;
    UISlider *previous = [gSeekSelected objectForKey:window];
    UISlider *winner = nil;
    double score = 0;
    if (CLDSeekEnabled()) {
        double previousScore = CLDSeekVisibleScore(previous, window);
        winner = previousScore > 0 ? previous : nil;
        score = previousScore;
        for (UISlider *slider in gSeekSliders.allObjects) {
            if (slider == previous || slider.window != window) continue;
            double candidate = CLDSeekVisibleScore(slider, window);
            if (candidate > score) { winner = slider; score = candidate; }
        }
    }
    if (previous != winner) CLDSeekRemove(previous);
    if (winner) {
        [gSeekSelected setObject:winner forKey:window];
        CLDSeekDraw(winner);
    } else {
        [gSeekSelected removeObjectForKey:window];
    }
}

static void CLDSeekRefresh(void) {
    NSMutableSet<UIWindow *> *windows = [NSMutableSet set];
    for (UIWindow *window in gSeekSelected.keyEnumerator) if (window) [windows addObject:window];
    for (UISlider *slider in gSeekSliders.allObjects) {
        if (slider.window) [windows addObject:slider.window];
        else CLDSeekRemove(slider);
    }
    for (UIWindow *window in windows) CLDSeekElect(window);
}

static void CLDSeekLayout(UISlider *slider) {
    if (!NSThread.isMainThread || ![slider isKindOfClass:UISlider.class]) return;
    if (!slider.window) { CLDSeekRemove(slider); return; }
    [gSeekSliders addObject:slider];
    CLDSeekElect(slider.window);
}

static void CLDSeekValue(UISlider *slider) {
    if (!NSThread.isMainThread || ![slider isKindOfClass:UISlider.class] || !slider.window) return;
    UIWindow *window = slider.window;
    UISlider *selected = [gSeekSelected objectForKey:window];
    if (!CLDSeekEnabled()) {
        if (selected) CLDSeekElect(window);
        return;
    }

    // Value updates can recover the selection after a temporary loss of visibility.
    CFTimeInterval now = CACurrentMediaTime();
    NSNumber *last = objc_getAssociatedObject(window, kSeekClockKey);
    if (!last || now - last.doubleValue > 0.24) {
        objc_setAssociatedObject(window, kSeekClockKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [gSeekSliders addObject:slider];
        CLDSeekElect(window);
    } else if (selected == slider) {
        CLDSeekDraw(slider);
    }
}

%hook AWEFeedPlayerBottomProgressBar
- (void)layoutSubviews { %orig; CLDSeekLayout((UISlider *)self); }
- (void)didMoveToWindow { %orig; CLDSeekLayout((UISlider *)self); }
- (void)setHidden:(BOOL)hidden { %orig; CLDSeekLayout((UISlider *)self); }
- (void)setValue:(float)value { %orig; CLDSeekValue((UISlider *)self); }
- (void)setValue:(float)value animated:(BOOL)animated { %orig; CLDSeekValue((UISlider *)self); }
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled() || !objc_getClass("AWEFeedPlayerBottomProgressBar")) return;
    gSeekSliders = [NSHashTable weakObjectsHashTable];
    gSeekSelected = [NSMapTable weakToWeakObjectsMapTable];
    %init;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                           NSProcessInfoPowerStateDidChangeNotification, UIWindowDidBecomeKeyNotification,
                                           UIWindowDidResignKeyNotification, UISceneDidActivateNotification]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                             usingBlock:^(__unused NSNotification *note) { CLDSeekRefresh(); }];
        }
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { gSeekSuspended = YES; CLDSeekRefresh(); }];
        [center addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { gSeekSuspended = YES; CLDSeekRefresh(); }];
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { gSeekSuspended = NO; CLDSeekRefresh(); }];
        [center addObserverForName:UISceneWillDeactivateNotification object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(NSNotification *note) {
            for (UIWindow *window in gSeekSelected.keyEnumerator.allObjects) {
                if (window.windowScene == note.object) {
                    CLDSeekRemove([gSeekSelected objectForKey:window]);
                    [gSeekSelected removeObjectForKey:window];
                }
            }
        }];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
