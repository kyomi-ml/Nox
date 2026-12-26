// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDRate.h"
#import "CLDLogger.h"
#import "CLDShapes.h"
#import "CLDRegistry.h"
#import "CLDAvatarHook.h"
#import "CLDFrameIdentity.h"
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDFrameAssets.h"
#import "CLDBadgeView.h"
#import "CLDVisualActivity.h"
#include <string.h>

static BOOL      gEnabled = NO;
static NSInteger gShape   = 0;
static BOOL      gBorder  = YES;
static UIColor  *gBorderColor;
static BOOL      gSpin    = NO;
static double    gSpinSecs = 8;
static BOOL gAvatarSuspended;
static const void *kBorderKey = &kBorderKey;
static const void *kMaskKey   = &kMaskKey;

@interface CLDAvatarMaskState : NSObject
@property (nonatomic, strong) CAShapeLayer *shape;
@property (nonatomic, strong) CALayer *nativeMask;
@property (nonatomic, weak) UIView *picture;
@property (nonatomic) BOOL nativeClips;
@property (nonatomic) BOOL updating;
@end
@implementation CLDAvatarMaskState
@end

static void CLDSpinOn(CALayer *l, CALayer *base) {
    [CLDShapes spinLayer:l seconds:gSpinSecs on:gSpin && gEnabled && gShape != 0 base:base];
}
static UIBezierPath *CLDAvatarPath(CGRect r) {
    return gSpin && gEnabled && gShape != 0 ? [CLDShapes spinPathForShape:gShape inRect:r] : [CLDShapes avatarPathForShape:gShape inRect:r];
}
static const void *kRetryKey  = &kRetryKey;
static NSHashTable<UIView *> *gTouched;

static void CLDTouch(UIView *v) {
    if (!NSThread.isMainThread) return;
    if (!gTouched) gTouched = [NSHashTable weakObjectsHashTable];
    [gTouched addObject:v];
}

static id CLDKV(id obj, NSString *key) {
    if (!obj) return nil;
    return CLDSafeKV(obj, key);
}

static UIImageView *CLDFindImageView(UIView *v, int depth) {
    if ([v isKindOfClass:UIImageView.class]) return (UIImageView *)v;
    UIImageView *best = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *level = [v.subviews mutableCopy];
    for (int d = 0; d < depth && level.count; d++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *s in level) {
            if (s.hidden) continue;
            CGFloat area = s.bounds.size.width * s.bounds.size.height;
            if ([s isKindOfClass:UIImageView.class] && area > bestArea) { best = (UIImageView *)s; bestArea = area; }
            [next addObjectsFromArray:s.subviews];
        }
        level = next;
    }
    return best;
}

static BOOL CLDActive(void) { return gEnabled && (gShape != 0 || gBorder); }

static BOOL CLDInBanner(UIView *v) {
    static Class swiftPoster, poster, swiftVideo, video, player;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        swiftPoster = objc_getClass("_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView");
        poster = objc_getClass("TTKProfileBackgroundView");
        swiftVideo = objc_getClass("_TtC21TikTokUserProfileImpl43TTKProfileBackgroundVideoPreviewContentView");
        video = objc_getClass("TTKProfileBackgroundVideoPreviewContentView");
        player = objc_getClass("CLDBannerPlayerView");
    });
    for (; v; v = v.superview) {
        if ([v isKindOfClass:swiftVideo] || [v isKindOfClass:video] || [v isKindOfClass:player] ||
            [v isKindOfClass:swiftPoster] || [v isKindOfClass:poster]) return YES;
    }
    return NO;
}

static BOOL CLDMayShapeAvatar(UIView *v) {
    return !CLDInBanner(v);
}

static BOOL CLDShouldSpinAvatar(UIView *v) {
    return gSpin && gEnabled && gShape != 0 && !CLDInBanner(v);
}

static UIBezierPath *CLDAvatarPathForView(UIView *v, CGRect rect) {
    return CLDShouldSpinAvatar(v) ? [CLDShapes spinPathForShape:gShape inRect:rect] : [CLDShapes avatarPathForShape:gShape inRect:rect];
}

static int CLDURLIsAvatar(UIImageView *iv) {
    if (![iv respondsToSelector:sel_registerName("bd_imageURL")]) return 0;
    NSURL *url = CLDImageURLOf(iv);
    if (!url) return -1;
    NSString *path = ((NSURL *)url).path.lowercaseString;
    return [path containsString:@"-avt-"] || [path containsString:@"/avatar"];
}

static const void *kSpinPicture = &kSpinPicture;
static const void *kPictureMasksKey = &kPictureMasksKey;

static void CLDSetBorder(UIView *v, BOOL on) {
    CAShapeLayer *line = objc_getAssociatedObject(v, kBorderKey);
    if (on && (!CLDMayShapeAvatar(v) || v.bounds.size.width > 220 || v.bounds.size.height > 220)) on = NO;
    if (!on || !gBorder) { [line removeFromSuperlayer]; objc_setAssociatedObject(v, kBorderKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); return; }
    if (!line) {
        line = [CAShapeLayer layer];
        line.name = @"cld.border";
        line.fillColor = UIColor.clearColor.CGColor;
        objc_setAssociatedObject(v, kBorderKey, line, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (line.superlayer != v.layer) [v.layer addSublayer:line];
    CLDTouch(v);
    CGRect b = v.bounds;
    CGFloat w = MAX(1.0, MIN(3.0, b.size.width * 0.035));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    line.frame = b;
    line.path = CLDAvatarPathForView(v, b).CGPath;
    line.lineWidth = w * 2;
    line.strokeColor = (gBorderColor ?: UIColor.blackColor).CGColor;
    line.zPosition = 1000;
    [CATransaction commit];
    [CLDShapes spinLayer:line seconds:gSpinSecs on:!objc_getAssociatedObject(v, kSpinPicture) && CLDShouldSpinAvatar(v)];
}

static void CLDSetMask(UIView *v, BOOL on) {
    CALayer *layer = v.layer;
    CLDAvatarMaskState *state = objc_getAssociatedObject(v, kMaskKey);
    BOOL picture = objc_getAssociatedObject(v, kSpinPicture) != nil;
    CGRect b = v.bounds;
    on = on && CLDMayShapeAvatar(v) && b.size.width >= 4 && b.size.height >= 4;
    if (!on) {
        if (picture) [CLDShapes spinLayer:layer seconds:gSpinSecs on:NO];
        if (!state) return;
        objc_setAssociatedObject(v, kMaskKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (layer.mask == state.shape) layer.mask = state.nativeMask;
        if (!layer.masksToBounds) layer.masksToBounds = state.nativeClips;
        [CATransaction commit];
        return;
    }
    if (!state) {
        state = [CLDAvatarMaskState new];
        state.shape = [CAShapeLayer layer];
        state.shape.name = @"cld.mask";
        state.nativeMask = layer.mask;
        state.nativeClips = layer.masksToBounds;
        objc_setAssociatedObject(v, kMaskKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDTouch(v);
    }
    if (layer.mask != state.shape) state.nativeMask = layer.mask;
    BOOL spin = CLDShouldSpinAvatar(v);
    CAShapeLayer *mask = state.shape;
    state.updating = YES;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    mask.bounds = (CGRect){CGPointZero, b.size};
    mask.position = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
    mask.path = CLDAvatarPathForView(v, mask.bounds).CGPath;
    if (layer.masksToBounds) layer.masksToBounds = NO;
    if (layer.mask != mask) layer.mask = mask;
    [CATransaction commit];
    state.updating = NO;
    if (picture) {
        [CLDShapes spinLayer:mask seconds:gSpinSecs on:NO];
        [CLDShapes spinLayer:layer seconds:gSpinSecs on:spin];
    } else [CLDShapes spinLayer:mask seconds:gSpinSecs on:spin base:layer];
}

static void CLDReleasePictureMasks(UIView *picture) {
    CLDSetMask(picture, NO);
    NSHashTable<UIView *> *wrapped = objc_getAssociatedObject(picture, kPictureMasksKey);
    for (UIView *v in wrapped.allObjects) {
        CLDAvatarMaskState *state = objc_getAssociatedObject(v, kMaskKey);
        if (state.picture == picture) CLDSetMask(v, NO);
    }
    objc_setAssociatedObject(picture, kPictureMasksKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL CLDIsCornerBadge(UIView *v) {
    CGSize s = v.bounds.size;
    if (s.width < 6 || s.width > 24 || fabs(s.width - s.height) > 3 || v.hidden || v.alpha < 0.05) return NO;
    NSString *n = NSStringFromClass(v.class);
    if ([n containsString:@"Badge"] || [n containsString:@"Online"] || [n containsString:@"Active"] || [n containsString:@"Dot"] ||
        [n containsString:@"Mark"] || [n containsString:@"Tag"]) return YES;
    CGFloat h = 0, sat = 0, b = 0, a = 0;
    UIColor *c = v.backgroundColor;
    if (!c && [v.layer isKindOfClass:CAShapeLayer.class]) c = [UIColor colorWithCGColor:((CAShapeLayer *)v.layer).fillColor];
    return [c getHue:&h saturation:&sat brightness:&b alpha:&a] && a > 0.6 && sat > 0.3 && b > 0.4;
}

static BOOL CLDHasOtherContent(UIView *v, UIView *child) {
    for (UIView *s in v.subviews)
        if (s != child && !s.hidden && s.alpha > 0.01 && s.bounds.size.width > 1 && ![s.layer.name isEqualToString:@"cld.frame"]) return YES;
    return NO;
}

static BOOL CLDHasBadgeIn(UIView *v, int depth) {
    for (UIView *s in v.subviews) {
        if (CLDIsCornerBadge(s)) return YES;
        if (depth > 0 && !s.hidden && CLDHasBadgeIn(s, depth - 1)) return YES;
    }
    return NO;
}

static void CLDFreeBadgeUp(UIView *badge) {
    int i = 0;
    for (UIView *up = badge.superview; up && i < 4; up = up.superview, i++) {
        if ([up isKindOfClass:UIImageView.class]) continue;
        CLDAvatarMaskState *state = objc_getAssociatedObject(up, kMaskKey);
        if (state.shape && up.layer.mask == state.shape) CLDSetMask(up, NO);
        if (up.bounds.size.width > 120) break;
    }
}

static void CLDFreeAvatarBadges(UIView *root, int depth) {
    for (UIView *v in root.subviews) {
        if (CLDIsCornerBadge(v)) { CLDFreeBadgeUp(v); continue; }
        if (depth > 0) CLDFreeAvatarBadges(v, depth - 1);
    }
}


#pragma mark - Avatar frames («Рамки аватаров», avatar.frame, 0.60)

static NSInteger gFrame = 0;
static BOOL gSocialFrames = NO;
static const void *kDecoKey = &kDecoKey;
static const void *kWantDecoKey = &kWantDecoKey;
static NSHashTable *gDecos;

@interface CLDFrameDeco : UIView
@property (nonatomic, weak) UIView *picture;
@property (nonatomic) NSInteger kind;
@property (nonatomic) BOOL covered;
@property (nonatomic) CFTimeInterval coveredAt;
@property (nonatomic, weak) UIView *cover;
@end
@implementation CLDFrameDeco
@end

static const CGFloat kBadgeFrameSide = 240, kBadgeFrameR = 86;
static NSString *CLDBadgeFrameBID(NSInteger kind) {
    NSArray *ids = CLDRegistry.shared.catalogIDs;
    return kind > 100 && kind - 101 < (NSInteger)ids.count ? ids[(NSUInteger)(kind - 101)] : nil;
}
NSInteger CLDBadgeFrameKind(NSString *bid) {
    NSUInteger i = [CLDRegistry.shared.catalogIDs indexOfObject:bid ?: @""];
    return i == NSNotFound ? 0 : 101 + (NSInteger)i;
}
static const NSInteger kRaysKind = 200;
static const CGFloat kRaysSide = 360, kRaysR = 90;
static BOOL CLDFrameKindValid(NSInteger k) { return k == kRaysKind; }

static UIImage *CLDBadgeEmblemImage(NSInteger kind) {
    static NSMutableDictionary<NSNumber *, UIImage *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    UIImage *hit = cache[@(kind)];
    if (hit) return hit;
    CLDBadgeDef *d = [CLDRegistry.shared badgeForID:CLDBadgeFrameBID(kind)];
    if (!d) return nil;
    UIColor *c1 = [CLDTheme colorFromHex:d.c1], *c2 = [CLDTheme colorFromHex:d.c2];
    const CGFloat S = 60, er = 26;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    fmt.scale = 3;
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(S, S) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGContextRef cx = rc.CGContext;
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGGradientRef g = CGGradientCreateWithColors(sp, (__bridge CFArrayRef)@[(id)c1.CGColor, (id)c2.CGColor], NULL);
        CGPoint ec = CGPointMake(S / 2, S / 2);
        UIBezierPath *disc = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(ec.x - er, ec.y - er, er * 2, er * 2)];
        CGContextSaveGState(cx);
        [disc addClip];
        CGContextDrawLinearGradient(cx, g, CGPointMake(ec.x - er, ec.y - er), CGPointMake(ec.x + er, ec.y + er), 0);
        CGContextRestoreGState(cx);
        [[UIColor colorWithWhite:1 alpha:0.9] setStroke];
        disc.lineWidth = 3;
        [disc stroke];
        UIImage *sym = [CLDBadgeSymbol(d, 30) imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        if (sym) {
            CGSize ss = sym.size;
            CGFloat k = MIN(30 / MAX(ss.width, 1), 30 / MAX(ss.height, 1));
            CGSize ds = CGSizeMake(ss.width * k, ss.height * k);
            [sym drawInRect:CGRectMake(ec.x - ds.width / 2, ec.y - ds.height / 2, ds.width, ds.height)];
        }
        CGGradientRelease(g);
        CGColorSpaceRelease(sp);
    }];
    if (img) cache[@(kind)] = img;
    return img;
}

static CGFloat CLDBadgeRingWidth(CGRect b) { return MAX(2.0, MIN(b.size.width, b.size.height) * 0.075); }
static CGRect CLDBadgeEmblemRect(CGRect b) {
    CGFloat D = MIN(b.size.width, b.size.height), es = MIN(30, D * 0.30);
    return CGRectMake(CGRectGetMidX(b) - es / 2, CGRectGetMaxY(b) - es - D * 0.015, es, es);
}

UIImage *CLDBadgeFrameImage(NSInteger kind) {
    static NSMutableDictionary<NSNumber *, UIImage *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    UIImage *hit = cache[@(kind)];
    if (hit) return hit;
    CLDBadgeDef *d = [CLDRegistry.shared badgeForID:CLDBadgeFrameBID(kind)];
    if (!d) return nil;
    UIColor *c1 = [CLDTheme colorFromHex:d.c1], *c2 = [CLDTheme colorFromHex:d.c2];
    const CGFloat S = 120;
    CGRect b = CGRectMake(0, 0, S, S);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    fmt.scale = 3;
    UIImage *emblem = CLDBadgeEmblemImage(kind);
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:b.size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGContextRef cx = rc.CGContext;
        CGFloat bw = CLDBadgeRingWidth(b);
        [[UIColor colorWithWhite:0.5 alpha:0.35] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:b] fill];
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGGradientRef g = CGGradientCreateWithColors(sp, (__bridge CFArrayRef)@[(id)c1.CGColor, (id)c2.CGColor], NULL);
        UIBezierPath *band = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(b, bw / 2, bw / 2)];
        CGContextSaveGState(cx);
        CGContextAddPath(cx, band.CGPath);
        CGContextSetLineWidth(cx, bw);
        CGContextReplacePathWithStrokedPath(cx);
        CGContextClip(cx);
        CGContextDrawLinearGradient(cx, g, CGPointZero, CGPointMake(S, S), 0);
        CGContextRestoreGState(cx);
        UIBezierPath *line = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(b, bw + 0.8, bw + 0.8)];
        line.lineWidth = 1.4;
        [[UIColor colorWithWhite:1 alpha:0.55] setStroke];
        [line stroke];
        if (emblem) [emblem drawInRect:CLDBadgeEmblemRect(b)];
        CGGradientRelease(g);
        CGColorSpaceRelease(sp);
    }];
    if (img) cache[@(kind)] = img;
    return img;
}

@interface CLDBadgeRing : CALayer
@property (nonatomic) NSInteger kind;
@property (nonatomic) CGRect laidOut;
@property (nonatomic) NSInteger shapeSig;
@property (nonatomic, strong) CAGradientLayer *grad;
@property (nonatomic, strong) CAShapeLayer *band, *line;
@property (nonatomic, strong) CALayer *emblem;
@end
@implementation CLDBadgeRing
@end
static const void *kBRingKey = &kBRingKey;
static NSHashTable *gBRings;

