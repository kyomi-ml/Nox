// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "CLDTheme.h"
#import "CLDAmbient.h"

BOOL CLDModDisabled(void);

%group NoLoopHooks
%hook TTVideoEngine
- (void)setLooping:(BOOL)looping {
    %orig(looping && ![CLDSettings.shared boolForKey:@"video.noLoop"]);
}
- (BOOL)looping {
    if ([CLDSettings.shared boolForKey:@"video.noLoop"]) return NO;
    return %orig;
}
%end
%end

static const void *kFeedRefreshControl = &kFeedRefreshControl;

static CGPoint CLDFeedOffset(UIScrollView *feed, CGPoint proposed) {
    CGFloat top = -feed.adjustedContentInset.top;
    if ([CLDSettings.shared boolForKey:@"feed.noPullRefresh"] && (feed.isTracking || feed.isDragging) &&
        proposed.y < top && !feed.refreshControl.isRefreshing) {
        proposed.y = top;
    }
    return proposed;
}

static void CLDFeedAmbientOffset(UIScrollView *feed, CGPoint previous) {
    if (feed.window && !feed.isTracking && !feed.isDragging && fabs(previous.y - feed.contentOffset.y) > 0.5)
        CLDAmbientRequestSample();
}

%group NoPullRefreshHooks
%hook AWENewFeedTableView
- (void)setRefreshControl:(UIRefreshControl *)refreshControl {
    objc_setAssociatedObject(self, kFeedRefreshControl, refreshControl, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    %orig([CLDSettings.shared boolForKey:@"feed.noPullRefresh"] && !refreshControl.isRefreshing ? nil : refreshControl);
}
- (void)setContentOffset:(CGPoint)offset {
    UIScrollView *feed = (UIScrollView *)self;
    CGPoint previous = feed.contentOffset;
    %orig(CLDFeedOffset(feed, offset));
    CLDFeedAmbientOffset(feed, previous);
}
- (void)setContentOffset:(CGPoint)offset animated:(BOOL)animated {
    UIScrollView *feed = (UIScrollView *)self;
    CGPoint previous = feed.contentOffset;
    %orig(CLDFeedOffset(feed, offset), animated);
    CLDFeedAmbientOffset(feed, previous);
}
- (void)layoutSubviews {
    %orig;
    UIScrollView *feed = (UIScrollView *)self;
    UIRefreshControl *requested = objc_getAssociatedObject(feed, kFeedRefreshControl);
    if (!requested || requested.isRefreshing) return;
    UIRefreshControl *expected = [CLDSettings.shared boolForKey:@"feed.noPullRefresh"] ? nil : requested;
    if (feed.refreshControl != expected) [feed setRefreshControl:requested];
}
%end
%end

static double CLDPositiveDuration(id value) {
    if (![value respondsToSelector:@selector(doubleValue)]) return 0;
    double seconds = [value doubleValue];
    return isfinite(seconds) && seconds > 0 ? seconds : 0;
}

double CLDFeedItemDuration(id item) {
    id video = CLDSafeKV(item, @"video");
    double seconds = CLDPositiveDuration(CLDSafeKV(video, @"durationSeconds"));
    if (seconds > 0) return seconds;
    return CLDPositiveDuration(CLDSafeKV(video, @"duration")) / 1000.0;
}

static NSArray *CLDFilterByDuration(NSArray *list) {
    if (![CLDSettings.shared boolForKey:@"feature.durationFilter"] || ![list isKindOfClass:NSArray.class] || !list.count) return list;
    NSInteger minimum = MAX(0, [CLDSettings.shared integerForKey:@"feed.minDuration"]);
    NSInteger maximum = MAX(0, [CLDSettings.shared integerForKey:@"feed.maxDuration"]);
    if (!minimum && !maximum) return list;
    if (maximum && minimum > maximum) {
        NSInteger previous = minimum;
        minimum = maximum;
        maximum = previous;
    }
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:list.count];
    id closest = nil;
    double closestDistance = INFINITY;
    for (id item in list) {
        double seconds = CLDFeedItemDuration(item);
        double distance = 0;
        if (seconds > 0) {
            if (minimum && seconds < minimum) distance = minimum - seconds;
            if (maximum && seconds > maximum) distance = seconds - maximum;
        }
        if (distance == 0) {
            [kept addObject:item];
        } else if (distance < closestDistance) {
            closestDistance = distance;
            closest = item;
        }
    }
    if (kept.count) return kept.count == list.count ? list : kept;
    return closest ? @[closest] : list;
}

%group BaseDurationHook
%hook TTKFeedBaseResponseModel
- (void)setAwemeList:(NSArray *)awemeList { %orig(CLDFilterByDuration(awemeList)); }
%end
%end

%group ResultDurationHook
%hook TTKFeedDataResponseResult
- (void)setAwemeList:(NSArray *)awemeList { %orig(CLDFilterByDuration(awemeList)); }
%end
%end

