// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDTheme.h"

static const void *kScrollOwnerKey = &kScrollOwnerKey;
static const void *kScrollPageKey = &kScrollPageKey;
static NSHashTable<UITableView *> *gScrollTables;
static Class gScrollTableClass;
static BOOL gScrollInactive;

BOOL CLDScrollAnimEffect(NSInteger mode, CGFloat fraction, CGFloat height,
                         CATransform3D *transform, CGFloat *depth, CGFloat *shade, CGFloat *jade) {
    *transform = CATransform3DIdentity;
    *depth = *shade = *jade = 0;
    if (mode <= 0 || mode > 3 || !isfinite(fraction) || !isfinite(height) ||
        height <= 0 || fabs(fraction) <= 0.001 || fabs(fraction) >= 1) return NO;

    CGFloat k = fabs(fraction);
    if (mode == 1) {
        if (fraction < 0) {
            CATransform3D back = CATransform3DMakeTranslation(0, k * height, 0);
            *transform = CATransform3DScale(back, 1 - 0.072 * k, 1 - 0.072 * k, 1);
            *depth = -1;
            *shade = 0.42 * k;
        } else {
            *depth = 1;
        }
    } else if (mode == 2) {
        CGFloat pivot = fraction < 0 ? height / 2 : -height / 2;
        CATransform3D turn = CATransform3DIdentity;
        turn.m34 = -1.0 / (height * 2.5);
        turn = CATransform3DTranslate(turn, 0, pivot, 0);
        turn = CATransform3DRotate(turn, -fraction * M_PI_2, 1, 0, 0);
        *transform = CATransform3DTranslate(turn, 0, -pivot, 0);
        *shade = 0.46 * k;
    } else {
        CGFloat eased = k * k * (3 - 2 * k);
        CGFloat distance = MIN(24, height * 0.052) * eased;
        CATransform3D shift = CATransform3DMakeTranslation(0, -copysign(distance, fraction), 0);
        *transform = CATransform3DScale(shift, 1 - 0.021 * eased, 1 - 0.021 * eased, 1);
        *shade = 0.11 * eased;
        *jade = 0.28 * eased;
    }
    return YES;
}

static UIColor *CLDScrollJade(void) { return [CLDTheme colorFromHex:0x47A76A]; }

CAGradientLayer *CLDScrollAnimJadeLayer(void) {
    CAGradientLayer *layer = [CAGradientLayer layer];
    UIColor *jade = CLDScrollJade();
    UIColor *clear = [jade colorWithAlphaComponent:0];
    layer.colors = @[(__bridge id)jade.CGColor, (__bridge id)clear.CGColor,
                     (__bridge id)clear.CGColor, (__bridge id)jade.CGColor];
    layer.locations = @[@0, @0.27, @0.73, @1];
    layer.opacity = 0;
    return layer;
}

@interface CLDScrollPageState : NSObject
@property (nonatomic, strong) NSObject *token;
@property (nonatomic, strong) CALayer *shade;
@property (nonatomic, strong) CAGradientLayer *jade;
@property (nonatomic) CATransform3D originalTransform;
@property (nonatomic) CATransform3D appliedTransform;
@property (nonatomic) CGFloat originalDepth;
@property (nonatomic) CGFloat appliedDepth;
@property (nonatomic) BOOL wroteTransform;
@property (nonatomic) BOOL wroteDepth;
@end

@implementation CLDScrollPageState
@end

@interface CLDScrollEffectState : NSObject
@property (nonatomic, strong) NSObject *token;
@property (nonatomic, strong) NSHashTable<UITableViewCell *> *pages;
@end

static void CLDScrollRestorePage(UIView *cell, NSObject *token) {
    CLDScrollPageState *state = objc_getAssociatedObject(cell, kScrollPageKey);
    if (!state || state.token != token) return;
    CALayer *layer = cell.layer;
    if (state.wroteTransform && CATransform3DEqualToTransform(layer.transform, state.appliedTransform)) {
        layer.transform = state.originalTransform;
    }
    if (state.wroteDepth && layer.zPosition == state.appliedDepth) layer.zPosition = state.originalDepth;
    [state.shade removeFromSuperlayer];
    [state.jade removeFromSuperlayer];
    objc_setAssociatedObject(cell, kScrollPageKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDScrollRestorePages(NSArray<UITableViewCell *> *pages, NSObject *token) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *cell in pages) CLDScrollRestorePage(cell, token);
    [CATransaction commit];
}

@implementation CLDScrollEffectState
- (instancetype)init {
    if ((self = [super init])) {
        _token = [NSObject new];
        _pages = [NSHashTable weakObjectsHashTable];
    }
    return self;
}