static void CLDSetBadgeRing(UIView *pic, NSInteger kind) {
    CLDBadgeRing *r = objc_getAssociatedObject(pic, kBRingKey);
    CGRect b = pic.bounds;
    BOOL on = kind > 100 && CLDBadgeFrameBID(kind) && b.size.width >= 18 && b.size.width <= 260 && fabs(b.size.width - b.size.height) < 3 && !CLDInBanner(pic);
    if (!on) {
        if (r) { [r removeFromSuperlayer]; objc_setAssociatedObject(pic, kBRingKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        return;
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!r) {
        r = [CLDBadgeRing layer];
        r.name = @"cld.bring";
        r.grad = [CAGradientLayer layer];
        r.grad.startPoint = CGPointMake(0, 0);
        r.grad.endPoint = CGPointMake(1, 1);
        r.band = [CAShapeLayer layer];
        r.band.fillColor = UIColor.clearColor.CGColor;
        r.band.strokeColor = UIColor.blackColor.CGColor;
        r.grad.mask = r.band;
        r.line = [CAShapeLayer layer];
        r.line.fillColor = UIColor.clearColor.CGColor;
        r.line.strokeColor = [UIColor colorWithWhite:1 alpha:0.55].CGColor;
        r.emblem = [CALayer layer];
        r.emblem.contentsGravity = kCAGravityResizeAspect;
        [r addSublayer:r.grad];
        [r addSublayer:r.line];
        [r addSublayer:r.emblem];
        objc_setAssociatedObject(pic, kBRingKey, r, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gBRings) gBRings = [NSHashTable weakObjectsHashTable];
        [gBRings addObject:r];
    }
    if (r.superlayer != pic.layer) [pic.layer addSublayer:r];
    r.zPosition = 900;
    if (r.kind != kind) {
        CLDBadgeDef *d = [CLDRegistry.shared badgeForID:CLDBadgeFrameBID(kind)];
        r.grad.colors = @[(id)[CLDTheme colorFromHex:d.c1].CGColor, (id)[CLDTheme colorFromHex:d.c2].CGColor];
        UIImage *e = CLDBadgeEmblemImage(kind);
        r.emblem.contents = (__bridge id)e.CGImage;
        r.emblem.contentsScale = e.scale ?: 3;
        r.kind = kind;
    }
    NSInteger sig = (gEnabled ? 1 : 0) | (gShape << 1) | ((gSpin ? 1 : 0) << 8);
    if (!CGRectEqualToRect(r.laidOut, b) || r.shapeSig != sig) {
        CGFloat bw = CLDBadgeRingWidth(b);
        CGRect L = CGRectMake(0, 0, b.size.width, b.size.height);
        NSInteger shape = gEnabled ? gShape : 0;
        UIBezierPath *(^path)(CGRect) = ^UIBezierPath *(CGRect rr) {
            return shape ? CLDAvatarPath(rr) : [UIBezierPath bezierPathWithOvalInRect:rr];
        };
        r.frame = b;
        r.grad.frame = r.bounds;
        r.band.frame = r.bounds;
        r.band.path = path(CGRectInset(L, bw / 2, bw / 2)).CGPath;
        r.band.lineWidth = bw;
        r.line.frame = r.bounds;
        r.line.path = path(CGRectInset(L, bw + 0.6, bw + 0.6)).CGPath;
        r.line.lineWidth = MAX(0.6, b.size.width * 0.011);
        r.emblem.hidden = b.size.width < 34;
        r.emblem.frame = CLDBadgeEmblemRect(L);
        r.laidOut = b;
        r.shapeSig = sig;
    }
    [CATransaction commit];
}

static UIImage *CLDRaysImage(void) {
    static UIImage *img;
    if (img) return img;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    fmt.scale = 2;
    const CGFloat S = kRaysSide, R = kRaysR, c = S / 2;
    img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(S, S) format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGContextRef cx = rc.CGContext;
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGFloat gc[] = { 1.0, 0.86, 0.52, 0.75,   1.0, 0.80, 0.40, 0.0 };
        CGFloat gl[] = { 0, 1 };
        CGGradientRef g = CGGradientCreateWithColorComponents(sp, gc, gl, 2);
        CGContextDrawRadialGradient(cx, g, CGPointMake(c, c), R * 0.96, CGPointMake(c, c), R * 1.62, 0);
        CGGradientRelease(g);
        __block uint32_t seed = 0x5EED1234;
        CGFloat (^rnd)(void) = ^CGFloat { seed = seed * 1664525u + 1013904223u; return (seed >> 8) / (CGFloat)(1 << 24); };
        CGContextSaveGState(cx);
        CGContextSetShadowWithColor(cx, CGSizeZero, 6, [UIColor colorWithRed:1 green:0.85 blue:0.45 alpha:0.9].CGColor);
        const int n = 34;
        for (int i = 0; i < n; i++) {
            CGFloat a = (CGFloat)i / n * 2 * M_PI + rnd() * 0.08;
            CGFloat len = R * (1.38 + rnd() * 0.42), w = 0.045 + rnd() * 0.035;
            CGPoint p0 = CGPointMake(c + cos(a - w) * R * 0.98, c + sin(a - w) * R * 0.98);
            CGPoint p1 = CGPointMake(c + cos(a + w) * R * 0.98, c + sin(a + w) * R * 0.98);
            CGPoint tip = CGPointMake(c + cos(a) * len, c + sin(a) * len);
            CGContextBeginPath(cx);
            CGContextMoveToPoint(cx, p0.x, p0.y);
            CGContextAddLineToPoint(cx, tip.x, tip.y);
            CGContextAddLineToPoint(cx, p1.x, p1.y);
            CGContextClosePath(cx);
            CGContextSaveGState(cx);
            CGContextClip(cx);
            CGFloat rc2[] = { 1.0, 0.97, 0.85, 0.95,   1.0, 0.82, 0.38, 0.0 };
            CGGradientRef rg = CGGradientCreateWithColorComponents(sp, rc2, gl, 2);
            CGContextDrawLinearGradient(cx, rg, CGPointMake(c + cos(a) * R, c + sin(a) * R), tip, 0);
            CGGradientRelease(rg);
            CGContextRestoreGState(cx);
        }
        CGContextRestoreGState(cx);
        CGContextSaveGState(cx);
        CGContextSetShadowWithColor(cx, CGSizeZero, 8, [UIColor colorWithWhite:1 alpha:0.95].CGColor);
        CGContextSetStrokeColorWithColor(cx, [UIColor colorWithWhite:1 alpha:0.95].CGColor);
        CGContextSetLineWidth(cx, 3.2);
        CGContextStrokeEllipseInRect(cx, CGRectMake(c - R * 1.0, c - R * 1.0, R * 2.0, R * 2.0));
        CGContextRestoreGState(cx);
        for (int i = 0; i < 16; i++) {
            CGFloat a = rnd() * 2 * M_PI, d = R * (1.35 + rnd() * 0.55), rr = 1.2 + rnd() * 1.8;
            CGContextSetFillColorWithColor(cx, [UIColor colorWithRed:1 green:0.9 blue:0.6 alpha:0.6 + rnd() * 0.4].CGColor);
            CGContextFillEllipseInRect(cx, CGRectMake(c + cos(a) * d - rr, c + sin(a) * d - rr, rr * 2, rr * 2));
        }
        CGColorSpaceRelease(sp);
    }];
    return img;
}

static UIImage *CLDFrameImage(NSInteger kind) {
    if (kind == kRaysKind) return CLDRaysImage();
    if (kind > 100) return CLDBadgeFrameImage(kind);
    static UIImage *cache[8];
    if (kind < 1 || kind > CLD_FRAME_COUNT || kind > 8) return nil;
    if (!cache[kind - 1]) {
        const CLDFrameAsset *a = &cld_frames[kind - 1];
        if (!a->png || !a->len) return nil;
        cache[kind - 1] = [UIImage imageWithData:[NSData dataWithBytesNoCopy:(void *)a->png length:a->len freeWhenDone:NO]];
    }
    return cache[kind - 1];
}

@interface CLDAvatarWeakBox : NSObject
@property (nonatomic, weak) id obj;
@end
@implementation CLDAvatarWeakBox
@end

static BOOL CLDClips(UIView *v) { return v.clipsToBounds || v.layer.masksToBounds || v.layer.mask != nil; }

static const CGFloat kDecoScale = 0.60;

static CGRect CLDPicRect(UIView *pic, UIView *host) {
    BOOL animating = NO;
    for (UIView *v = pic; v && v != host; v = v.superview) if (v.layer.animationKeys.count) { animating = YES; break; }
    if (animating) {
        CALayer *pl = pic.layer.presentationLayer, *hl = host.layer.presentationLayer;
        if (pl && hl) {
            CGRect r = [pl convertRect:pl.bounds toLayer:hl];
            if (!CGRectIsNull(r) && isfinite(r.origin.x) && isfinite(r.origin.y)) return r;
        }
    }
    return [pic convertRect:pic.bounds toView:host];
}

static CGRect CLDDecoRectFor(CGRect pr, NSInteger kind, CGFloat scale) {
    if (kind == kRaysKind) {
        CGFloat k = (pr.size.width / 2.0) / kRaysR;
        return CGRectMake(CGRectGetMidX(pr) - kRaysSide / 2 * k, CGRectGetMidY(pr) - kRaysSide / 2 * k, kRaysSide * k, kRaysSide * k);
    }
    if (kind > 100) {
        CGFloat k = (pr.size.width / 2.0) / kBadgeFrameR;
        return CGRectMake(CGRectGetMidX(pr) - kBadgeFrameSide / 2 * k, CGRectGetMidY(pr) - kBadgeFrameSide / 2 * k, kBadgeFrameSide * k, kBadgeFrameSide * k);
    }
    if (kind < 1 || kind > CLD_FRAME_COUNT) return CGRectZero;
    const CLDFrameAsset *a = &cld_frames[kind - 1];
    CGFloat k = (pr.size.width / 2.0) / a->r;
    CGRect f = CGRectMake(CGRectGetMidX(pr) - a->cx * k, CGRectGetMidY(pr) - a->cy * k, a->w * k, a->h * k);
    CGPoint p = CGPointMake(CGRectGetMidX(pr), CGRectGetMinY(pr));
    return CGRectMake(p.x + (f.origin.x - p.x) * scale, p.y + (f.origin.y - p.y) * scale,
                      f.size.width * scale, f.size.height * scale);
}
static CGRect CLDDecoRect(UIView *pic, UIView *host, NSInteger kind) {
    return CLDDecoRectFor([pic convertRect:pic.bounds toView:host], kind, kDecoScale);
}

static BOOL CLDCutsRect(UIView *host, CGRect f) {
    for (UIView *a = host; a && ![a isKindOfClass:UIWindow.class]; a = a.superview) {
        if (!CLDClips(a)) continue;
        CGRect r = [host convertRect:f toView:a];
        if (!CGRectContainsRect(CGRectInset(a.bounds, -1, -1), r)) return YES;
    }
    return NO;
}

static UIViewController *CLDOwningVC(UIView *v) {
    for (UIResponder *r = v.nextResponder; r; r = r.nextResponder)
        if ([r isKindOfClass:UIViewController.class]) return (UIViewController *)r;
    return nil;
}

static UIView *CLDDecoHostNear(UIView *pic) {
    CGFloat w = pic.bounds.size.width;
    int i = 0;
    for (UIView *up = pic.superview; up && i < 10; up = up.superview, i++) {
        if ([up isKindOfClass:UIWindow.class]) return nil;
        if ([up isKindOfClass:UIScrollView.class]) return up;
        if (!CLDClips(up) && up.bounds.size.width >= w * 1.25 && up.bounds.size.height >= w * 0.9) return up;
    }
    return nil;
}

static UIView *CLDDecoHost(UIView *pic, NSInteger kind) {
    NSMutableArray<UIView *> *cands = [NSMutableArray array];
    UIViewController *vc = CLDOwningVC(pic);
    for (int i = 0; vc && i < 8; i++, vc = vc.parentViewController) {
        if ([vc isKindOfClass:UINavigationController.class] || [vc isKindOfClass:UITabBarController.class]) break;
        UIView *h = vc.isViewLoaded ? vc.view : nil;
        if (!h || h.window != pic.window || ![pic isDescendantOfView:h]) break;
        if ([h isKindOfClass:UIScrollView.class]) continue;
        [cands addObject:h];
    }
    for (UIView *h in cands.reverseObjectEnumerator)
        if (!CLDCutsRect(h, CLDDecoRect(pic, h, kind))) return h;
    UIView *base = cands.lastObject ?: CLDDecoHostNear(pic);
    for (UIView *a = base.superview; a && ![a isKindOfClass:UIWindow.class]; a = a.superview) {
        if ([a isKindOfClass:UIScrollView.class] || [NSStringFromClass(a.class) hasPrefix:@"UITransition"]) continue;
        if (!CLDCutsRect(a, CLDDecoRect(pic, a, kind))) return a;
    }
    return base;
}

static BOOL CLDIsNoteBubble(UIView *v) {
    NSString *n = NSStringFromClass(v.class);
    return [n containsString:@"ThoughtBubble"] || [n containsString:@"NoteBubble"] || [n containsString:@"StoryNote"] ||
           [n containsString:@"ThoughtContent"] || [n containsString:@"ThoughtEntrance"];
}
static UIView *CLDFindNoteBubble(UIView *root, int depth) {
    for (UIView *s in root.subviews) {
        if (s.hidden || s.alpha < 0.05 || [s isKindOfClass:CLDFrameDeco.class]) continue;
        if (CLDIsNoteBubble(s)) return s;
        if (depth > 0) { UIView *f = CLDFindNoteBubble(s, depth - 1); if (f) return f; }
    }
    return nil;
}
static UIView *CLDNoteBubbleNear(UIView *pic) {
    if (YES) return nil;
    UIView *up = pic.superview;
    for (int i = 0; up && i < 4; i++, up = up.superview) {
        UIView *b = CLDFindNoteBubble(up, 3);
        if (b) return b;
        if (up.bounds.size.width > pic.bounds.size.width * 3) break;
    }
    return nil;
}
static const void *kNoteKey = &kNoteKey;

static NSHashTable<UIView *> *gHiddenNotes;
static void CLDHideNotesIn(UIView *root, int depth, BOOL hide) {
    for (UIView *s in root.subviews) {
        if (CLDIsNoteBubble(s)) {
            if (hide && !s.hidden) {
                if (!gHiddenNotes) gHiddenNotes = [NSHashTable weakObjectsHashTable];
                [gHiddenNotes addObject:s];
                s.hidden = YES;
            }
            continue;
        }
        if (depth > 0) CLDHideNotesIn(s, depth - 1, hide);
    }
}
static void CLDHideNotesNear(UIView *pic) {
    if (![CLDSettings.shared boolForKey:@"avatar.hideThoughts"]) return;
    UIView *up = pic.superview;
    for (int i = 0; up && i < 4; i++, up = up.superview) {
        CLDHideNotesIn(up, 3, YES);
        if (up.bounds.size.width > pic.bounds.size.width * 3) break;
    }
}
void CLDShowHiddenNotes(void) {
    for (UIView *v in gHiddenNotes.allObjects) v.hidden = NO;
    [gHiddenNotes removeAllObjects];
}

static CGFloat CLDDecoAlpha(UIView *pic, UIView *host, CLDFrameDeco *d) {
    CGFloat a = 1;
    CGPoint c = CGPointMake(CGRectGetMidX(pic.bounds), CGRectGetMidY(pic.bounds));
    for (UIView *v = pic; v && v != host; v = v.superview) {
        if (v.hidden) return 0;
        a *= v.alpha;
        if (v != pic && CLDClips(v) && ![v.layer.mask.name isEqualToString:@"cld.mask"] &&
            !CGRectContainsPoint(v.bounds, [pic convertPoint:c toView:v])) return 0;
    }
    CGPoint ch = [pic convertPoint:c toView:host];
    if (ch.y < host.safeAreaInsets.top) return 0;
    CFTimeInterval now = CACurrentMediaTime();
    if (!d || now - d.coveredAt > 0.12) {
        UIView *container = pic.superview;
        for (UIView *v = pic.superview; v && v != host; v = v.superview) if ([v isKindOfClass:UIScrollView.class]) { container = v; break; }
        UIView *hit = [host hitTest:ch withEvent:nil];
        BOOL covered = hit && container && ![hit isDescendantOfView:container] && ![container isDescendantOfView:hit];
        if (covered) {
            BOOL drawn = NO;
            for (UIView *v = hit; v && v != host && !drawn; v = v.superview) {
                if ([pic isDescendantOfView:v]) break;
                CGFloat a = v.backgroundColor ? CGColorGetAlpha(v.backgroundColor.CGColor) : 0;
                BOOL fill = (a >= 0.5 && v.alpha >= 0.5) || [v isKindOfClass:UIVisualEffectView.class];
                if (fill && CGRectContainsPoint(v.bounds, [host convertPoint:ch toView:v])) drawn = YES;
            }
            covered = drawn;
        }
        if (d) { d.covered = covered; d.coveredAt = now; }
        if (d && !CGRectIsEmpty(d.frame)) {
            CGPoint tp = CGPointMake(CGRectGetMidX(d.frame), CGRectGetMinY(d.frame) + 2);
            UIView *top = CGRectContainsPoint(host.bounds, tp) ? [host hitTest:tp withEvent:nil] : nil;
            if (top && container && ![top isDescendantOfView:container] && ![container isDescendantOfView:top]) {
                UIView *bar = top;
                while (bar.superview && bar.superview != host && ![container isDescendantOfView:bar.superview]) bar = bar.superview;
                if (![pic isDescendantOfView:bar] && bar.bounds.size.width >= pic.bounds.size.width * 2) d.cover = bar;
            }
        }
        if (covered) return 0;
    } else if (d.covered) return 0;
    return a;
}

