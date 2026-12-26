// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"

static const CGFloat kMinimumBlur = 0.6;
static const CGFloat kAxisStretch = 4;
static const void *kMotionSource = &kMotionSource;
static const void *kCommentMotionSource = &kCommentMotionSource;
static BOOL gMotionEnabled;
static BOOL gMotionSuspended;
static NSInteger gMotionStrength;
static Class gInboxCellClass;

static CGFloat CLDMotionAxis(CGFloat distance, CFTimeInterval seconds, CGFloat previous, NSInteger strength) {
    if (!isfinite(distance) || !isfinite(seconds) || seconds <= 0 || seconds > 0.2) return 0;
    const CGFloat gains[] = {0.375, 0.24, 0.50};
    const CGFloat limits[] = {28, 16, 36};
    NSInteger index = strength >= 0 && strength < 3 ? strength : 0;
    CGFloat frames = fmax(seconds * 60, 0.25);
    CGFloat impulse = fmin(limits[index], fabs(distance) / frames * gains[index]);
    CGFloat radius = fmax(impulse, fmin(previous, limits[index]) * pow(0.72, frames));
    return radius >= kMinimumBlur ? radius : 0;
}

@interface CLDMotionBackdrop : UIView
@end

@implementation CLDMotionBackdrop
+ (Class)layerClass {
    Class backdrop = NSClassFromString(@"CABackdropLayer");
    return [backdrop isSubclassOfClass:CALayer.class] ? backdrop : CALayer.class;
}
@end

@interface CLDMotionVeil : UIView
@property (nonatomic, strong) CLDMotionBackdrop *backdrop;
@property (nonatomic, strong) UIVisualEffectView *fallback;
@property (nonatomic) CGFloat displayedRadius;
@property (nonatomic) BOOL vertical;
- (void)showRadius:(CGFloat)radius vertical:(BOOL)vertical inFrame:(CGRect)frame;
@end

@implementation CLDMotionVeil
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO;
    self.accessibilityElementsHidden = YES;
    self.clipsToBounds = YES;

    Class backdropClass = NSClassFromString(@"CABackdropLayer");
    Class filterClass = NSClassFromString(@"CAFilter");
    SEL makeFilter = NSSelectorFromString(@"filterWithType:");
    if ([backdropClass isSubclassOfClass:CALayer.class] && [filterClass respondsToSelector:makeFilter]) {
        @try {
            CLDMotionBackdrop *backdrop = [[CLDMotionBackdrop alloc] initWithFrame:self.bounds];
            id filter = ((id (*)(id, SEL, id))objc_msgSend)(filterClass, makeFilter, @"gaussianBlur");
            if (filter && [backdrop.layer isKindOfClass:backdropClass]) {
                [filter setValue:@"blur" forKey:@"name"];
                [filter setValue:@0 forKey:@"inputRadius"];
                [filter setValue:@YES forKey:@"inputNormalizeEdges"];
                backdrop.layer.filters = @[filter];
                [backdrop.layer setValue:@0.5 forKey:@"scale"];
                if (backdrop.layer.filters.count) {
                    self.backdrop = backdrop;
                    [self addSubview:backdrop];
                }
            }
        } @catch (__unused NSException *exception) {}
    }
    return self;
}

- (void)showRadius:(CGFloat)radius vertical:(BOOL)vertical inFrame:(CGRect)frame {
    BOOL geometryChanged = !CGRectEqualToRect(self.frame, frame) || self.vertical != vertical;
    if (!geometryChanged && fabs(self.displayedRadius - radius) < 0.3) return;
    self.displayedRadius = radius;
    self.vertical = vertical;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.frame = frame;
    if (self.backdrop) {
        if (geometryChanged) {
            CGSize size = self.bounds.size;
            self.backdrop.bounds = CGRectMake(0, 0, vertical ? size.width : size.width / kAxisStretch,
                                                vertical ? size.height / kAxisStretch : size.height);
            self.backdrop.center = CGPointMake(size.width / 2, size.height / 2);
            self.backdrop.transform = vertical ? CGAffineTransformMakeScale(1, kAxisStretch)
                                               : CGAffineTransformMakeScale(kAxisStretch, 1);
        }
        @try {
            [self.backdrop.layer setValue:@(radius / kAxisStretch) forKeyPath:@"filters.blur.inputRadius"];
        } @catch (__unused NSException *exception) {
            [self.backdrop removeFromSuperview];
            self.backdrop = nil;
        }
    }
    if (!self.backdrop) {
        if (!self.fallback) {
            self.fallback = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
            [self addSubview:self.fallback];
        }
        self.fallback.frame = self.bounds;
        self.fallback.alpha = fmin(radius / 52, 0.66);
    }
    [CATransaction commit];
}
@end

