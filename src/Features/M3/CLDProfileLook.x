// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDProfileCorner.h"
#import "CLDLogger.h"
#import "CLDRegistry.h"
#import <QuartzCore/QuartzCore.h>

BOOL CLDModDisabled(void);

static BOOL CLDLookOn(void) { return [CLDSettings.shared boolForKey:@"feature.m3Profile"]; }
static NSInteger CLDAvatarSide(void) {
    NSInteger s = [CLDSettings.shared integerForKey:@"profile.avatarSide"];
    return s >= 0 && s <= 2 ? s : 0;
}

static UIView *CLDCompView(id comp) {
    SEL g = NSSelectorFromString(@"getView");
    if (!comp || ![comp respondsToSelector:g]) return nil;
    id v = nil;
    @try { v = ((id (*)(id, SEL))objc_msgSend)(comp, g); } @catch (__unused NSException *e) { v = nil; }
    return [v isKindOfClass:UIView.class] ? v : nil;
}

#pragma mark - avatar side

@interface CLDHeaderParts : NSObject
@property (nonatomic, weak) id comp;
@property (nonatomic, weak) UIView *cta;
@property (nonatomic, strong) NSMapTable<UILabel *, NSDictionary *> *counters;
@property (nonatomic, strong) NSArray<CALayer *> *separators;
@end
@implementation CLDHeaderParts @end
static const void *kPartsKey = &kPartsKey;
id CLDProfileHeaderComponent(UIView *header) {
    CLDHeaderParts *p = header ? objc_getAssociatedObject(header, kPartsKey) : nil;
    return p.comp;
}

static __weak UIView *gProfilePreviewHeader;

static BOOL CLDProfileDarkHub(UIView *view) {
    return view.window && CLDLookOn() && CLDTheme.shared.hub &&
           view.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
}

static NSString *CLDProfilePageUID(UIView *header) {
    id context = CLDSafeKV(CLDProfileHeaderComponent(header), @"profileContext");
    id user = CLDSafeKV(context, @"currentPageUser");
    NSString *uid = user ? [CLDRegistry.shared uidFromUser:user] : nil;
    if (uid.length) return uid;
    for (UIResponder *r = header; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        NSString *name = NSStringFromClass(r.class);
        if ([name containsString:@"ProfileOther"]) return nil;
        if ([name containsString:@"ProfileHome"]) return CLDRegistry.shared.currentUID;
    }
    return nil;
}

static UIView *CLDProfileBannerNear(UIView *header) {
    static Class banner;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        banner = NSClassFromString(@"_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView") ?:
                 NSClassFromString(@"TTKProfileBackgroundView");
    });
    if (!banner) return nil;
    UIView *scope = header;
    for (NSInteger i = 0; scope && i < 4; i++, scope = scope.superview) {
        for (UIView *part in scope.subviews) {
            if ([part isKindOfClass:banner]) return part;
            for (UIView *v in part.subviews) if ([v isKindOfClass:banner]) return v;
        }
    }
    return nil;
}

static UIImageView *CLDProfileBannerPoster(UIView *banner) {
    id image = CLDSafeKV(banner, @"$__lazy_storage_$_imageView");
    if ([image isKindOfClass:UIImageView.class] && ((UIImageView *)image).image) return image;
    for (UIView *v in banner.subviews) {
        if ([v isKindOfClass:UIImageView.class] && ((UIImageView *)v).image &&
            CGRectGetWidth(v.bounds) >= CGRectGetWidth(banner.bounds) * 0.8) return (UIImageView *)v;
    }
    return nil;
}