static void CLDDropDeco(CLDFrameDeco *d) {
    UIView *pic = d.picture;
    if (pic && objc_getAssociatedObject(pic, kDecoKey) == d) objc_setAssociatedObject(pic, kDecoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [d removeFromSuperview];
    [gDecos removeObject:d];
}

static void CLDRaysLayout(CLDFrameDeco *d, UIView *pic, CGSize size) {
    CALayer *rays = nil;
    for (CALayer *l in d.layer.sublayers) if ([l.name isEqualToString:@"cld.rays"]) { rays = l; break; }
    if (!rays) return;
    CGRect b = CGRectMake(0, 0, size.width, size.height);
    BOOL shaped = pic.layer.mask != nil && gShape != 0;
    NSInteger sig = ((NSInteger)lround(size.width) << 8) | (shaped ? gShape : 0) | ((gSpin && shaped) ? 64 : 0);
    if ([[rays valueForKey:@"cldSig"] integerValue] == sig && sig) return;
    [rays setValue:@(sig) forKey:@"cldSig"];
    rays.frame = b;
    rays.opacity = 0.9;
    CGFloat k = size.width / kRaysSide, r = kRaysR * k;
    CGRect hole = CGRectMake(size.width / 2 - r, size.height / 2 - r, r * 2, r * 2);
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:CGRectInset(b, -2, -2)];
    [p appendPath:shaped ? CLDAvatarPath(hole) : [UIBezierPath bezierPathWithOvalInRect:hole]];
    p.usesEvenOddFillRule = YES;
    CAShapeLayer *m = [rays.mask isKindOfClass:CAShapeLayer.class] ? (CAShapeLayer *)rays.mask : [CAShapeLayer layer];
    m.frame = b;
    m.fillRule = kCAFillRuleEvenOdd;
    m.path = p.CGPath;
    rays.mask = m;
    [CLDShapes spinLayer:rays seconds:gSpinSecs on:gSpin && shaped];
}

static void CLDLayoutDeco(CLDFrameDeco *d) {
    UIView *pic = d.picture, *host = d.superview;
    if (!pic || !host || !pic.window || pic.window != host.window || ![pic isDescendantOfView:host] || !CLDFrameKindValid(d.kind) || CLDInBanner(pic)) {
        CLDDropDeco(d);
        return;
    }
    if (gAvatarSuspended || !CLDVisualWindowReady(pic.window)) return;
    CGRect pr = CLDPicRect(pic, host);
    if (pr.size.width > 200 || pr.size.height > 200) {
        if (d.alpha > 0) { [CATransaction begin]; [CATransaction setDisableActions:YES]; d.alpha = 0; [CATransaction commit]; }
        return;
    }
    CGRect f = CLDDecoRectFor(pr, d.kind, kDecoScale);
    CGFloat alpha = CLDDecoAlpha(pic, host, d);
    CGFloat cut = 0;
    UIView *cv = d.cover;
    if (cv && alpha > 0) {
        if (!cv.window || cv.window != host.window || cv.hidden || cv.alpha < 0.05 || ![cv isDescendantOfView:host]) d.cover = nil;
        else {
            CGRect br = [cv convertRect:cv.bounds toView:host];
            if (CGRectGetMaxX(br) > CGRectGetMinX(f) && CGRectGetMinX(br) < CGRectGetMaxX(f) && CGRectGetMinY(br) <= CGRectGetMinY(pr)) {
                CGFloat gap = CGRectGetMinY(pr) - CGRectGetMaxY(br), over = MAX(0, CGRectGetMinY(pr) - CGRectGetMinY(f));
                if (gap < 0) cut = CGRectGetMaxY(br) - MAX(0, over + gap) - CGRectGetMinY(f);
            }
        }
    }
    if (cut >= f.size.height - 1) alpha = 0;
    CGRect cur = d.frame;
    BOOL moved = fabs(cur.origin.x - f.origin.x) > 0.2 || fabs(cur.origin.y - f.origin.y) > 0.2 ||
                 fabs(cur.size.width - f.size.width) > 0.2 || fabs(cur.size.height - f.size.height) > 0.2;
    if (!moved && fabs(d.alpha - alpha) <= 0.01 && !d.layer.mask && cut <= 0.5) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (moved) d.frame = f;
    if (fabs(d.alpha - alpha) > 0.01) d.alpha = alpha;
    if (cut <= 0.5) {
        if (d.layer.mask) d.layer.mask = nil;
    } else {
        static CGColorRef black;
        if (!black) { CGFloat c[4] = {0, 0, 0, 1}; CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB(); black = CGColorCreate(sp, c); CGColorSpaceRelease(sp); }
        CALayer *m = [d.layer.mask.name isEqualToString:@"cld.barcut"] ? d.layer.mask : [CALayer layer];
        m.name = @"cld.barcut";
        m.backgroundColor = black;
        m.frame = CGRectMake(0, cut, f.size.width, MAX(0, f.size.height - cut));
        d.layer.mask = m;
    }
    if (d.kind == kRaysKind) CLDRaysLayout(d, pic, f.size);
    [CATransaction commit];
}

