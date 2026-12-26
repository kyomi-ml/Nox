// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "CLDTheme.h"
#import "CLDGlassTabLens.h"

BOOL CLDModDisabled(void);

@interface CLDFeedTabDecoration : NSObject
@property (nonatomic, weak) UIView *displayedItem;
@property (nonatomic, weak) CALayer *nativeMarker;
@property (nonatomic, strong) CALayer *rail;
@property (nonatomic, strong) CALayer *indicator;
@property (nonatomic, weak) UIView *glassHost;
@property (nonatomic, weak) UIVisualEffectView *backdrop;
@property (nonatomic, strong) CLDGlassTabLens *lens;
@property (nonatomic) BOOL pending;
@end
@implementation CLDFeedTabDecoration @end

static const void *kFeedTabState = &kFeedTabState;
static NSHashTable<UIView *> *gFeedTabControls;
static Class gFeedTabItemClass;
static BOOL gFeedTabsSuspended;

static NSArray *CLDFeedTabItems(UIView *control) {
    id items = CLDSafeKV(control, @"itemList");
    return [items isKindOfClass:NSArray.class] && [items count] <= 24 ? items : @[];
}

static BOOL CLDFeedTabIsVisible(UIView *view, UIView *control) {
    if (CGRectIsEmpty(view.bounds) || ![view isDescendantOfView:control]) return NO;
    for (UIView *part = view; part; part = part.superview) {
        if (part.hidden || part.alpha < 0.06) return NO;
        if (part == control) return YES;
    }
    return NO;
}

static UIView *CLDFeedTabLabel(UIView *item) {
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithArray:item.subviews];
    UIView *best = nil;
    CGFloat bestArea = 0;
    for (NSUInteger i = 0; i < queue.count && i < 38; i++) {
        UIView *view = queue[i];
        if (view.hidden || view.alpha < 0.06) continue;
        if ([view isKindOfClass:UILabel.class] && ((UILabel *)view).text.length) {
            CGSize size = view.bounds.size;
            CGFloat area = size.width * size.height;
            if (area > bestArea) { best = view; bestArea = area; }
        }
        [queue addObjectsFromArray:view.subviews];
    }
    return best ?: item;
}

static void CLDFeedTabClear(CLDFeedTabDecoration *state) {
    CLDRemoveGlassBackdrop(state.glassHost);
    state.glassHost = nil;
    [state.lens reset];
    [state.lens removeFromSuperview];
    state.nativeMarker.hidden = NO;
    state.nativeMarker = nil;
    [state.rail removeFromSuperlayer];
    [state.indicator removeFromSuperlayer];
    [state.indicator removeAllAnimations];
    state.displayedItem = nil;
}

static BOOL CLDFeedTabEnabled(UIView *control) {
    UIWindow *window = control.window;
    return !gFeedTabsSuspended && window.isKeyWindow && !control.hidden && control.alpha >= 0.06 &&
           UIApplication.sharedApplication.applicationState == UIApplicationStateActive &&
           window.windowScene.activationState == UISceneActivationStateForegroundActive &&
           [CLDSettings.shared boolForKey:@"feature.feedTopTabs"] && [CLDSettings.shared boolForKey:@"topTabs.new"];
}

static CALayer *CLDFeedTabLayer(NSString *name) {
    CALayer *layer = [CALayer layer];
    layer.name = name;
    layer.cornerCurve = kCACornerCurveContinuous;
    layer.allowsEdgeAntialiasing = YES;
    return layer;
}