// The wardrobe borrows only images already loaded on the current account's own page.
UIImage *CLDProfilePreviewImageForUID(NSString *uid, BOOL cover) {
    UIView *header = gProfilePreviewHeader;
    if (!header || !uid.length || ![uid isEqualToString:CLDRegistry.shared.currentUID] ||
        ![uid isEqualToString:CLDProfilePageUID(header)]) return nil;
    if (cover) return CLDProfileBannerPoster(CLDProfileBannerNear(header)).image;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:header];
    for (NSUInteger i = 0; i < queue.count && i < 220; i++) {
        UIView *v = queue[i];
        if (v.hidden || v.alpha < 0.01) continue;
        if ([v isKindOfClass:UIImageView.class] && ((UIImageView *)v).image &&
            CGRectGetWidth(v.bounds) >= 44 && fabs(CGRectGetWidth(v.bounds) - CGRectGetHeight(v.bounds)) < 3) {
            for (UIView *host = v; host && host != header; host = host.superview) {
                if ([NSStringFromClass(host.class) containsString:@"Avatar"]) return ((UIImageView *)v).image;
            }
        }
        [queue addObjectsFromArray:v.subviews];
    }
    return nil;
}

static void CLDProfileStatType(UILabel *label, BOOL number, CLDHeaderParts *parts) {
    UIFont *font = [CLDTheme.shared bodyFontOfSize:number ? 21 : 13 weight:number ? UIFontWeightSemibold : UIFontWeightMedium];
    UIColor *color = number ? CLDTheme.shared.textPrimary : CLDTheme.shared.textMuted;
    NSDictionary *saved = [parts.counters objectForKey:label];
    if (!saved) {
        saved = @{@"font":label.font, @"color":label.textColor ?: UIColor.labelColor,
                  @"appliedFont":font, @"appliedColor":color};
        [parts.counters setObject:saved forKey:label];
    }
    // Keep TikTok's measured geometry and never clip a long, localized count.
    if (![label.font isEqual:font] && [label.text sizeWithAttributes:@{NSFontAttributeName:font}].width <= CGRectGetWidth(label.bounds) + 1 &&
        font.lineHeight <= CGRectGetHeight(label.bounds) + 2) label.font = font;
    if (![label.textColor isEqual:color]) label.textColor = color;
}