@interface CLDDecoClock : NSObject
@end
static CADisplayLink *gDecoLink;
static CFTimeInterval gDecoSheetCheckAt;
static BOOL gDecoSheetUp;
static void CLDDecoSweep(void) {
    if (gAvatarSuspended || !CLDVisualAppReady()) return;
    for (CLDFrameDeco *d in gDecos.allObjects) { d.coveredAt = 0; CLDLayoutDeco(d); }
    if (!gDecos.count) { [gDecoLink invalidate]; gDecoLink = nil; }
}
@implementation CLDDecoClock
- (void)tick:(CADisplayLink *)link {
    if (gAvatarSuspended || !CLDVisualAppReady()) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gDecoSheetCheckAt > 0.5) {
        extern BOOL CLDSystemSheetUp(void);
        gDecoSheetCheckAt = now;
        gDecoSheetUp = CLDSystemSheetUp();
    }
    if (gDecoSheetUp) return;
    if (!gDecos.count) { [gDecoLink invalidate]; gDecoLink = nil; return; }
    for (CLDFrameDeco *d in gDecos.allObjects) CLDLayoutDeco(d);
}
@end
static void CLDDecoClockStart(void) {
    if (gAvatarSuspended || !CLDVisualAppReady() || !gDecos.count) return;
    static CFRunLoopObserverRef obs;
    if (!obs) {
        obs = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeWaiting, true, 1999000,
                                                 ^(__unused CFRunLoopObserverRef o, __unused CFRunLoopActivity a) {
            if (gAvatarSuspended || !CLDVisualAppReady() || !gDecos.count || gDecoSheetUp) return;
            @try { for (CLDFrameDeco *d in gDecos.allObjects) CLDLayoutDeco(d); } @catch (__unused NSException *e) {}
        });
        CFRunLoopAddObserver(CFRunLoopGetMain(), obs, kCFRunLoopCommonModes);
    }
    if (gDecoLink) return;
    static CLDDecoClock *clock;
    if (!clock) clock = [CLDDecoClock new];
    gDecoLink = [CADisplayLink displayLinkWithTarget:clock selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gDecoLink.preferredFrameRateRange = CAFrameRateRangeMake(30, 120, 120);
    [gDecoLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

static const void *kScrollDecosKey = &kScrollDecosKey;
static void CLDFollowScrolls(CLDFrameDeco *d, UIView *pic, UIView *host) {
    for (UIView *v = pic.superview; v && v != host; v = v.superview) {
        if (![v isKindOfClass:UIScrollView.class]) continue;
        NSHashTable *t = objc_getAssociatedObject(v, kScrollDecosKey);
        if (!t) { t = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(v, kScrollDecosKey, t, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        if (![t containsObject:d]) [t addObject:d];
    }
}

static void CLDPlaceDecoKind(UIView *pic, NSInteger kind) {
    if (kind > 100 && kind != kRaysKind) kind = 0;
    BOOL on = kind > 0 && !CLDInBanner(pic);
    if (!NSThread.isMainThread) return;
    if (on && pic.window && (gAvatarSuspended || !CLDVisualWindowReady(pic.window))) return;
    CLDFrameDeco *d = objc_getAssociatedObject(pic, kDecoKey);
    CGFloat w = pic.bounds.size.width, h = pic.bounds.size.height;
    if (!on) objc_setAssociatedObject(pic, kWantDecoKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    else if (pic.window) objc_setAssociatedObject(pic, kWantDecoKey, @(kind), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (on && (!CLDFrameKindValid(kind) || w < 22 || w > 260 || fabs(w - h) > 3 || !pic.window)) on = NO;
    UIView *host = on ? CLDDecoHost(pic, kind) : nil;
    if (!host) { if (d) CLDDropDeco(d); return; }
    if (!d) {
        d = [CLDFrameDeco new];
        d.userInteractionEnabled = NO;
        d.layer.contentsGravity = kCAGravityResize;
        d.layer.name = @"cld.frame";
        d.picture = pic;
        objc_setAssociatedObject(pic, kDecoKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gDecos) gDecos = [NSHashTable weakObjectsHashTable];
        [gDecos addObject:d];
    }
    if (d.kind != kind) {
        UIImage *img = CLDFrameImage(kind);
        if (kind == kRaysKind) {
            d.layer.contents = nil;
            CALayer *rays = [CALayer layer];
            rays.name = @"cld.rays";
            rays.contents = (__bridge id)img.CGImage;
            rays.contentsScale = img.scale ?: 1;
            rays.contentsGravity = kCAGravityResize;
            for (CALayer *old in [d.layer.sublayers copy]) if ([old.name isEqualToString:@"cld.rays"]) [old removeFromSuperlayer];
            [d.layer addSublayer:rays];
        } else {
            d.layer.contents = (__bridge id)img.CGImage;
            d.layer.contentsScale = img.scale ?: 1;
        }
        d.kind = kind;
    }
    if (d.layer.mask && ![d.layer.mask.name isEqualToString:@"cld.barcut"]) d.layer.mask = nil;
    {
        UIView *note = CLDNoteBubbleNear(pic);
        CLDAvatarWeakBox *nb = objc_getAssociatedObject(d, kNoteKey);
        if (!nb) { nb = [CLDAvatarWeakBox new]; objc_setAssociatedObject(d, kNoteKey, nb, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        nb.obj = note;
    }
    if (d.superview != host) [host addSubview:d];
    d.layer.zPosition = 50;
    CLDFollowScrolls(d, pic, host);
    CLDLayoutDeco(d);
    CLDDecoClockStart();
    __weak CLDFrameDeco *wd = d;
    dispatch_async(dispatch_get_main_queue(), ^{ CLDFrameDeco *s = wd; if (s) CLDLayoutDeco(s); });
}

static BOOL CLDHooksOn(void) {
    if (CLDActive() || gFrame > 0 || gSocialFrames) return YES;
    static CFTimeInterval last;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - last > 3) { last = now; @try { gSocialFrames = [CLDRegistry.shared anyFrames]; } @catch (__unused NSException *e) {} }
    return gSocialFrames;
}

static inline CGPoint CLDFramePoint(CGFloat angle, CGFloat radius) {
    return CGPointMake(cos(angle) * radius, sin(angle) * radius);
}

static CGFloat CLDFrameRadius(CGPathRef contour, CGFloat angle, CGFloat radius) {
    if (!contour) return radius;
    CGFloat lo = 0, hi = radius * 1.5;
    for (NSInteger i = 0; i < 10; i++) {
        CGFloat mid = (lo + hi) / 2;
        if (CGPathContainsPoint(contour, NULL, CLDFramePoint(angle, mid), false)) lo = mid;
        else hi = mid;
    }
    return (lo + hi) / 2;
}

static const CGFloat kAngelSpan = 1.56;

CGRect CLDAvatarFrameRect(CGRect avatarRect) {
    CGFloat side = MIN(avatarRect.size.width, avatarRect.size.height) * kAngelSpan;
    return CGRectMake(CGRectGetMidX(avatarRect) - side / 2, CGRectGetMidY(avatarRect) - side / 2, side, side);
}

static void CLDDrawAngelArtwork(CGContextRef context, CGPathRef contour, CGFloat radius);

typedef NS_ENUM(NSInteger, CLDAvatarFrameMotif) {
    CLDFrameHalo, CLDFrameGeass, CLDFrameLeaves, CLDFrameOrbit, CLDFrameGlass,
    CLDFrameSakura, CLDFrameSeigaiha, CLDFrameKintsugi, CLDFrameShoji, CLDFrameMotifCount,
};

static void CLDPositionFrameMotif(CGContextRef context, CGPathRef contour, CGFloat radius, CGFloat angle, CGFloat gap) {
    CGPoint point = CLDFramePoint(angle, CLDFrameRadius(contour, angle, radius) + gap);
    CGContextTranslateCTM(context, point.x, point.y);
    CGContextRotateCTM(context, angle + M_PI_2);
}

#import "CLDJapaneseFrames.h"

static void CLDDrawSakuraFrame(CGContextRef context, CGPathRef contour, CGFloat radius, CGColorRef accent, CGColorRef light) {
    const CGFloat angles[] = {-2.25, -1.86, 0.80, 1.23};
    CGContextSetLineWidth(context, 1.35);
    for (NSInteger i = 0; i < 4; i += 2) {
        CGFloat angle = angles[i], next = angles[i + 1];
        CGPoint start = CLDFramePoint(angle, CLDFrameRadius(contour, angle, radius) + 10);
        CGPoint end = CLDFramePoint(next, CLDFrameRadius(contour, next, radius) + 8);
        CGFloat middle = (angle + next) / 2;
        CGPoint bend = CLDFramePoint(middle, CLDFrameRadius(contour, middle, radius) + 16);
        CGContextMoveToPoint(context, start.x, start.y);
        CGContextAddQuadCurveToPoint(context, bend.x, bend.y, end.x, end.y);
        CGContextStrokePath(context);
    }
    for (NSInteger i = 0; i < 4; i++) {
        CGContextSaveGState(context);
        CLDPositionFrameMotif(context, contour, radius, angles[i], i % 2 == 0 ? 10 : 8);
        CGContextScaleCTM(context, i % 2 == 0 ? 1 : 0.69, i % 2 == 0 ? 1 : 0.69);
        CGContextSetFillColorWithColor(context, accent);
        for (NSInteger petal = 0; petal < 5; petal++) {
            CGContextFillEllipseInRect(context, CGRectMake(-2.2, -7, 4.4, 7.8));
            CGContextRotateCTM(context, 2 * M_PI / 5);
        }
        CGContextSetFillColorWithColor(context, light);
        CGContextFillEllipseInRect(context, CGRectMake(-1.3, -1.3, 2.6, 2.6));
        CGContextRestoreGState(context);
    }
}

static void CLDDrawSeigaihaFrame(CGContextRef context, CGPathRef contour, CGFloat radius) {
    CGContextSetLineWidth(context, 1.25);
    for (NSInteger i = 0; i < 8; i++) {
        CGContextSaveGState(context);
        CLDPositionFrameMotif(context, contour, radius, i * M_PI_4 + M_PI / 8, 6);
        for (NSInteger ring = 1; ring <= 3; ring++) {
            CGContextAddArc(context, 0, 1, ring * 3.2, M_PI, 2 * M_PI, 0);
            CGContextStrokePath(context);
        }
        CGContextRestoreGState(context);
    }
}

static void CLDDrawKintsugiFrame(CGContextRef context, CGPathRef contour, CGFloat radius, CGColorRef accent, CGColorRef light) {
    const CGFloat angles[] = {-2.76, -1.12, -0.18, 1.36, 2.38};
    for (NSInteger i = 0; i < 5; i++) {
        CGContextSaveGState(context);
        CLDPositionFrameMotif(context, contour, radius, angles[i], 2);
        if (i % 2) CGContextScaleCTM(context, -1, 1);
        CGContextSetLineJoin(context, kCGLineJoinRound);
        CGContextSetStrokeColorWithColor(context, light);
        CGContextSetLineWidth(context, 1.9);
        CGContextMoveToPoint(context, -10, -11);
        CGContextAddLineToPoint(context, -4, -7);
        CGContextAddLineToPoint(context, -5, -4);
        CGContextAddLineToPoint(context, 0, -5);
        CGContextAddLineToPoint(context, 5, 2);
        CGContextStrokePath(context);
        CGContextSetStrokeColorWithColor(context, accent);
        CGContextSetLineWidth(context, 1);
        CGContextMoveToPoint(context, 0, -5);
        CGContextAddLineToPoint(context, 3, -9);
        CGContextAddLineToPoint(context, 9, -10);
        CGContextStrokePath(context);
        CGContextRestoreGState(context);
    }
}

static void CLDDrawShojiFrame(CGContextRef context, CGPathRef contour, CGFloat radius) {
    for (NSInteger i = 0; i < 4; i++) {
        CGContextSaveGState(context);
        CLDPositionFrameMotif(context, contour, radius, i * M_PI_2, 9);
        CGContextSetLineWidth(context, 1.5);
        CGContextAddRect(context, CGRectMake(-10, -5, 20, 10));
        CGContextDrawPath(context, kCGPathFillStroke);
        for (NSInteger divider = -1; divider <= 1; divider++) {
            CGContextMoveToPoint(context, divider * 5, -5);
            CGContextAddLineToPoint(context, divider * 5, 5);
        }
        CGContextMoveToPoint(context, -10, 0);
        CGContextAddLineToPoint(context, 10, 0);
        CGContextStrokePath(context);
        CGContextRestoreGState(context);
    }
}

NSInteger CLDAvatarFrameKind(NSString *frameID) {
    if (![frameID isKindOfClass:NSString.class] || !frameID.length) return 0;
    NSUInteger i = [@[@"rays", @"geass", @"laurel", @"orbit", @"glass", @"sakura", @"seigaiha", @"kintsugi", @"shoji"] indexOfObject:frameID];
    if (i != NSNotFound) return kRaysKind + (NSInteger)i;
    for (NSUInteger j = 0; j < CLDJapaneseFrameCount; j++) {
        if ([frameID isEqualToString:CLDJapaneseFrames[j].ID]) return kRaysKind + CLDFrameMotifCount + (NSInteger)j;
    }
    return 0;
}

NSArray<NSString *> *CLDAvatarExclusiveFrameIDs(void) {
    static NSArray<NSString *> *exclusive;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray<NSString *> *ids = [NSMutableArray arrayWithCapacity:CLDJapaneseFrameCount];
        for (NSUInteger i = 0; i < CLDJapaneseFrameCount; i++) [ids addObject:CLDJapaneseFrames[i].ID];
        exclusive = [ids copy];
    });
    return exclusive;
}

NSString *CLDAvatarFrameName(NSString *frameID) {
    NSInteger motif = CLDAvatarFrameKind(frameID) - kRaysKind;
    NSInteger index = motif - CLDFrameMotifCount;
    if (index >= 0 && (NSUInteger)index < CLDJapaneseFrameCount) {
        const CLDJapaneseFrame *spec = &CLDJapaneseFrames[index];
        return CLDLocalized(spec->english, spec->russian, spec->japanese);
    }
    switch (motif) {
        case CLDFrameHalo: return CLDLocalized(@"Golden Halo", @"Золотой ореол", @"金の光輪");
        case CLDFrameGeass: return CLDLocalized(@"Geass Crest", @"Герб Гиасса", @"ギアスの紋章");
        case CLDFrameLeaves: return CLDLocalized(@"Leaf Wreath", @"Венок из листьев", @"葉の冠");
        case CLDFrameOrbit: return CLDLocalized(@"Jade Orbit", @"Нефритовая орбита", @"翡翠の軌道");
        case CLDFrameGlass: return CLDLocalized(@"Jade Glass", @"Нефритовое стекло", @"翡翠ガラス");
        case CLDFrameSakura: return CLDLocalized(@"Sakura Branch", @"Ветвь сакуры", @"桜の枝");
        case CLDFrameSeigaiha: return CLDLocalized(@"Seigaiha", @"Сэйгайха", @"青海波");
        case CLDFrameKintsugi: return CLDLocalized(@"Kintsugi", @"Кинцуги", @"金継ぎ");
        case CLDFrameShoji: return CLDLocalized(@"Jade Shoji", @"Нефритовые сёдзи", @"翡翠の障子");
        default: return CLDLocalized(@"Avatar frame", @"Рамка аватарки", @"アバターのフレーム");
    }
}

UIImage *CLDAvatarFramePreview(NSInteger kind) {
    return CLDAvatarFrameArtwork(kind, 0, NO);
}

// Render the rim once with the artwork. The same clipped path follows shaped and spinning portraits.
static void CLDDrawFrameRim(CGContextRef context, CGPathRef path, CGPathRef contour,
                            CGFloat radius, UIColor *accent, UIColor *light) {
    CGContextSaveGState(context);
    CGContextSetShadowWithColor(context, CGSizeZero, 0, NULL);
    CGContextSetLineJoin(context, kCGLineJoinRound);
    CGContextSetLineWidth(context, 5);
    CGContextSetStrokeColorWithColor(context, [UIColor.blackColor colorWithAlphaComponent:0.42].CGColor);
    CGContextAddPath(context, path);
    CGContextStrokePath(context);
    CGContextSaveGState(context);
    CGContextSetLineWidth(context, 3.8);
    CGContextAddPath(context, path);
    CGContextReplacePathWithStrokedPath(context);
    CGContextClip(context);
    NSArray *colors = @[(__bridge id)accent.CGColor, (__bridge id)UIColor.whiteColor.CGColor,
                        (__bridge id)light.CGColor, (__bridge id)accent.CGColor,
                        (__bridge id)light.CGColor, (__bridge id)UIColor.whiteColor.CGColor,
                        (__bridge id)accent.CGColor];
    CGFloat stops[] = {0, 0.13, 0.24, 0.50, 0.72, 0.87, 1};
    CGGradientRef gradient = CGGradientCreateWithColors(NULL, (__bridge CFArrayRef)colors, stops);
    if (gradient) {
        CGContextDrawLinearGradient(context, gradient, CGPointMake(-radius, -radius * 0.45),
            CGPointMake(radius, radius * 0.45), kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(gradient);
    }
    CGContextRestoreGState(context);
    CGContextSetFillColorWithColor(context, UIColor.whiteColor.CGColor);
    for (int i = 0; i < 2; ++i) {
        CGContextSaveGState(context);
        CGFloat angle = (i ? 0.72 : -0.28) * M_PI;
        CLDPositionFrameMotif(context, contour, radius, angle, 3.2);
        CGFloat length = i ? 2.8 : 3.8;
        CGContextSetShadowWithColor(context, CGSizeZero, 2, accent.CGColor);
        for (int k = 0; k < 8; ++k) {
            CGPoint point = CLDFramePoint(k * M_PI_4, k % 2 ? length * 0.30 : length);
            if (k) CGContextAddLineToPoint(context, point.x, point.y);
            else CGContextMoveToPoint(context, point.x, point.y);
        }
        CGContextClosePath(context);
        CGContextFillPath(context);
        CGContextRestoreGState(context);
    }
    CGContextRestoreGState(context);
}

UIImage *CLDAvatarFrameArtwork(NSInteger kind, NSInteger shape, BOOL spin) {
    if (kind < kRaysKind) return CLDFrameImage(kind);
    CLDAvatarFrameMotif motif = (CLDAvatarFrameMotif)(kind - kRaysKind);
    NSInteger index = motif - CLDFrameMotifCount;
    if (index >= 0 && (NSUInteger)index >= CLDJapaneseFrameCount) return nil;
    const CLDJapaneseFrame *spec = index >= 0 ? &CLDJapaneseFrames[index] : NULL;
    static NSCache<NSNumber *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 10; });
    NSNumber *key = @((kind - kRaysKind) * 32 + (shape >= 0 && shape <= 9 ? shape : 1) * 2 + !!spin);
    UIImage *cached = [cache objectForKey:key];
    if (cached) return cached;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.scale = 3;
    format.opaque = NO;
    const CGFloat radius = 50, span = 2 * radius * kAngelSpan, center = span / 2;
    UIImage *image = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(span, span) format:format] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGContextRef c = rc.CGContext;
        CGContextTranslateCTM(c, center, center);
        CGRect portrait = CGRectMake(-radius, -radius, 2 * radius, 2 * radius);
        UIBezierPath *path = spin ? [CLDShapes spinPathForShape:shape inRect:portrait] : [CLDShapes avatarPathForShape:shape inRect:portrait];
        CGPathRef contour = shape == 0 ? NULL : path.CGPath;
        UIBezierPath *outside = [UIBezierPath bezierPathWithRect:CGRectMake(-center, -center, span, span)];
        [outside appendPath:path];
        outside.usesEvenOddFillRule = YES;
        [outside addClip];
        uint32_t accentHex = 0x47A76A, lightHex = 0xC8E8D0;
        switch (motif) {
            case CLDFrameHalo: accentHex = 0xC6A46A; lightHex = 0xEED9A9; break;
            case CLDFrameSakura: accentHex = 0xD66A91; lightHex = 0xF7DCE4; break;
            case CLDFrameSeigaiha: accentHex = 0x459D92; lightHex = 0xB4E5D7; break;
            case CLDFrameKintsugi: accentHex = 0xCF9B58; lightHex = 0xFFE2A9; break;
            default: break;
        }
        UIColor *accent = [CLDTheme colorFromHex:spec ? spec->accent : accentHex];
        UIColor *light = [CLDTheme colorFromHex:spec ? spec->light : lightHex];
        CGContextSetShadowWithColor(c, CGSizeZero, 3, accent.CGColor);
        CGContextSetStrokeColorWithColor(c, light.CGColor);
        CGContextSetFillColorWithColor(c, accent.CGColor);
        CGContextSetLineWidth(c, 2);
        if (spec) {
            CLDDrawJapaneseFrame(c, contour, radius, spec, accent.CGColor, light.CGColor);
        } else if (motif == CLDFrameSakura) {
            CLDDrawSakuraFrame(c, contour, radius, accent.CGColor, light.CGColor);
        } else if (motif == CLDFrameSeigaiha) {
            CLDDrawSeigaihaFrame(c, contour, radius);
        } else if (motif == CLDFrameKintsugi) {
            CLDDrawKintsugiFrame(c, contour, radius, accent.CGColor, light.CGColor);
        } else if (motif == CLDFrameShoji) {
            CLDDrawShojiFrame(c, contour, radius);
        } else if (motif == CLDFrameHalo) {
            CLDDrawAngelArtwork(c, contour, radius);
        } else if (motif == CLDFrameLeaves) {
            for (NSInteger side = -1; side <= 1; side += 2) {
                for (NSInteger i = 0; i < 7; i++) {
                    CGFloat a = -0.55 + 0.27 * i;
                    CGFloat r = CLDFrameRadius(contour, atan2(sin(a), side * cos(a)), radius) + 5 + i * 0.55;
                    CGContextSaveGState(c);
                    CGContextTranslateCTM(c, side * cos(a) * r, sin(a) * r);
                    CGContextRotateCTM(c, side * (a + 0.5));
                    CGContextFillEllipseInRect(c, CGRectMake(-3, -6, 6, 12));
                    CGContextRestoreGState(c);
                }
            }
        } else if (motif == CLDFrameGeass) {
            for (NSInteger i = 0; i < 8; i++) {
                CGFloat angle = i * M_PI_4;
                CGFloat edge = CLDFrameRadius(contour, angle - M_PI_2, radius);
                CGContextSaveGState(c);
                CGContextRotateCTM(c, angle);
                CGContextMoveToPoint(c, -8, -edge - 3);
                CGContextAddLineToPoint(c, 0, -edge - 13);
                CGContextAddLineToPoint(c, 8, -edge - 3);
                CGContextStrokePath(c);
                CGContextRestoreGState(c);
            }
        } else if (motif == CLDFrameOrbit) {
            for (NSInteger i = 0; i < 3; i++) {
                CGFloat start = i * 2 * M_PI / 3;
                for (NSInteger j = 0; j <= 24; j++) {
                    CGFloat angle = start + 1.48 * j / 24;
                    CGPoint point = CLDFramePoint(angle, CLDFrameRadius(contour, angle, radius) + 7);
                    if (j == 0) CGContextMoveToPoint(c, point.x, point.y);
                    else CGContextAddLineToPoint(c, point.x, point.y);
                }
                CGContextStrokePath(c);
                CGFloat angle = start + 1.65;
                CGPoint dot = CLDFramePoint(angle, CLDFrameRadius(contour, angle, radius) + 7);
                CGContextFillEllipseInRect(c, CGRectMake(dot.x - 2, dot.y - 2, 4, 4));
            }
        } else {
            for (NSInteger i = 0; i < 4; i++) {
                CGFloat angle = i * M_PI_2 + M_PI_4;
                CGFloat edge = CLDFrameRadius(contour, angle - M_PI_2, radius);
                CGContextSaveGState(c);
                CGContextRotateCTM(c, angle);
                CGContextSetAlpha(c, 0.8);
                CGContextMoveToPoint(c, -18, -edge - 3);
                CGContextAddLineToPoint(c, -16, -edge - 8);
                CGContextAddLineToPoint(c, 16, -edge - 8);
                CGContextAddLineToPoint(c, 18, -edge - 3);
                CGContextClosePath(c);
                CGContextDrawPath(c, kCGPathFillStroke);
                CGContextRestoreGState(c);
            }
        }
        CLDDrawFrameRim(c, path.CGPath, contour, radius, accent, light);
    }];
    [cache setObject:image forKey:key];
    return image;
}
NSInteger CLDAvatarFrameCount(void) { return CLD_FRAME_COUNT; }

static const void *kTargetKey = &kTargetKey;
static const void *kProfileAvatarOwner = &kProfileAvatarOwner;

static UIView *CLDProfileAvatarHost(UIView *picture) {
    for (UIView *view = picture; view && view.window == picture.window; view = view.superview) {
        CLDAvatarWeakBox *target = objc_getAssociatedObject(view, kTargetKey);
        if (target.obj != picture) continue;
        CLDAvatarWeakBox *box = objc_getAssociatedObject(view, kProfileAvatarOwner);
        UIViewController *owner = box.obj;
        UIView *header = owner.viewIfLoaded;
        if (header.window && [view isDescendantOfView:header]) return view;
    }
    return nil;
}

id CLDProfileHeaderComponent(UIView *header);
static const void *kLastProfileUID = &kLastProfileUID;

static uint64_t CLDFrameUID(id raw) {
    if ([raw isKindOfClass:NSNumber.class]) {
        if (CFGetTypeID((__bridge CFTypeRef)raw) == CFBooleanGetTypeID()) return 0;
        raw = [raw stringValue];
    }
    if (![raw isKindOfClass:NSString.class] || ![raw length] || [raw length] > 20) return 0;
    const char *text = [raw UTF8String];
    return text && strlen(text) == [raw length] ? CLDFrameParseUID(text) : 0;
}

static uint64_t CLDFrameUser(id user) {
    for (NSString *key in @[@"userID", @"uid", @"userId"]) {
        id raw = CLDKV(user, key);
        if (raw) return CLDFrameUID(raw);
    }
    return 0;
}

// Use the current owner rather than the identity supplied to a previous layout or completion.
static uint64_t CLDLiveFrameOwner(UIView *picture, UIView **source) {
    if (!picture.window || ![picture isKindOfClass:UIImageView.class] || !((UIImageView *)picture).image) return 0;
    static Class profileClass, avatarClass, feedClass, messageClass, commentClass, shareClass, otherClass, homeClass;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        profileClass = NSClassFromString(@"TTKProfileAvatarContainerView");
        avatarClass = NSClassFromString(@"TTKAvatarAvatarView");
        feedClass = NSClassFromString(@"AWEPlayInteractionUserAvatarView");
        messageClass = NSClassFromString(@"AWEIMAvatarView");
        commentClass = NSClassFromString(@"_TtC17TikTokCommentImpl23TTKCommentNewAvatarView");
        shareClass = NSClassFromString(@"AWEProfileShareAvatarHeaderView");
        otherClass = NSClassFromString(@"TTKProfileOtherViewController");
        homeClass = NSClassFromString(@"TTKProfileHomeViewController");
    });
    CLDFrameIdentity identity = {0};
    UIView *owner = nil, *v = picture;
    for (int i = 0; v && i < 16; ++i, v = v.superview) {
        if ([v isKindOfClass:profileClass]) {
            CLDAvatarWeakBox *box = objc_getAssociatedObject(v, kProfileAvatarOwner);
            UIViewController *profile = box.obj;
            CLDAvatarWeakBox *target = objc_getAssociatedObject(v, kTargetKey);
            if (!profile || target.obj != picture || ![v isDescendantOfView:profile.viewIfLoaded]) return 0;
            identity.profileView = true;
            identity.profile = CLDFrameUser(CLDKV(profile, @"user"));
            identity.account = CLDFrameUID(CLDCurrentTikTokUID());
            identity.otherPage = [profile isKindOfClass:otherClass];
            identity.homePage = !identity.otherPage && [profile isKindOfClass:homeClass];
            if (identity.profile != [objc_getAssociatedObject(profile, kLastProfileUID) unsignedLongLongValue]) return 0;
            for (UIView *part = v; part && part != profile.viewIfLoaded; part = part.superview) {
                id component = CLDProfileHeaderComponent(part);
                if (!component) continue;
                id user = CLDKV(CLDKV(component, @"profileContext"), @"currentPageUser");
                identity.page = CLDFrameUser(user);
                if (user && !identity.page) return 0;
                break;
            }
            owner = v;
            break;
        }
        if ([v isKindOfClass:UITableViewCell.class] || [v isKindOfClass:UICollectionViewCell.class]) break;
        uint64_t model = 0;
        if ([v isKindOfClass:avatarClass]) model = CLDFrameUID(CLDKV(CLDKV(v, @"props"), @"uid"));
        else if ([v isKindOfClass:feedClass]) model = CLDFrameUser(CLDKV(CLDKV(v, @"model"), @"author"));
        else if ([v isKindOfClass:messageClass]) model = CLDFrameUID(CLDKV(CLDKV(v, @"model"), @"ttkAvatarUserID"));
        else if ([v isKindOfClass:commentClass]) model = CLDFrameUID(CLDKV(v, @"userID"));
        else if ([v isKindOfClass:shareClass]) model = CLDFrameUser(CLDKV(v, @"user"));
        else continue;
        if (!model || (identity.model && identity.model != model)) return 0;
        identity.model = model;
        owner = v;
    }
    if (source) *source = owner;
    return CLDFrameResolve(identity);
}

