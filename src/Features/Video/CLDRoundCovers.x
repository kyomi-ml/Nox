// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"

typedef NS_ENUM(NSInteger, CLDCoverStyle) {
    CLDCoverContinuous,
    CLDCoverCircular,
    CLDCoverCut,
};

typedef NS_ENUM(NSInteger, CLDCoverScope) {
    CLDCoverEveryList,
    CLDCoverProfileOnly,
    CLDCoverOtherLists,
};

typedef NS_ENUM(NSInteger, CLDCoverMedia) {
    CLDCoverUnknown,
    CLDCoverVideo,
    CLDCoverAvatar,
};

static BOOL gCoversEnabled;
static BOOL gStickersEnabled;
static CGFloat gCornerSize = 12;
static CLDCoverStyle gCoverStyle;
static CLDCoverScope gCoverScope;
static NSHashTable<UIImageView *> *gCoverCandidates;
static NSHashTable<UIImageView *> *gStickerCandidates;
static const void *kCoverState = &kCoverState;
static const void *kStickerState = &kStickerState;

@interface CLDMediaCornerState : NSObject
@property(nonatomic) CGFloat originalRadius;
@property(nonatomic) CGFloat appliedRadius;
@property(nonatomic, copy) CALayerCornerCurve originalCurve;
@property(nonatomic, copy) CALayerCornerCurve appliedCurve;
@property(nonatomic) CACornerMask originalCorners;
@property(nonatomic) CACornerMask appliedCorners;
@property(nonatomic) BOOL originalClipping;
@property(nonatomic) BOOL appliedClipping;
@property(nonatomic, strong) CAShapeLayer *cutMask;
@property(nonatomic) CGFloat bevel;
@end

@implementation CLDMediaCornerState
@end

static void CLDReadCoverSettings(void) {
    CLDSettings *settings = CLDSettings.shared;
    gCoversEnabled = [settings boolForKey:@"feature.roundCovers"];
    gStickersEnabled = [settings boolForKey:@"stickers.round"];
    id radius = [settings objectForKey:@"covers.radius"];
    double requested = [radius isKindOfClass:NSNumber.class] ? [radius doubleValue] : 12;
    gCornerSize = isfinite(requested) ? MIN(24, MAX(4, requested)) : 12;
    NSInteger style = [settings integerForKey:@"covers.style"];
    NSInteger scope = [settings integerForKey:@"covers.scope"];
    gCoverStyle = style >= CLDCoverContinuous && style <= CLDCoverCut ? (CLDCoverStyle)style : CLDCoverContinuous;
    gCoverScope = scope >= CLDCoverEveryList && scope <= CLDCoverOtherLists ? (CLDCoverScope)scope : CLDCoverEveryList;
}