@interface CLDMotionSource : NSObject
@property (nonatomic, weak) UIScrollView *scroll;
@property (nonatomic, weak) UIViewController *owner;
@property (nonatomic) BOOL needsOwner;
@property (nonatomic) BOOL inbox;
@property (nonatomic, strong) CLDMotionVeil *veil;
@property (nonatomic) CGPoint lastOffset;
@property (nonatomic) CFTimeInterval lastTime;
@property (nonatomic) CFTimeInterval lastMotion;
@property (nonatomic) CGFloat blurX;
@property (nonatomic) CGFloat blurY;
- (void)panChanged:(UIPanGestureRecognizer *)pan;
@end

static NSMutableSet<CLDMotionSource *> *gMovingSources;
static CADisplayLink *gMotionLink;

static BOOL CLDMotionPermitted(void) {
    return gMotionEnabled && !gMotionSuspended &&
           UIApplication.sharedApplication.applicationState == UIApplicationStateActive &&
           !NSProcessInfo.processInfo.lowPowerModeEnabled &&
           !UIAccessibilityIsReduceMotionEnabled() && !UIAccessibilityIsReduceTransparencyEnabled();
}

static CGRect CLDMotionVisibleFrame(CLDMotionSource *source) {
    UIScrollView *scroll = source.scroll;
    UIWindow *window = scroll.window;
    UIView *host = scroll.superview;
    if (!window || !host || scroll.bounds.size.width < 120 || scroll.bounds.size.height < 120) return CGRectNull;
    if (@available(iOS 13.0, *)) {
        if (window.windowScene && window.windowScene.activationState != UISceneActivationStateForegroundActive) return CGRectNull;
    }
    if (source.needsOwner) {
        UIView *root = source.owner.viewIfLoaded;
        if (!root || root.window != window || ![scroll isDescendantOfView:root]) return CGRectNull;
    }
    if (source.inbox) {
        BOOL showsInbox = NO;
        for (UICollectionViewCell *cell in [(UICollectionView *)scroll visibleCells]) {
            if ([cell isKindOfClass:gInboxCellClass]) { showsInbox = YES; break; }
        }
        if (!showsInbox) return CGRectNull;
    }
    CGRect visible = [scroll convertRect:scroll.bounds toView:host];
    for (UIView *view = scroll; view; view = view.superview) {
        if (view.hidden || view.alpha < 0.03) return CGRectNull;
        if (view.clipsToBounds || view == window)
            visible = CGRectIntersection(visible, [view convertRect:view.bounds toView:host]);
        if (view == window) break;
    }
    return visible;
}

static void CLDMotionStopClockIfIdle(void) {
    if (gMovingSources.count) return;
    [gMotionLink invalidate];
    gMotionLink = nil;
}

static void CLDMotionStop(CLDMotionSource *source) {
    [source.veil removeFromSuperview];
    source.veil = nil;
    source.blurX = 0;
    source.blurY = 0;
    source.lastTime = 0;
    source.lastMotion = 0;
    [gMovingSources removeObject:source];
    CLDMotionStopClockIfIdle();
}

static void CLDMotionStopAll(void) {
    for (CLDMotionSource *source in gMovingSources.allObjects) CLDMotionStop(source);
    CLDMotionStopClockIfIdle();
}

static CGPoint CLDMotionOffset(UIScrollView *scroll) {
    CALayer *presentation = scroll.layer.presentationLayer;
    return presentation ? presentation.bounds.origin : scroll.contentOffset;
}

@interface CLDMotionClock : NSObject
@end