static void CLDDropStaleBorders(UIView *root, UIView *target, int depth) {
    for (UIView *s in root.subviews) {
        if (s != target && objc_getAssociatedObject(s, kBorderKey)) CLDSetBorder(s, NO);
        if (depth > 0 && s != target) CLDDropStaleBorders(s, target, depth - 1);
    }
}

static NSInteger CLDFrameKindForUID(uint64_t uid) {
    if (!uid) return 0;
    return CLDAvatarFrameKind([CLDRegistry.shared frameIDForUID:@(uid).stringValue]);
}

static void CLDRelayout(UIView *v);
static void CLDRefreshVisibleAvatars(void);
static CLDVisualWork gAvatarRelayoutWork;

static void CLDRelayoutAllSoon(void) {
    if (gAvatarSuspended || !CLDVisualAppReady()) return;
    uint64_t generation = CLDVisualSchedule(&gAvatarRelayoutWork);
    if (!generation) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!CLDVisualTake(&gAvatarRelayoutWork, generation) || gAvatarSuspended || !CLDVisualAppReady()) return;
        CLDRefreshVisibleAvatars();
    });
}
@interface CLDFrameBinding : NSObject
@property(nonatomic, weak) UIView *owner;
@property(nonatomic, weak) UIImage *image;
@property(nonatomic) uint64_t uid;
@property(nonatomic, strong) CALayer *layer;
@end
@implementation CLDFrameBinding
- (void)dealloc {
    // The overlay may have a different parent from the avatar being recycled.
    CALayer *layer = _layer;
    if (NSThread.isMainThread) [layer removeFromSuperlayer];
    else dispatch_async(dispatch_get_main_queue(), ^{ [layer removeFromSuperlayer]; });
}
@end

static const void *kAngelKey = &kAngelKey;
static const void *kCellPicturesKey = &kCellPicturesKey;
static NSHashTable<UIView *> *gAngelPics;
static CADisplayLink *gAngelLink;

static void CLDDrawAngelArtwork(CGContextRef context, CGPathRef contour, CGFloat radius) {
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    const CGFloat stops[] = {0, 1};
    const CGFloat colors[] = {0.94, 0.85, 0.66, 0.92, 0.78, 0.63, 0.40, 0};
    CGGradientRef gradient = CGGradientCreateWithColorComponents(space, colors, stops, 2);
    __block uint32_t seed = 0xA11E1C05;
    CGFloat (^random)(void) = ^CGFloat { seed = seed * 1664525u + 1013904223u; return (seed >> 8) / (CGFloat)(1 << 24); };
    CGFloat limit = radius * kAngelSpan - 4;
    for (NSInteger i = 0; i < 24; i++) {
        CGFloat angle = i * 2 * M_PI / 24 + random() * 0.07;
        CGFloat edge = CLDFrameRadius(contour, angle, radius);
        CGFloat reach = MIN(limit - edge, radius * (0.12 + random() * 0.19));
        CGFloat width = 0.022 + random() * 0.023;
        CGPoint first = CLDFramePoint(angle - width, CLDFrameRadius(contour, angle - width, radius) - 0.5);
        CGPoint last = CLDFramePoint(angle + width, CLDFrameRadius(contour, angle + width, radius) - 0.5);
        CGPoint root = CLDFramePoint(angle, edge), tip = CLDFramePoint(angle, edge + reach);
        CGContextSaveGState(context);
        CGContextBeginPath(context);
        CGContextMoveToPoint(context, first.x, first.y);
        CGContextAddLineToPoint(context, tip.x, tip.y);
        CGContextAddLineToPoint(context, last.x, last.y);
        CGContextClosePath(context);
        CGContextClip(context);
        CGContextDrawLinearGradient(context, gradient, root, tip, kCGGradientDrawsBeforeStartLocation);
        CGContextRestoreGState(context);
    }
    for (NSInteger i = 0; i < 9; i++) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        CGFloat angle = random() * 2 * M_PI;
        CGFloat distance = MIN(limit, CLDFrameRadius(contour, angle, radius) + radius * (0.15 + random() * 0.2));
        CGFloat size = (0.9 + random() * 1.5) * 0.65;
        CGPoint dot = CLDFramePoint(angle, distance);
        CGContextSetRGBFillColor(context, 1, 0.92, 0.65, 0.55 + random() * 0.45);
        CGContextFillEllipseInRect(context, CGRectMake(dot.x - size, dot.y - size, 2 * size, 2 * size));
    }
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);
}

static UIView *CLDShapedPicture(UIView *pic) {
    CGSize size = pic.bounds.size;
    for (NSInteger i = 0; pic && i < 4; i++, pic = pic.superview) {
        if (fabs(pic.bounds.size.width - size.width) > 1.5 || fabs(pic.bounds.size.height - size.height) > 1.5) break;
        CLDAvatarMaskState *state = objc_getAssociatedObject(pic, kMaskKey);
        CAShapeLayer *mask = state.shape;
        if (mask && pic.layer.mask == mask && mask.path) return pic;
    }
    return nil;
}

static BOOL CLDIsListCell(UIView *v) {
    if ([v isKindOfClass:UICollectionViewCell.class] || [v isKindOfClass:UITableViewCell.class]) return YES;
    UIView *up = v.superview;
    return ([up isKindOfClass:UICollectionViewCell.class] && ((UICollectionViewCell *)up).contentView == v)
        || ([up isKindOfClass:UITableViewCell.class] && ((UITableViewCell *)up).contentView == v);
}
static UIView *CLDAngelHost(UIView *pic, UIView **blockOut) {
    CGFloat D = MIN(pic.bounds.size.width, pic.bounds.size.height);
    UIView *block = pic, *host = pic.superview, *firstBig = nil, *firstBlock = nil;
    for (int i = 0; host && i < 7; i++, block = host, host = host.superview) {
        if ([host isKindOfClass:UIWindow.class]) break;
        if (CLDClips(host) && (CLDIsListCell(host) || [host isKindOfClass:UIScrollView.class])) {
            *blockOut = block;
            return host;
        }
        BOOL big = host.bounds.size.width >= D * 1.08 && host.bounds.size.height >= D * 1.08;
        if (!big) continue;
        if (!firstBig) { firstBig = host; firstBlock = block; }
        if (!CLDClips(host)) { *blockOut = block; return host; }
        if (host.bounds.size.width > D * 4) break;
    }
    *blockOut = firstBlock;
    return firstBig;
}

static CGFloat CLDAngelAlpha(UIView *pic, UIView *host) {
    CGFloat a = 1;
    for (UIView *v = pic; v && v != host; v = v.superview) {
        if (v.hidden) return 0;
        a *= v.alpha;
    }
    return a;
}

static void CLDAngelFollow(UIView *pic);
@interface CLDAngelClock : NSObject
@end
@implementation CLDAngelClock
- (void)tick:(CADisplayLink *)l {
    if (gAvatarSuspended || !CLDVisualAppReady()) return;
    NSArray *pics = gAngelPics.allObjects;
    if (!pics.count) { [gAngelLink invalidate]; gAngelLink = nil; return; }
    for (UIView *p in pics) CLDAngelFollow(p);
}
@end

