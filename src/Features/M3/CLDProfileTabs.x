// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDProfileCorner.h"
#import "CLDSafeKV.h"

typedef NS_ENUM(NSInteger, CLDProfileTabsStyle) {
    CLDProfileTabsGlide,
    CLDProfileTabsStill,
    CLDProfileTabsAccentLine,
    CLDProfileTabsNative,
};

static const void *kProfileRail = &kProfileRail;
static NSHashTable<UIView *> *gProfileBars;
static NSHashTable<UIScene *> *gInactiveProfileScenes;
static Class gProfileBarClass;
static BOOL gProfileRailInactive;

@class CLDProfileTabRail;
static void CLDProfileTabsSync(UIView *bar);

@interface CLDProfileTabRail : NSObject
@property (nonatomic, weak) UIView *bar;
@property (nonatomic, weak) UIScrollView *scroll;
@property (nonatomic, weak) UIView *selected;
@property (nonatomic, weak) UIView *nativeIndicator;
@property (nonatomic) float nativeOpacity;
@property (nonatomic, strong) UIView *track;
@property (nonatomic, strong) UIView *indicator;
@property (nonatomic, strong) NSHashTable<UIControl *> *controls;
@property (nonatomic) CLDProfileTabsStyle lastStyle;
@property (nonatomic) CGRect lastTarget;
- (void)controlDidActivate:(UIControl *)sender;
@end

@implementation CLDProfileTabRail
- (instancetype)init {
    if ((self = [super init])) {
        _track = [UIView new];
        _track.userInteractionEnabled = NO;
        _track.accessibilityElementsHidden = YES;
        _track.layer.cornerCurve = kCACornerCurveContinuous;
        _indicator = [UIView new];
        _indicator.userInteractionEnabled = NO;
        _indicator.accessibilityElementsHidden = YES;
        _indicator.layer.cornerCurve = kCACornerCurveContinuous;
        [_track addSubview:_indicator];
        _controls = [NSHashTable weakObjectsHashTable];
        _lastStyle = CLDProfileTabsNative;
        _lastTarget = CGRectNull;
    }
    return self;
}

- (void)controlDidActivate:(UIControl *)sender {
    if (![self.controls containsObject:sender]) return;
    __weak CLDProfileTabRail *weakRail = self;
    void (^refresh)(void) = ^{
        CLDProfileTabRail *rail = weakRail;
        UIView *bar = rail.bar;
        if (bar && objc_getAssociatedObject(bar, kProfileRail) == rail) CLDProfileTabsSync(bar);
    };
    dispatch_async(dispatch_get_main_queue(), refresh);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.14 * NSEC_PER_SEC)), dispatch_get_main_queue(), refresh);
}
@end

static CLDProfileTabsStyle CLDProfileTabsCurrentStyle(void) {
    NSInteger style = [CLDSettings.shared integerForKey:@"profile.tabsStyle"];
    return style >= CLDProfileTabsGlide && style <= CLDProfileTabsNative ? (CLDProfileTabsStyle)style : CLDProfileTabsGlide;
}

static BOOL CLDProfileTabsCanShow(UIView *bar) {
    UIWindow *window = bar.window;
    UIWindowScene *scene = window.windowScene;
    if (gProfileRailInactive || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        !window.isKeyWindow || !scene || scene.activationState != UISceneActivationStateForegroundActive ||
        [gInactiveProfileScenes containsObject:scene] ||
        ![CLDSettings.shared boolForKey:@"feature.m3Profile"]) return NO;
    for (UIView *ancestor = bar; ancestor && ancestor != window; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.06) return NO;
    }
    return YES;
}

static BOOL CLDProfileTabButton(UIView *view) {
    if (view.isHidden || view.alpha < 0.06 ||
        CGRectGetWidth(view.bounds) < 22 || CGRectGetHeight(view.bounds) < 17) return NO;
    NSString *name = [NSStringFromClass(view.class) componentsSeparatedByString:@"."].lastObject;
    return ([name hasPrefix:@"TTKProfileTab"] || ([name hasPrefix:@"_TtC"] && [name containsString:@"TTKProfileTab"])) &&
           [name hasSuffix:@"Button"];
}