- (void)dealloc {
    NSArray<UITableViewCell *> *pages = _pages.allObjects;
    if (!pages.count) return;
    NSObject *token = _token;
    if (NSThread.isMainThread) CLDScrollRestorePages(pages, token);
    else dispatch_async(dispatch_get_main_queue(), ^{ CLDScrollRestorePages(pages, token); });
}
@end

static void CLDScrollClear(UITableView *table) {
    if (!table || !NSThread.isMainThread) return;
    CLDScrollEffectState *state = objc_getAssociatedObject(table, kScrollOwnerKey);
    if (!state) return;
    CLDScrollRestorePages(state.pages.allObjects, state.token);
    [state.pages removeAllObjects];
    objc_setAssociatedObject(table, kScrollOwnerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDScrollSetPage(UITableViewCell *cell, CLDScrollEffectState *effect, CATransform3D transform, CGFloat depth, CGFloat shade, CGFloat jade) {
    CLDScrollPageState *state = objc_getAssociatedObject(cell, kScrollPageKey);
    if (state && state.token != effect.token) {
        CLDScrollRestorePage(cell, state.token);
        state = nil;
    }
    CALayer *layer = cell.layer;
    if (!state) {
        state = [CLDScrollPageState new];
        state.token = effect.token;
        objc_setAssociatedObject(cell, kScrollPageKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [effect.pages addObject:cell];
    }
    if (!state.wroteTransform || !CATransform3DEqualToTransform(layer.transform, state.appliedTransform)) {
        state.originalTransform = layer.transform;
    }
    if (!state.wroteDepth || layer.zPosition != state.appliedDepth) state.originalDepth = layer.zPosition;
    CATransform3D composed = CATransform3DConcat(state.originalTransform, transform);
    CGFloat z = state.originalDepth + depth;
    if (!CATransform3DEqualToTransform(layer.transform, composed)) layer.transform = composed;
    if (layer.zPosition != z) layer.zPosition = z;
    state.appliedTransform = composed;
    state.appliedDepth = z;
    state.wroteTransform = !CATransform3DEqualToTransform(composed, state.originalTransform);
    state.wroteDepth = z != state.originalDepth;

    if (shade > 0 && !state.shade) {
        state.shade = [CALayer layer];
        state.shade.name = @"cld.scrollShade";
        state.shade.backgroundColor = UIColor.blackColor.CGColor;
        [layer addSublayer:state.shade];
    }
    state.shade.frame = layer.bounds;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    state.shade.opacity = shade;
    if (jade > 0 && !state.jade) {
        state.jade = CLDScrollAnimJadeLayer();
        state.jade.name = @"cld.scrollJade";
        [layer addSublayer:state.jade];
    }
    state.jade.frame = layer.bounds;
    state.jade.opacity = jade;
}

static NSInteger CLDScrollLiveMode(UITableView *table) {
    UIWindow *window = table.window;
    if (gScrollInactive || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        !window.isKeyWindow || window.windowScene.activationState != UISceneActivationStateForegroundActive ||
        table.hidden || table.alpha < 0.05 || UIAccessibilityIsReduceMotionEnabled()) return 0;
    NSInteger mode = [CLDSettings.shared integerForKey:@"feed.scrollAnim"];
    if (mode < 1 || mode > 3) return 0;
    CGFloat height = CGRectGetHeight(table.bounds);
    if (height < 100 || height < CGRectGetHeight(window.bounds) * 0.60 ||
        table.contentSize.width > CGRectGetWidth(table.bounds) + 1 ||
        table.contentSize.height <= height + 1) return 0;
    for (UIView *ancestor = table.superview; ancestor && ancestor != window; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.05) return 0;
    }
    return mode;
}

static void CLDScrollUpdate(UITableView *table) {
    if (!NSThread.isMainThread || ![table isKindOfClass:gScrollTableClass]) return;
    [gScrollTables addObject:table];
    NSInteger mode = CLDScrollLiveMode(table);
    if (!mode) { CLDScrollClear(table); return; }
    NSArray<UITableViewCell *> *visible = table.visibleCells;
    CLDScrollEffectState *effect = objc_getAssociatedObject(table, kScrollOwnerKey);
    CGFloat viewportHeight = CGRectGetHeight(table.bounds);
    CGFloat midpoint = table.contentOffset.y + viewportHeight * 0.5;
    if (!isfinite(midpoint)) { CLDScrollClear(table); return; }

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UITableViewCell *old in effect.pages.allObjects) {
        if ([visible indexOfObjectIdenticalTo:old] == NSNotFound) {
            CLDScrollRestorePage(old, effect.token);
            [effect.pages removeObject:old];
        }
    }
    for (UITableViewCell *cell in visible) {
        NSIndexPath *index = [table indexPathForCell:cell];
        CGRect row = index ? [table rectForRowAtIndexPath:index] : CGRectNull;
        CGFloat height = CGRectGetHeight(row);
        CATransform3D transform;
        CGFloat depth, shade, jade;
        if (CGRectIsNull(row) || height < viewportHeight * 0.72 ||
            !CLDScrollAnimEffect(mode, (CGRectGetMidY(row) - midpoint) / height, height, &transform, &depth, &shade, &jade)) {
            if (effect) {
                CLDScrollRestorePage(cell, effect.token);
                [effect.pages removeObject:cell];
            }
            continue;
        }
        if (!effect) {
            effect = [CLDScrollEffectState new];
            objc_setAssociatedObject(table, kScrollOwnerKey, effect, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        CLDScrollSetPage(cell, effect, transform, depth, shade, jade);
    }
    [CATransaction commit];
}

static void CLDScrollRefreshTables(void) {
    for (UITableView *table in gScrollTables.allObjects) CLDScrollUpdate(table);
}

static BOOL CLDScrollDelegateMatches(Class owner, SEL selector, BOOL takesFlag) {
    Method method = owner ? class_getInstanceMethod(owner, selector) : NULL;
    if (!method || method_getNumberOfArguments(method) != (takesFlag ? 4 : 3)) return NO;
    char ret[16] = {0}, view[16] = {0}, flag[16] = {0};
    method_getReturnType(method, ret, sizeof ret);
    method_getArgumentType(method, 2, view, sizeof view);
    if (ret[0] != 'v' || view[0] != '@') return NO;
    if (!takesFlag) return YES;
    method_getArgumentType(method, 3, flag, sizeof flag);
    return flag[0] == 'B' || flag[0] == 'c';
}

%group ScrollAnimationTable
%hook AWENewFeedTableView
- (void)layoutSubviews { %orig; CLDScrollUpdate((UITableView *)self); }
- (void)didMoveToWindow { %orig; CLDScrollUpdate((UITableView *)self); }
- (void)setHidden:(BOOL)hidden { %orig; CLDScrollUpdate((UITableView *)self); }
- (void)setContentOffset:(CGPoint)offset { %orig; CLDScrollUpdate((UITableView *)self); }
- (void)setContentOffset:(CGPoint)offset animated:(BOOL)animated { %orig; CLDScrollUpdate((UITableView *)self); }
%end
%end

%group ScrollAnimationDelegateMove
%hook AWENewFeedTableViewController
- (void)scrollViewDidScroll:(UIScrollView *)scrollView { %orig; CLDScrollUpdate((UITableView *)scrollView); }
%end
%end

%group ScrollAnimationDelegateDeceleration
%hook AWENewFeedTableViewController
- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    %orig;
    if ([scrollView isKindOfClass:gScrollTableClass]) CLDScrollClear((UITableView *)scrollView);
}
%end
%end

%group ScrollAnimationDelegateRelease
%hook AWENewFeedTableViewController
- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)willDecelerate {
    %orig;
    if (!willDecelerate && [scrollView isKindOfClass:gScrollTableClass]) CLDScrollClear((UITableView *)scrollView);
}
%end
%end

%group ScrollAnimationDelegateFinish
%hook AWENewFeedTableViewController
- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)scrollView {
    %orig;
    if ([scrollView isKindOfClass:gScrollTableClass]) CLDScrollClear((UITableView *)scrollView);
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class table = objc_getClass("AWENewFeedTableView");
    if (!table || ![table isSubclassOfClass:UITableView.class]) return;
    gScrollTableClass = table;
    gScrollTables = [NSHashTable weakObjectsHashTable];
    %init(ScrollAnimationTable);
    Class owner = objc_getClass("AWENewFeedTableViewController");
    if (CLDScrollDelegateMatches(owner, @selector(scrollViewDidScroll:), NO)) %init(ScrollAnimationDelegateMove);
    if (CLDScrollDelegateMatches(owner, @selector(scrollViewDidEndDecelerating:), NO)) %init(ScrollAnimationDelegateDeceleration);
    if (CLDScrollDelegateMatches(owner, @selector(scrollViewDidEndDragging:willDecelerate:), YES)) %init(ScrollAnimationDelegateRelease);
    if (CLDScrollDelegateMatches(owner, @selector(scrollViewDidEndScrollingAnimation:), NO)) %init(ScrollAnimationDelegateFinish);

    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                      UIWindowDidBecomeKeyNotification, UIWindowDidResignKeyNotification, UISceneDidActivateNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { CLDScrollRefreshTables(); }];
    }
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            gScrollInactive = YES;
            CLDScrollRefreshTables();
        }];
    }
    [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) { gScrollInactive = NO; CLDScrollRefreshTables(); }];
    [center addObserverForName:UISceneWillDeactivateNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        for (UITableView *view in gScrollTables.allObjects) {
            if (view.window.windowScene == note.object) CLDScrollClear(view);
        }
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