static void CLDAngelClockStart(void) {
    if (gAvatarSuspended || !CLDVisualAppReady() || gAngelLink || !gAngelPics.count) return;
    static CLDAngelClock *clock;
    if (!clock) clock = [CLDAngelClock new];
    gAngelLink = [CADisplayLink displayLinkWithTarget:clock selector:@selector(tick:)];
    if (@available(iOS 15.0, *)) gAngelLink.preferredFrameRateRange = CAFrameRateRangeMake(24, 60, 30);
    [gAngelLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

static void CLDAngelOff(UIView *pic) {
    CLDFrameBinding *binding = objc_getAssociatedObject(pic, kAngelKey);
    if (!binding) return;
    [binding.layer removeFromSuperlayer];
    objc_setAssociatedObject(pic, kAngelKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gAngelPics removeObject:pic];
}

static BOOL CLDFrameBindingMatches(UIView *pic, CLDFrameBinding *binding, BOOL checkGrant) {
    if (!binding) return NO;
    UIView *owner = nil;
    uint64_t uid = CLDLiveFrameOwner(pic, &owner);
    if (!CLDFrameMayRetain(binding.uid, uid,
        uid && ((UIImageView *)pic).image == binding.image, owner && owner == binding.owner)) return NO;
    return !checkGrant || [[binding.layer valueForKey:@"cldKind"] integerValue] == CLDFrameKindForUID(uid);
}

static void CLDPruneFrames(BOOL checkGrant) {
    for (UIView *pic in gAngelPics.allObjects) {
        CLDFrameBinding *binding = objc_getAssociatedObject(pic, kAngelKey);
        if (!CLDFrameBindingMatches(pic, binding, checkGrant)) CLDAngelOff(pic);
    }
}

void CLDAvatarClearFramesIn(UIView *container) {
    if (!container || !NSThread.isMainThread) return;
    for (UIView *pic in gAngelPics.allObjects) {
        if (pic == container || [pic isDescendantOfView:container]) CLDAngelOff(pic);
    }
}

static void CLDTrackFramedCell(UIView *picture) {
    for (UIView *cell = picture.superview; cell; cell = cell.superview) {
        if (![cell isKindOfClass:UITableViewCell.class] && ![cell isKindOfClass:UICollectionViewCell.class]) continue;
        NSHashTable *pictures = objc_getAssociatedObject(cell, kCellPicturesKey);
        if (!pictures) {
            pictures = [NSHashTable weakObjectsHashTable];
            objc_setAssociatedObject(cell, kCellPicturesKey, pictures, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [pictures addObject:picture];
        break;
    }
}

static void CLDResetFramedCell(UIView *cell) {
    NSHashTable *pictures = objc_getAssociatedObject(cell, kCellPicturesKey);
    if (!pictures) return;
    objc_setAssociatedObject(cell, kCellPicturesKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIView *picture in pictures.allObjects) {
        if ([picture isDescendantOfView:cell]) CLDAngelOff(picture);
    }
}

BOOL CLDAvatarProfileChanged(UIViewController *profile) {
    if (!profile || !NSThread.isMainThread) return NO;
    uint64_t uid = profile.viewIfLoaded.window ? CLDFrameUser(CLDKV(profile, @"user")) : 0;
    NSNumber *last = objc_getAssociatedObject(profile, kLastProfileUID);
    if (last && last.unsignedLongLongValue == uid) return NO;
    CLDAvatarClearFramesIn(profile.viewIfLoaded);
    objc_setAssociatedObject(profile, kLastProfileUID, @(uid), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return YES;
}

void CLDAvatarLearnUser(id user, NSString *uid) {
    // Called by the registry before a profile finishes rendering. Never bind a file name to a UID.
    if (!NSThread.isMainThread || !user || !uid.length || !gAngelPics.count) return;
    CLDPruneFrames(NO);
}

static CGRect CLDFrameVisibleBounds(UIView *host) {
    CGRect safe = [host convertRect:host.window.bounds fromView:host.window];
    for (UIView *view = host; view && view != host.window; view = view.superview) {
        if (CLDClips(view)) safe = CGRectIntersection(safe, [view convertRect:view.bounds toView:host]);
        if (CGRectIsEmpty(safe)) break;
    }
    return safe;
}

static void CLDSoftenFrameAxis(CALayer *layer, CGFloat start, CGFloat length, CGFloat safeMin, CGFloat safeMax, BOOL vertical) {
    CGFloat left = MAX(0, (safeMin - start) / length);
    CGFloat right = MIN(1, (safeMax - start) / length);
    CGFloat fade = MIN(7 / length, (right - left) / 2);
    CAGradientLayer *mask = (CAGradientLayer *)layer.mask ?: [CAGradientLayer layer];
    id clear = (__bridge id)UIColor.clearColor.CGColor;
    id solid = (__bridge id)UIColor.whiteColor.CGColor;
    NSArray *colors = @[left > 0 ? clear : solid, solid, solid, right < 1 ? clear : solid];
    if (!layer.mask) {
        mask.startPoint = vertical ? CGPointMake(0.5, 0) : CGPointMake(0, 0.5);
        mask.endPoint = vertical ? CGPointMake(0.5, 1) : CGPointMake(1, 0.5);
        layer.mask = mask;
    }
    if (![mask.colors isEqualToArray:colors]) mask.colors = colors;
    if (!CGRectEqualToRect(mask.frame, layer.bounds)) mask.frame = layer.bounds;
    NSArray *stops = @[@(left), @(left > 0 ? left + fade : 0), @(right < 1 ? right - fade : 1), @(right)];
    if (![mask.locations isEqualToArray:stops]) mask.locations = stops;
}

static void CLDSyncFrameSpin(CALayer *rays, UIView *portrait) {
    NSString *key = @"cld.spin";
    CLDAvatarMaskState *state = objc_getAssociatedObject(portrait, kMaskKey);
    CABasicAnimation *source = (CABasicAnimation *)[portrait.layer animationForKey:key] ?: (CABasicAnimation *)[state.shape animationForKey:key];
    if (!source) {
        if ([rays animationForKey:key]) [rays removeAnimationForKey:key];
        return;
    }
    CFTimeInterval start = [rays convertTime:source.beginTime fromLayer:portrait.layer];
    CFTimeInterval duration = [rays convertTime:source.beginTime + source.duration fromLayer:portrait.layer] - start;
    if (!isfinite(start) || !isfinite(duration) || duration <= 0) return;
    CAAnimation *previous = [rays animationForKey:key];
    if (previous && fabs(previous.beginTime - start) < 0.004 && fabs(previous.duration - duration) < 0.004) return;
    CABasicAnimation *animation = [source copy];
    animation.beginTime = start;
    animation.duration = duration;
    [rays addAnimation:animation forKey:key];
}

static void CLDAngelFollow(UIView *pic) {
    CLDFrameBinding *binding = objc_getAssociatedObject(pic, kAngelKey);
    CALayer *g = binding.layer;
    if (!g) return;
    if (!pic.window || CLDInBanner(pic) || !CLDFrameBindingMatches(pic, binding, NO)) { CLDAngelOff(pic); return; }
    if (gAvatarSuspended || !CLDVisualWindowReady(pic.window)) return;
    UIView *block = nil, *host = CLDAngelHost(pic, &block);
    if (!host || !block) { CLDAngelOff(pic); return; }
    UIView *shaped = CLDShapedPicture(pic);
    UIView *portrait = shaped ?: pic;
    CGRect localFrame = CLDAvatarFrameRect(portrait.bounds);
    CGRect frame = [portrait convertRect:localFrame toView:host];
    CGPoint middle = CGPointMake(CGRectGetMidX(localFrame), CGRectGetMidY(localFrame));
    CGPoint c = [portrait convertPoint:middle toView:host];
    CGPoint x = [portrait convertPoint:CGPointMake(middle.x + 1, middle.y) toView:host];
    CGPoint y = [portrait convertPoint:CGPointMake(middle.x, middle.y + 1) toView:host];
    CGAffineTransform placement = CGAffineTransformMake(x.x - c.x, x.y - c.y, y.x - c.x, y.y - c.y, 0, 0);
    CGFloat D = localFrame.size.width / kAngelSpan;
    CGRect safe = CLDFrameVisibleBounds(host);
    CGFloat alpha = CGRectContainsPoint(safe, c) && !CGRectIsEmpty(frame) && MAX(frame.size.width, frame.size.height) <= 200 * kAngelSpan
        ? CLDAngelAlpha(pic, host) : 0;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (g.superlayer != host.layer || ![[g valueForKey:@"cldBlock"] isEqual:[NSValue valueWithNonretainedObject:block]]) {
        CALayer *below = block.layer;
        for (UIView *s in host.subviews) {
            if (s == block) break;
            CGRect f = s.frame;
            if (!s.hidden && fabs(CGRectGetMidX(f) - c.x) < 3 && fabs(CGRectGetMidY(f) - c.y) < 3 && f.size.width > D * 0.9 && f.size.width < D * 1.7) { below = s.layer; break; }
        }
        [g removeFromSuperlayer];
        [host.layer insertSublayer:g below:below];
        [g setValue:[NSValue valueWithNonretainedObject:block] forKey:@"cldBlock"];
    }
    if (fabs(g.position.x - c.x) > 0.1 || fabs(g.position.y - c.y) > 0.1) g.position = c;
    if (fabs(g.opacity - alpha) > 0.01) g.opacity = alpha;
    CGRect bounds = (CGRect){CGPointZero, frame.size};
    CALayer *base = g.sublayers.firstObject;
    CALayer *rays = base.sublayers.firstObject;
    if (!CGRectEqualToRect(g.bounds, bounds)) {
        g.bounds = bounds;
        base.position = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    }
    CGRect localBounds = (CGRect){CGPointZero, localFrame.size};
    if (!CGRectEqualToRect(base.bounds, localBounds)) {
        base.bounds = localBounds;
        rays.bounds = localBounds;
        rays.position = CGPointMake(CGRectGetMidX(localBounds), CGRectGetMidY(localBounds));
    }
    if (!CGAffineTransformEqualToTransform(base.affineTransform, placement)) base.affineTransform = placement;
    NSInteger shape = shaped && gEnabled ? gShape : 0;
    BOOL spin = shape != 0 && CLDShouldSpinAvatar(shaped);
    NSInteger sig = (shape & 15) | (spin ? 64 : 0);
    NSNumber *lastSignature = [g valueForKey:@"cldSig"];
    if (!lastSignature || lastSignature.integerValue != sig) {
        [g setValue:@(sig) forKey:@"cldSig"];
        UIImage *artwork = CLDAvatarFrameArtwork([[g valueForKey:@"cldKind"] integerValue], shape, spin);
        rays.contents = (__bridge id)artwork.CGImage;
        rays.contentsScale = artwork.scale;
    }
    CLDSyncFrameSpin(rays, spin ? shaped : nil);
    if (alpha > 0 && !CGRectContainsRect(safe, frame)) {
        CLDSoftenFrameAxis(g, CGRectGetMinX(frame), frame.size.width, CGRectGetMinX(safe), CGRectGetMaxX(safe), NO);
        CLDSoftenFrameAxis(g.mask, CGRectGetMinY(frame), frame.size.height, CGRectGetMinY(safe), CGRectGetMaxY(safe), YES);
    } else if (g.mask) g.mask = nil;
    [CATransaction commit];
}

static void CLDAngelSet(UIView *pic) {
    if (!gSocialFrames && gFrame <= 0) { CLDAngelOff(pic); return; }
    UIView *owner = nil;
    uint64_t uid = CLDLiveFrameOwner(pic, &owner);
    CLDFrameBinding *binding = objc_getAssociatedObject(pic, kAngelKey);
    UIImage *image = uid ? ((UIImageView *)pic).image : nil;
    if (binding && !CLDFrameMayRetain(binding.uid, uid, image && image == binding.image, owner && owner == binding.owner)) {
        CLDAngelOff(pic);
        binding = nil;
    }
    if (!uid || !owner || !image || !pic.window || CLDInBanner(pic) || gAvatarSuspended ||
        !CLDVisualWindowReady(pic.window) || pic.bounds.size.width < 18 || fabs(pic.bounds.size.width - pic.bounds.size.height) > 3) {
        CLDAngelOff(pic);
        return;
    }
    NSInteger kind = CLDFrameKindForUID(uid);
    if (!kind) { CLDAngelOff(pic); return; }
    CALayer *g = binding.layer;
    if (g && [[g valueForKey:@"cldKind"] integerValue] != kind) { CLDAngelOff(pic); g = nil; }
    if (!g) {
        g = [CALayer layer];
        g.name = @"cld.angel";
        [g setValue:@(kind) forKey:@"cldKind"];
        CALayer *rays = [CALayer layer];
        rays.contentsGravity = kCAGravityResize;
        if (!CLDTheme.shared.reduceMotion && !CLDPerfMode()) {
            CABasicAnimation *b = [CABasicAnimation animationWithKeyPath:@"opacity"];
            b.fromValue = @0.88;
            b.toValue = @1.0;
            b.duration = 2.6;
            b.autoreverses = YES;
            b.repeatCount = HUGE_VALF;
            CLDCapRate(b, 30);
            b.removedOnCompletion = NO;
            b.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [rays addAnimation:b forKey:@"cld.breathe"];
        }
        CALayer *base = [CALayer layer];
        [base addSublayer:rays];
        [g addSublayer:base];
        binding = [CLDFrameBinding new];
        binding.uid = uid;
        binding.owner = owner;
        binding.image = image;
        binding.layer = g;
        objc_setAssociatedObject(pic, kAngelKey, binding, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDTrackFramedCell(pic);
        if (!gAngelPics) gAngelPics = [NSHashTable weakObjectsHashTable];
        [gAngelPics addObject:pic];
    }
    CLDAngelFollow(pic);
    CLDAngelClockStart();
}

static void CLDShapeAvatarEx(UIView *host, UIView *inner, BOOL byURL) {
    if (!NSThread.isMainThread || !host || gAvatarSuspended) return;
    if (inner && inner != host && ![inner isDescendantOfView:host]) return;
    @try {
        UIWindow *window = host.window ?: inner.window;
        if (window && !CLDVisualWindowReady(window)) return;
        UIImageView *iv = CLDFindImageView(inner ?: host, 3);
        UIView *target = iv ?: inner ?: host;
        BOOL banner = CLDInBanner(target);
        CLDAvatarWeakBox *box = objc_getAssociatedObject(host, kTargetKey);
        UIView *prev = box.obj;
        if (prev && prev != target) {
            CLDSetBorder(prev, NO);
            CLDReleasePictureMasks(prev);
            objc_setAssociatedObject(prev, kSpinPicture, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDAngelOff(prev);
            CLDFrameDeco *old = objc_getAssociatedObject(prev, kDecoKey);
            if (old) CLDDropDeco(old);
            CLDSetBadgeRing(prev, 0);
        }
        if (banner) {
            CLDReleasePictureMasks(target);
            CLDSetBorder(target, NO);
            objc_setAssociatedObject(target, kSpinPicture, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDAngelOff(target);
            box.obj = nil;
            return;
        }
        CLDHideNotesNear(target);
        if (!box) { box = [CLDAvatarWeakBox new]; objc_setAssociatedObject(host, kTargetKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        box.obj = target;
        CLDDropStaleBorders(inner ?: host, target, 4);
        int mine = CLDActive() ? 1 : 0;
        UIView *profile = CLDProfileAvatarHost(target);
        if (mine && !CLDMayShapeAvatar(target)) mine = 0;
        if (mine && byURL && !profile) mine = CLDURLIsAvatar(iv);
        {
            if (profile || !byURL || CLDURLIsAvatar(iv) == 1) CLDAngelSet(target);
            else CLDAngelOff(target);
            if (objc_getAssociatedObject(target, kDecoKey)) CLDPlaceDecoKind(target, 0);
            if (objc_getAssociatedObject(target, kBRingKey)) CLDSetBadgeRing(target, 0);
        }
        if (mine < 0) {
            CLDReleasePictureMasks(target);
            CLDSetBorder(target, NO);
            NSInteger n = [objc_getAssociatedObject(host, kRetryKey) integerValue];
            if (n < 3) {
                objc_setAssociatedObject(host, kRetryKey, @(n + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                __weak UIView *wh = host;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                               dispatch_get_main_queue(), ^{ [wh setNeedsLayout]; });
            }
            return;
        }
        objc_setAssociatedObject(host, kRetryKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGSize s = target.bounds.size;
        objc_setAssociatedObject(target, kSpinPicture, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        int above = 0;
        UIView *child = nil, *v = target;
        for (; v && above <= 3; child = v, v = v.superview) {
            BOOL sameSize = fabs(v.bounds.size.width - s.width) < 1.5 && fabs(v.bounds.size.height - s.height) < 1.5;
            if (v != target && (!sameSize || CLDInBanner(v))) break;
            if (v != target && objc_getAssociatedObject(v, kSpinPicture)) {
                [CLDShapes spinLayer:v.layer seconds:gSpinSecs on:NO];
                objc_setAssociatedObject(v, kSpinPicture, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            BOOL wrap = v != target && !CLDHasOtherContent(v, child) && !CLDHasBadgeIn(v, 3);
            CLDSetMask(v, mine == 1 && (v == target || wrap));
            CLDAvatarMaskState *state = objc_getAssociatedObject(v, kMaskKey);
            if (state && wrap) {
                state.picture = target;
                NSHashTable<UIView *> *wrapped = objc_getAssociatedObject(target, kPictureMasksKey);
                if (!wrapped) {
                    wrapped = [NSHashTable weakObjectsHashTable];
                    objc_setAssociatedObject(target, kPictureMasksKey, wrapped, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
                [wrapped addObject:v];
            }
            if (v == host || above) above++;
        }
        for (int up = 0; v && up < 3 && !CLDInBanner(v); up++, v = v.superview)
            if (objc_getAssociatedObject(v, kMaskKey)) CLDSetMask(v, NO);
        CLDSetBorder(target, mine == 1);
        if (mine == 1) {
            UIView *scope = host;
            for (int i = 0; i < 2 && scope.superview && scope.bounds.size.width < 120; i++) scope = scope.superview;
            CLDFreeAvatarBadges(scope, 5);
        }
        if (objc_getAssociatedObject(target, kAngelKey)) CLDAngelFollow(target);
    } @catch (__unused NSException *e) {}
}

static void CLDShapeAvatar(UIView *host, UIView *inner) {
    CLDShapeAvatarEx(host, inner, NO);
}

static BOOL CLDReapplyProfileAvatar(UIView *picture) {
    if (!objc_getAssociatedObject(picture, kSpinPicture)) return NO;
    UIView *host = CLDProfileAvatarHost(picture);
    if (!host) return NO;
    CLDShapeAvatarEx(host, picture, NO);
    return YES;
}

static void CLDRelayout(UIView *v) {
    [v setNeedsLayout];
    for (UIView *sub in v.subviews) CLDRelayout(sub);
}

static void CLDReadSettings(void) {
    gEnabled = [CLDSettings.shared boolForKey:@"feature.avatarShape"];
    gShape   = [CLDSettings.shared integerForKey:@"avatar.shape"];
    gBorder  = NO;
    gSpin    = [CLDSettings.shared boolForKey:@"avatar.spin"];
    gFrame   = 0;
    @try { gSocialFrames = [CLDRegistry.shared anyFrames]; } @catch (__unused NSException *e) {}
    double secs = [[CLDSettings.shared objectForKey:@"avatar.spinSpeed"] doubleValue];
    gSpinSecs = secs >= 1 && secs <= 30 ? secs : 8;
    unsigned hex = 0;
    NSString *h = [CLDSettings.shared objectForKey:@"avatar.borderColor"];
    if (![h isKindOfClass:NSString.class]) h = nil;
    if (h.length == 6 && [[NSScanner scannerWithString:h] scanHexInt:&hex])
        gBorderColor = [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0 green:((hex >> 8) & 0xFF) / 255.0 blue:(hex & 0xFF) / 255.0 alpha:1];
    else gBorderColor = UIColor.blackColor;
}

static BOOL gAvatarMasksDirty;
static BOOL gAvatarLegacyFramesDirty;

static void CLDRefreshVisibleAvatars(void) {
    if (gAvatarLegacyFramesDirty) {
        gAvatarLegacyFramesDirty = NO;
        CLDDecoSweep();
        for (CALayer *r in gBRings.allObjects) [r removeFromSuperlayer];
    }
    if (gAvatarMasksDirty) {
        gAvatarMasksDirty = NO;
        for (UIView *v in gTouched.allObjects) {
            if (!CLDVisualWindowReady(v.window)) continue;
            BOOL masked = objc_getAssociatedObject(v, kMaskKey) != nil, stroked = objc_getAssociatedObject(v, kBorderKey) != nil;
            BOOL on = CLDActive() && CLDMayShapeAvatar(v);
            if (masked) CLDSetMask(v, on);
            if (stroked || (masked && [v isKindOfClass:UIImageView.class])) CLDSetBorder(v, on);
        }
    }
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (CLDVisualWindowReady(window)) CLDRelayout(window);
        }
    }
}

void CLDAvatarRefresh(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDAvatarRefresh(); });
        return;
    }
    BOOL e = gEnabled, b = gBorder, sp = gSpin, sf = gSocialFrames; NSInteger sh = gShape, fr = gFrame; UIColor *c = gBorderColor; double ss = gSpinSecs;
    CLDReadSettings();
    if (e == gEnabled && sh == gShape && b == gBorder && [c isEqual:gBorderColor] && sp == gSpin && ss == gSpinSecs && fr == gFrame && sf == gSocialFrames) return;
    gAvatarLegacyFramesDirty |= fr != gFrame;
    gAvatarMasksDirty = YES;
    CLDRelayoutAllSoon();
}

void CLDAvatarInit(void) {
    CLDReadSettings();
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                      UIApplicationProtectedDataWillBecomeUnavailable]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            gAvatarSuspended = YES;
            CLDVisualCancel(&gAvatarRelayoutWork);
            [gDecoLink invalidate];
            gDecoLink = nil;
            [gAngelLink invalidate];
            gAngelLink = nil;
            for (UIView *pic in gAngelPics.allObjects) CLDAngelOff(pic);
        }];
    }
    for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIApplicationProtectedDataDidBecomeAvailable,
                                      UISceneDidActivateNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if (!CLDVisualAppReady()) return;
            gAvatarSuspended = NO;
            gAvatarMasksDirty = YES;
            gDecoSheetCheckAt = 0;
            gDecoSheetUp = NO;
            CLDDecoClockStart();
            CLDAngelClockStart();
            CLDRelayoutAllSoon();
        }];
    }
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *x) {
        if (![CLDSettings.shared boolForKey:@"avatar.hideThoughts"]) CLDShowHiddenNotes();
    }];
    for (NSString *n in @[UIKeyboardDidShowNotification, UIKeyboardDidHideNotification, UIKeyboardDidChangeFrameNotification])
        [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *x) {
            if (gFrame > 0 || gSocialFrames) CLDDecoSweep();
        }];
    [NSNotificationCenter.defaultCenter addObserverForName:@"CLDSocialChanged" object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *x) {
        static NSDictionary *lastPicks;
        NSMutableDictionary *picks = [NSMutableDictionary dictionary];
        id meAll = [CLDSettings.shared objectForKey:@"social.meCache"];
        if ([meAll isKindOfClass:NSDictionary.class]) [(NSDictionary *)meAll enumerateKeysAndObjectsUsingBlock:^(id uid, id entry, __unused BOOL *stop) {
            id pick = [entry isKindOfClass:NSDictionary.class] ? entry[@"framePick"] : nil;
            if ([uid isKindOfClass:NSString.class] && [pick isKindOfClass:NSString.class] && [pick length]) picks[uid] = pick;
        }];
        if ([picks isEqualToDictionary:lastPicks ?: @{}]) return;
        lastPicks = [picks copy];
        CLDPruneFrames(YES);
        gSocialFrames = [CLDRegistry.shared anyFrames];
        CLDRelayoutAllSoon();
    }];
    [center addObserverForName:CLDRegistrySharedChangedNotification object:nil queue:NSOperationQueue.mainQueue
                   usingBlock:^(__unused NSNotification *note) {
        BOOL previouslyHadFrames = gSocialFrames;
        CLDPruneFrames(YES);
        gSocialFrames = [CLDRegistry.shared anyFrames];
        if (previouslyHadFrames || gSocialFrames) CLDRelayoutAllSoon();
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification
                                                    object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *n) {
        CLDAvatarRefresh();
    }];
}

static BOOL CLDHideThoughts(void) { return [CLDSettings.shared boolForKey:@"avatar.hideThoughts"]; }
static const void *kThoughtWasKey = &kThoughtWasKey;
%hook TTKStoryNoteBubbleView
- (void)setHidden:(BOOL)hidden {
    %orig(CLDHideThoughts() ? YES : hidden);
}
- (void)didMoveToWindow {
    %orig;
    if (CLDHideThoughts() && ((UIView *)self).window) ((UIView *)self).hidden = YES;
}
%end

%hook TTKThoughtBubbleBackgroundView
- (void)setHidden:(BOOL)hidden {
    if (CLDHideThoughts()) {
        objc_setAssociatedObject(self, kThoughtWasKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        hidden = YES;
    }
    %orig(hidden);
}
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    if (v.window && CLDHideThoughts() && !v.hidden) {
        objc_setAssociatedObject(self, kThoughtWasKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        v.hidden = YES;
    } else if (v.window && !CLDHideThoughts()) {
        NSNumber *was = objc_getAssociatedObject(self, kThoughtWasKey);
        if (was) { objc_setAssociatedObject(self, kThoughtWasKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); v.hidden = was.boolValue; }
    }
}
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    if (CLDHideThoughts() && !v.hidden) v.hidden = YES;
}
%end

%hook UIScrollView
- (void)setContentOffset:(CGPoint)offset {
    %orig;
    if (gFrame <= 0 && !gSocialFrames) return;
    NSHashTable *t = objc_getAssociatedObject(self, kScrollDecosKey);
    if (!t.count) return;
    @try { for (CLDFrameDeco *d in t.allObjects) CLDLayoutDeco(d); } @catch (__unused NSException *e) {}
}
%end

%hook TTKAvatarAvatarView
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil);
}
- (void)setImage:(UIImage *)image {
    %orig;
    CLDShapeAvatar((UIView *)self, nil);
}
%end