static BOOL CLDProfileTabSelected(UIView *button) {
    if ([button isKindOfClass:UIControl.class] && ((UIControl *)button).isSelected) return YES;
    if ((button.accessibilityTraits & UIAccessibilityTraitSelected) != 0) return YES;
    id selected = CLDSafeKV(button, @"isSelected") ?: CLDSafeKV(button, @"selected");
    return [selected isKindOfClass:NSNumber.class] && [selected boolValue];
}

static UIView *CLDProfileTabNativeIndicator(UIScrollView *scroll, UIView *owned, CGRect allButtons) {
    UIView *best = nil;
    BOOL ambiguous = NO;
    for (UIView *view in scroll.subviews) {
        if (view == owned || view.hidden || view.alpha < 0.06) continue;
        CGRect rect = view.frame;
        CGFloat width = CGRectGetWidth(rect), height = CGRectGetHeight(rect);
        if (!isfinite(width) || !isfinite(height) || height <= 0 || height > 4 || width < 15 ||
            width > CGRectGetWidth(allButtons) * 0.74 ||
            fabs(CGRectGetMidY(rect) - CGRectGetMaxY(allButtons)) > 11) continue;
        if (CGRectGetMidX(rect) < CGRectGetMinX(allButtons) || CGRectGetMidX(rect) > CGRectGetMaxX(allButtons)) continue;
        NSString *name = NSStringFromClass(view.class).lowercaseString;
        if ([name containsString:@"indicator"] || [name containsString:@"underline"]) return view;
        if (!best) best = view;
        else ambiguous = YES;
    }
    return ambiguous ? nil : best;
}

static UIView *CLDProfileTabSelection(NSArray<UIView *> *buttons, UIScrollView *scroll, UIView *nativeIndicator) {
    NSMutableArray<UIView *> *marked = [NSMutableArray array];
    for (UIView *button in buttons) {
        if (CLDProfileTabSelected(button)) [marked addObject:button];
    }
    if (marked.count == 1) return marked.firstObject;
    if (!nativeIndicator) return nil;

    NSArray<UIView *> *candidates = marked.count ? marked : buttons;
    CGFloat markerX = CGRectGetMidX(nativeIndicator.frame);
    CGFloat distance = CGFLOAT_MAX;
    UIView *chosen = nil;
    for (UIView *button in candidates) {
        CGRect rect = [button convertRect:button.bounds toView:scroll];
        CGFloat d = fabs(CGRectGetMidX(rect) - markerX);
        if (d < distance && d <= CGRectGetWidth(rect) * 0.66) {
            distance = d;
            chosen = button;
        }
    }
    return chosen;
}

static const UIControlEvents kProfileRailEvents = UIControlEventTouchUpInside | UIControlEventValueChanged;

