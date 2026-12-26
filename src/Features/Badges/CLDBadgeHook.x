// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#include <malloc/malloc.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDRegistry.h"
#import "CLDBadgeView.h"
#import "CLDNoxStyle.h"
#import "CLDTheme.h"
#import "CLDAvatarHook.h"
#import "CLDLoc.h"

static const void *kStyleKey = &kStyleKey;
static const void *kBadgeKey = &kBadgeKey;
static const void *kOrigColorKey = &kOrigColorKey;
static const void *kTimeKey = &kTimeKey;
static const void *kScanKey = &kScanKey;
static const void *kHandledKey = &kHandledKey;
static const void *kNickStyleKey = &kNickStyleKey;
static const void *kNickSizeKey = &kNickSizeKey;
static const void *kNickTextKey = &kNickTextKey;
static const void *kNameUIDKey = &kNameUIDKey;
static const void *kAuthorNickKey = &kAuthorNickKey;
static const CGFloat kBadgeH = 20.0;
static const CGFloat kBadgeGap = 5.0;

static id CLDValue(id obj, NSString *key) {
    if (!obj) return nil;
    return CLDSafeKV(obj, key);
}

static CLDUserStyle *CLDStyleFor(id user) {
    if (!user || ![CLDSettings.shared boolForKey:@"feature.badges"]) return nil;
    return [CLDRegistry.shared styleForUser:user];
}

static const void *kOurColorKey = &kOurColorKey;
static UIColor *CLDMarkOurs(UIColor *c) {
    if (c) objc_setAssociatedObject(c, kOurColorKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return c;
}
static BOOL CLDIsOurs(UIColor *c) {
    if (![c isKindOfClass:UIColor.class]) return NO;
    return objc_getAssociatedObject(c, kOurColorKey) || CGColorGetPattern(c.CGColor) != NULL;
}

static NSMutableDictionary<NSString *, UIColor *> *gOrigByKind;
static NSString *CLDKindOf(UIView *l) {
    return [NSString stringWithFormat:@"%@/%@/%@", NSStringFromClass(l.class), NSStringFromClass(l.superview.class),
            NSStringFromClass(l.superview.superview.class)];
}
static void CLDNoteOrig(UIView *l, UIColor *c) {
    if (!c || CLDIsOurs(c)) return;
    if (!gOrigByKind) gOrigByKind = [NSMutableDictionary dictionary];
    gOrigByKind[CLDKindOf(l)] = c;
}

static NSString *CLDLoose(NSString *s);
static BOOL CLDSameName(NSString *a, NSString *b) {
    if (![a isKindOfClass:NSString.class] || ![b isKindOfClass:NSString.class]) return NO;
    if ([a isEqualToString:b]) return YES;
    NSString *x = CLDLoose(a), *y = CLDLoose(b);
    if (!x.length || !y.length) return NO;
    if (x.length > y.length) { NSString *t = x; x = y; y = t; }
    return [y hasPrefix:x] && y.length - x.length <= 2;
}

static uint32_t CLDRich(uint32_t c) { return c & 0xFFFFFF; }
__attribute__((unused)) static uint32_t CLDRicher(uint32_t c) {
    CGFloat r = ((c >> 16) & 0xFF) / 255.0, g = ((c >> 8) & 0xFF) / 255.0, b = (c & 0xFF) / 255.0;
    CGFloat mx = MAX(r, MAX(g, b)), mn = MIN(r, MIN(g, b)), d = mx - mn;
    if (mx <= 0 || d < 0.04) return c & 0xFFFFFF;
    CGFloat s = d / mx, h;
    if (mx == r) h = fmod((g - b) / d, 6.0);
    else if (mx == g) h = (b - r) / d + 2.0;
    else h = (r - g) / d + 4.0;
    if (h < 0) h += 6.0;
    s = MIN(1.0, s * 1.28 + 0.04);
    CGFloat v = MIN(1.0, mx * 1.03), C = v * s, X = C * (1 - fabs(fmod(h, 2.0) - 1)), m = v - C, R = 0, G = 0, B = 0;
    switch ((int)floor(h) % 6) {
        case 0: R = C; G = X; break;
        case 1: R = X; G = C; break;
        case 2: G = C; B = X; break;
        case 3: G = X; B = C; break;
        case 4: R = X; B = C; break;
        default: R = C; B = X; break;
    }
    return ((uint32_t)lround((R + m) * 255) << 16) | ((uint32_t)lround((G + m) * 255) << 8) | (uint32_t)lround((B + m) * 255);
}
static UIColor *CLDGradientColor(CGSize size, uint32_t c1, uint32_t c2) {
    if (size.width < 2 || size.height < 2) return nil;
    static NSCache<NSString *, UIColor *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 96; });
    size = CGSizeMake(ceil(size.width), ceil(size.height));
    NSString *key = [NSString stringWithFormat:@"%.0fx%.0f|%x|%x", size.width, size.height, c1, c2];
    UIColor *hit = [cache objectForKey:key];
    if (hit) return hit;
    CGFloat textW = size.width;
    c1 = CLDRich(c1); c2 = CLDRich(c2);
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size.width + 600, size.height)];
    UIImage *img = [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGFloat comps[8] = { ((c1 >> 16) & 0xFF) / 255.0, ((c1 >> 8) & 0xFF) / 255.0, (c1 & 0xFF) / 255.0, 1,
                             ((c2 >> 16) & 0xFF) / 255.0, ((c2 >> 8) & 0xFF) / 255.0, (c2 & 0xFF) / 255.0, 1 };
        CGContextRef cx = ctx.CGContext;
        if (c1 == c2) {
            CGFloat locs[2] = {0.0, 1.0};
            CGGradientRef g = CGGradientCreateWithColorComponents(sp, comps, locs, 2);
            CGContextDrawLinearGradient(cx, g, CGPointMake(0, 0), CGPointMake(textW, 0), kCGGradientDrawsAfterEndLocation);
            CGGradientRelease(g);
        } else {
            CGFloat m[3];
            for (int i = 0; i < 3; i++) m[i] = MIN(1.0, (comps[i] + comps[4 + i]) / 2.0 * 0.6 + 0.4);
            CGFloat c5[16] = { comps[0], comps[1], comps[2], 1,   m[0], m[1], m[2], 1,
                               comps[4], comps[5], comps[6], 1,   comps[4] * 0.85, comps[5] * 0.85, comps[6] * 0.85, 1 };
            CGFloat locs[4] = {0.0, 0.42, 0.72, 1.0};
            CGGradientRef g = CGGradientCreateWithColorComponents(sp, c5, locs, 4);
            CGFloat h = size.height;
            CGContextDrawLinearGradient(cx, g, CGPointMake(0, -h * 0.4), CGPointMake(textW, h * 1.4),
                                        kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
            CGGradientRelease(g);
        }
        CGColorSpaceRelease(sp);
    }];
    UIColor *c = CLDMarkOurs([UIColor colorWithPatternImage:img]);
    [cache setObject:c forKey:key];
    return c;
}

static BOOL gOurColor;
static int gLabelHookDepth;
#define CLD_LABEL_HOOK_BEGIN if (gLabelHookDepth || gOurColor) return; gLabelHookDepth++;
#define CLD_LABEL_HOOK_END gLabelHookDepth--;

static void CLDSetTextColor(UIView *label, UIColor *c) {
    if (!c) return;
    gOurColor = YES;
    UIButton *btn = [label.superview isKindOfClass:UIButton.class] ? (UIButton *)label.superview : nil;
    if (btn && btn.titleLabel == (id)label) [btn setTitleColor:c forState:UIControlStateNormal];
    else {
        NSAttributedString *at = nil;
        @try { at = [label respondsToSelector:@selector(attributedText)] ? [(id)label attributedText] : nil; } @catch (__unused NSException *e) {}
        NSRange whole = NSMakeRange(0, 0);
        id have = [at isKindOfClass:NSAttributedString.class] && at.length ? [at attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:&whole] : nil;
        if (have && [have isEqual:c] && whole.length == at.length) { gOurColor = NO; return; }
        if ([at isKindOfClass:NSAttributedString.class] && at.length && [label respondsToSelector:@selector(setAttributedText:)]) {
            NSMutableAttributedString *m = [at mutableCopy];
            [m addAttribute:NSForegroundColorAttributeName value:c range:NSMakeRange(0, m.length)];
            @try { [(id)label setAttributedText:m]; } @catch (__unused NSException *e) {}
        } else if ([label respondsToSelector:@selector(setTextColor:)]) [(id)label setTextColor:c];
    }
    gOurColor = NO;
}

static NSString *CLDTextOf(UIView *v) {
    if (![v respondsToSelector:@selector(text)] || ![v respondsToSelector:@selector(setTextColor:)]) return nil;
    id t = nil;
    @try { t = [(id)v text]; } @catch (__unused NSException *e) {}
    if ([t isKindOfClass:NSAttributedString.class]) t = [(NSAttributedString *)t string];
    return [t isKindOfClass:NSString.class] ? t : nil;
}