// UIKit can recycle a visible cell without detaching its image view from the window.
%hook UITableViewCell
- (void)prepareForReuse {
    CLDResetFramedCell((UIView *)self);
    %orig;
}
%end

%hook UICollectionViewCell
- (void)prepareForReuse {
    CLDResetFramedCell((UIView *)self);
    %orig;
}
%end

%hook TTKCommentAvatarView
- (void)layoutSublayersOfLayer:(CALayer *)layer {
    %orig;
    if (layer == ((UIView *)self).layer) CLDShapeAvatar((UIView *)self, nil);
}
- (void)setImage:(UIImage *)image {
    %orig;
    CLDShapeAvatar((UIView *)self, nil);
}
%end

%hook AWEPlayInteractionUserAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"userAvatarView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil);
}
- (void)setModel:(id)model {
    CLDAvatarClearFramesIn((UIView *)self);
    %orig;
    [(UIView *)self setNeedsLayout];
}
%end

%hook AWEProfileShareAvatarHeaderView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"avatarView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil);
}
%end

%hook GBLSocialAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"avatarImageView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil);
}
%end

%hook TTKAvatarCommonBadgeView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDActive() && !((UIView *)self).hidden) CLDFreeBadgeUp((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    @try { if (CLDActive() && !hidden) CLDFreeBadgeUp((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    @try { if (CLDActive() && ((UIView *)self).window) CLDFreeBadgeUp((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMUserMessageCellView
- (void)layoutSubviews {
    %orig;
    @try {
        UIView *c = CLDKV(self, @"avatarContainerView");
        if (![c isKindOfClass:UIView.class] || c.hidden || c.bounds.size.width < 16) return;
        if (!CLDHooksOn() && !objc_getAssociatedObject(c, kMaskKey)) return;
        CLDShapeAvatarEx(c, nil, NO);
    } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *inner = CLDKV(self, @"imageView");
    CLDShapeAvatar((UIView *)self, [inner isKindOfClass:UIView.class] ? inner : nil);
}
%end

void CLDAvatarShapeHost(UIView *host, UIViewController *profile) {
    if (!host || !profile || ![host isDescendantOfView:profile.viewIfLoaded]) return;
    CLDAvatarWeakBox *owner = objc_getAssociatedObject(host, kProfileAvatarOwner);
    if (!owner) {
        owner = [CLDAvatarWeakBox new];
        objc_setAssociatedObject(host, kProfileAvatarOwner, owner, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (owner.obj != profile) CLDAvatarClearFramesIn(host);
    owner.obj = profile;
    CLDShapeAvatar(host, nil);
}

%hook _TtC17TikTokCommentImpl23TTKCommentNewAvatarView
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil);
}
%end

static const void *kMineImgKey = &kMineImgKey;

static const void *kShareCheckedKey = &kShareCheckedKey;
static const void *kShareAvatarKey = &kShareAvatarKey;
static BOOL CLDShareSheetAvatar(UIImageView *iv) {
    if (objc_getAssociatedObject(iv, kShareCheckedKey)) return objc_getAssociatedObject(iv, kShareAvatarKey) != nil;
    CGSize sz = iv.bounds.size;
    UIImage *img = iv.image;
    if (sz.width < 36 || sz.width > 90 || fabs(sz.width - sz.height) > 2 || !img || !iv.window) return NO;
    objc_setAssociatedObject(iv, kShareCheckedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (img.renderingMode == UIImageRenderingModeAlwaysTemplate || img.isSymbolImage || img.size.width * img.scale < 40) return NO;
    BOOL round = NO;
    UIView *v = iv;
    for (int i = 0; v && i < 3 && !round; i++, v = v.superview) {
        CGFloat w = v.bounds.size.width;
        if (fabs(w - sz.width) > 6) break;
        round = (v.layer.cornerRadius >= w * 0.45 && (v.layer.masksToBounds || v.clipsToBounds)) || v.layer.mask != nil;
    }
    if (!round) return NO;
    BOOL share = NO;
    v = iv.superview;
    for (int i = 0; v && i < 14 && !share; i++, v = v.superview) {
        NSString *n = NSStringFromClass(v.class);
        share = [n containsString:@"Share"] || [n containsString:@"Transmit"] || [n containsString:@"Forward"] || [n containsString:@"SendTo"];
    }
    if (share) objc_setAssociatedObject(iv, kShareAvatarKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return share;
}

%hook UIImageView
- (void)setImage:(UIImage *)image {
    // Drop the detached overlay before a recycled or asynchronously updated image is displayed.
    if (NSThread.isMainThread && objc_getAssociatedObject(self, kAngelKey)) CLDAngelOff((UIView *)self);
    %orig;
    if (!CLDHooksOn()) return;
    @try {
        UIImageView *iv = (UIImageView *)self;
        CGSize sz = iv.bounds.size;
        if (sz.width >= 1 && (sz.width < 16 || fabs(sz.width - sz.height) > 2)) return;
        int avatar = CLDURLIsAvatar(iv);
        BOOL was = objc_getAssociatedObject(iv, kMineImgKey) != nil;
        if (avatar == 1 || was) {
            objc_setAssociatedObject(iv, kMineImgKey, avatar == 1 ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDShapeAvatarEx(iv, nil, YES);
        }
    } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    if (!v.window || CLDInBanner(v)) {
        if (objc_getAssociatedObject(v, kMaskKey) || objc_getAssociatedObject(v, kPictureMasksKey)) CLDReleasePictureMasks(v);
        if (objc_getAssociatedObject(v, kBorderKey)) CLDSetBorder(v, NO);
        if (objc_getAssociatedObject(v, kAngelKey)) CLDAngelOff(v);
        return;
    }
    if (CLDReapplyProfileAvatar(v)) return;
    if (objc_getAssociatedObject(v, kWantDecoKey)) CLDPlaceDecoKind(v, 0);
}
- (void)layoutSubviews {
    %orig;
    if (!CLDHooksOn()) return;
    if (objc_getAssociatedObject(self, kMineImgKey)) { CLDShapeAvatarEx((UIView *)self, nil, YES); return; }
    @try { if (CLDShareSheetAvatar((UIImageView *)self)) CLDShapeAvatarEx((UIView *)self, nil, NO); } @catch (__unused NSException *e) {}
}
%end

%hook _TtC17TikTokCommentImpl19TTKCommentInputView
- (void)layoutSubviews {
    %orig;
    if (!CLDHooksOn()) return;
    @try {
        UIImageView *best = nil;
        NSMutableArray<UIView *> *level = [((UIView *)self).subviews mutableCopy];
        for (int d = 0; d < 5 && level.count; d++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *s in level) {
                if (s.hidden) continue;
                CGRect f = [s convertRect:s.bounds toView:(UIView *)self];
                BOOL square = f.size.width >= 20 && f.size.width <= 64 && fabs(f.size.width - f.size.height) < 2;
                if ([s isKindOfClass:UIImageView.class] && square && (!best || CGRectGetMinX(f) <
                        CGRectGetMinX([best convertRect:best.bounds toView:(UIView *)self]))) best = (UIImageView *)s;
                [next addObjectsFromArray:s.subviews];
            }
            level = next;
        }
        if (best) CLDShapeAvatarEx(best, nil, YES);
    } @catch (__unused NSException *e) {}
}
%end

%hook TIKTOKProfileEditAvatarCell
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil);
}
%end

%hook TIKTOKProfileAvatarEditView
- (void)layoutSubviews {
    %orig;
    UIView *bg = CLDKV(self, @"backgroundView");
    if ([bg isKindOfClass:UIView.class]) CLDSetMask(bg, CLDActive());
}
%end

%hook TTKStoryAvatarView
- (void)layoutSubviews {
    %orig;
    UIView *c = CLDKV(self, @"contentView");
    CLDShapeAvatar((UIView *)self, [c isKindOfClass:UIView.class] ? c : nil);
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) return;
    UIView *c = CLDKV(self, @"contentView");
    UIView *inner = [c isKindOfClass:UIView.class] ? c : nil;
    CLDShapeAvatar((UIView *)self, inner);
    __weak UIView *ws = (UIView *)self, *wi = inner;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *s = ws; if (s.window) CLDShapeAvatar(s, wi); });
}
%end

static void CLDShapeTTKAvatar(id avatar) {
    UIView *iv = CLDKV(avatar, @"avatarImageView");
    if (![iv isKindOfClass:UIView.class]) return;
    CLDShapeAvatar(iv, nil);
    __weak UIView *w = iv;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *s = w; if (s) CLDShapeAvatar(s, nil); });
}

%hook TTKAvatar
- (void)render {
    %orig;
    CLDShapeTTKAvatar(self);
}
- (void)imageDidLoadWithImage:(id)image error:(id)error {
    %orig;
    CLDShapeTTKAvatar(self);
}
%end

static void CLDReshapeSkylight(id cell) {
    id avatar = CLDKV(cell, @"avatar");
    if (!avatar) return;
    CLDShapeTTKAvatar(avatar);
    __weak id wa = avatar;
    for (NSNumber *t in @[@0.08, @0.2, @0.4, @0.7]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id a = wa; if (a) CLDShapeTTKAvatar(a);
        });
    }
}

%hook TTKInboxSkylightStoryCell
- (void)setTtk_isTransiting:(BOOL)on {
    %orig;
    @try { CLDReshapeSkylight(self); } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) return;
    @try { CLDReshapeSkylight(self); } @catch (__unused NSException *e) {}
}
%end

%hook TTKAvatarSocialAvatarView
- (void)layoutSubviews {
    %orig;
    CLDShapeAvatar((UIView *)self, nil);
}
%end

#pragma mark - story upload ring in the avatar shape (2.1.5)

static BOOL CLDNearAvatar(UIView *v) {
    int n = 0;
    for (UIView *x = v.superview; x && n < 6; x = x.superview, n++) {
        NSString *c = NSStringFromClass(x.class);
        if ([c containsString:@"Avatar"] || [c containsString:@"StoryPublishProgress"]) return YES;
        for (UIView *s in x.subviews) if (s != v && [NSStringFromClass(s.class) containsString:@"Avatar"]) return YES;
    }
    return NO;
}
static BOOL CLDIsCirclePath(CGPathRef p) {
    if (!p) return NO;
    CGRect b = CGPathGetBoundingBox(p);
    return b.size.width > 12 && fabs(b.size.width - b.size.height) < 1.5;
}
static void CLDShapeRingLayers(CALayer *root, int depth) {
    for (CALayer *l in root.sublayers) {
        if ([l isKindOfClass:CAShapeLayer.class]) {
            CAShapeLayer *sl = (CAShapeLayer *)l;
            if (CLDIsCirclePath(sl.path)) {
                sl.name = sl.name.length ? sl.name : @"cld.uploadRing";
                if (![sl.name isEqualToString:@"cld.uploadRing"]) continue;
                CGRect b = CGPathGetBoundingBox(sl.path);
                sl.path = CLDAvatarPath(b).CGPath;
            }
        }
        if (depth > 0) CLDShapeRingLayers(l, depth - 1);
    }
}
static void CLDShapeUploadRing(UIView *v) {
    if (!gEnabled || gShape == 0 || !v.window || CLDInBanner(v)) return;
    CGSize s = v.bounds.size;
    if (s.width < 24 || s.width > 260 || fabs(s.width - s.height) > 3) return;
    CLDShapeRingLayers(v.layer, 3);
}