static void CLDProfileTabsRemove(UIView *bar) {
    CLDProfileTabRail *rail = objc_getAssociatedObject(bar, kProfileRail);
    if (!rail) return;
    for (UIControl *control in rail.controls.allObjects) {
        [control removeTarget:rail action:@selector(controlDidActivate:) forControlEvents:kProfileRailEvents];
    }
    [rail.controls removeAllObjects];
    if (rail.nativeIndicator && rail.nativeIndicator.layer.opacity == 0)
        rail.nativeIndicator.layer.opacity = rail.nativeOpacity;
    [rail.indicator.layer removeAllAnimations];
    [rail.track removeFromSuperview];
    objc_setAssociatedObject(bar, kProfileRail, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDProfileTabsBindControls(CLDProfileTabRail *rail, NSArray<UIView *> *buttons) {
    for (UIControl *control in rail.controls.allObjects) {
        if ([buttons indexOfObjectIdenticalTo:control] != NSNotFound) continue;
        [control removeTarget:rail action:@selector(controlDidActivate:) forControlEvents:kProfileRailEvents];
        [rail.controls removeObject:control];
    }
    for (UIView *button in buttons) {
        if (![button isKindOfClass:UIControl.class]) continue;
        UIControl *control = (UIControl *)button;
        if ([rail.controls containsObject:control]) continue;
        [control addTarget:rail action:@selector(controlDidActivate:) forControlEvents:kProfileRailEvents];
        [rail.controls addObject:control];
    }
}

static CGRect CLDProfileTrackRect(CGRect tabs) {
    CGFloat height = MIN(CGRectGetHeight(tabs), 40);
    return CGRectMake(CGRectGetMinX(tabs) - 4, CGRectGetMidY(tabs) - height / 2,
                      CGRectGetWidth(tabs) + 8, height);
}

static CGRect CLDProfileIndicatorRect(CGRect button, CGRect track, CLDProfileTabsStyle style) {
    CGFloat left = CGRectGetMinX(button) - CGRectGetMinX(track);
    CGFloat width = CGRectGetWidth(button);
    CGFloat height = CGRectGetHeight(track);
    if (CLDTheme.shared.hub && style != CLDProfileTabsStill) {
        CGFloat line = MIN(46, width * 0.63);
        return CGRectMake(left + (width - line) / 2, height - 2.5, line, 2.5);
    }
    if (style == CLDProfileTabsAccentLine) {
        CGFloat line = MIN(30, width * 0.56);
        return CGRectMake(left + (width - line) / 2, height - 4, line, 2);
    }
    return CGRectMake(left + 2, 3, MAX(1, width - 4), MAX(1, height - 6));
}

static void CLDProfileTabsMove(CLDProfileTabRail *rail, UIView *selected, CGRect target, CLDProfileTabsStyle style) {
    UIView *view = rail.indicator;
    if (!selected || CGRectIsEmpty(target)) {
        [view.layer removeAllAnimations];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        view.hidden = YES;
        rail.selected = nil;
        rail.lastTarget = CGRectNull;
        return;
    }
    BOOL allowMotion = style == CLDProfileTabsGlide && !UIAccessibilityIsReduceMotionEnabled() &&
                       ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] && ![CLDSettings.shared perfMode];
    BOOL changed = !CGRectEqualToRect(rail.lastTarget, target);
    if (!changed && rail.lastStyle == style && !view.hidden && allowMotion) {
        rail.selected = selected;
        return;
    }
    CALayer *layer = view.layer;
    CALayer *presented = layer.presentationLayer ?: layer;
    CGPoint oldPosition = presented.position;
    CGRect oldBounds = presented.bounds;
    BOOL animate = changed && allowMotion && !view.hidden && rail.selected && rail.selected != selected &&
                   rail.lastStyle == style && !CGRectIsNull(rail.lastTarget);
    [layer removeAnimationForKey:@"profileTabPosition"];
    [layer removeAnimationForKey:@"profileTabSize"];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    view.hidden = NO;
    view.frame = target;
    layer.cornerRadius = CLDProfileRadius(CGRectGetWidth(target), CGRectGetHeight(target));
    if (animate) {
        CGFloat travel = fabs(layer.position.x - oldPosition.x);
        CFTimeInterval duration = MIN(0.30, MAX(0.16, 0.16 + travel * 0.00055));
        CAMediaTimingFunction *ease = [CAMediaTimingFunction functionWithControlPoints:0.22 :0.8 :0.27 :1.0];
        CABasicAnimation *position = [CABasicAnimation animationWithKeyPath:@"position"];
        position.fromValue = [NSValue valueWithCGPoint:oldPosition];
        position.toValue = [NSValue valueWithCGPoint:layer.position];
        position.duration = duration;
        position.timingFunction = ease;
        [layer addAnimation:position forKey:@"profileTabPosition"];
        CABasicAnimation *size = [CABasicAnimation animationWithKeyPath:@"bounds"];
        size.fromValue = [NSValue valueWithCGRect:oldBounds];
        size.toValue = [NSValue valueWithCGRect:layer.bounds];
        size.duration = duration;
        size.timingFunction = ease;
        [layer addAnimation:size forKey:@"profileTabSize"];
    }
    [CATransaction commit];
    rail.selected = selected;
    rail.lastTarget = target;
    rail.lastStyle = style;
}

static void CLDProfileTabsSync(UIView *bar) {
    if (!NSThread.isMainThread || ![bar isKindOfClass:gProfileBarClass]) return;
    [gProfileBars addObject:bar];
    CLDProfileTabsStyle style = CLDProfileTabsCurrentStyle();
    if (style == CLDProfileTabsNative || !CLDProfileTabsCanShow(bar)) { CLDProfileTabsRemove(bar); return; }

    UIScrollView *scroll = nil;
    NSMutableArray<UIView *> *buttons = nil;
    for (UIView *child in bar.subviews) {
        if (![child isKindOfClass:UIScrollView.class] || child.hidden || child.alpha < 0.06) continue;
        NSMutableArray<UIView *> *candidate = [NSMutableArray array];
        for (UIView *view in child.subviews) if (CLDProfileTabButton(view)) [candidate addObject:view];
        if (candidate.count >= 2 && candidate.count <= 12) {
            scroll = (UIScrollView *)child;
            buttons = candidate;
            break;
        }
    }
    if (!scroll) { CLDProfileTabsRemove(bar); return; }

    CGRect unionRect = CGRectNull;
    for (UIView *button in buttons) unionRect = CGRectUnion(unionRect, [button convertRect:button.bounds toView:scroll]);
    if (CGRectIsEmpty(unionRect) || !isfinite(CGRectGetWidth(unionRect)) || !isfinite(CGRectGetHeight(unionRect))) {
        CLDProfileTabsRemove(bar);
        return;
    }

    CLDProfileTabRail *rail = objc_getAssociatedObject(bar, kProfileRail);
    if (rail && rail.scroll != scroll) {
        CLDProfileTabsRemove(bar);
        rail = nil;
    }
    if (!rail) {
        rail = [CLDProfileTabRail new];
        rail.bar = bar;
        rail.scroll = scroll;
        objc_setAssociatedObject(bar, kProfileRail, rail, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIView *nativeIndicator = CLDProfileTabNativeIndicator(scroll, rail.track, unionRect);
    if (!nativeIndicator && rail.nativeIndicator.superview == scroll) nativeIndicator = rail.nativeIndicator;
    UIView *anchor = buttons.firstObject;
    NSArray<UIView *> *siblings = scroll.subviews;
    NSUInteger firstIndex = [siblings indexOfObjectIdenticalTo:anchor];
    NSUInteger nativeIndex = nativeIndicator ? [siblings indexOfObjectIdenticalTo:nativeIndicator] : NSNotFound;
    NSUInteger railIndex = [siblings indexOfObjectIdenticalTo:rail.track];
    if (firstIndex == NSNotFound) { CLDProfileTabsRemove(bar); return; }
    if (nativeIndex < firstIndex) {
        anchor = nativeIndicator;
        firstIndex = nativeIndex;
    }
    if (rail.track.superview != scroll || railIndex >= firstIndex) [scroll insertSubview:rail.track belowSubview:anchor];
    CGFloat depth = nativeIndicator ? nativeIndicator.layer.zPosition : buttons.firstObject.layer.zPosition;
    for (UIView *button in buttons) depth = MIN(depth, button.layer.zPosition);
    if (rail.track.layer.zPosition != depth) rail.track.layer.zPosition = depth;

    CLDProfileTabsBindControls(rail, buttons);
    CGRect track = CLDProfileTrackRect(unionRect);
    if (!CGRectEqualToRect(rail.track.frame, track)) rail.track.frame = track;
    rail.track.layer.cornerRadius = CLDProfileRadius(CGRectGetWidth(track), CGRectGetHeight(track));
    UIColor *accent = CLDTheme.shared.accentBright;
    BOOL underline = CLDTheme.shared.hub && style != CLDProfileTabsStill;
    rail.track.backgroundColor = underline ? UIColor.clearColor :
        [accent colorWithAlphaComponent:style == CLDProfileTabsAccentLine ? 0.045 : 0.10];
    rail.indicator.backgroundColor = (underline || style == CLDProfileTabsAccentLine) ? accent : [accent colorWithAlphaComponent:0.24];
    UIView *selected = CLDProfileTabSelection(buttons, scroll, nativeIndicator);
    CGRect tab = selected ? [selected convertRect:selected.bounds toView:scroll] : CGRectNull;
    CGRect target = selected ? CLDProfileIndicatorRect(tab, track, style) : CGRectNull;
    CLDProfileTabsMove(rail, selected, target, style);
    if (rail.nativeIndicator != nativeIndicator) {
        if (rail.nativeIndicator && rail.nativeIndicator.layer.opacity == 0)
            rail.nativeIndicator.layer.opacity = rail.nativeOpacity;
        rail.nativeIndicator = nativeIndicator;
        rail.nativeOpacity = nativeIndicator.layer.opacity;
    }
    if (nativeIndicator) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (nativeIndicator.layer.opacity > 0) rail.nativeOpacity = nativeIndicator.layer.opacity;
        nativeIndicator.layer.opacity = CGRectIsNull(target) ? rail.nativeOpacity : 0;
        [CATransaction commit];
    }
}

static void CLDProfileTabsRefresh(void) {
    for (UIView *bar in gProfileBars.allObjects) CLDProfileTabsSync(bar);
}

static char CLDProfileTabsIndexType(Class owner) {
    Method method = class_getInstanceMethod(owner, @selector(setSelectedIndex:));
    if (!method || method_getNumberOfArguments(method) != 3) return 0;
    char result[16] = {0}, index[16] = {0};
    method_getReturnType(method, result, sizeof result);
    method_getArgumentType(method, 2, index, sizeof index);
    return result[0] == 'v' ? index[0] : 0;
}

%group ProfileTabsLayout
%hook TTKProfileTabBarView
- (void)layoutSubviews { %orig; CLDProfileTabsSync((UIView *)self); }
- (void)didMoveToWindow { %orig; CLDProfileTabsSync((UIView *)self); }
- (void)setHidden:(BOOL)hidden { %orig; CLDProfileTabsSync((UIView *)self); }
%end
%end

%group ProfileTabsIndexInteger
%hook TTKProfileTabBarView
- (void)setSelectedIndex:(NSInteger)selectedIndex { %orig; CLDProfileTabsSync((UIView *)self); }
%end
%end

%group ProfileTabsIndexInt
%hook TTKProfileTabBarView
- (void)setSelectedIndex:(int)selectedIndex { %orig; CLDProfileTabsSync((UIView *)self); }
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class bar = objc_getClass("TTKProfileTabBarView") ?:
                objc_getClass("_TtC25TikTokProfilePlatformImpl20TTKProfileTabBarView") ?:
                objc_getClass("_TtC21TikTokUserProfileImpl20TTKProfileTabBarView");
    if (!bar || ![bar isSubclassOfClass:UIView.class]) return;
    gProfileBarClass = bar;
    gProfileBars = [NSHashTable weakObjectsHashTable];
    gInactiveProfileScenes = [NSHashTable weakObjectsHashTable];
    %init(ProfileTabsLayout, TTKProfileTabBarView = bar);
    char indexType = CLDProfileTabsIndexType(bar);
    if (indexType == @encode(NSInteger)[0]) %init(ProfileTabsIndexInteger, TTKProfileTabBarView = bar);
    if (indexType == @encode(int)[0]) %init(ProfileTabsIndexInt, TTKProfileTabBarView = bar);

    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                      UIWindowDidBecomeKeyNotification, UIWindowDidResignKeyNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { CLDProfileTabsRefresh(); }];
    }
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            gProfileRailInactive = YES;
            CLDProfileTabsRefresh();
        }];
    }
    [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) { gProfileRailInactive = NO; CLDProfileTabsRefresh(); }];
    [center addObserverForName:UISceneWillDeactivateNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        if ([note.object isKindOfClass:UIScene.class]) [gInactiveProfileScenes addObject:note.object];
        CLDProfileTabsRefresh();
    }];
    [center addObserverForName:UISceneDidActivateNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        if ([note.object isKindOfClass:UIScene.class]) [gInactiveProfileScenes removeObject:note.object];
        CLDProfileTabsRefresh();
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