static const void *kFeedCaptionIsland = &kFeedCaptionIsland;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
void CLDFeedApplyContrast(UIView *feed, CGFloat luminance) {
    static char captionKey, cleanedKey;
    CAGradientLayer *caption = objc_getAssociatedObject(feed, &captionKey);
    // Drop legacy gradients once per interaction view, even when contrast is off.
    if (!caption && !objc_getAssociatedObject(feed, &cleanedKey)) {
        for (CALayer *layer in [feed.layer.sublayers copy]) {
            if ([layer.name isEqualToString:@"cld.feed.actions"] || [layer.name isEqualToString:@"cld.feed.caption"])
                [layer removeFromSuperlayer];
        }
        objc_setAssociatedObject(feed, &cleanedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGSize size = feed.bounds.size;
    if (![CLDSettings.shared boolForKey:@"feed.autoContrast"] || !feed.window || size.width < 220 || size.height < 300) {
        [caption removeFromSuperlayer];
        if (caption) objc_setAssociatedObject(feed, &captionKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!caption) {
        caption = [CAGradientLayer layer];
        caption.name = @"cld.feed.caption";
        caption.colors = @[(__bridge id)UIColor.clearColor.CGColor, (__bridge id)UIColor.blackColor.CGColor];
        objc_setAssociatedObject(feed, &captionKey, caption, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat height = MIN(255, size.height * .35);
    CGFloat strength = UIAccessibilityDarkerSystemColorsEnabled() ? 1 : MAX(.1,MIN(1,luminance));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (caption.superlayer != feed.layer) [feed.layer insertSublayer:caption atIndex:0];
    caption.frame = CGRectMake(0,size.height-height,size.width,height);
    caption.opacity = ([CLDSettings.shared boolForKey:@"video.descBlurIsland"] ? .29 : .65)*strength + .10;
    [CATransaction commit];
}

static void CLDStyleCaption(UIView *caption) {
    UIView *island = objc_getAssociatedObject(caption, kFeedCaptionIsland);
    id content = CLDSafeKV(caption, @"attributedText") ?: CLDSafeKV(caption, @"text");
    NSString *text = [content isKindOfClass:NSAttributedString.class] ? [content string] : content;
    UIView *parent = caption.superview;
    CGRect box = parent ? CGRectIntersection(CGRectInset(caption.frame, -5, -3), parent.bounds) : CGRectNull;
    if (!caption.window || CGRectIsEmpty(box) || ![text isKindOfClass:NSString.class] ||
        !text.length || ![CLDSettings.shared boolForKey:@"video.descBlurIsland"]) {
        [island removeFromSuperview];
        if (island) objc_setAssociatedObject(caption, kFeedCaptionIsland, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!island) {
        island = [[UIView alloc] initWithFrame:box];
        island.userInteractionEnabled = NO;
        island.accessibilityElementsHidden = YES;
        island.layer.cornerRadius = 9;
        island.layer.cornerCurve = kCACornerCurveContinuous;
        island.layer.borderWidth = 0.5;
        objc_setAssociatedObject(caption, kFeedCaptionIsland, island, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    BOOL contrast = [CLDSettings.shared integerForKey:@"video.descBlurIsland.style"] == 1;
    if (island.superview != parent) [parent insertSubview:island belowSubview:caption];
    island.frame = box;
    island.alpha = caption.alpha;
    island.hidden = caption.hidden;
    island.backgroundColor = [UIColor colorWithWhite:0 alpha:contrast ? 0.87 : 0.52];
    island.layer.borderColor = [CLDTheme.shared.accentBright colorWithAlphaComponent:contrast ? 0.27 : 0.17].CGColor;
}

%group CaptionStyleHooks
%hook AWEPlayInteractionDescriptionLabel
- (void)layoutSubviews { %orig; CLDStyleCaption((UIView *)self); }
- (void)didMoveToWindow { %orig; CLDStyleCaption((UIView *)self); }
- (void)setAlpha:(CGFloat)alpha {
    %orig;
    UIView *island = objc_getAssociatedObject(self, kFeedCaptionIsland);
    island.alpha = ((UIView *)self).alpha;
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    UIView *island = objc_getAssociatedObject(self, kFeedCaptionIsland);
    island.hidden = ((UIView *)self).hidden;
}
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    if (objc_getClass("TTVideoEngine")) %init(NoLoopHooks);
    if (objc_getClass("AWENewFeedTableView")) %init(NoPullRefreshHooks);
    if (objc_getClass("TTKFeedBaseResponseModel")) %init(BaseDurationHook);
    if (objc_getClass("TTKFeedDataResponseResult")) %init(ResultDurationHook);
    if (objc_getClass("AWEPlayInteractionDescriptionLabel")) %init(CaptionStyleHooks);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