%hook TTKAvatarStoryRingAnimationView
- (void)layoutSubviews {
    %orig;
    @try { CLDShapeUploadRing((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook TUXCircularProgressView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDNearAvatar((UIView *)self)) CLDShapeUploadRing((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook CAShapeLayer
- (void)setPath:(CGPathRef)path {
    if (gEnabled && gShape != 0 && [((CAShapeLayer *)self).name isEqualToString:@"cld.uploadRing"] && CLDIsCirclePath(path)) {
        %orig(CLDAvatarPath(CGPathGetBoundingBox(path)).CGPath);
        return;
    }
    %orig;
}
%end

#pragma mark - story ring in the avatar shape

static const void *kRingColorsKey = &kRingColorsKey;
static const void *kRingWidthKey = &kRingWidthKey;
static const void *kRingLayerKey = &kRingLayerKey;
static const void *kRingBlankKey = &kRingBlankKey;
static const void *kRingSavedKey = &kRingSavedKey;
static const void *kRingOrigKey = &kRingOrigKey;

static NSArray *CLDCGColors(id colors) {
    NSMutableArray *cg = [NSMutableArray array];
    for (id c in [colors isKindOfClass:NSArray.class] ? colors : @[]) {
        if ([c isKindOfClass:UIColor.class]) [cg addObject:(__bridge id)((UIColor *)c).CGColor];
        else if (c && CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID()) [cg addObject:c];
    }
    return cg.count ? cg : nil;
}

static NSArray *CLDRingColorsOf(UIView *border) {
    NSArray *stored = objc_getAssociatedObject(border, kRingColorsKey);
    if (stored.count) return stored;
    if ([border respondsToSelector:@selector(colors)]) {
        NSArray *own = CLDCGColors(((id (*)(id, SEL))objc_msgSend)(border, @selector(colors)));
        if (own) return own;
    }
    NSMutableArray<CALayer *> *level = [NSMutableArray arrayWithObject:border.layer];
    for (int d = 0; d < 4 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (CALayer *l in level) {
            if ([l isKindOfClass:CAGradientLayer.class] && ((CAGradientLayer *)l).colors.count) return ((CAGradientLayer *)l).colors;
            if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).strokeColor) return @[ (__bridge id)((CAShapeLayer *)l).strokeColor ];
            if (l.borderWidth > 0 && l.borderColor) return @[ (__bridge id)l.borderColor ];
            [next addObjectsFromArray:l.sublayers ?: @[]];
        }
        level = next;
    }
    CGColorRef bg = border.layer.backgroundColor;
    return bg && CGColorGetAlpha(bg) > 0.05 ? @[ (__bridge id)bg ] : nil;
}

static CGFloat CLDRingWidthOf(UIView *border) {
    CGFloat w = [objc_getAssociatedObject(border, kRingWidthKey) doubleValue];
    if (w > 0) return w;
    if ([border respondsToSelector:@selector(borderWidth)]) {
        w = ((CGFloat (*)(id, SEL))objc_msgSend)(border, @selector(borderWidth));
        if (w > 0 && w < border.bounds.size.width / 3) return w;
    }
    if (border.layer.borderWidth > 0) return border.layer.borderWidth;
    for (CALayer *l in border.layer.sublayers) {
        if ([l isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l).lineWidth > 0) return ((CAShapeLayer *)l).lineWidth;
        if ([l.mask isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)l.mask).lineWidth > 0) return ((CAShapeLayer *)l.mask).lineWidth;
    }
    return MAX(2, round(border.bounds.size.width * 0.045 * 2) / 2);
}

static const void *kWantBlankKey = &kWantBlankKey;

%hook CALayer
- (void)setMask:(CALayer *)mask {
    UIView *owner = [self.delegate isKindOfClass:UIView.class] ? (UIView *)self.delegate : nil;
    CLDAvatarMaskState *state = owner && owner.layer == self ? objc_getAssociatedObject(owner, kMaskKey) : nil;
    if (state && !state.updating && mask != state.shape) {
        state.nativeMask = mask;
        if (CLDActive() && CLDMayShapeAvatar(owner)) mask = state.shape;
    }
    CALayer *blank = objc_getAssociatedObject(self, kWantBlankKey);
    if (blank && mask != blank) {
        if (owner) objc_setAssociatedObject(owner, kRingSavedKey, mask ?: NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        mask = blank;
    }
    %orig(mask);
}
- (void)setMasksToBounds:(BOOL)clips {
    UIView *owner = [self.delegate isKindOfClass:UIView.class] ? (UIView *)self.delegate : nil;
    CLDAvatarMaskState *state = owner && owner.layer == self ? objc_getAssociatedObject(owner, kMaskKey) : nil;
    if (state && !state.updating) {
        state.nativeClips = clips;
        if (CLDActive() && CLDMayShapeAvatar(owner)) clips = NO;
    }
    %orig(clips);
}
%end

static void CLDBlankBorder(UIView *border, BOOL blankOn) {
    CALayer *blank = objc_getAssociatedObject(border, kRingBlankKey);
    if (!blankOn) {
        objc_setAssociatedObject(border.layer, kWantBlankKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (blank && border.layer.mask == blank) {
            id saved = objc_getAssociatedObject(border, kRingSavedKey);
            border.layer.mask = saved == NSNull.null ? nil : saved;
        }
        objc_setAssociatedObject(border, kRingSavedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!blank) {
        blank = [CALayer layer];
        blank.name = @"cld.blank";
        objc_setAssociatedObject(border, kRingBlankKey, blank, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (border.layer.mask != blank) {
        objc_setAssociatedObject(border, kRingSavedKey, border.layer.mask ?: NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        border.layer.mask = blank;
    }
    objc_setAssociatedObject(border.layer, kWantBlankKey, blank, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static NSArray<UIView *> *CLDRingBorders(UIView *container) {
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    for (UIView *v in container.subviews)
        if ([NSStringFromClass(v.class) containsString:@"GradientBorderView"] || objc_getAssociatedObject(v, kRingColorsKey))
            [out addObject:v];
    return out;
}

static id CLDStoryUser(UIView *container) {
    static Class borderCls, avatarCls;
    if (!borderCls) borderCls = NSClassFromString(@"TTKStoryBorderView");
    if (!avatarCls) avatarCls = NSClassFromString(@"TTKStoryAvatarView");
    if (!borderCls || ![container isKindOfClass:borderCls] || ![container.superview isKindOfClass:avatarCls]) return nil;
    return CLDKV(container.superview, @"user");
}

static __attribute__((unused)) NSString *CLDStoryUID(id user) {
    id uid = CLDKV(user, @"userID");
    return [uid isKindOfClass:NSString.class] && [(NSString *)uid length] ? uid : nil;
}

static NSMutableDictionary<NSString *, NSNumber *> *gStoryWatched;

static NSUserDefaults *CLDStoryStore(void) {
    return [[NSUserDefaults alloc] initWithSuiteName:@"com.claudetok.ios.settings"];
}

static void CLDLoadWatched(void) {
    if (gStoryWatched) return;
    gStoryWatched = [NSMutableDictionary dictionary];
    NSUserDefaults *db = CLDStoryStore();
    [db removeObjectForKey:@"story.seen"];
    NSDictionary *saved = [db objectForKey:@"story.watched"];
    double now = CFAbsoluteTimeGetCurrent();
    if ([saved isKindOfClass:NSDictionary.class])
        for (NSString *k in saved) if (now - [saved[k] doubleValue] < 24 * 3600) gStoryWatched[k] = saved[k];
}

static void CLDRefreshStoryRings(void);

void CLDStoryNoteWatched(id uidObj) {
    NSString *uid = [uidObj isKindOfClass:NSString.class] ? uidObj : [uidObj respondsToSelector:@selector(stringValue)] ? [uidObj stringValue] : nil;
    if (!uid.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL me = [uid isEqualToString:[CLDRegistry.shared currentUID] ?: @""];
        static int logged;
        if (logged++ < 6) CLDLog(@"story ring: story viewed, uid %@%@", uid, me ? @" (это ты — не автор, пропуск)" : @"");
        if (me) return;
        CLDLoadWatched();
        gStoryWatched[uid] = @(CFAbsoluteTimeGetCurrent());
        [CLDStoryStore() setObject:[gStoryWatched copy] forKey:@"story.watched"];
        CLDRefreshStoryRings();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDRefreshStoryRings(); });
    });
}

static __attribute__((unused)) BOOL CLDStoryWasWatched(NSString *uid) {
    if (!uid) return NO;
    CLDLoadWatched();
    double t = [gStoryWatched[uid] doubleValue];
    return t > 0 && CFAbsoluteTimeGetCurrent() - t < 24 * 3600;
}

static void CLDShapeContainerRing(UIView *container);

static __attribute__((unused)) int CLDStockMaskShows(UIView *b) {
    CALayer *m = b.layer.mask;
    CALayer *blank = objc_getAssociatedObject(b, kRingBlankKey);
    if (blank && m == blank) { id saved = objc_getAssociatedObject(b, kRingSavedKey); m = saved == NSNull.null ? nil : saved; }
    if (![m isKindOfClass:CALayer.class]) return -1;
    if (m.hidden || m.opacity < 0.01) return 0;
    CGSize sz = b.bounds.size;
    if (sz.width < 2 || sz.height < 2) return 0;
    CGFloat k = MIN(1.0, 40.0 / MAX(sz.width, sz.height));
    size_t w = (size_t)ceil(sz.width * k), h = (size_t)ceil(sz.height * k);
    uint8_t *px = calloc(w * h, 1);
    if (!px) return -1;
    CGContextRef ctx = CGBitmapContextCreate(px, w, h, 8, w, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
    int shows = -1;
    if (ctx) {
        CGContextTranslateCTM(ctx, 0, h);
        CGContextScaleCTM(ctx, k, -k);
        CGContextTranslateCTM(ctx, m.frame.origin.x, m.frame.origin.y);
        [m renderInContext:ctx];
        shows = 0;
        for (size_t i = 0; i < w * h; i++) if (px[i] > 40) { shows = 1; break; }
        CGContextRelease(ctx);
    }
    free(px);
    return shows;
}

static __attribute__((unused)) id CLDRingUser(UIView *container) {
    id u = CLDStoryUser(container);
    if (u) return u;
    UIView *v = container;
    for (int up = 0; v && up < 8; up++, v = v.superview) {
        for (NSString *k in @[@"user", @"userModel", @"author", @"model", @"chat"]) {
            id o = CLDKV(v, k);
            if ([k isEqualToString:@"chat"] || [k isEqualToString:@"model"]) { id inner = CLDKV(o, @"peerUser") ?: CLDKV(o, @"user") ?: CLDKV(o, @"author"); if (inner) o = inner; }
            if (o && [o respondsToSelector:NSSelectorFromString(@"storyState")]) return o;
        }
    }
    return nil;
}

static __attribute__((unused)) NSInteger CLDStoryStateOf(id user) {
    if (!user || ![user respondsToSelector:NSSelectorFromString(@"storyState")]) return -1;
    id v = CLDKV(user, @"storyState");
    return [v respondsToSelector:@selector(integerValue)] ? [v integerValue] : -1;
}

static __attribute__((unused)) BOOL CLDColorsVisible(NSArray *cgColors) {
    for (id c in cgColors) if (CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID() && CGColorGetAlpha((__bridge CGColorRef)c) >= 0.4) return YES;
    return NO;
}

static BOOL CLDColorsAreGrey(NSArray *cgColors) {
    for (id c in cgColors) {
        CGFloat h = 0, sat = 0, b = 0, a = 0;
        if ([[UIColor colorWithCGColor:(__bridge CGColorRef)c] getHue:&h saturation:&sat brightness:&b alpha:&a] && sat > 0.18 && a > 0.05) return NO;
    }
    return YES;
}

static void CLDShapeContainerRing(UIView *container) {
    if (![container isKindOfClass:UIView.class]) return;
    NSArray<UIView *> *borders = CLDRingBorders(container);
    if (!borders.count) return;
    CAGradientLayer *g = objc_getAssociatedObject(container, kRingLayerKey);
    CGSize sz = container.bounds.size;
    UIView *lead = nil;
    NSArray *cols = nil;
    BOOL usable = gEnabled && gShape != 0 && sz.width > 8 && sz.width < 240 && fabs(sz.width - sz.height) < 2 && container.superview && !CLDInBanner(container);

    BOOL anyRing = NO, anyColour = NO;
    if (usable) {
        for (UIView *b in borders) {
            if (b.hidden || b.alpha < 0.5) continue;
            NSArray *orig = objc_getAssociatedObject(b, kRingOrigKey);
            NSArray *src = orig.count ? orig : CLDRingColorsOf(b);
            BOOL draws = src.count > 0 || b.layer.contents != nil || b.layer.borderWidth > 0.1;
            if (!draws) continue;
            lead = b;
            anyRing = YES;
            if (src.count && !CLDColorsAreGrey(src)) anyColour = YES;
        }
    }
    static Class borderCls;
    if (!borderCls) borderCls = NSClassFromString(@"TTKStoryBorderView");
    if (usable && !anyRing && borderCls && [container isKindOfClass:borderCls] &&
        CLDStoryWasWatched(CLDStoryUID(CLDStoryUser(container)))) {
        anyRing = YES;
    }
    BOOL colour = anyRing && anyColour;
    BOOL watched = anyRing && !anyColour;
    if (usable) {
        static int loggedFeed, loggedList;
        BOOL feed = [container isKindOfClass:NSClassFromString(@"TTKStoryBorderView")];
        int *logged = feed ? &loggedFeed : &loggedList;
        if (anyRing && *logged < 20) {
            (*logged)++;
            CLDLog(@"story ring: %@ ring=%d colour=%d → %@", feed ? @"feed" : @"list",
                   anyRing, anyColour, watched ? @"серое" : colour ? @"акцент" : @"нет");
        }
    }
    if (watched) {
        id grey = (__bridge id)[UIColor colorWithWhite:0.62 alpha:0.9].CGColor;
        cols = @[ grey, grey ];
    } else if (colour) {
        UIColor *acc = CLDTheme.shared.accentBright;
        CGFloat h = 0, sat = 0, br = 0, a = 1;
        [acc getHue:&h saturation:&sat brightness:&br alpha:&a];
        UIColor *acc2 = [UIColor colorWithHue:fmod(h + 0.08, 1.0) saturation:sat brightness:MIN(1, br * 1.1) alpha:a];
        cols = @[ (__bridge id)acc.CGColor, (__bridge id)acc2.CGColor ];
    }
    BOOL on = anyRing && cols.count > 0;
    if (sz.width > 170 || sz.height > 170 || [container convertRect:container.bounds toView:nil].size.width > 170) on = NO;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *b in borders) CLDBlankBorder(b, on);
    if (!on) {
        [g removeFromSuperlayer];
        objc_setAssociatedObject(container, kRingLayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [CATransaction commit];
        return;
    }
    if (!g) {
        g = [CAGradientLayer layer];
        g.name = @"cld.ring";
        g.startPoint = CGPointMake(0, 0);
        g.endPoint = CGPointMake(1, 1);
        CAShapeLayer *m = [CAShapeLayer layer];
        m.fillColor = UIColor.clearColor.CGColor;
        m.strokeColor = UIColor.blackColor.CGColor;
        g.mask = m;
        objc_setAssociatedObject(container, kRingLayerKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [container.layer addSublayer:g];
    CGFloat wdt = 0;
    if (watched && !lead) wdt = [CLDKV(container, @"inactiveBorderWidth") doubleValue] ?: [CLDKV(container, @"borderWidth") doubleValue];
    if (wdt <= 0 || wdt > sz.width / 4) wdt = lead ? CLDRingWidthOf(lead) : MAX(1.5, round(sz.width * 0.03 * 2) / 2);
    CGRect rf = container.bounds;
    if (lead) {
        CGRect lr = [lead convertRect:lead.bounds toView:container];
        if (lr.size.width > 8 && fabs(lr.size.width - lr.size.height) < 2) rf = lr;
    }
    if (wdt > rf.size.width / 4) wdt = MAX(1.5, round(rf.size.width * 0.03 * 2) / 2);
    wdt = MIN(wdt, MAX(1.5, round(rf.size.width * 0.06 * 2) / 2));
    g.frame = rf;
    g.opacity = lead ? lead.alpha : 1;
    g.colors = cols.count == 1 ? @[cols[0], cols[0]] : cols;
    CAShapeLayer *m = (CAShapeLayer *)g.mask;
    m.frame = g.bounds;
    m.lineWidth = wdt;
    CGRect ringRect = CGRectInset(CGRectMake(0, 0, rf.size.width, rf.size.height), wdt / 2, wdt / 2);
    m.path = (gEnabled && gShape != 0 ? CLDAvatarPath(ringRect) : [UIBezierPath bezierPathWithOvalInRect:ringRect]).CGPath;
    [CATransaction commit];
    CLDSpinOn(m, g);
    CLDTouch(container);
    UIView *up = container.superview;
    for (int i = 0; up && i < 4; i++, up = up.superview) {
        if (!objc_getAssociatedObject(up, kMaskKey)) continue;
        CGRect r = [container convertRect:container.bounds toView:up];
        if (!CGRectContainsRect(CGRectInset(up.bounds, -0.5, -0.5), r)) {
            CLDSetMask(up, NO);
            static int logged;
            if (logged++ < 6) CLDLog(@"story ring: removed a stale shape mask above the ring (%@ %.0fx%.0f)",
                                     NSStringFromClass(up.class), up.bounds.size.width, up.bounds.size.height);
        }
    }
}

static void CLDRefreshStoryRings(void) {
    Class borderCls = NSClassFromString(@"TTKStoryBorderView");
    if (!borderCls) return;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:w];
            for (int d = 0; d < 40 && level.count; d++) {
                NSMutableArray *next = [NSMutableArray array];
                for (UIView *v in level) {
                    if ([v isKindOfClass:borderCls]) { @try { CLDShapeContainerRing(v); } @catch (__unused NSException *e) {} continue; }
                    if (!v.hidden) [next addObjectsFromArray:v.subviews];
                }
                level = next;
            }
        }
    }
}

static void CLDShapeRingBorder(UIView *borderOrContainer) {
    if (![borderOrContainer isKindOfClass:UIView.class]) return;
    UIView *container = CLDRingBorders(borderOrContainer).count ? borderOrContainer : borderOrContainer.superview;
    if (container) CLDShapeContainerRing(container);
}


void CLDRingNoteOriginal(UIView *border, NSArray *colors) {
    if ([border isKindOfClass:UIView.class]) objc_setAssociatedObject(border, kRingOrigKey, CLDCGColors(colors), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

void CLDRingNoteColors(UIView *border, NSArray *colors) {
    if (![border isKindOfClass:UIView.class]) return;
    objc_setAssociatedObject(border, kRingColorsKey, CLDCGColors(colors), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try { if (border.superview) CLDShapeContainerRing(border.superview); } @catch (__unused NSException *e) {}
}

%hook TTKAvatarRingView
- (void)setHidden:(BOOL)hidden {
    %orig;
    if (hidden) return;
    @try { CLDShapeContainerRing((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    @try { if (((UIView *)self).window) CLDShapeContainerRing((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setBorderWidth:(CGFloat)w forBorderView:(id)view {
    %orig;
    if ([view isKindOfClass:UIView.class]) objc_setAssociatedObject(view, kRingWidthKey, @(w), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)layoutSubviews {
    %orig;
    @try {
        CLDShapeContainerRing((UIView *)self);
        for (NSString *k in @[@"commonColorBorder", @"backgroundColorBorder"]) CLDShapeRingBorder(CLDKV(self, k));
    } @catch (__unused NSException *e) {}
}
%end

%hook TTKStoryAvatarView
- (void)p_refreshUIForStateChange {
    %orig;
    @try { CLDShapeContainerRing(CLDKV(self, @"border")); } @catch (__unused NSException *e) {}
}
%end

%hook TTKStoryBorderView
- (void)layoutSubviews {
    %orig;
    @try { CLDShapeContainerRing((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

static BOOL CLDIsStoryRing(UIView *v) {
    static Class storyBorder, avatarRing;
    if (!storyBorder) storyBorder = NSClassFromString(@"TTKStoryBorderView");
    if (!avatarRing) avatarRing = NSClassFromString(@"TTKAvatarRingView");
    UIView *s = v.superview;
    return objc_getAssociatedObject(s, kRingLayerKey) || (storyBorder && [s isKindOfClass:storyBorder]) ||
           (avatarRing && [s isKindOfClass:avatarRing]);
}

%hook AWEGradientBorderView
- (void)layoutSubviews {
    %orig;
    @try { if (CLDIsStoryRing((UIView *)self)) CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    @try { if (objc_getAssociatedObject(self, kRingLayerKey) || (hidden == NO && CLDIsStoryRing((UIView *)self))) CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setColors:(NSArray *)colors {
    %orig;
    @try {
        objc_setAssociatedObject(self, kRingColorsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (CLDIsStoryRing((UIView *)self)) CLDShapeRingBorder((UIView *)self);
    } @catch (__unused NSException *e) {}
}
%end

%hook TTKStoryGradientBorderView
- (void)layoutSubviews {
    %orig;
    @try { CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    @try { CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setColors:(NSArray *)colors {
    %orig;
    @try {
        objc_setAssociatedObject(self, kRingColorsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDShapeRingBorder((UIView *)self);
    } @catch (__unused NSException *e) {}
}
- (void)setAlpha:(CGFloat)alpha {
    %orig;
    @try { if (objc_getAssociatedObject(self, kRingLayerKey)) CLDShapeRingBorder((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook _TtC16TikTokRepostImpl24RepostStackedAvatarsView
- (void)layoutSubviews {
    %orig;
    @try {
        for (UIView *wrap in ((UIView *)self).subviews) {
            UIImageView *iv = CLDFindImageView(wrap, 2);
            if (iv && iv.bounds.size.width >= 12) CLDShapeAvatar(wrap, iv);
        }
    } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