static const void *kGlowSavedKey = &kGlowSavedKey;
static void CLDNickGlow(UIView *label, CLDUserStyle *style) {
    CALayer *l = label.layer;
    BOOL want = style.hasNickColor && style.nickGradient;
    NSArray *saved = objc_getAssociatedObject(label, kGlowSavedKey);
    if (!want) {
        if (saved) {
            l.shadowColor = saved[0] == NSNull.null ? NULL : (__bridge CGColorRef)saved[0];
            l.shadowOpacity = [saved[1] floatValue]; l.shadowRadius = [saved[2] doubleValue];
            l.shadowOffset = [saved[3] CGSizeValue]; l.shouldRasterize = [saved[4] boolValue];
            objc_setAssociatedObject(label, kGlowSavedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    if (!saved)
        objc_setAssociatedObject(label, kGlowSavedKey, @[l.shadowColor ? (__bridge id)l.shadowColor : (id)NSNull.null, @(l.shadowOpacity),
                                                         @(l.shadowRadius), [NSValue valueWithCGSize:l.shadowOffset], @(l.shouldRasterize)],
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    uint32_t c = style.nickHex;
    CGFloat comp[4] = { ((c >> 16) & 0xFF) / 255.0, ((c >> 8) & 0xFF) / 255.0, (c & 0xFF) / 255.0, 1 };
    CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
    CGColorRef glow = CGColorCreate(sp, comp);
    CGColorSpaceRelease(sp);
    l.shadowColor = glow;
    CGColorRelease(glow);
    l.shadowOpacity = 0.55;
    l.shadowRadius = MAX(2.5, MIN(5.0, label.bounds.size.height * 0.18));
    l.shadowOffset = CGSizeZero;
    l.masksToBounds = NO;
    l.shouldRasterize = YES;
    l.rasterizationScale = UIScreen.mainScreen.scale;
}

void CLDNickSheen(UIView *label, BOOL want, NSArray<NSNumber *> *stops, NSString *effect);
void CLDNickParticles(UIView *label, BOOL want, NSArray<NSNumber *> *stops);
static void CLDApplyNickTo(UIView *label, CLDUserStyle *style) {
    if (![label isKindOfClass:UIView.class] || ![label respondsToSelector:@selector(setTextColor:)]) return;
    @try { CLDNickGlow(label, style); } @catch (__unused NSException *e) {}
    NSArray<NSNumber *> *flow = CLDNoxStops(style.noxEffect) ?: @[@(CLDRich(style.nickHex)), @(CLDRich(style.nickHex2))];
    @try { CLDNickSheen(label, style.hasNickColor && style.nickGradient, flow, style.noxEffect); } @catch (__unused NSException *e) {}
    @try { CLDNickParticles(label, style.hasNickColor && style.nickGradient, flow); } @catch (__unused NSException *e) {}
    UIColor *orig = objc_getAssociatedObject(label, kOrigColorKey);
    objc_setAssociatedObject(label, kNickStyleKey, style.hasNickColor ? style : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(label, kNickSizeKey, [NSValue valueWithCGSize:label.bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(label, kNickTextKey, style.hasNickColor ? CLDTextOf(label) : nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    UIColor *cur = [label respondsToSelector:@selector(textColor)] ? [(id)label textColor] : nil;
    if (CLDIsOurs(orig)) orig = nil;
    if (!style.hasNickColor) {
        UIColor *back = orig ?: (CLDIsOurs(cur) ? gOrigByKind[CLDKindOf(label)] : nil);
        if (CLDIsOurs(cur) && !back) back = UIColor.labelColor;
        if (back) CLDSetTextColor(label, back);
        objc_setAssociatedObject(label, kOrigColorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!orig && [cur isKindOfClass:UIColor.class] && !CLDIsOurs(cur)) {
        objc_setAssociatedObject(label, kOrigColorKey, cur, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDNoteOrig(label, cur);
    }
    UIColor *color = nil;
    if (style.nickGradient) {
        CGSize text = [label sizeThatFits:CGSizeMake(CGFLOAT_MAX, label.bounds.size.height)];
        CGSize sz = CGSizeMake(MIN(MAX(text.width, 2), MAX(label.bounds.size.width, 2)), MAX(label.bounds.size.height, 2));
        color = CLDGradientColor(sz, style.nickHex, style.nickHex2);
    }
    if (!color) color = CLDGradientColor(CGSizeMake(4, 4), style.nickHex, style.nickHex);
    if (!color) color = CLDMarkOurs([CLDTheme colorFromHex:style.nickHex]);
    CLDSetTextColor(label, color);
}

static CGFloat CLDTextMaxX(UIView *label, UIView *host) {
    CGRect b = label.bounds;
    CGFloat w = MIN(b.size.width, [label sizeThatFits:CGSizeMake(CGFLOAT_MAX, b.size.height)].width);
    if (w <= 0) w = b.size.width;
    NSTextAlignment al = [label respondsToSelector:@selector(textAlignment)] ? [(id)label textAlignment] : NSTextAlignmentLeft;
    CGFloat x0 = al == NSTextAlignmentRight ? b.size.width - w
               : al == NSTextAlignmentCenter ? (b.size.width - w) / 2.0 : 0;
    return [label convertPoint:CGPointMake(x0 + w, 0) toView:host].x;
}

static UILabel *CLDInnerLabel(id v) {
    if ([v isKindOfClass:UILabel.class]) return v;
    id n = CLDValue(v, @"nameLabel");
    return [n isKindOfClass:UILabel.class] ? n : nil;
}

static CGFloat CLDNameEnd(id nameView, UIView *host) {
    UILabel *l = CLDInnerLabel(nameView);
    CGFloat x = l ? CLDTextMaxX(l, host) : 0;
    UIView *icon = [nameView isKindOfClass:UILabel.class] ? nil : CLDValue(nameView, @"iconImageView");
    if ([icon isKindOfClass:UIView.class] && icon.superview && !icon.hidden && icon.alpha > 0.01)
        x = MAX(x, CGRectGetMaxX([icon convertRect:icon.bounds toView:host]));
    return x;
}

static CGFloat CLDBadgeHeightFor(UIView *label) {
    UIFont *f = [label respondsToSelector:@selector(font)] ? [(id)label font] : nil;
    if (![f isKindOfClass:UIFont.class]) return kBadgeH;
    return round(MIN(22, MAX(14, f.lineHeight * 0.95)));
}

static CGFloat CLDPlaceBadgesIn(id owner, UIView *host, CGFloat x, CGFloat midY, CGFloat maxX, CLDUserStyle *style, UIView *label) {
    CLDBadgeView *row = objc_getAssociatedObject(owner, kBadgeKey);
    NSArray<CLDBadgeDef *> *defs = style.badges;
    if (!defs.count || ![host isKindOfClass:UIView.class] || midY <= 0 || x <= 0) { row.hidden = YES; return x; }
    if (!row) {
        row = [[CLDBadgeView alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(owner, kBadgeKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (row.superview != host) [host addSubview:row];
    [row applyBadges:defs];
    CGFloat h = CLDBadgeHeightFor(label);
    CGFloat room = MIN(maxX, host.bounds.size.width - 4) - (x + kBadgeGap);
    CGFloat w = [row widthForHeight:h maxWidth:room];
    if (w <= 0) { row.hidden = YES; return x; }
    row.frame = CGRectMake(x + kBadgeGap, round(midY - h / 2.0), w, h);
    [host bringSubviewToFront:row];
    row.hidden = NO;
    return CGRectGetMaxX(row.frame);
}

static CGFloat CLDPlaceBadges(id owner, UIView *host, CGFloat x, CGFloat midY, CLDUserStyle *style, UIView *label) {
    return CLDPlaceBadgesIn(owner, host, x, midY, CGFLOAT_MAX, style, label);
}

static void CLDRoomEndIn(UIView *host, UIView *v, UIView *skip, CGFloat x, CGFloat midY, CGFloat half, int depth, CGFloat *end) {
    for (UIView *s in v.subviews) {
        if (s == skip || s.hidden || s.alpha < 0.01 || [s isKindOfClass:CLDBadgeView.class]) continue;
        CGRect f = [v convertRect:s.frame toView:host];
        if (fabs(CGRectGetMidY(f) - midY) > half + f.size.height / 2.0) continue;
        BOOL holdsName = skip && [skip isDescendantOfView:s];
        if (!holdsName && CGRectGetMinX(f) >= x + 1) { *end = MIN(*end, CGRectGetMinX(f) - 4); continue; }
        if (depth > 0 && s.subviews.count && (holdsName || CGRectGetMaxX(f) > x + 1))
            CLDRoomEndIn(host, s, skip, x, midY, half, depth - 1, end);
    }
}
static CGFloat CLDRoomEnd(UIView *host, UIView *skip, CGFloat x, CGFloat midY, CGFloat half) {
    CGFloat end = host.bounds.size.width;
    CLDRoomEndIn(host, host, skip, x, midY, half, 4, &end);
    return end;
}

static UIView *CLDRoomyHost(UIView *label, CGFloat need) {
    UIView *host = label.superview;
    for (int up = 0; host && up < 4; up++) {
        if (host.bounds.size.width - CLDTextMaxX(label, host) >= need || !host.superview) return host;
        host = host.superview;
    }
    return host ?: label.superview;
}

static void CLDHideBadges(id owner) {
    CLDBadgeView *row = objc_getAssociatedObject(owner, kBadgeKey);
    row.hidden = YES;
}

#pragma mark - Comments

static const void *kRowStyleKey = &kRowStyleKey;

@interface CLDRowStyle : NSObject
@property (nonatomic, strong) CLDUserStyle *style;
@end
@implementation CLDRowStyle @end

static void CLDRowCollect(UIView *v, UIView *row, CGFloat midY, CGFloat half, int depth, NSMutableArray<NSValue *> *out, NSMutableArray<UIView *> *views) {
    for (UIView *s in v.subviews) {
        if (s.hidden || s.alpha < 0.01 || [s isKindOfClass:CLDBadgeView.class]) continue;
        CGRect f = [s convertRect:s.bounds toView:row];
        if (f.size.width < 1 || CGRectGetMinX(f) > row.bounds.size.width * 0.7) continue;
        if (fabs(CGRectGetMidY(f) - midY) > half + f.size.height / 2.0) continue;
        CGFloat end = -1;
        if (CLDTextOf(s).length) {
            if (fabs(CGRectGetMidY(f) - midY) <= half) end = CLDTextMaxX(s, row);
            if (end >= 0) { [out addObject:[NSValue valueWithCGPoint:CGPointMake(CGRectGetMinX(f), end)]]; [views addObject:s]; }
            continue;
        }
        if ([NSStringFromClass(s.class) containsString:@"TagLabel"]) {
            if (fabs(CGRectGetMidY(f) - midY) <= half + 4) end = CGRectGetMaxX(f);
        } else if ([s isKindOfClass:UIImageView.class] && s.subviews.count == 0) {
            if (fabs(CGRectGetMidY(f) - midY) <= half && f.size.width < 40) end = CGRectGetMaxX(f);
        } else {
            CGColorRef bg = s.layer.backgroundColor;
            if (s.subviews.count == 0 && f.size.width < 160 && f.size.height <= half * 2 + 12 &&
                ((bg && CGColorGetAlpha(bg) > 0.01) || s.layer.contents || s.layer.sublayers.count)) {
                if (fabs(CGRectGetMidY(f) - midY) <= half + 4) end = CGRectGetMaxX(f);
            } else {
                if (depth > 0) CLDRowCollect(s, row, midY, half, depth - 1, out, views);
                continue;
            }
        }
        if (end >= 0) { [out addObject:[NSValue valueWithCGPoint:CGPointMake(CGRectGetMinX(f), end)]]; [views addObject:s]; }
    }
}

static void CLDRowScanGap(UIView *v, UIView *row, CGFloat midY, CGFloat half, int depth, CGFloat *x, CGFloat maxGap) {
    NSMutableArray<NSValue *> *items = [NSMutableArray array];
    CLDRowCollect(v, row, midY, half, depth, items, nil);
    [items sortUsingComparator:^NSComparisonResult(NSValue *a, NSValue *b) {
        CGFloat ax = a.CGPointValue.x, bx = b.CGPointValue.x;
        return ax < bx ? NSOrderedAscending : ax > bx ? NSOrderedDescending : NSOrderedSame;
    }];
    for (NSValue *it in items) {
        CGPoint p = it.CGPointValue;
        if (maxGap < CGFLOAT_MAX && p.x > *x + maxGap) break;
        *x = MAX(*x, p.y);
    }
}

static void CLDRowScan(UIView *v, UIView *row, CGFloat midY, CGFloat half, int depth, CGFloat *x) {
    CLDRowScanGap(v, row, midY, half, depth, x, CGFLOAT_MAX);
}

static CGFloat CLDLineMidY(UIView *v, UIView *host) {
    CGRect f = [v convertRect:v.bounds toView:host];
    UIFont *font = [v respondsToSelector:@selector(font)] ? [(id)v font] : nil;
    if (![v isKindOfClass:UILabel.class] || ![font isKindOfClass:UIFont.class]) return CGRectGetMidY(f);
    CGFloat th = MIN(f.size.height, [v sizeThatFits:CGSizeMake(MAX(v.bounds.size.width, 1), CGFLOAT_MAX)].height);
    if (th <= font.lineHeight * 1.4) return CGRectGetMidY(f);
    return CGRectGetMidY(f) - th / 2.0 + font.lineHeight / 2.0;
}

static UIView *CLDRowAnchor(UIView *row, UILabel *label) {
    if (label && !label.hidden && label.alpha > 0.01 && label.window && label.bounds.size.width >= 1 && CLDTextOf(label).length)
        return label;
    UIView *best = nil;
    CGRect bestF = CGRectNull;
    NSMutableArray<UIView *> *level = [row.subviews mutableCopy];
    for (int d = 0; d < 5 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) {
            if (v.hidden || v.alpha < 0.01 || [v isKindOfClass:CLDBadgeView.class]) continue;
            CGRect f = [v convertRect:v.bounds toView:row];
            if (f.size.width >= 1 && f.size.height >= 1 && CLDTextOf(v).length &&
                (!best || CGRectGetMinY(f) < CGRectGetMinY(bestF) - 1 ||
                 (fabs(CGRectGetMinY(f) - CGRectGetMinY(bestF)) <= 1 && CGRectGetMinX(f) < CGRectGetMinX(bestF)))) {
                best = v; bestF = f;
                continue;
            }
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
    return best;
}

static CGFloat CLDRowEnd(UIView *row, id nameView, UIView *label) {
    CGRect lf = [label convertRect:label.bounds toView:row];
    CGFloat x = label == (id)CLDInnerLabel(nameView) ? CLDNameEnd(nameView, row) : CLDTextMaxX(label, row);
    CGFloat midY = CLDLineMidY(label, row), half = MAX(MIN(lf.size.height / 2.0, 12.0), 6.0);
    CLDRowScan(row, row, midY, half, 4, &x);
    static Class itemCls;
    if (!itemCls) itemCls = NSClassFromString(@"_TtC17TikTokCommentImpl18TTKCommentItemView");
    UIView *item = row.superview;
    for (int up = 0; item && up < 4 && !(itemCls && [item isKindOfClass:itemCls]); up++) item = item.superview;
    if (item && itemCls && [item isKindOfClass:itemCls]) CLDRowScan(item, row, midY, half, 5, &x);
    return x;
}

static const void *kSettleKey = &kSettleKey;
static const void *kLabelRowKey = &kLabelRowKey;

@interface CLDWeakBox : NSObject
@property (nonatomic, weak) id obj;
@end
@implementation CLDWeakBox @end

static void CLDPlaceRowBadgesNow(UIView *row);

static void CLDPlaceRowBadges(UIView *row) {
    CLDPlaceRowBadgesNow(row);
    if (objc_getAssociatedObject(row, kSettleKey)) return;
    objc_setAssociatedObject(row, kSettleKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *wr = row;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *r = wr;
        if (!r) return;
        objc_setAssociatedObject(r, kSettleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        @try { CLDPlaceRowBadgesNow(r); } @catch (__unused NSException *e) {}
    });
}

static const void *kShiftedKey = &kShiftedKey;

static void CLDUnshiftRow(UIView *row) {
    NSHashTable *t = objc_getAssociatedObject(row, kShiftedKey);
    for (UIView *v in t.allObjects) if (!CGAffineTransformIsIdentity(v.transform)) v.transform = CGAffineTransformIdentity;
    [t removeAllObjects];
}

static BOOL CLDIsTagText(UIView *v) {
    if ([NSStringFromClass(v.class) containsString:@"TagLabel"]) return YES;
    NSString *t = [CLDTextOf(v) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    return [t hasPrefix:@"·"] || [t hasPrefix:@"•"];
}

static BOOL CLDPlaceReplyBadges(UIView *row, UIView *anchor, CGFloat nameEnd, CGFloat midY, CGFloat half, CLDUserStyle *style) {
    NSMutableArray<NSValue *> *pts = [NSMutableArray array];
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    CLDRowCollect(row, row, midY, half, 4, pts, views);
    NSMutableArray<NSNumber *> *order = [NSMutableArray array];
    for (NSUInteger i = 0; i < pts.count && i < views.count; i++) {
        UIView *v = views[i];
        if (pts[i].CGPointValue.x >= nameEnd - 2 && v != anchor && ![v isDescendantOfView:anchor] && ![anchor isDescendantOfView:v])
            [order addObject:@(i)];
    }
    [order sortUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
        CGFloat ax = pts[a.unsignedIntegerValue].CGPointValue.x, bx = pts[b.unsignedIntegerValue].CGPointValue.x;
        return ax < bx ? NSOrderedAscending : ax > bx ? NSOrderedDescending : NSOrderedSame;
    }];
    NSInteger tail = -1;
    for (NSUInteger k = 0; k < order.count; k++) {
        UIView *v = views[order[k].unsignedIntegerValue];
        if (CLDTextOf(v).length && !CLDIsTagText(v)) { tail = (NSInteger)k; break; }
    }
    if (tail < 0) return NO;
    UIView *target = views[order[(NSUInteger)tail].unsignedIntegerValue];
    if (tail > 0) {
        UIView *prev = views[order[(NSUInteger)tail - 1].unsignedIntegerValue];
        if (!CLDTextOf(prev).length && !CLDIsTagText(prev)) tail--;
    }
    CGFloat headEnd = nameEnd;
    for (NSInteger k = 0; k < tail; k++) headEnd = MAX(headEnd, pts[order[(NSUInteger)k].unsignedIntegerValue].CGPointValue.y);
    CGFloat tailStart = pts[order[(NSUInteger)tail].unsignedIntegerValue].CGPointValue.x, tailEnd = tailStart;
    for (NSUInteger k = (NSUInteger)tail; k < order.count; k++) tailEnd = MAX(tailEnd, pts[order[k].unsignedIntegerValue].CGPointValue.y);
    CGFloat limit = row.bounds.size.width - 8;
    CGFloat room = MAX(0, tailStart - headEnd) + MAX(0, limit - tailEnd);
    CGFloat oneChip = CLDBadgeHeightFor(anchor) + kBadgeGap + 2;
    CGFloat end = CLDPlaceBadgesIn(row, row, headEnd, midY, headEnd + MAX(room, oneChip), style, anchor);
    if (end <= headEnd) return YES;
    CGFloat shift = MAX(0, end + 5 - tailStart);
    if (shift <= 0) return YES;
    NSHashTable *t = objc_getAssociatedObject(row, kShiftedKey);
    if (!t) { t = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(row, kShiftedKey, t, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    for (NSUInteger k = (NSUInteger)tail; k < order.count; k++) {
        UIView *v = views[order[k].unsignedIntegerValue];
        v.transform = CGAffineTransformMakeTranslation(shift, 0);
        [t addObject:v];
    }
    CGFloat over = tailEnd + shift - limit;
    if (over > 0 && [target isKindOfClass:UILabel.class] && target.bounds.size.width - over > 24) {
        CGRect b = target.bounds;
        CGPoint c = target.center;
        target.bounds = CGRectMake(b.origin.x, b.origin.y, b.size.width - over, b.size.height);
        target.center = CGPointMake(c.x - over / 2.0, c.y);
        ((UILabel *)target).lineBreakMode = NSLineBreakByTruncatingTail;
    }
    return YES;
}

static void CLDPlaceRowBadgesNow(UIView *row) {
    CLDRowStyle *rs = objc_getAssociatedObject(row, kRowStyleKey);
    CLDUnshiftRow(row);
    if (!rs) return;
    id name = CLDValue(row, @"exposedUserNameLabel");
    UILabel *label = CLDInnerLabel(name);
    if (!label) { CLDHideBadges(row); return; }
    objc_setAssociatedObject(label, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDWeakBox *box = objc_getAssociatedObject(label, kLabelRowKey);
    if (box.obj != row) {
        box = [CLDWeakBox new];
        box.obj = row;
        objc_setAssociatedObject(label, kLabelRowKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CLDApplyNickTo(label, rs.style);
    UIView *anchor = CLDRowAnchor(row, label);
    if (!anchor) { CLDHideBadges(row); return; }
    CGFloat midY = CLDLineMidY(anchor, row);
    if (rs.style.badges.count) {
        CGRect lf = [anchor convertRect:anchor.bounds toView:row];
        CGFloat half = MAX(MIN(lf.size.height / 2.0, 12.0), 6.0);
        CGFloat nameEnd = anchor == (id)CLDInnerLabel(name) ? CLDNameEnd(name, row) : CLDTextMaxX(anchor, row);
        if (CLDPlaceReplyBadges(row, anchor, nameEnd, midY, half, rs.style)) return;
    }
    CLDPlaceBadgesIn(row, row, CLDRowEnd(row, name, anchor), midY, row.bounds.size.width - 8, rs.style, anchor);
}

static void CLDBadgeCommentItem(UIView *item) {
    UIView *row = CLDValue(item, @"usernameView");
    if (![row isKindOfClass:UIView.class]) return;
    id author = CLDValue(CLDValue(item, @"comment"), @"author");
    CLDUserStyle *style = nil;
    if (author) style = CLDStyleFor(author);
    else if ([CLDSettings.shared boolForKey:@"feature.badges"])
        style = [CLDRegistry.shared styleForUID:[CLDValue(CLDValue(item, @"avatarView"), @"userID") description]];
    CLDRowStyle *rs = [CLDRowStyle new];
    rs.style = style;
    objc_setAssociatedObject(row, kRowStyleKey, rs, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDPlaceRowBadges(row);
}

%hook _TtC17TikTokCommentImpl18TTKCommentItemView
- (void)layoutSubviews {
    %orig;
    @try { CLDBadgeCommentItem((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook _TtC17TikTokCommentImpl22TTKCommentUsernameView
- (void)layoutSubviews {
    %orig;
    @try { CLDPlaceRowBadges((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

static void CLDBadgeLayoutAuthorButton(UIView *button);

%hook AWEUserNameLabel
- (void)layoutSubviews {
    %orig;
    static Class rowCls, authorCls;
    if (!rowCls) rowCls = NSClassFromString(@"_TtC17TikTokCommentImpl22TTKCommentUsernameView");
    if (!authorCls) authorCls = NSClassFromString(@"AWEPlayInteractionAuthorUserNameButton");
    UIView *row = ((UIView *)self).superview;
    for (int up = 0; row && up < 3; up++, row = row.superview) {
        @try {
            if (rowCls && [row isKindOfClass:rowCls]) { CLDPlaceRowBadges(row); break; }
            if (authorCls && [row isKindOfClass:authorCls]) { CLDBadgeLayoutAuthorButton(row); break; }
        } @catch (__unused NSException *e) {}
    }
}
%end

static void CLDBadgeLayoutCell(id cell) {
    CLDUserStyle *style = CLDStyleFor(CLDValue(CLDValue(cell, @"commentModel"), @"author"));
    id name = CLDValue(cell, @"nameLabel");
    UILabel *nameLabel = CLDInnerLabel(name);
    UIView *content = CLDValue(cell, @"contentView");
    if (![content isKindOfClass:UIView.class] || !nameLabel) { CLDHideBadges(cell); return; }
    CLDApplyNickTo(nameLabel, style);
    CGRect nf = [nameLabel convertRect:nameLabel.bounds toView:content];
    CGFloat midY = CLDLineMidY(nameLabel, content), half = MAX(MIN(nf.size.height / 2.0, 12.0), 6.0);
    CGFloat x = CLDNameEnd(name, content);
    CLDRowScanGap(content, content, midY, half, 5, &x, 30);
    CGFloat room = MIN(CLDRoomEnd(content, nil, x, midY, half), content.bounds.size.width - 8);
    CLDPlaceBadgesIn(cell, content, x, midY, room, style, nameLabel);
}

static void CLDBadgeLayoutCellSettled(id cell) {
    CLDBadgeLayoutCell(cell);
    if (objc_getAssociatedObject(cell, kSettleKey)) return;
    objc_setAssociatedObject(cell, kSettleKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak id wc = cell;
    dispatch_async(dispatch_get_main_queue(), ^{
        id c = wc;
        if (!c) return;
        objc_setAssociatedObject(c, kSettleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        @try { CLDBadgeLayoutCell(c); } @catch (__unused NSException *e) {}
    });
}

%hook AWECommentPanelCell
- (void)layoutNameLabel {
    %orig;
    @try { CLDBadgeLayoutCellSettled(self); } @catch (__unused NSException *e) {}
}
- (void)layoutSubviews {
    %orig;
    @try { if (objc_getAssociatedObject(self, kBadgeKey)) CLDBadgeLayoutCellSettled(self); } @catch (__unused NSException *e) {}
}
%end

%hook AWECommentPanelSubCell
- (void)layoutNameLabel {
    %orig;
    @try { CLDBadgeLayoutCellSettled(self); } @catch (__unused NSException *e) {}
}
- (void)layoutSubviews {
    %orig;
    @try { if (objc_getAssociatedObject(self, kBadgeKey)) CLDBadgeLayoutCellSettled(self); } @catch (__unused NSException *e) {}
}
%end

#pragma mark - Account check

static id CLDGet(id o, NSString *key) {
    if (!o || ![o respondsToSelector:NSSelectorFromString(key)]) return nil;
    return CLDSafeKV(o, key);
}

static BOOL CLDIsUserModel(id o) {
    return o && [o respondsToSelector:@selector(nickname)] &&
           ([o respondsToSelector:NSSelectorFromString(@"userID")] || [o respondsToSelector:NSSelectorFromString(@"uid")]);
}

static id CLDUserIn(id o) {
    if (CLDIsUserModel(o)) return o;
    for (NSString *k in @[@"author", @"user", @"userModel", @"fromUser", @"peerUser"]) {
        id u = CLDGet(o, k);
        if (CLDIsUserModel(u)) return u;
    }
    return nil;
}

static NSString *CLDAccountUIDNear(UIView *label, NSString *text) {
    if (!text.length) return nil;
    NSMutableArray *objs = [NSMutableArray array];
    UIResponder *r = label;
    for (int up = 0; r && up < 14; up++, r = r.nextResponder) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        [objs addObject:r];
        for (NSString *k in @[@"model", @"viewModel", @"aweme", @"awemeModel", @"item", @"cellModel", @"data", @"comment", @"commentModel", @"chat", @"detailCell",
                               @"user", @"userModel", @"author", @"repostUser", @"repost", @"repostModel"]) {
            id v = CLDGet(r, k);
            if (v) [objs addObject:v];
            id inner = CLDGet(v, @"model");
            if (inner) [objs addObject:inner];
        }
    }
    for (id o in objs) {
        id u = CLDUserIn(o);
        if (!u) continue;
        for (NSString *k in @[@"nickname", @"imDisplayName"]) {
            NSString *nick = CLDGet(u, k);
            if ([nick isKindOfClass:NSString.class] && CLDSameName(nick, text)) return [CLDRegistry.shared uidFromUser:u];
        }
        NSString *bare = [text hasPrefix:@"@"] ? [text substringFromIndex:1] : text;
        for (NSString *k in @[@"uniqueID", @"uniqueId"]) {
            NSString *h = CLDGet(u, k);
            if ([h isKindOfClass:NSString.class] && h.length && [h caseInsensitiveCompare:bare] == NSOrderedSame) return [CLDRegistry.shared uidFromUser:u];
        }
    }
    return nil;
}

#pragma mark - Feed author line

static void CLDBadgeConfigureAuthor(id element) {
    UIView *button = CLDValue(element, @"authorButton");
    if (![button isKindOfClass:UIView.class]) return;
    id author = CLDValue(CLDValue(CLDValue(element, @"viewModel"), @"model"), @"author");
    objc_setAssociatedObject(button, kStyleKey, CLDStyleFor(author), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    id nick = CLDValue(author, @"nickname");
    objc_setAssociatedObject(button, kAuthorNickKey, [nick isKindOfClass:NSString.class] ? nick : nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    UILabel *time = CLDValue(element, @"timeStampLabel");
    objc_setAssociatedObject(button, kTimeKey, [time isKindOfClass:UILabel.class] ? time : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [button setNeedsLayout];
}

static void CLDBadgeLayoutAuthorButton(UIView *button) {
    CLDUserStyle *style = objc_getAssociatedObject(button, kStyleKey);
    id name = CLDValue(button, @"authorLabel");
    UILabel *label = CLDInnerLabel(name);
    UILabel *time = objc_getAssociatedObject(button, kTimeKey);
    NSString *nick = objc_getAssociatedObject(button, kAuthorNickKey), *shown = CLDTextOf(label);
    if (shown.length && (!nick || !CLDSameName(shown, nick))) {
        NSString *uid = [CLDSettings.shared boolForKey:@"feature.badges"] ? CLDAccountUIDNear(label ?: button, shown) : nil;
        style = uid ? [CLDRegistry.shared styleForUID:uid] : nil;
    }
    if (!label) style = nil;
    if (label) objc_setAssociatedObject(label, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDApplyNickTo(label, style);
    if (label.bounds.size.width < 1) style = nil;

    CGRect lf = style ? [label convertRect:label.bounds toView:button] : CGRectZero;
    CGFloat x = style ? CLDNameEnd(name, button) : 0;
    UIView *streak = CLDValue(button, @"streakBadgeView");
    if (style && [streak isKindOfClass:UIView.class] && !streak.hidden && streak.superview)
        x = MAX(x, CGRectGetMaxX([streak convertRect:streak.bounds toView:button]));
    UIView *line = button.superview ?: button;
    CGFloat lineEnd = [line convertPoint:CGPointMake(line.bounds.size.width - 70, 0) toView:button].x;
    CGFloat end = CLDPlaceBadgesIn(button, button, x, CGRectGetMidY(lf), MAX(lineEnd, x + kBadgeGap + kBadgeH), style, label);

    if (!time.superview) return;
    CGFloat shift = 0;
    CLDBadgeView *row = objc_getAssociatedObject(button, kBadgeKey);
    if (style && row && !row.hidden) {
        CGFloat badgeEnd = [button convertPoint:CGPointMake(end, 0) toView:time.superview].x;
        CGFloat timeMinX = time.center.x - time.bounds.size.width / 2.0;
        shift = MAX(0, badgeEnd + 4.0 - timeMinX);
    }
    time.transform = shift > 0 ? CGAffineTransformMakeTranslation(shift, 0) : CGAffineTransformIdentity;
}

%hook AWEIMMessageTitleView
- (void)layoutSubviews {
    %orig;
    @try {
        UILabel *l = CLDValue(self, @"titleLabel");
        if (![l isKindOfClass:UILabel.class]) return;
        id user = CLDValue(CLDValue(self, @"viewModel"), @"avatarUser");
        NSString *uid = user ? [CLDRegistry.shared uidFromUser:user] : nil;
        CLDUserStyle *style = uid && [CLDSettings.shared boolForKey:@"feature.badges"] ? [CLDRegistry.shared styleForUID:uid] : nil;
        objc_setAssociatedObject(l, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDApplyNickTo(l, style);
    } @catch (__unused NSException *e) {}
}
%end

%hook AWEPlayInteractionAuthorElement
- (void)updateWithModel:(id)model {
    %orig;
    @try { CLDBadgeConfigureAuthor(self); } @catch (__unused NSException *e) {}
}
- (void)updateAuthorLabel {
    %orig;
    @try { CLDBadgeConfigureAuthor(self); } @catch (__unused NSException *e) {}
}
%end

%hook AWEPlayInteractionAuthorUserNameButton
- (void)layoutSubviews {
    %orig;
    @try { CLDBadgeLayoutAuthorButton((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

#pragma mark - Profile header

NSDictionary *CLDSocialRec(NSString *uid);
BOOL CLDSocialRecIsBad(NSDictionary *rec);
NSMutableSet<NSString *> *CLDPlatedUIDs(void);
static CLDUserStyle *CLDStyleWithRec(CLDUserStyle *style, NSString *uid) {
    if ([CLDSettings.shared boolForKey:@"feature.m3Profile"]) return style;
    if (uid && [CLDPlatedUIDs() containsObject:uid]) return style;
    NSDictionary *rec = uid ? CLDSocialRec(uid) : nil;
    if (!rec) return style;
    BOOL bad = CLDSocialRecIsBad(rec);
    CLDBadgeDef *d = [CLDBadgeDef new];
    d.bid = bad ? @"_notrec" : @"_rec";
    d.title = bad ? CLDL(@"Не рекомендуемый") : CLDL(@"Рекомендуемый");
    NSString *reason = [rec[@"reason"] isKindOfClass:NSString.class] ? [rec[@"reason"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : @"";
    if (bad)
        d.desc = reason.length ? [NSString stringWithFormat:CLDL(@"Администрация KyoTok отметила этот аккаунт как плохой. Причина: «%@»."), reason]
                               : CLDL(@"Администрация KyoTok отметила этот аккаунт как плохой.");
    else
        d.desc = reason.length ? [NSString stringWithFormat:CLDL(@"Администрация KyoTok отметила этот аккаунт как хороший. Причина: «%@»."), reason]
                               : CLDL(@"Администрация KyoTok отметила этот аккаунт как хороший.");
    d.symbol = bad ? @"minus.circle.fill" : @"checkmark.seal.fill";
    if (bad) { d.c1 = 0xFF453A; d.c2 = 0xC81E1E; }
    else { d.c1 = 0x6F9FF4; d.c2 = 0x34D399; }
    d.grantedBy = [rec[@"byName"] isKindOfClass:NSString.class] && [rec[@"byName"] length] ? rec[@"byName"] : nil;
    double at = [rec[@"at"] respondsToSelector:@selector(doubleValue)] ? [rec[@"at"] doubleValue] : 0;
    if (at > 1e9) d.grantedAt = [NSDate dateWithTimeIntervalSince1970:at];
    CLDUserStyle *s = [CLDUserStyle new];
    s.uid = uid;
    s.badges = [(style.badges ?: @[]) arrayByAddingObject:d];
    s.badgeIDs = [(style.badgeIDs ?: @[]) arrayByAddingObject:d.bid];
    s.hasNickColor = style.hasNickColor;
    s.nickHex = style.nickHex;
    s.nickHex2 = style.nickHex2;
    s.nickGradient = style.nickGradient;
    return s;
}

static void CLDCollectHeader(UIView *root, CGFloat maxY, NSMutableArray<UIView *> *labels, UIView **avatar) {
    Class avatarCls = NSClassFromString(@"TTKProfileAvatarContainerView");
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:root];
    NSUInteger seen = 0;
    for (int d = 0; d < 40 && level.count && seen < 6000; d++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *v in level) {
            seen++;
            if (v.hidden || v.alpha < 0.01 || [v isKindOfClass:CLDBadgeView.class]) continue;
            CGRect w = [v convertRect:v.bounds toView:nil];
            if (CGRectGetMinY(w) > maxY) continue;
            if (CLDTextOf(v).length) [labels addObject:v];
            if (avatarCls && !*avatar && [v isKindOfClass:avatarCls]) *avatar = v;
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
}

static NSString *CLDLoose(NSString *s) {
    NSMutableString *out = [NSMutableString string];
    [s enumerateSubstringsInRange:NSMakeRange(0, s.length) options:NSStringEnumerationByComposedCharacterSequences
                       usingBlock:^(NSString *ch, NSRange r, NSRange er, BOOL *stop) {
        if ([ch rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet].location != NSNotFound ||
            [ch rangeOfCharacterFromSet:NSCharacterSet.symbolCharacterSet].location != NSNotFound ||
            [ch rangeOfCharacterFromSet:NSCharacterSet.punctuationCharacterSet].location != NSNotFound) [out appendString:ch];
    }];
    return out.lowercaseString;
}

// Nox names never change TikTok's text model, copy action, mentions or account handle.
// Keep a separate companion label when the source name was only one or two glyphs.
@interface CLDNoxAliasLabel : UILabel
@property(nonatomic, weak) UILabel *nativeLabel;
@property(nonatomic, copy) NSString *userID;
@end
@implementation CLDNoxAliasLabel
@end

static char kBoundAliases;
static void CLDClearNoxAliases(UIViewController *owner) {
    CLDNoxAliasLabel *label = objc_getAssociatedObject(owner, &kBoundAliases);
    if (!label) return;
    CLDApplyNickTo(label, nil);
    [label removeFromSuperview];
    objc_setAssociatedObject(owner, &kBoundAliases, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDBindAlias(UIViewController *owner, UIView *target, UIView *avatar, CLDUserStyle *style) {
    NSString *alias = style.noxDisplayName;
    if (!alias.length || !style.uid.length || ![target isKindOfClass:UILabel.class] ||
        [target isKindOfClass:CLDNoxAliasLabel.class] || !target.window) {
        CLDClearNoxAliases(owner);
        return;
    }
    UILabel *label = (UILabel *)target;
    if (!label.text.length || [label.text hasPrefix:@"@"] || [alias isEqualToString:label.text]) {
        CLDClearNoxAliases(owner);
        return;
    }
    UIView *host = target.superview;
    for (int i = 0; host && host.superview && i < 9 && host.bounds.size.width < 225; i++) host = host.superview;
    if (!host) { CLDClearNoxAliases(owner); return; }
    CGRect box = [target convertRect:target.bounds toView:host];
    CGFloat edge = host.bounds.size.width - 6;
    CGFloat start = CLDTextMaxX(target, host) + 32;
    if (avatar && avatar.window == target.window) {
        CGRect face = [avatar convertRect:avatar.bounds toView:host];
        if (CGRectGetMinX(face) > start && CGRectGetMaxY(face) > CGRectGetMinY(box) &&
            CGRectGetMinY(face) < CGRectGetMaxY(box)) edge = MIN(edge, CGRectGetMinX(face) - 13);
    }
    CGFloat available = edge - start;
    if (available < 66 || box.size.height < 8) { CLDClearNoxAliases(owner); return; }
    CLDNoxAliasLabel *aliasLabel = objc_getAssociatedObject(owner, &kBoundAliases);
    if (!aliasLabel || aliasLabel.nativeLabel != label || ![aliasLabel.userID isEqualToString:style.uid]) {
        CLDClearNoxAliases(owner);
        aliasLabel = [CLDNoxAliasLabel new];
        aliasLabel.nativeLabel = label;
        aliasLabel.userID = style.uid;
        aliasLabel.userInteractionEnabled = NO;
        aliasLabel.accessibilityLabel = CLDLocalized(@"Nox display name", @"Визуальный ник Nox", @"Nox 表示名");
        aliasLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        aliasLabel.adjustsFontSizeToFitWidth = YES;
        aliasLabel.minimumScaleFactor = 0.70;
        aliasLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        aliasLabel.textColor = UIColor.labelColor;
        objc_setAssociatedObject(aliasLabel, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(owner, &kBoundAliases, aliasLabel, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (![aliasLabel.text isEqualToString:alias]) {
        aliasLabel.text = alias;
        aliasLabel.accessibilityValue = alias;
    }
    CGFloat width = ceil([alias sizeWithAttributes:@{NSFontAttributeName:aliasLabel.font}].width) + 5;
    aliasLabel.frame = CGRectMake(round(start), round(CGRectGetMidY(box)-12), MIN(available,width), 24);
    if (aliasLabel.superview != host) [host addSubview:aliasLabel];
    CLDApplyNickTo(aliasLabel, style);
}

static __weak UIViewController *gLastProfileVC;
static void CLDBadgeProfile(UIViewController *vc) {
    // Drop stale avatar layers before the label scan throttle or a missing user can skip this pass.
    if (CLDAvatarProfileChanged(vc)) objc_setAssociatedObject(vc, kScanKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    static const void *kProfileUID = &kProfileUID;
    id model = CLDValue(vc, @"user");
    NSString *uidNow = model ? [CLDRegistry.shared uidFromUser:model] : nil;
    if (!uidNow.length || ![uidNow isEqual:objc_getAssociatedObject(vc, kProfileUID)]) {
        CLDClearNoxAliases(vc);
        CLDHideBadges(vc);
        objc_setAssociatedObject(vc, kScanKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(vc, kProfileUID, uidNow, OBJC_ASSOCIATION_COPY_NONATOMIC);
        if (!uidNow.length) return;
    }
    static const void *kBornKey = &kBornKey;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    NSNumber *born = objc_getAssociatedObject(vc, kBornKey);
    if (!born) { born = @(now); objc_setAssociatedObject(vc, kBornKey, born, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    BOOL early = now - born.doubleValue < 1.5;
    NSNumber *last = objc_getAssociatedObject(vc, kScanKey);
    if (last && now - last.doubleValue < (early ? 0.05 : 0.25)) return;
    objc_setAssociatedObject(vc, kScanKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    id user = CLDValue(vc, @"user");
    if (!user || !vc.isViewLoaded || !vc.view.window) return;
    gLastProfileVC = vc;
    [CLDRegistry.shared noteViewedUser:user];
    CLDUserStyle *style = CLDStyleFor(user);
    if (!style) {
        static const void *kNoStyleTries = &kNoStyleTries;
        NSInteger t = [objc_getAssociatedObject(vc, kNoStyleTries) integerValue];
        if (t < 15) {
            objc_setAssociatedObject(vc, kNoStyleTries, @(t + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIViewController *wvc = vc;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIViewController *s2 = wvc;
                if (!s2.view.window) return;
                objc_setAssociatedObject(s2, kScanKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                @try { CLDBadgeProfile(s2); } @catch (__unused NSException *e) {}
            });
        }
    }
    NSString *nick = CLDValue(user, @"nickname");
    NSString *handle = [CLDRegistry.shared usernameFromUser:user];

    NSMutableArray<UIView *> *labels = [NSMutableArray array];
    UIView *avatar = nil;
    CLDCollectHeader(vc.view, UIScreen.mainScreen.bounds.size.height * 0.6, labels, &avatar);
    CLDAvatarShapeHost(avatar, vc);

    NSString *nickKey = [nick isKindOfClass:NSString.class] ? CLDLoose(nick) : nil;
    NSMutableArray<UIView *> *nickLabels = [NSMutableArray array];
    UIView *handleLabel = nil;
    for (UIView *l in labels) {
        NSString *t = [CLDTextOf(l) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!t.length) continue;
        NSString *lt = CLDLoose(t);
        NSString *cut = nil;
        for (NSString *ell in @[@"…", @"..."]) if ([t hasSuffix:ell]) cut = CLDLoose([t substringToIndex:t.length - ell.length]);
        if (nickKey.length && ([lt isEqualToString:nickKey] || ([lt hasPrefix:nickKey] && lt.length - nickKey.length <= 2) ||
                               (cut.length >= MIN((NSUInteger)4, nickKey.length) && [nickKey hasPrefix:cut])))
            [nickLabels addObject:l];
        else if (handle && [t hasPrefix:@"@"] && [[CLDRegistry normalizeUsername:t] isEqualToString:handle]) handleLabel = l;
    }
    UIView *primary = nil;
    for (UIView *l in nickLabels) {
        if (!primary && [l isKindOfClass:UILabel.class] && ![l isKindOfClass:CLDNoxAliasLabel.class]) primary = l;
        objc_setAssociatedObject(l, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(l, kNameUIDKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDHideBadges(l);
        CLDApplyNickTo(l, style);
    }
    CLDBindAlias(vc, handleLabel && [uidNow isEqual:style.uid] ? primary : nil, avatar, style);
    if (style && (!handleLabel || !nickLabels.count)) {
        static const void *kRetry = &kRetry;
        NSInteger n = [objc_getAssociatedObject(vc, kRetry) integerValue];
        if (n == 12) {
            NSMutableArray *seen = [NSMutableArray array];
            for (UIView *l in labels) if (seen.count < 24) [seen addObject:[NSString stringWithFormat:@"%@'%@'", NSStringFromClass(l.class), CLDTextOf(l)]];
            CLDLog(@"profile badges: nick=%lu handle=%d (@%@ / %@) texts=%@", (unsigned long)nickLabels.count, handleLabel != nil,
                   handle, nick, [seen componentsJoinedByString:@" | "]);
            objc_setAssociatedObject(vc, kRetry, @13, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (n < 12) {
            objc_setAssociatedObject(vc, kRetry, @(n + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIViewController *wvc = vc;
            double after = n < 6 ? 0.08 : 0.5;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIViewController *s = wvc;
                if (!s) return;
                objc_setAssociatedObject(s, kScanKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                @try { CLDBadgeProfile(s); } @catch (__unused NSException *e) {}
            });
        }
    }
    if (!handleLabel) { CLDHideBadges(vc); return; }
    objc_setAssociatedObject(handleLabel, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *host = CLDRoomyHost(handleLabel, kBadgeGap + kBadgeH * 2);
    CGRect hf = [handleLabel convertRect:handleLabel.bounds toView:host];
    CLDUserStyle *row = CLDStyleWithRec(style, [CLDValue(user, @"userID") description]);
    CLDPlaceBadges(vc, host, CLDTextMaxX(handleLabel, host), CGRectGetMidY(hf), row, handleLabel);
}

%hook TTKProfileHomeViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try { CLDBadgeProfile((UIViewController *)self); } @catch (__unused NSException *e) {}
}
%end

%hook TTKProfileOtherViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try { CLDBadgeProfile((UIViewController *)self); } @catch (__unused NSException *e) {}
}
%end

#pragma mark - Any other place a styled name is shown

static BOOL CLDInMentionPicker(UIView *l) {
    int up = 0;
    for (UIView *v = l.superview; v && up < 14; v = v.superview, up++) {
        NSString *n = NSStringFromClass(v.class);
        if ([n containsString:@"Mention"] || [n containsString:@"AtUser"] || [n containsString:@"AtFriend"]) return YES;
        if ([v isKindOfClass:UIWindow.class]) break;
    }
    return NO;
}

static BOOL CLDGenericCandidate(UILabel *l) {
    if (objc_getAssociatedObject(l, kHandledKey) || l.numberOfLines > 2) return NO;
    if (CLDInMentionPicker(l)) return NO;
    int up = 0;
    for (UIView *v = l.superview; v && up < 10; v = v.superview, up++) {
        NSString *n = NSStringFromClass(v.class);
        if (([n containsString:@"Edit"] && ![n containsString:@"EditLabel"]) || [n hasPrefix:@"CLD"] || [v isKindOfClass:UITextField.class]) return NO;
    }
    return YES;
}

static BOOL CLDAnyUserNear(UIView *label) {
    UIResponder *r = label;
    for (int up = 0; r && up < 14; up++, r = r.nextResponder) {
        if (CLDUserIn(r)) return YES;
        for (NSString *k in @[@"model", @"viewModel", @"item", @"cellModel", @"data", @"comment", @"chat", @"user", @"author", @"repostUser", @"repost"]) {
            id v = CLDGet(r, k);
            if (v && (CLDUserIn(v) || CLDUserIn(CLDGet(v, @"model")))) return YES;
        }
    }
    return NO;
}
static BOOL CLDInRepostPanel(UIView *v) {
    for (int i = 0; v && i < 30; i++, v = v.superview)
        if ([NSStringFromClass(v.class) containsString:@"Repost"]) return YES;
    return NO;
}
static BOOL CLDNearIsOK(UILabel *l, NSString *text, NSString *uid) {
    NSString *near = CLDAccountUIDNear(l, text);
    if (near) return [near isEqualToString:uid];
    if (CLDAnyUserNear(l)) return NO;
    return [text hasPrefix:@"@"] || CLDInRepostPanel(l);
}

static void CLDSkipStreakIn(UIView *host, UIView *v, UIView *skip, CGFloat midY, CGFloat half, int depth, CGFloat *x) {
    for (UIView *s in v.subviews) {
        if (s == skip || s.hidden || s.alpha < 0.01 || [s isKindOfClass:CLDBadgeView.class]) continue;
        NSString *n = NSStringFromClass(s.class);
        BOOL streak = [n rangeOfString:@"Streak" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [n rangeOfString:@"Flame" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [s.accessibilityIdentifier rangeOfString:@"streak" options:NSCaseInsensitiveSearch].location != NSNotFound;
        CGRect f = [v convertRect:s.frame toView:host];
        if (streak) {
            if (fabs(CGRectGetMidY(f) - midY) <= half + f.size.height / 2.0 && CGRectGetMaxX(f) > *x && CGRectGetMinX(f) >= *x - 40)
                *x = CGRectGetMaxX(f);
            continue;
        }
        if (depth > 0 && s.subviews.count) CLDSkipStreakIn(host, s, skip, midY, half, depth - 1, x);
    }
}
static void CLDSkipStreak(UIView *host, UIView *label, CGFloat midY, CGFloat half, CGFloat *x) {
    UIView *root = host;
    for (int i = 0; i < 2 && root.superview; i++) root = root.superview;
    CLDSkipStreakIn(host, root, label, midY, half, 5, x);
}

static void CLDGenericPlace(UILabel *l) {
    NSString *uid = objc_getAssociatedObject(l, kNameUIDKey);
    CLDBadgeView *row = objc_getAssociatedObject(l, kBadgeKey);
    if (!uid || !l.superview || !l.window || objc_getAssociatedObject(l, kHandledKey)) { row.hidden = YES; return; }
    if (![[CLDRegistry.shared uidForDisplayName:CLDTextOf(l)] isEqualToString:uid] || !CLDNearIsOK(l, CLDTextOf(l), uid)) {
        objc_setAssociatedObject(l, kNameUIDKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDApplyNickTo(l, nil);
        row.hidden = YES;
        return;
    }
    CLDUserStyle *style = [CLDRegistry.shared styleForUID:uid];
    CLDApplyNickTo(l, style);
    if (!style || l.bounds.size.width < 1) { row.hidden = YES; return; }
    // A name match alone cannot vouch for a Nox identity.
    if (style.noxVerified && ![uid isEqualToString:CLDAccountUIDNear(l, CLDTextOf(l))]) {
        style.badges = [style.badges filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(CLDBadgeDef *d, __unused NSDictionary *bindings) {
            return ![d.bid isEqualToString:@"nox_verified"];
        }]];
    }
    for (UIView *v = l.superview; v; v = v.superview) {
        NSString *n = NSStringFromClass(v.class);
        if ([n containsString:@"NavigationBarTitle"] || [n containsString:@"NavBar"] || [v isKindOfClass:UINavigationBar.class]) { row.hidden = YES; return; }
        if ([v isKindOfClass:UIWindow.class]) break;
    }
    UIView *host = CLDRoomyHost(l, kBadgeGap + kBadgeH * 2);
    CGRect f = [l convertRect:l.bounds toView:host];
    CGFloat x = CLDTextMaxX(l, host), midY = CLDLineMidY(l, host), half = MAX(MIN(f.size.height / 2.0, 12.0), 6.0);
    CLDRowScanGap(l.superview, host, midY, half, 2, &x, 30);
    CLDSkipStreak(host, l, midY, half, &x);
    CGFloat room = CLDRoomEnd(host, l, x, midY, half);
    CLDPlaceBadgesIn(l, host, x, midY, room, style, l);
}

static void CLDKeepNick(UILabel *l, BOOL sizeOnly) {
    CLDUserStyle *st = objc_getAssociatedObject(l, kNickStyleKey);
    if (!st) return;
    if (CLDInMentionPicker(l)) { CLDApplyNickTo(l, nil); CLDHideBadges(l); return; }
    NSString *was = objc_getAssociatedObject(l, kNickTextKey), *now = CLDTextOf(l);
    if (!was || !CLDSameName(now, was)) { CLDApplyNickTo(l, nil); return; }
    if (![now isEqualToString:was]) objc_setAssociatedObject(l, kNickTextKey, now, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (sizeOnly) {
        NSValue *was = objc_getAssociatedObject(l, kNickSizeKey);
        if (was && CGSizeEqualToSize(was.CGSizeValue, l.bounds.size)) return;
    }
    CLDApplyNickTo(l, st);
}

static void CLDGenericNote(UILabel *l, NSString *text) {
    if ([l isKindOfClass:CLDNoxAliasLabel.class]) return;
    if (!NSThread.isMainThread || ![CLDSettings.shared boolForKey:@"feature.badges"]) return;
    NSString *uid = text.length >= 3 && text.length <= 60 ? [CLDRegistry.shared uidForDisplayName:text] : nil;
    if (uid && !CLDGenericCandidate(l)) uid = nil;
    NSString *was = objc_getAssociatedObject(l, kNameUIDKey);
    if (!uid && !was) return;
    objc_setAssociatedObject(l, kNameUIDKey, uid, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!uid) {
        if (!objc_getAssociatedObject(l, kHandledKey)) CLDApplyNickTo(l, nil);
        CLDHideBadges(l);
        return;
    }
    __weak UILabel *wl = l;
    dispatch_async(dispatch_get_main_queue(), ^{ UILabel *s = wl; if (s) CLDGenericPlace(s); });
}

static void CLDSweepNick(UILabel *l) {
    if (objc_getAssociatedObject(l, kNickStyleKey) || objc_getAssociatedObject(l, kNameUIDKey)) return;
    if (!objc_getAssociatedObject(l, kOrigColorKey) && !CLDIsOurs(l.textColor)) return;
    CLDApplyNickTo(l, nil);
}

%hook UILabel
- (void)setText:(NSString *)text {
    %orig;
    CLD_LABEL_HOOK_BEGIN
    @try {
        CLDGenericNote((UILabel *)self, text);
        CLDKeepNick((UILabel *)self, NO);
        CLDSweepNick((UILabel *)self);
    } @catch (__unused NSException *e) {}
    CLD_LABEL_HOOK_END
}
- (void)setAttributedText:(NSAttributedString *)text {
    %orig;
    CLD_LABEL_HOOK_BEGIN
    @try {
        CLDGenericNote((UILabel *)self, [text isKindOfClass:NSAttributedString.class] ? text.string : nil);
        CLDKeepNick((UILabel *)self, NO);
        CLDSweepNick((UILabel *)self);
    } @catch (__unused NSException *e) {}
    CLD_LABEL_HOOK_END
}
- (void)drawTextInRect:(CGRect)rect {
    if (NSThread.isMainThread && !gOurColor && !gLabelHookDepth &&
        (objc_getAssociatedObject(self, kNickStyleKey) || objc_getAssociatedObject(self, kNameUIDKey))) {
        gLabelHookDepth++;
        @try {
            UILabel *l = (UILabel *)self;
            NSString *now = CLDTextOf(l);
            NSString *uid = objc_getAssociatedObject(l, kNameUIDKey);
            if (uid && ![[CLDRegistry.shared uidForDisplayName:now ?: @""] isEqualToString:uid]) CLDGenericNote(l, now);
            CLDKeepNick(l, NO);
        } @catch (__unused NSException *e) {}
        gLabelHookDepth--;
    }
    %orig;
}
- (void)layoutSubviews {
    %orig;
    CLD_LABEL_HOOK_BEGIN
    @try {
        if (objc_getAssociatedObject(self, kNameUIDKey)) CLDGenericPlace((UILabel *)self);
        CLDKeepNick((UILabel *)self, YES);
        UIView *row = ((CLDWeakBox *)objc_getAssociatedObject(self, kLabelRowKey)).obj;
        if (row) CLDPlaceRowBadges(row);
    } @catch (__unused NSException *e) {}
    CLD_LABEL_HOOK_END
}
- (void)setTextColor:(UIColor *)color {
    %orig;
    if (gOurColor || gLabelHookDepth || !NSThread.isMainThread || !objc_getAssociatedObject(self, kNickStyleKey)) return;
    UILabel *l = (UILabel *)self;
    UIButton *btn = [l.superview isKindOfClass:UIButton.class] ? (UIButton *)l.superview : nil;
    gLabelHookDepth++;
    BOOL title = btn && btn.titleLabel == l;
    gLabelHookDepth--;
    if (title) return;
    gLabelHookDepth++;
    @try {
        if (color && !CLDIsOurs(color)) {
            objc_setAssociatedObject(l, kOrigColorKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDNoteOrig(l, color);
        }
        CLDKeepNick(l, NO);
    } @catch (__unused NSException *e) {}
    gLabelHookDepth--;
}
- (void)didMoveToWindow {
    %orig;
    if (objc_getAssociatedObject(self, kNameUIDKey) && ((UILabel *)self).window) {
        @try { CLDGenericPlace((UILabel *)self); } @catch (__unused NSException *e) {}
    }
}
%end

%hook AWEUserModel
- (void)setUserID:(NSString *)uid {
    %orig;
    if (![uid isKindOfClass:NSString.class] || ![CLDRegistry.shared mayBeStyledUID:uid]) return;
    __weak id wm = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        id m = wm;
        if (!m) return;
        @try { [CLDRegistry.shared learnUser:m]; } @catch (__unused NSException *e) {}
    });
}
%end

#pragma mark - Inbox rows: the style belongs to the row's peer only

static NSString *CLDInboxPeerUID(UIView *cell) {
    id peer = CLDValue(CLDValue(cell, @"chat"), @"peerUser");
    if (!peer) return nil;
    NSString *uid = [CLDRegistry.shared uidFromUser:peer];
    if (!uid.length) {
        id raw = CLDValue(peer, @"userID") ?: CLDValue(peer, @"uid");
        uid = [raw isKindOfClass:NSString.class] ? raw : [raw respondsToSelector:@selector(stringValue)] ? [raw stringValue] : nil;
    }
    return uid.length ? uid : nil;
}

static void CLDInboxRowCheck(UIView *cell, BOOL reuse) {
    NSString *uid = reuse ? nil : CLDInboxPeerUID(cell);
    if (!reuse && !uid) return;
    CLDUserStyle *style = uid ? [CLDRegistry.shared styleForUID:uid] : nil;
    NSMutableArray<UIView *> *level = [cell.subviews mutableCopy];
    for (int d = 0; d < 10 && level.count; d++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *v in level) {
            if ([v isKindOfClass:UILabel.class]) {
                UILabel *l = (UILabel *)v;
                CLDUserStyle *worn = objc_getAssociatedObject(l, kNickStyleKey);
                NSString *named = objc_getAssociatedObject(l, kNameUIDKey);
                if (!worn && !named) continue;
                BOOL wrong = reuse || !style || (named && ![named isEqualToString:uid]);
                if (!wrong) {
                    if (worn && !style.hasNickColor) CLDApplyNickTo(l, nil);
                    continue;
                }
                objc_setAssociatedObject(l, kNameUIDKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                CLDApplyNickTo(l, nil);
                CLDHideBadges(l);
                static int logged;
                if (!reuse && logged++ < 6) CLDLog(@"inbox: a name wore another account's style — cleared (peer %@)", uid);
                continue;
            }
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
}

%hook AWEIMInboxChatCollectionViewCell
- (void)prepareForReuse {
    CLDAvatarClearFramesIn((UIView *)self);
    %orig;
    @try { CLDInboxRowCheck((UIView *)self, YES); } @catch (__unused NSException *e) {}
}
- (void)willDisplayChat:(id)chat index:(NSInteger)index {
    %orig;
    __weak UIView *ws = (UIView *)self;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *s = ws; if (s) { @try { CLDInboxRowCheck(s, NO); } @catch (__unused NSException *e) {} } });
}
- (void)layoutSubviews {
    %orig;
    @try { CLDInboxRowCheck((UIView *)self, NO); } @catch (__unused NSException *e) {}
}
%end

#pragma mark - 0.98: names drawn before their account was known

static void CLDSweepVisibleNames(void) {
    if (![CLDSettings.shared boolForKey:@"feature.badges"]) return;
    NSUInteger seen = 0, fixed = 0;
    for (UIWindow *w in UIApplication.sharedApplication.windows) {
        if (w.hidden || w.alpha < 0.01 || [NSStringFromClass(w.class) hasPrefix:@"CLD"]) continue;
        NSMutableArray<UIView *> *stack = [NSMutableArray arrayWithObject:w];
        while (stack.count && seen < 8000) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            seen++;
            if (v.hidden || v.alpha < 0.01) continue;
            NSString *cn = NSStringFromClass(v.class);
            if ([cn containsString:@"CommentItemView"] || [cn containsString:@"CommentUsernameView"] || [cn containsString:@"AuthorUserNameButton"] ||
                [cn isEqualToString:@"AWEPlayInteractionAuthorElement"] || [cn containsString:@"AWEIMMessageTitleView"] || [cn containsString:@"CommentPanelCell"])
                [v setNeedsLayout];
            if ([v isKindOfClass:UILabel.class]) {
                UILabel *l = (UILabel *)v;
                NSString *t = CLDTextOf(l);
                if (objc_getAssociatedObject(l, kNameUIDKey)) { CLDGenericPlace(l); continue; }
                if (t.length >= 3 && t.length <= 60 && !objc_getAssociatedObject(l, kHandledKey) &&
                    [CLDRegistry.shared uidForDisplayName:t]) { CLDGenericNote(l, t); fixed++; }
                continue;
            }
            [stack addObjectsFromArray:v.subviews];
        }
    }
    static int logged;
    if (fixed && logged++ < 8) CLDLog(@"badges: %lu name(s) on screen decorated late (%lu views looked at)", (unsigned long)fixed, (unsigned long)seen);
}

BOOL CLDModDisabled(void);
__attribute__((constructor)) static void CLDBadgeSweepInit(void) {
    if (CLDModDisabled()) return;
    static CFTimeInterval last;
    void (^sweep)(NSNotification *) = ^(__unused NSNotification *n) {
        UIViewController *pvc = gLastProfileVC;
        if (pvc.view.window) {
            objc_setAssociatedObject(pvc, kScanKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            @try { CLDBadgeProfile(pvc); } @catch (__unused NSException *e) {}
        }
        CFTimeInterval now = CACurrentMediaTime();
        if (now - last < 0.6) return;
        last = now;
        @try { CLDSweepVisibleNames(); } @catch (__unused NSException *e) {}
    };
    [NSNotificationCenter.defaultCenter addObserverForName:CLDRegistrySharedChangedNotification object:nil
                                                     queue:NSOperationQueue.mainQueue usingBlock:sweep];
    [NSNotificationCenter.defaultCenter addObserverForName:CLDRegistryNamesChangedNotification object:nil
                                                     queue:NSOperationQueue.mainQueue usingBlock:sweep];
    [NSNotificationCenter.defaultCenter addObserverForName:@"CLDSocialChanged" object:nil queue:NSOperationQueue.mainQueue usingBlock:sweep];
}

%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (![CLDSettings.shared boolForKey:@"feature.badges"]) return;
    for (NSNumber *after in @[@0.5, @1.5]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            static CFTimeInterval last;
            CFTimeInterval now = CACurrentMediaTime();
            if (now - last < 0.4) return;
            last = now;
            @try { CLDSweepVisibleNames(); } @catch (__unused NSException *e) {}
        });
    }
}
%end

static id CLDSwiftObject(id obj, const char *name) {
    Ivar iv = obj ? class_getInstanceVariable(object_getClass(obj), name) : NULL;
    if (!iv) return nil;
    const char *type = ivar_getTypeEncoding(iv);
    if (type && type[0] == '@') return object_getIvar(obj, iv);
    if (type && type[0] != '\0') return nil;
    void *p = *(void **)((uint8_t *)(__bridge void *)obj + ivar_getOffset(iv));
    if (!p || (uintptr_t)p < 0x100000 || ((uintptr_t)p & 7)) return nil;
    if ((intptr_t)p >= 0 && malloc_zone_from_ptr(p) == NULL) return nil;
    id o = (__bridge id)p;
    return [o isKindOfClass:NSObject.class] ? o : nil;
}
static void CLDStoryViewerRow(UIView *cell) {
    UILabel *l = CLDSwiftObject(cell, "$__lazy_storage_$_nameLabel");
    if (![l isKindOfClass:UILabel.class]) return;
    id iu = CLDSwiftObject(cell, "user");
    id user = iu ? CLDValue(iu, @"user") : nil;
    CLDUserStyle *style = CLDStyleFor(user);
    objc_setAssociatedObject(l, kHandledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDApplyNickTo(l, style);
    UIView *host = ((UICollectionViewCell *)cell).contentView;
    if (!style || !l.window || l.bounds.size.width < 1) { CLDHideBadges(cell); return; }
    CGRect nf = [l convertRect:l.bounds toView:host];
    CGFloat midY = CLDLineMidY(l, host), half = MAX(MIN(nf.size.height / 2.0, 12.0), 6.0);
    CGFloat x = CLDTextMaxX(l, host);
    CLDRowScanGap(l.superview, host, midY, half, 2, &x, 30);
    CGFloat room = MIN(CLDRoomEnd(host, l, x, midY, half), host.bounds.size.width - 8);
    CLDPlaceBadgesIn(cell, host, x, midY, room, style, l);
}
%hook _TtC21TikTokSocialImplSwift20Story2ViewerListCell
- (void)layoutSubviews {
    %orig;
    @try { CLDStoryViewerRow((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