@implementation CLDMotionClock
+ (void)tick:(__unused CADisplayLink *)link {
    if (!CLDMotionPermitted()) {
        CLDMotionStopAll();
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        return;
    }
    CFTimeInterval now = CACurrentMediaTime();
    for (CLDMotionSource *source in gMovingSources.allObjects) {
        CGRect frame = CLDMotionVisibleFrame(source);
        if (CGRectIsEmpty(frame)) {
            CLDMotionStop(source);
            continue;
        }
        UIScrollView *scroll = source.scroll;
        CGPoint offset = CLDMotionOffset(scroll);
        CFTimeInterval elapsed = now - source.lastTime;
        CGFloat dx = offset.x - source.lastOffset.x;
        CGFloat dy = offset.y - source.lastOffset.y;
        source.lastOffset = offset;
        source.lastTime = now;
        BOOL jump = fabs(dx) > CGRectGetWidth(scroll.bounds) || fabs(dy) > CGRectGetHeight(scroll.bounds);
        if (jump || !isfinite(dx) || !isfinite(dy) || elapsed > 0.2) {
            CLDMotionStop(source);
            continue;
        }
        source.blurX = CLDMotionAxis(dx, elapsed, source.blurX, gMotionStrength);
        source.blurY = CLDMotionAxis(dy, elapsed, source.blurY, gMotionStrength);
        if (fabs(dx) + fabs(dy) >= 0.15) source.lastMotion = now;
        CGFloat radius = fmax(source.blurX, source.blurY);
        if (radius == 0) {
            [source.veil removeFromSuperview];
            source.veil = nil;
            if (now - source.lastMotion >= 0.12) CLDMotionStop(source);
            continue;
        }
        if (!source.veil) source.veil = [[CLDMotionVeil alloc] initWithFrame:CGRectZero];
        UIView *host = scroll.superview;
        if (source.veil.superview != host) [host insertSubview:source.veil aboveSubview:scroll];
        [source.veil showRadius:radius vertical:source.blurY >= source.blurX inFrame:frame];
    }
}
@end