static void CLDFeedTabUpdate(UIView *control, CLDFeedTabDecoration *state) {
    if (!CLDFeedTabEnabled(control)) { CLDFeedTabClear(state); return; }
    NSMutableArray<UIView *> *visible = [NSMutableArray array];
    NSArray *items = CLDFeedTabItems(control);
    for (id object in items) {
        if ([object isKindOfClass:gFeedTabItemClass] && CLDFeedTabIsVisible(object, control))
            [visible addObject:object];
    }
    id index = CLDSafeKV(control, @"selectedIndex");
    NSInteger selectedIndex = [index isKindOfClass:NSNumber.class] ? [index integerValue] : NSNotFound;
    id selectedItem = selectedIndex >= 0 && (NSUInteger)selectedIndex < items.count ? items[(NSUInteger)selectedIndex] : nil;
    if (!selectedItem || [visible indexOfObjectIdenticalTo:selectedItem] == NSNotFound || visible.count < 2) {
        CLDFeedTabClear(state);
        return;
    }
    UIView *selected = selectedItem;
    UIView *host = selected.superview;
    for (UIView *item in visible) {
        while (host != control && host && ![item isDescendantOfView:host]) host = host.superview;
    }
    if (!host) { CLDFeedTabClear(state); return; }

    CGRect rail = CGRectNull;
    CGRect target = CGRectNull;
    CGFloat depth = 0;
    CGRect viewport = CGRectIntersection(host.bounds, [control convertRect:control.bounds toView:host]);
    if (CGRectIsEmpty(viewport)) { CLDFeedTabClear(state); return; }
    for (UIView *item in visible) {
        UIView *branch = item;
        while (branch.superview && branch.superview != host) branch = branch.superview;
        depth = MIN(depth, branch.layer.zPosition);
        UIView *label = CLDFeedTabLabel(item);
        CGRect box = [label convertRect:label.bounds toView:host];
        CGRect clipped = CGRectIntersection(box, viewport);
        if (CGRectIsEmpty(clipped)) continue;
        rail = CGRectUnion(rail, clipped);
        if (item == selected) target = CGRectIntersection(CGRectInset(box, -8, -4), viewport);
    }
    if (CGRectIsEmpty(rail) || CGRectIsEmpty(target) || CGRectGetWidth(target) < 14 || CGRectGetHeight(target) < 14) {
        CLDFeedTabClear(state);
        return;
    }
    // Some releases put the underline in a nested layer, others use a plain
    // UIView with interaction enabled. Limit the search to this tab control.
    CALayer *marker = nil;
    NSMutableArray<CALayer *> *layers = [NSMutableArray arrayWithArray:control.layer.sublayers ?: @[]];
    for (NSUInteger i = 0; i < layers.count && i < 96; i++) {
        CALayer *candidate = layers[i];
        if ((candidate.hidden && candidate != state.nativeMarker) || candidate.opacity < 0.05 ||
            [candidate.name hasPrefix:@"cld."] || candidate == state.backdrop.layer ||
            candidate == state.lens.layer || [candidate isKindOfClass:CATextLayer.class]) continue;
        CGRect frame = [candidate convertRect:candidate.bounds toLayer:host.layer];
        CGFloat gap = CGRectGetMinY(frame) - CGRectGetMaxY(target);
        if (frame.size.height >= 0.5 && frame.size.height <= 3.5 && frame.size.width >= 10 &&
            frame.size.width <= target.size.width && fabs(CGRectGetMidX(frame)-CGRectGetMidX(target)) < 5 &&
            gap >= -6 && gap <= 10) { marker = candidate; break; }
        if (candidate.sublayers.count && layers.count < 96) [layers addObjectsFromArray:candidate.sublayers];
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (marker != state.nativeMarker) { state.nativeMarker.hidden = NO; state.nativeMarker = marker; }
    marker.hidden = YES;
    [CATransaction commit];
    rail = CGRectIntersection(CGRectInset(rail, -12, -6), viewport);
    BOOL outline = [CLDSettings.shared integerForKey:@"topTabs.indicatorStyle"] == 1;
    BOOL opaque = UIAccessibilityIsReduceTransparencyEnabled();
    BOOL allowMotion = !CLDTheme.shared.reduceMotion;
    UIColor *accent = CLDTheme.shared.accentBright;
    if (!state.rail) state.rail = CLDFeedTabLayer(@"cld.feedTabRail");
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (!state.indicator) state.indicator = CLDFeedTabLayer(@"cld.feedTabIndicator");
    CALayer *indicator = state.indicator;
    CALayer *previous = indicator.presentationLayer ?: indicator;
    CGPoint oldPosition = previous.position;
    CGRect oldBounds = previous.bounds;
    BOOL slide = allowMotion && indicator.superlayer == host.layer && state.displayedItem && state.displayedItem != selected;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (state.rail.superlayer != host.layer) {
        [state.rail removeFromSuperlayer];
        [host.layer insertSublayer:state.rail atIndex:0];
    }
    if (state.glassHost != host) CLDRemoveGlassBackdrop(state.glassHost);
    state.glassHost = host;
    UIVisualEffectView *glass = CLDApplyGlassBackdrop(host, rail, CGRectGetHeight(rail) * .5,
                                                     [CLDTheme.shared.bg colorWithAlphaComponent:.32]);
    state.backdrop = glass;
    glass.layer.zPosition = depth;
    // Keep TikTok's own selection if its marker cannot be isolated. Drawing
    // a second active capsule over an unknown tab hierarchy duplicates it.
    BOOL replaceSelection = marker && marker.hidden;
    if (glass && replaceSelection) {
        if (!state.lens) state.lens = [[CLDGlassTabLens alloc] initWithFrame:CGRectZero];
        if (state.lens.superview != host) [host insertSubview:state.lens aboveSubview:glass];
        state.lens.layer.zPosition = depth;
        [state.lens selectRect:target animated:slide];
    } else {
        [state.lens reset];
        [state.lens removeFromSuperview];
    }
    if (indicator.superlayer != host.layer || (glass && indicator != glass.layer &&
        [host.layer.sublayers indexOfObjectIdenticalTo:indicator] < [host.layer.sublayers indexOfObjectIdenticalTo:glass.layer])) {
        [indicator removeFromSuperlayer];
        [host.layer insertSublayer:indicator above:glass ? glass.layer : state.rail];
    }
    state.rail.hidden = outline || glass != nil;
    indicator.hidden = glass != nil || !replaceSelection;
    state.rail.zPosition = depth;
    state.rail.frame = rail;
    state.rail.backgroundColor = [UIColor colorWithWhite:0.035 alpha:opaque ? 0.98 : 0.70].CGColor;
    state.rail.cornerRadius = CGRectGetHeight(rail) * 0.5;
    state.rail.borderWidth = 0.7;
    state.rail.borderColor = [UIColor colorWithWhite:1 alpha:0.17].CGColor;
    indicator.frame = target;
    indicator.zPosition = depth;
    indicator.cornerRadius = CGRectGetHeight(target) * 0.5;
    indicator.backgroundColor = [accent colorWithAlphaComponent:outline ? 0.09 : 0.24].CGColor;
    indicator.borderWidth = outline ? 1.15 : 0.8;
    indicator.borderColor = [accent colorWithAlphaComponent:outline ? 0.95 : 0.62].CGColor;
    if (!allowMotion) [indicator removeAllAnimations];
    if (slide && !glass && replaceSelection) {
        CABasicAnimation *position = [CABasicAnimation animationWithKeyPath:@"position"];
        position.fromValue = [NSValue valueWithCGPoint:oldPosition];
        position.toValue = [NSValue valueWithCGPoint:indicator.position];
        position.duration = 0.23;
        CABasicAnimation *bounds = [CABasicAnimation animationWithKeyPath:@"bounds"];
        bounds.fromValue = [NSValue valueWithCGRect:oldBounds];
        bounds.toValue = [NSValue valueWithCGRect:indicator.bounds];
        bounds.duration = position.duration;
        CAAnimationGroup *animation = [CAAnimationGroup animation];
        animation.animations = @[position, bounds];
        animation.duration = position.duration;
        animation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [indicator addAnimation:animation forKey:@"cld.feedTabSelection"];
    }
    state.displayedItem = selected;
    [CATransaction commit];
}

static CLDFeedTabDecoration *CLDFeedTabState(UIView *control) {
    CLDFeedTabDecoration *state = objc_getAssociatedObject(control, kFeedTabState);
    if (!state) {
        state = [CLDFeedTabDecoration new];
        objc_setAssociatedObject(control, kFeedTabState, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [gFeedTabControls addObject:control];
    }
    return state;
}

static void CLDFeedTabSchedule(UIView *control) {
    if (!NSThread.isMainThread) return;
    CLDFeedTabDecoration *state = CLDFeedTabState(control);
    if (state.pending) return;
    state.pending = YES;
    __weak UIView *weakControl = control;
    dispatch_async(dispatch_get_main_queue(), ^{
        state.pending = NO;
        UIView *owner = weakControl;
        if (owner) CLDFeedTabUpdate(owner, state);
    });
}

%group FeedTabsLayout
%hook TikTokFeedTabControl
- (void)layoutSubviews {
    %orig;
    CLDFeedTabSchedule((UIView *)self);
}
- (void)didMoveToWindow {
    %orig;
    if (!NSThread.isMainThread) return;
    UIView *control = (UIView *)self;
    if (control.window) CLDFeedTabSchedule(control);
    else CLDFeedTabClear(objc_getAssociatedObject(control, kFeedTabState));
}
%end
%end

%group FeedTabsSelection
%hook TikTokFeedTabControl
- (void)selectedItemAtIndex:(NSInteger)index transitionType:(NSInteger)type completion:(id)completion {
    %orig;
    CLDFeedTabSchedule((UIView *)self);
}
%end
%end

static BOOL CLDFeedTabSelectionSignature(Class control) {
    Method method = class_getInstanceMethod(control, @selector(selectedItemAtIndex:transitionType:completion:));
    if (!method || method_getNumberOfArguments(method) != 5) return NO;
    char result[8] = {0}, index[8] = {0}, type[8] = {0}, completion[8] = {0};
    method_getReturnType(method, result, sizeof(result));
    method_getArgumentType(method, 2, index, sizeof(index));
    method_getArgumentType(method, 3, type, sizeof(type));
    method_getArgumentType(method, 4, completion, sizeof(completion));
    return result[0] == 'v' && index[0] == @encode(NSInteger)[0] && type[0] == @encode(NSInteger)[0] && completion[0] == '@';
}

%ctor {
    if (CLDModDisabled()) return;
    Class control = objc_getClass("TikTokFeedTabControl");
    gFeedTabItemClass = objc_getClass("TikTokFeedTabItemControl");
    if (![control isSubclassOfClass:UIView.class] || ![gFeedTabItemClass isSubclassOfClass:UIView.class]) return;
    gFeedTabControls = [NSHashTable weakObjectsHashTable];
    %init(FeedTabsLayout);
    if (CLDFeedTabSelectionSignature(control)) { %init(FeedTabsSelection); }
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIApplicationDidBecomeActiveNotification,
                                      UISceneDidActivateNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                      UIAccessibilityReduceTransparencyStatusDidChangeNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if ([note.name isEqualToString:UIApplicationDidBecomeActiveNotification]) gFeedTabsSuspended = NO;
            for (UIView *owner in gFeedTabControls.allObjects) CLDFeedTabSchedule(owner);
        }];
    }
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UISceneWillDeactivateNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            BOOL app = [note.name isEqualToString:UIApplicationWillResignActiveNotification];
            if (app) gFeedTabsSuspended = YES;
            for (UIView *owner in gFeedTabControls.allObjects) {
                if (app || owner.window.windowScene == note.object) CLDFeedTabClear(objc_getAssociatedObject(owner, kFeedTabState));
            }
        }];
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