static void CLDProfileStats(UIView *header, CLDHeaderParts *parts, BOOL enabled) {
    NSMutableArray<UILabel *> *labels = [NSMutableArray array];
    if (enabled) {
        static NSSet *words;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            words = [NSSet setWithArray:@[@"подписки", @"подписчики", @"подписчиков", @"подписчика", @"подписчик",
                @"лайки", @"лайк", @"лайков", @"лайка", @"following", @"followers", @"follower", @"likes", @"like",
                @"フォロー中", @"フォロワー", @"いいね"]];
        });
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:header];
        for (NSUInteger i = 0; i < queue.count && i < 200; i++) {
            UIView *v = queue[i];
            if (v.hidden || v.alpha < 0.05 || [v isKindOfClass:UIVisualEffectView.class]) continue;
            if ([v isKindOfClass:UILabel.class]) {
                NSString *word = [((UILabel *)v).text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString;
                if (word && [words containsObject:word]) [labels addObject:(UILabel *)v];
            } else [queue addObjectsFromArray:v.subviews];
        }
    }
    NSMutableSet<UILabel *> *styled = [NSMutableSet set];
    if (labels.count == 3) {
        [labels sortUsingComparator:^NSComparisonResult(UILabel *a, UILabel *b) {
            CGFloat x = CGRectGetMidX([a convertRect:a.bounds toView:header]);
            CGFloat y = CGRectGetMidX([b convertRect:b.bounds toView:header]);
            return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame;
        }];
        CGFloat baseline = CGRectGetMidY([labels.firstObject convertRect:labels.firstObject.bounds toView:header]);
        for (UILabel *label in labels) {
            if (fabs(CGRectGetMidY([label convertRect:label.bounds toView:header]) - baseline) > 5) { enabled = NO; break; }
        }
    } else enabled = NO;
    if (enabled) {
        if (!parts.counters) parts.counters = [NSMapTable weakToStrongObjectsMapTable];
        if (!parts.separators) {
            parts.separators = @[[CALayer layer], [CALayer layer]];
            for (CALayer *line in parts.separators) {
                line.name = @"cld.profile.stat.separator";
                line.backgroundColor = CLDTheme.shared.hairline.CGColor;
                [header.layer addSublayer:line];
            }
        }
        CGRect previous = CGRectZero;
        for (NSUInteger i = 0; i < labels.count; i++) {
            UILabel *label = labels[i];
            CGRect rect = [label convertRect:label.bounds toView:header];
            [styled addObject:label];
            CLDProfileStatType(label, NO, parts);
            for (UIView *v in label.superview.subviews) {
                if (v == label || v.hidden || ![v isKindOfClass:UILabel.class]) continue;
                UILabel *count = (UILabel *)v;
                if (!count.text.length || [count.text rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet].location == NSNotFound) continue;
                CGRect num = [count convertRect:count.bounds toView:header];
                CGFloat gap = CGRectGetMinY(rect) - CGRectGetMaxY(num);
                if (gap < -3 || gap > 12 || CGRectGetMaxX(num) <= CGRectGetMinX(rect) || CGRectGetMinX(num) >= CGRectGetMaxX(rect)) continue;
                [styled addObject:count];
                CLDProfileStatType(count, YES, parts);
                break;
            }
            if (i) {
                CALayer *line = parts.separators[i - 1];
                CGFloat left = CGRectGetMaxX(previous), right = CGRectGetMinX(rect);
                [CATransaction begin];
                [CATransaction setDisableActions:YES];
                line.hidden = right - left < 6;
                line.frame = CGRectMake(floor((left + right) * 0.5), CGRectGetMinY(rect) - 16, 0.5, 28);
                [CATransaction commit];
            }
            previous = rect;
        }
    } else {
        for (CALayer *line in parts.separators) [line removeFromSuperlayer];
        parts.separators = nil;
    }
    for (UILabel *label in parts.counters.keyEnumerator.allObjects) {
        if ([styled containsObject:label]) continue;
        NSDictionary *saved = [parts.counters objectForKey:label];
        if ([label.font isEqual:saved[@"appliedFont"]]) label.font = saved[@"font"];
        if ([label.textColor isEqual:saved[@"appliedColor"]]) label.textColor = saved[@"color"];
        [parts.counters removeObjectForKey:label];
    }
}

static void CLDApplySide(id comp) {
    UIView *side = CLDSafeKV(comp, @"sideView"), *main = CLDSafeKV(comp, @"mainView");
    if (![side isKindOfClass:UIView.class] || ![main isKindOfClass:UIView.class]) return;
    if (!side.superview || side.superview != main.superview || side.hidden) return;
    NSInteger want = CLDLookOn() ? CLDAvatarSide() : 0;
    if (want == 0) return;
    CGRect s = side.frame, m = main.frame;
    if (s.size.width < 20 || m.size.width < 40) return;
    BOOL sideLeft = CGRectGetMinX(s) < CGRectGetMinX(m);
    if ((want == 1) == sideLeft) return;
    CGFloat L = MIN(CGRectGetMinX(s), CGRectGetMinX(m)), R = MAX(CGRectGetMaxX(s), CGRectGetMaxX(m));
    CGFloat gap = sideLeft ? CGRectGetMinX(m) - CGRectGetMaxX(s) : CGRectGetMinX(s) - CGRectGetMaxX(m);
    gap = MAX(0, gap);
    if (want == 1) { s.origin.x = L; m.origin.x = L + s.size.width + gap; }
    else           { m.origin.x = L; s.origin.x = R - s.size.width; }
    if (CGRectGetMaxX(m) > R + 0.5) m.origin.x = R - m.size.width;
    side.frame = s;
    main.frame = m;
    static int logged;
    if (logged++ < 2) CLDLog(@"profile look: avatar moved to the %@", want == 1 ? @"left" : @"right");
}

#pragma mark - bio plate and capsule buttons

static const void *kBioPlateKey = &kBioPlateKey;
static const void *kBtnBgKey = &kBtnBgKey;
static const void *kBtnGlassHost = &kBtnGlassHost;
static const void *kNativeCornersKey = &kNativeCornersKey;