static void CLDMotionStart(CLDMotionSource *source, CGPoint baseline) {
    if (!source || !NSThread.isMainThread || [gMovingSources containsObject:source] ||
        !CLDMotionPermitted() || CGRectIsEmpty(CLDMotionVisibleFrame(source))) return;
    source.lastOffset = baseline;
    source.lastTime = CACurrentMediaTime();
    source.lastMotion = source.lastTime;
    if (!gMovingSources) gMovingSources = [NSMutableSet set];
    [gMovingSources addObject:source];
    if (gMotionLink) return;
    gMotionLink = [CADisplayLink displayLinkWithTarget:CLDMotionClock.class selector:@selector(tick:)];
    gMotionLink.preferredFramesPerSecond = 60;
    [gMotionLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

@implementation CLDMotionSource
- (void)panChanged:(UIPanGestureRecognizer *)pan {
    UIGestureRecognizerState state = pan.state;
    if (state == UIGestureRecognizerStateBegan || state == UIGestureRecognizerStateChanged ||
        state == UIGestureRecognizerStateEnded) CLDMotionStart(self, CLDMotionOffset(self.scroll));
}
@end

static void CLDMotionUnbind(UIScrollView *scroll) {
    CLDMotionSource *source = objc_getAssociatedObject(scroll, kMotionSource);
    if (!source) return;
    CLDMotionStop(source);
    [scroll.panGestureRecognizer removeTarget:source action:@selector(panChanged:)];
    objc_setAssociatedObject(scroll, kMotionSource, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static CLDMotionSource *CLDMotionBind(UIScrollView *scroll, UIViewController *owner) {
    if (!NSThread.isMainThread) return nil;
    if (!scroll.window) {
        CLDMotionUnbind(scroll);
        return nil;
    }
    CLDMotionSource *source = objc_getAssociatedObject(scroll, kMotionSource);
    if (!source) {
        source = [CLDMotionSource new];
        source.scroll = scroll;
        source.owner = owner;
        source.needsOwner = owner != nil;
        objc_setAssociatedObject(scroll, kMotionSource, source, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [scroll.panGestureRecognizer addTarget:source action:@selector(panChanged:)];
    }
    return source;
}

static void CLDMotionUpdateComment(UIViewController *owner, BOOL appearing) {
    if (!NSThread.isMainThread) return;
    CLDMotionSource *current = objc_getAssociatedObject(owner, kCommentMotionSource);
    UIView *root = appearing ? owner.viewIfLoaded : nil;
    id candidate = root.window ? CLDSafeKV(owner, @"listTableView") : nil;
    UIScrollView *scroll = [candidate isKindOfClass:UITableView.class] &&
                          [candidate isDescendantOfView:root] ? candidate : nil;
    if (current.scroll && current.scroll != scroll) CLDMotionUnbind(current.scroll);
    CLDMotionSource *source = scroll ? CLDMotionBind(scroll, owner) : nil;
    if (source != current)
        objc_setAssociatedObject(owner, kCommentMotionSource, source, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDMotionBindInbox(UICollectionViewCell *cell) {
    if (!NSThread.isMainThread || !cell.window) return;
    for (UIView *view = cell.superview; view; view = view.superview) {
        if (![view isKindOfClass:UICollectionView.class]) continue;
        UICollectionView *collection = (UICollectionView *)view;
        if ([collection indexPathForCell:cell]) {
            CLDMotionSource *source = CLDMotionBind(collection, nil);
            source.inbox = YES;
        }
        return;
    }
}

%group MotionFeed
%hook AWENewFeedTableView
- (void)didMoveToWindow {
    %orig;
    CLDMotionBind((UIScrollView *)self, nil);
}
- (void)setContentOffset:(CGPoint)offset animated:(BOOL)animated {
    UIScrollView *scroll = (UIScrollView *)self;
    CGPoint baseline = animated ? CLDMotionOffset(scroll) : CGPointZero;
    %orig;
    if (animated && !CGPointEqualToPoint(baseline, offset))
        CLDMotionStart(objc_getAssociatedObject(scroll, kMotionSource), baseline);
}
%end
%end

%group MotionStory
%hook TTKStory2FeedCollectionView
- (void)didMoveToWindow {
    %orig;
    CLDMotionBind((UIScrollView *)self, nil);
}
%end
%end

%group MotionComments
%hook TTKCommentPanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    CLDMotionUpdateComment((UIViewController *)self, YES);
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    CLDMotionUpdateComment((UIViewController *)self, NO);
}
%end
%end

%group MotionInbox
%hook AWEIMInboxChatCollectionViewCell
- (void)layoutSubviews {
    %orig;
    CLDMotionBindInbox((UICollectionViewCell *)self);
}
%end
%end

static void CLDMotionReadSettings(void) {
    CLDSettings *settings = CLDSettings.shared;
    gMotionEnabled = [settings boolForKey:@"fun.motionBlur"] && ![settings boolForKey:@"cld.reduceMotion"];
    gMotionStrength = [settings integerForKey:@"motionBlur.strength"];
    if (!gMotionEnabled) CLDMotionStopAll();
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    if ([NSClassFromString(@"AWENewFeedTableView") isSubclassOfClass:UITableView.class]) %init(MotionFeed);
    if ([NSClassFromString(@"TTKStory2FeedCollectionView") isSubclassOfClass:UICollectionView.class]) %init(MotionStory);
    if ([NSClassFromString(@"TTKCommentPanelViewController") isSubclassOfClass:UIViewController.class]) %init(MotionComments);
    gInboxCellClass = NSClassFromString(@"AWEIMInboxChatCollectionViewCell");
    if ([gInboxCellClass isSubclassOfClass:UICollectionViewCell.class]) %init(MotionInbox);
    NSNotificationCenter *notifications = NSNotificationCenter.defaultCenter;
    NSOperationQueue *main = NSOperationQueue.mainQueue;
    [notifications addObserverForName:CLDSettingsDidChangeNotification object:nil queue:main
                           usingBlock:^(__unused NSNotification *note) { CLDMotionReadSettings(); }];
    [notifications addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:main
                           usingBlock:^(__unused NSNotification *note) {
        gMotionSuspended = YES;
        CLDMotionStopAll();
    }];
    [notifications addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:main
                           usingBlock:^(__unused NSNotification *note) { gMotionSuspended = NO; }];
    NSArray<NSNotificationName> *policyChanges = @[
        NSProcessInfoPowerStateDidChangeNotification,
        UIAccessibilityReduceMotionStatusDidChangeNotification,
        UIAccessibilityReduceTransparencyStatusDidChangeNotification
    ];
    for (NSNotificationName name in policyChanges) {
        [notifications addObserverForName:name object:nil queue:main usingBlock:^(__unused NSNotification *note) {
            if (!CLDMotionPermitted()) CLDMotionStopAll();
        }];
    }
    CLDMotionReadSettings();
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