static void CLDRestoreMediaCorners(UIView *view, const void *key) {
    CLDMediaCornerState *saved = objc_getAssociatedObject(view, key);
    if (!saved) return;
    CALayer *layer = view.layer;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (layer.cornerRadius == saved.appliedRadius) layer.cornerRadius = saved.originalRadius;
    if ([layer.cornerCurve isEqual:saved.appliedCurve]) layer.cornerCurve = saved.originalCurve;
    if (layer.maskedCorners == saved.appliedCorners) layer.maskedCorners = saved.originalCorners;
    if (layer.masksToBounds == saved.appliedClipping) layer.masksToBounds = saved.originalClipping;
    if (saved.cutMask && layer.mask == saved.cutMask) layer.mask = nil;
    [CATransaction commit];
    objc_setAssociatedObject(view, key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static UIBezierPath *CLDCutCornerPath(CGSize size, CGFloat cut) {
    CGFloat w = size.width, h = size.height;
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(cut, 0)];
    [path addLineToPoint:CGPointMake(w - cut, 0)];
    [path addLineToPoint:CGPointMake(w, cut)];
    [path addLineToPoint:CGPointMake(w, h - cut)];
    [path addLineToPoint:CGPointMake(w - cut, h)];
    [path addLineToPoint:CGPointMake(cut, h)];
    [path addLineToPoint:CGPointMake(0, h - cut)];
    [path addLineToPoint:CGPointMake(0, cut)];
    [path closePath];
    return path;
}

static void CLDApplyMediaCorners(UIImageView *view, CLDCoverStyle style, const void *key) {
    CALayer *layer = view.layer;
    CGSize size = layer.bounds.size;
    CGFloat shortSide = MIN(size.width, size.height);
    if (!isfinite(shortSide) || shortSide <= 0) { CLDRestoreMediaCorners(view, key); return; }
    CLDMediaCornerState *saved = objc_getAssociatedObject(view, key);
    if (!saved) {
        saved = [CLDMediaCornerState new];
        saved.originalRadius = layer.cornerRadius;
        saved.originalCurve = layer.cornerCurve;
        saved.originalCorners = layer.maskedCorners;
        saved.originalClipping = layer.masksToBounds;
        objc_setAssociatedObject(view, key, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else {
        if (layer.cornerRadius != saved.appliedRadius) saved.originalRadius = layer.cornerRadius;
        if (![layer.cornerCurve isEqual:saved.appliedCurve]) saved.originalCurve = layer.cornerCurve;
        if (layer.maskedCorners != saved.appliedCorners) saved.originalCorners = layer.maskedCorners;
        if (layer.masksToBounds != saved.appliedClipping) saved.originalClipping = layer.masksToBounds;
    }

    BOOL cut = style == CLDCoverCut && (!layer.mask || layer.mask == saved.cutMask);
    CGFloat radius = MIN(gCornerSize, shortSide / 2);
    saved.appliedRadius = cut ? 0 : radius;
    saved.appliedCurve = style == CLDCoverCircular ? kCACornerCurveCircular : kCACornerCurveContinuous;
    saved.appliedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner | kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    saved.appliedClipping = YES;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (layer.cornerRadius != saved.appliedRadius) layer.cornerRadius = saved.appliedRadius;
    if (![layer.cornerCurve isEqual:saved.appliedCurve]) layer.cornerCurve = saved.appliedCurve;
    if (layer.maskedCorners != saved.appliedCorners) layer.maskedCorners = saved.appliedCorners;
    if (!layer.masksToBounds) layer.masksToBounds = saved.appliedClipping;
    if (cut) {
        if (!saved.cutMask) {
            saved.cutMask = [CAShapeLayer layer];
            saved.cutMask.fillColor = UIColor.blackColor.CGColor;
        }
        CGFloat bevel = MIN(radius, shortSide * 0.28);
        CGRect bounds = layer.bounds;
        if (!saved.cutMask.path || !CGRectEqualToRect(saved.cutMask.frame, bounds) || saved.bevel != bevel) {
            saved.cutMask.frame = bounds;
            saved.bevel = bevel;
            saved.cutMask.path = CLDCutCornerPath(size, bevel).CGPath;
        }
        if (layer.mask != saved.cutMask) layer.mask = saved.cutMask;
    } else if (saved.cutMask && layer.mask == saved.cutMask) {
        layer.mask = nil;
    }
    [CATransaction commit];
}

static CLDCoverMedia CLDCoverType(UIImageView *view) {
    NSURL *url = CLDImageURLOf(view);
    NSString *path = url.path.lowercaseString;
    if ([path containsString:@"-avt-"] || [path containsString:@"/avatar"]) return CLDCoverAvatar;
    if ([path containsString:@"-p-"] || [path containsString:@"photomode"] || [path containsString:@"cropcenter"] ||
        [path containsString:@"tplv-tiktokx"] || [path containsString:@"tplv-dmt"]) return CLDCoverVideo;
    return CLDCoverUnknown;
}

static BOOL CLDInMessageSurface(UIView *view) {
    NSInteger depth = 0;
    for (UIView *node = view; node && depth < 15; node = node.superview, depth++) {
        NSString *name = NSStringFromClass(node.class);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        if ([name containsString:@"AWEIM"] || [name containsString:@"TikTokIM"] ||
            [name containsString:@"Comment"] || [name containsString:@"Sticker"] || [name containsString:@"Emoji"]) return YES;
    }
    return NO;
}

static UICollectionViewCell *CLDCoverCell(UIView *view, BOOL *profile) {
    NSInteger depth = 0;
    UICollectionViewCell *cell = nil;
    for (UIResponder *node = view; node && depth < 18; node = node.nextResponder, depth++) {
        if (!cell && [node isKindOfClass:UICollectionViewCell.class]) {
            cell = (UICollectionViewCell *)node;
            if ([NSStringFromClass(cell.class) containsString:@"UserWork"]) *profile = YES;
        }
        if (!cell) continue;
        NSString *name = NSStringFromClass(node.class);
        if ([name containsString:@"Profile"] || [name containsString:@"UserWork"]) *profile = YES;
        if ([node isKindOfClass:UIViewController.class]) break;
    }
    return cell;
}

static BOOL CLDLooksLikeCover(UIImageView *view, UICollectionViewCell *cell, BOOL profile, CLDCoverMedia type) {
    if (type == CLDCoverAvatar) return NO;
    if (type == CLDCoverVideo) return YES;
    CGRect imageFrame = [view convertRect:view.bounds toView:cell.contentView];
    CGSize area = cell.contentView.bounds.size;
    BOOL fillsWidth = area.width > 0 && imageFrame.size.width >= area.width * 0.79;
    BOOL fillsHeight = area.height > 0 && imageFrame.size.height >= area.height * 0.62;
    if (!fillsWidth || !fillsHeight) return NO;
    NSString *name = NSStringFromClass(cell.class);
    return profile || [name containsString:@"Video"] || [name containsString:@"Aweme"] || [name containsString:@"Search"];
}

static void CLDRefreshCover(UIImageView *view) {
    if (!NSThread.isMainThread) return;
    CGSize size = view.bounds.size;
    CGFloat ratio = size.height / MAX(1, size.width);
    if (!view.image || !view.superview || size.width < 60 || size.width > 260 || ratio < 1.12 || ratio > 2.0) {
        CLDRestoreMediaCorners(view, kCoverState);
        return;
    }
    BOOL profile = NO;
    UICollectionViewCell *cell = CLDCoverCell(view, &profile);
    if (!cell || CLDInMessageSurface(view) || !CLDLooksLikeCover(view, cell, profile, CLDCoverType(view))) {
        CLDRestoreMediaCorners(view, kCoverState);
        return;
    }
    if (!gCoverCandidates) gCoverCandidates = [NSHashTable weakObjectsHashTable];
    [gCoverCandidates addObject:view];
    BOOL allowed = gCoverScope == CLDCoverEveryList ||
        (profile ? gCoverScope == CLDCoverProfileOnly : gCoverScope == CLDCoverOtherLists);
    if (gCoversEnabled && allowed) CLDApplyMediaCorners(view, gCoverStyle, kCoverState);
    else CLDRestoreMediaCorners(view, kCoverState);
}

static void CLDRefreshSticker(UIImageView *view) {
    if (!NSThread.isMainThread) return;
    CGSize size = view.bounds.size;
    BOOL eligible = view.image && view.superview && size.width >= 60 && size.height >= 60 && CLDInMessageSurface(view);
    if (!eligible) {
        CLDRestoreMediaCorners(view, kStickerState);
        return;
    }
    if (!gStickerCandidates) gStickerCandidates = [NSHashTable weakObjectsHashTable];
    [gStickerCandidates addObject:view];
    if (gStickersEnabled) CLDApplyMediaCorners(view, CLDCoverContinuous, kStickerState);
    else CLDRestoreMediaCorners(view, kStickerState);
}

static void CLDScanStickers(UIView *root, NSInteger depth) {
    for (UIView *view in root.subviews) {
        if ([view isKindOfClass:UIImageView.class]) {
            CLDRefreshSticker((UIImageView *)view);
        } else if (depth > 0) {
            CLDScanStickers(view, depth - 1);
        }
    }
}

static void CLDRefreshRoundedImage(UIImageView *view) {
    @try {
        CLDRefreshCover(view);
        if (objc_getAssociatedObject(view, kStickerState)) CLDRefreshSticker(view);
    } @catch (__unused NSException *error) {}
}

%group MediaCorners
%hook UIImageView
- (void)setImage:(UIImage *)image {
    %orig;
    CLDRefreshRoundedImage((UIImageView *)self);
}
- (void)layoutSubviews {
    %orig;
    CLDRefreshRoundedImage((UIImageView *)self);
}
- (void)didMoveToSuperview {
    %orig;
    CLDRefreshRoundedImage((UIImageView *)self);
}
%end

%hook BDImageView
- (void)layoutSubviews {
    %orig;
    if ([(id)self isKindOfClass:UIImageView.class]) CLDRefreshRoundedImage((UIImageView *)self);
}
%end

%hook AWEUserWorkCollectionViewCell
- (void)prepareForReuse {
    %orig;
    UIView *content = ((UICollectionViewCell *)self).contentView;
    for (UIImageView *view in gCoverCandidates.allObjects)
        if ([view isDescendantOfView:content]) CLDRestoreMediaCorners(view, kCoverState);
}
%end

%hook _TtC17TikTokCommentImpl18TTKCommentItemView
- (void)layoutSubviews {
    %orig;
    @try { CLDScanStickers((UIView *)self, 6); } @catch (__unused NSException *error) {}
}
%end

%hook AWECommentPanelBaseCell
- (void)layoutSubviews {
    %orig;
    @try { CLDScanStickers(((UITableViewCell *)self).contentView, 6); } @catch (__unused NSException *error) {}
}
%end

%hook AWEIMMessageBaseCellView
- (void)layoutSubviews {
    %orig;
    @try { CLDScanStickers((UIView *)self, 6); } @catch (__unused NSException *error) {}
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    CLDReadCoverSettings();
    %init(MediaCorners);
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
        usingBlock:^(__unused NSNotification *note) {
            BOOL covers = gCoversEnabled, stickers = gStickersEnabled;
            CGFloat size = gCornerSize;
            CLDCoverStyle style = gCoverStyle;
            CLDCoverScope scope = gCoverScope;
            CLDReadCoverSettings();
            if (covers != gCoversEnabled || size != gCornerSize || style != gCoverStyle || scope != gCoverScope)
                for (UIImageView *view in gCoverCandidates.allObjects) CLDRefreshCover(view);
            if (stickers != gStickersEnabled || size != gCornerSize)
                for (UIImageView *view in gStickerCandidates.allObjects) CLDRefreshSticker(view);
        }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