@interface CLDProfileNativeCorners : NSObject
@property (nonatomic) CGFloat originalRadius;
@property (nonatomic) CGFloat appliedRadius;
@property (nonatomic, copy) CALayerCornerCurve originalCurve;
@end
@implementation CLDProfileNativeCorners @end

static void CLDProfileReconcileCorners(UIView *scope, NSSet<UIView *> *targets) {
    if (!scope) return;
    NSMapTable<UIView *, CLDProfileNativeCorners *> *states = objc_getAssociatedObject(scope, kNativeCornersKey);
    for (UIView *view in states.keyEnumerator.allObjects) {
        if ([targets containsObject:view] && !view.layer.mask) continue;
        CLDProfileNativeCorners *state = [states objectForKey:view];
        CALayer *layer = view.layer;
        if (layer.cornerRadius == state.appliedRadius) layer.cornerRadius = state.originalRadius;
        if ([layer.cornerCurve isEqualToString:kCACornerCurveContinuous]) layer.cornerCurve = state.originalCurve;
        [states removeObjectForKey:view];
    }
    if (!targets.count) return;
    if (!states) {
        states = [NSMapTable weakToStrongObjectsMapTable];
        objc_setAssociatedObject(scope, kNativeCornersKey, states, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (UIView *view in targets) {
        CALayer *layer = view.layer;
        if (layer.mask) continue;
        CGFloat radius = CLDProfileRadius(view.bounds.size.width, view.bounds.size.height);
        CLDProfileNativeCorners *state = [states objectForKey:view];
        if (!state) {
            state = [CLDProfileNativeCorners new];
            state.originalRadius = layer.cornerRadius;
            state.originalCurve = layer.cornerCurve ?: kCACornerCurveCircular;
            [states setObject:state forKey:view];
        } else {
            if (layer.cornerRadius != state.appliedRadius) state.originalRadius = layer.cornerRadius;
            if (![layer.cornerCurve isEqualToString:kCACornerCurveContinuous])
                state.originalCurve = layer.cornerCurve ?: kCACornerCurveCircular;
        }
        state.appliedRadius = radius;
        if (layer.cornerRadius != radius) layer.cornerRadius = radius;
        if (![layer.cornerCurve isEqualToString:kCACornerCurveContinuous]) layer.cornerCurve = kCACornerCurveContinuous;
    }
}

static BOOL CLDNeutral(UIColor *c, CGFloat *alphaOut) {
    if (!c) return NO;
    CGFloat h = 0, s = 0, b = 0, a = 0;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) {
        CGFloat w = 0;
        if (![c getWhite:&w alpha:&a]) return NO;
        s = 0;
    }
    if (alphaOut) *alphaOut = a;
    return a > 0.04 && s < 0.18;
}

static UIView *CLDFillView(UIView *b) {
    if (b.backgroundColor && CGColorGetAlpha(b.backgroundColor.CGColor) > 0.04) return b;
    for (UIView *v in b.subviews) {
        if (fabs(v.bounds.size.width - b.bounds.size.width) > 2 || fabs(v.bounds.size.height - b.bounds.size.height) > 2) continue;
        if (v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.04) return v;
    }
    return nil;
}

static void CLDStyleButtons(UIView *container) {
    if (!container.window) { CLDProfileReconcileCorners(container, nil); return; }
    NSMutableArray<UIView *> *buttons = [NSMutableArray array];
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:container];
    for (int n = 0; q.count && n < 200; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        if (v.hidden || v.alpha < 0.05 || [v isKindOfClass:UIVisualEffectView.class]) continue;
        CGSize sz = v.bounds.size;
        if (v != container && [v isKindOfClass:UIControl.class] && sz.height >= 26 && sz.height <= 54 && sz.width >= 36) { [buttons addObject:v]; continue; }
        [q addObjectsFromArray:v.subviews];
    }
    if (!buttons.count) { CLDProfileReconcileCorners(container, nil); return; }
    [buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat xa = [a convertRect:a.bounds toView:nil].origin.x, xb = [b convertRect:b.bounds toView:nil].origin.x;
        return xa < xb ? NSOrderedAscending : xa > xb ? NSOrderedDescending : NSOrderedSame;
    }];
    BOOL on = CLDLookOn();
    BOOL hub = CLDProfileDarkHub(container);
    UIColor *acc = CLDTheme.shared.accentBright;
    NSMutableSet<UIView *> *corners = [NSMutableSet setWithCapacity:buttons.count];
    BOOL first = YES;
    for (UIView *b in buttons) {
        UIView *previousGlassHost = objc_getAssociatedObject(b, kBtnGlassHost);
        if (previousGlassHost && ![previousGlassHost isDescendantOfView:b]) {
            CLDRemoveGlassBackdrop(previousGlassHost);
            objc_setAssociatedObject(b, kBtnGlassHost, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(b, kBtnBgKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            previousGlassHost = nil;
        }
        UIView *fill = previousGlassHost ?: CLDFillView(b) ?: b;
        NSDictionary *saved = objc_getAssociatedObject(b, kBtnBgKey);
        if (!on) {
            CLDRemoveGlassBackdrop(fill);
            objc_setAssociatedObject(b, kBtnGlassHost, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (saved) {
                fill.backgroundColor = saved[@"c"] == NSNull.null ? nil : saved[@"c"];
                objc_setAssociatedObject(b, kBtnBgKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            continue;
        }
        UIColor *cur = fill.backgroundColor;
        UIColor *mine = hub ? CLDTheme.shared.surface2 :
            (first ? [acc colorWithAlphaComponent:0.34] : [acc colorWithAlphaComponent:0.16]);
        if (!saved) {
            BOOL neutral = CLDNeutral(cur, NULL) || !cur;
            saved = @{ @"c": cur ?: (id)NSNull.null, @"n": @(neutral) };
            objc_setAssociatedObject(b, kBtnBgKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (cur && CGColorGetAlpha(cur.CGColor) > .04 && ![cur isEqual:mine] && !CLDNeutral(cur, NULL)) {
            saved = @{ @"c": cur, @"n": @NO };
            objc_setAssociatedObject(b, kBtnBgKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        BOOL neutral = [saved[@"n"] boolValue];
        UIColor *original = saved[@"c"] == NSNull.null ? nil : saved[@"c"];
        UIColor *tint = [(neutral ? mine : original) colorWithAlphaComponent:neutral ? .42 : .70];
        CGFloat radius = CLDProfileRadius(fill.bounds.size.width, fill.bounds.size.height);
        if (hub && CLDApplyGlassBackdrop(fill, fill.bounds, radius, tint)) {
            if (![fill.backgroundColor isEqual:UIColor.clearColor]) fill.backgroundColor = UIColor.clearColor;
            if (fill != b)
                objc_setAssociatedObject(b, kBtnGlassHost, fill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else {
            CLDRemoveGlassBackdrop(fill);
            objc_setAssociatedObject(b, kBtnGlassHost, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            UIColor *background = neutral ? mine : original;
            if (background != cur && ![cur isEqual:background]) fill.backgroundColor = background;
        }
        [corners addObject:b];
        [corners addObject:fill];
        first = NO;
    }
    CLDProfileReconcileCorners(container, corners);
}

static void CLDAddExistingCapsule(NSMutableSet<UIView *> *targets, UIView *view) {
    CGSize size = view.bounds.size;
    if (size.height < 23 || size.height > 54 || size.width < size.height + 10 ||
        [NSStringFromClass(view.class) hasPrefix:@"CLD"]) return;
    UIView *fill = CLDFillView(view);
    if (fill != view && fill.layer.cornerRadius > 2) [targets addObject:fill];
    if (view.layer.cornerRadius > 2 && (fill || view.layer.borderWidth > 0)) [targets addObject:view];
}

static void CLDBioPlate(id comp, UIView *header) {
    UIView *plate = objc_getAssociatedObject(header, kBioPlateKey);
    if (!CLDLookOn() || !header.window) {
        plate.hidden = YES;
        CLDProfileReconcileCorners(header, nil);
        return;
    }
    NSMutableSet<UIView *> *corners = [NSMutableSet set];
    UIView *bio = CLDCompView(CLDSafeKV(comp, @"bioComponent"));
    UIView *adv = CLDCompView(CLDSafeKV(comp, @"advancedComponent"));
    CGRect u = CGRectNull;
    for (UIView *part in @[bio ?: (UIView *)NSNull.null, adv ?: (UIView *)NSNull.null]) {
        if (![part isKindOfClass:UIView.class] || part.hidden || part.alpha < 0.05 || ![part isDescendantOfView:header]) continue;
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithArray:part.subviews];
        for (int n = 0; q.count && n < 300; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (v.hidden || v.alpha < 0.05 || [NSStringFromClass(v.class) isEqualToString:@"CLDOwnButton"]) continue;
            CLDAddExistingCapsule(corners, v);
            BOOL leaf = [v isKindOfClass:UILabel.class] || [v isKindOfClass:UICollectionViewCell.class] || [v isKindOfClass:UIControl.class]
                     || [NSStringFromClass(v.class) hasPrefix:@"TTT"];
            if (leaf && v.bounds.size.width > 4 && v.bounds.size.height > 4) { u = CGRectUnion(u, [v convertRect:v.bounds toView:header]); continue; }
            [q addObjectsFromArray:v.subviews];
        }
    }
    CLDProfileReconcileCorners(header, corners);
    BOOL glassDesign = CLDTheme.shared.design == CLDDesignGlass;
    if ((CLDProfileDarkHub(header) && !glassDesign) || CGRectIsNull(u) || u.size.height < 12) {
        if (!glassDesign || !CLDLookOn()) CLDRemoveGlassBackdrop(plate);
        plate.hidden = YES;
        return;
    }
    CGFloat W = header.bounds.size.width;
    CGRect f = CGRectMake(12, CGRectGetMinY(u) - 14, W - 24, u.size.height + 28);
    UIView *top = header.subviews.firstObject;
    for (UIView *s in header.subviews) if (!s.hidden && s != plate && s.bounds.size.height > 40) { top = s; break; }
    if (top && CGRectGetMaxY(top.frame) + 6 > CGRectGetMinY(f) && CGRectGetMinY(u) > CGRectGetMaxY(top.frame)) {
        CGFloat t = CGRectGetMaxY(top.frame) + 6;
        f.size.height -= t - f.origin.y; f.origin.y = t;
    }
    CGFloat lowest = header.bounds.size.height - 4;
    if (CGRectGetMaxY(f) > lowest && lowest - f.origin.y > 24) f.size.height = lowest - f.origin.y;
    if (!plate) {
        plate = [UIView new];
        plate.userInteractionEnabled = NO;
        plate.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(header, kBioPlateKey, plate, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIView *under = bio && [bio isDescendantOfView:header] ? bio : adv;
    while (under && under.superview != header) under = under.superview;
    if (plate.superview != header || (under && [header.subviews indexOfObject:plate] > [header.subviews indexOfObject:under])) {
        [plate removeFromSuperview];
        if (under) [header insertSubview:plate belowSubview:under]; else [header insertSubview:plate atIndex:0];
    }
    BOOL dark = header.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
    if (CGRectIsEmpty(f)) { plate.hidden = YES; return; }
    if (!CGRectEqualToRect(plate.frame, f)) plate.frame = f;
    CGFloat radius = CLDProfileRadius(f.size.width, f.size.height);
    if (plate.layer.cornerRadius != radius) plate.layer.cornerRadius = radius;
    UIColor *acc = CLDTheme.shared.accentBright;
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [acc getRed:&r green:&g blue:&b alpha:&a];
    UIColor *base = dark ? [UIColor colorWithRed:0.12 + r * 0.06 green:0.12 + g * 0.06 blue:0.14 + b * 0.06 alpha:0.9]
                                 : [UIColor colorWithRed:0.93 + r * 0.03 green:0.93 + g * 0.03 blue:0.95 + b * 0.03 alpha:1];
    UIColor *fill = CLDApplyGlassBackdrop(plate, plate.bounds, radius,
                              [base colorWithAlphaComponent:.19]) ? UIColor.clearColor : base;
    if (![plate.backgroundColor isEqual:fill]) plate.backgroundColor = fill;
    plate.hidden = NO;
}

static void CLDLookApply(id comp) {
    if (!NSThread.isMainThread) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    @try {
        CLDApplySide(comp);
        UIView *header = CLDCompView(comp);
        if (!header) return;
        CLDHeaderParts *p = objc_getAssociatedObject(header, kPartsKey);
        if (!p) { p = [CLDHeaderParts new]; objc_setAssociatedObject(header, kPartsKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        p.comp = comp;
        BOOL hub = CLDProfileDarkHub(header);
        if (hub && [CLDProfilePageUID(header) isEqualToString:CLDRegistry.shared.currentUID]) gProfilePreviewHeader = header;
        if (hub || p.counters.count) CLDProfileStats(header, p, hub);
        CLDBioPlate(comp, header);
        UIView *cta = CLDCompView(CLDSafeKV(comp, @"ctaComponent"));
        UIView *box = CLDSafeKV(CLDSafeKV(comp, @"ctaComponent"), @"containerView");
        if ([box isKindOfClass:UIView.class]) cta = box;
        if (p.cta != cta) CLDProfileReconcileCorners(p.cta, nil);
        p.cta = cta;
        if (cta) CLDStyleButtons(cta);
    } @catch (__unused NSException *e) {}
    @finally { [CATransaction commit]; }
}

%group Look
%hook TTKProfileHeaderViewComponent
- (void)updateUI {
    %orig;
    UIView *header = CLDCompView(self);
    if (!header) return;
    CLDHeaderParts *parts = objc_getAssociatedObject(header, kPartsKey);
    if (!parts) {
        parts = [CLDHeaderParts new];
        objc_setAssociatedObject(header, kPartsKey, parts, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    parts.comp = self;
    [header setNeedsLayout];
}
%end

%hook TTKProfileHeaderView
- (void)didMoveToWindow {
    %orig;
    UIView *header = (UIView *)self;
    if (header.window) { [header setNeedsLayout]; return; }
    CLDHeaderParts *parts = objc_getAssociatedObject(header, kPartsKey);
    CLDProfileReconcileCorners(header, nil);
    CLDProfileReconcileCorners(parts.cta, nil);
    if (parts.counters.count) CLDProfileStats(header, parts, NO);
}
- (void)layoutSubviews {
    %orig;
    CLDHeaderParts *p = objc_getAssociatedObject(self, kPartsKey);
    if (p.comp && ((UIView *)self).window) CLDLookApply(p.comp);
}
%end

%hook TTKProfileCTAComponent
- (void)p_relayoutItems {
    %orig;
    @try {
        UIView *box = CLDSafeKV(self, @"containerView");
        if ([box isKindOfClass:UIView.class]) CLDStyleButtons(box);
    } @catch (__unused NSException *e) {}
}
%end
%end

#pragma mark - the grid under the header (always on)

static const void *kGridFixKey = &kGridFixKey;

static UIView *CLDFindClass(UIView *root, NSString *name, int depth) {
    Class c = NSClassFromString(name);
    if (!c) return nil;
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:root];
    for (int d = 0; d < depth && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) { if ([v isKindOfClass:c]) return v; [next addObjectsFromArray:v.subviews]; }
        level = next;
    }
    return nil;
}

static UIScrollView *CLDTabScroll(UIViewController *tab) {
    if (!tab.isViewLoaded) return nil;
    UIScrollView *best = nil;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:tab.view];
    for (int n = 0; q.count && n < 120; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden) continue;
        if ([v isKindOfClass:UICollectionView.class] && v.bounds.size.height >= 300) {
            if (!best || v.bounds.size.height > best.bounds.size.height) best = (UIScrollView *)v;
            continue;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return best;
}

static void CLDGridGuard(UIViewController *vc) {
    if (!vc.isViewLoaded || !vc.view.window) return;
    UIView *container = CLDFindClass(vc.view, @"TTKProfileHeaderTopContainerView", 9);
    if (!container || container.hidden) return;
    UIWindow *win = vc.view.window;
    if (container.bounds.size.height > win.bounds.size.height * 0.9) return;
    id tab = CLDSafeKV(container, @"currentViewController");
    if (![tab isKindOfClass:UIViewController.class]) return;
    UIScrollView *sv = CLDTabScroll(tab);
    if (!sv || !sv.window || [container isDescendantOfView:sv]) return;
    NSMutableDictionary *st = objc_getAssociatedObject(sv, kGridFixKey);
    if ([st[@"off"] boolValue]) return;
    if (sv.isDragging || sv.isDecelerating || sv.isTracking) return;
    CGFloat top = -sv.adjustedContentInset.top;
    if (fabs(sv.contentOffset.y - top) > 1) return;
    CGFloat headerBottom = CGRectGetMaxY([container convertRect:container.bounds toView:nil]);
    CGFloat contentTop = [sv convertPoint:CGPointZero toView:nil].y;
    CGFloat diff = headerBottom - contentTop;
    if (!st) { st = [NSMutableDictionary dictionary]; objc_setAssociatedObject(sv, kGridFixKey, st, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    CGFloat added = [st[@"added"] doubleValue];
    NSInteger tries = [st[@"tries"] integerValue];
    if (st[@"before"] && diff > 12 && diff >= [st[@"before"] doubleValue] - 2) {
        UIEdgeInsets in = sv.contentInset; in.top -= added; sv.contentInset = in;
        sv.contentOffset = CGPointMake(sv.contentOffset.x, -sv.adjustedContentInset.top);
        st[@"off"] = @YES; st[@"added"] = @0;
        CLDLog(@"profile grid: raising the inset did not help (%.0f pt), taken back", diff);
        return;
    }
    [st removeObjectForKey:@"before"];
    if (diff <= 12 || diff > 420 || tries >= 4) return;
    UIEdgeInsets in = sv.contentInset;
    in.top += diff;
    sv.contentInset = in;
    sv.contentOffset = CGPointMake(sv.contentOffset.x, -sv.adjustedContentInset.top);
    st[@"added"] = @(added + diff);
    st[@"tries"] = @(tries + 1);
    st[@"before"] = @(diff);
    CLDLog(@"profile grid: the first row was %.0f pt under the header, inset raised", diff);
}

static void CLDGridGuardSoon(UIViewController *vc) {
    __weak UIViewController *w = vc;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        @try { if (w) CLDGridGuard(w); } @catch (__unused NSException *e) {}
    });
}

%group Grid
%hook TTKProfileHomeViewController
- (void)viewDidLayoutSubviews { %orig; CLDGridGuardSoon((UIViewController *)self); }
%end
%hook TTKProfileOtherViewController
- (void)viewDidLayoutSubviews { %orig; CLDGridGuardSoon((UIViewController *)self); }
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    if (NSClassFromString(@"TTKProfileHeaderViewComponent") && NSClassFromString(@"TTKProfileHeaderView") && NSClassFromString(@"TTKProfileCTAComponent")) {
        BOOL ok = class_getInstanceMethod(NSClassFromString(@"TTKProfileHeaderViewComponent"), @selector(updateUI))
               && class_getInstanceMethod(NSClassFromString(@"TTKProfileCTAComponent"), NSSelectorFromString(@"p_relayoutItems"));
        if (ok) %init(Look);
    }
    if (NSClassFromString(@"TTKProfileHomeViewController") && NSClassFromString(@"TTKProfileOtherViewController")) %init(Grid);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
