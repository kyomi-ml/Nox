// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <os/lock.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDRegistry.h"
#import "CLDBadgeView.h"
#import "CLDTheme.h"

static __thread BOOL gInNotice = NO;

@interface CLDNoticeAttachment : NSTextAttachment
@end
@implementation CLDNoticeAttachment
@end

static NSMutableAttributedString *CLDWithoutOurBadges(NSAttributedString *a) {
    NSMutableAttributedString *m = [a mutableCopy];
    NSMutableArray<NSValue *> *cut = [NSMutableArray array];
    [m enumerateAttribute:NSAttachmentAttributeName inRange:NSMakeRange(0, m.length) options:NSAttributedStringEnumerationReverse
               usingBlock:^(id v, NSRange r, __unused BOOL *stop) {
        if (![v isKindOfClass:CLDNoticeAttachment.class]) return;
        NSRange rr = r;
        if (rr.location > 0 && [m.string characterAtIndex:rr.location - 1] == ' ') { rr.location--; rr.length++; }
        [cut addObject:[NSValue valueWithRange:rr]];
    }];
    for (NSValue *v in cut) [m deleteCharactersInRange:v.rangeValue];
    return m;
}
static const void *kNoticeDoneKey = &kNoticeDoneKey;
static const void *kNoticeNickKey = &kNoticeNickKey;
static void CLDStyleNoticeLabel(UIView *l);
static void CLDStyleNoticeLabelLater(UIView *l) {
    __weak UIView *wl = l;
    dispatch_async(dispatch_get_main_queue(), ^{ UIView *v = wl; if (v) { @try { CLDStyleNoticeLabel(v); } @catch (__unused NSException *e) {} } });
}

static const void *kNoticeRowKey = &kNoticeRowKey;
static BOOL CLDInNoticeRowWalk(UIView *v);
static BOOL CLDInNoticeRow(UIView *v) {
    NSNumber *known = objc_getAssociatedObject(v, kNoticeRowKey);
    if (known) return known.boolValue;
    BOOL ok = CLDInNoticeRowWalk(v);
    if (v.window) objc_setAssociatedObject(v, kNoticeRowKey, @(ok), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return ok;
}
static BOOL CLDInNoticeRowWalk(UIView *v) {
    for (int i = 0; v && i < 8; i++, v = v.superview) {
        NSString *n = NSStringFromClass(v.class);
        if ([n containsString:@"Notice"] || [n containsString:@"Activity"] || [n containsString:@"Viewer"] ||
            [n containsString:@"Repost"]) return YES;
    }
    return NO;
}

static UIImage *CLDGradientImage(CGSize size, uint32_t c1, uint32_t c2) {
    if (size.width < 1 || size.height < 1) return nil;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
        CGFloat locs[2] = {0, 1};
        CGFloat comps[8] = { ((c1 >> 16) & 0xFF) / 255.0, ((c1 >> 8) & 0xFF) / 255.0, (c1 & 0xFF) / 255.0, 1,
                             ((c2 >> 16) & 0xFF) / 255.0, ((c2 >> 8) & 0xFF) / 255.0, (c2 & 0xFF) / 255.0, 1 };
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGGradientRef g = CGGradientCreateWithColorComponents(sp, comps, locs, 2);
        CGContextDrawLinearGradient(rc.CGContext, g, CGPointZero, CGPointMake(size.width, 0), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(sp);
    }];
}

static UIImage *CLDBadgeGlyph(CLDBadgeDef *d, CGFloat side) {
    UIImage *sym = CLDBadgeSymbol(d, side);
    if (!sym) return nil;
    CGSize sz = CGSizeMake(side, side);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:sz format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *rc) {
        CGRect r = CGRectMake(0, 0, side, side);
        CGSize s0 = sym.size;
        CGFloat k = MIN(side / MAX(s0.width, 1), side / MAX(s0.height, 1));
        CGRect g = CGRectMake((side - s0.width * k) / 2, (side - s0.height * k) / 2, s0.width * k, s0.height * k);
        [[sym imageWithTintColor:UIColor.blackColor renderingMode:UIImageRenderingModeAlwaysOriginal] drawInRect:g];
        [CLDGradientImage(sz, d.c1, d.c2) drawInRect:r blendMode:kCGBlendModeSourceIn alpha:1];
    }];
}

static UIImage *CLDBadgePicture(CLDBadgeDef *d, CGFloat side, UIView *relayout) {
    if (!d.imageURL.length) return nil;
    __block UIImage *pic = nil;
    __weak UIView *wl = relayout;
    CLDBadgeImage(d.imageURL, ^(UIImage *img) {
        if (!pic) { pic = img; return; }
    });
    if (!pic) {
        CLDBadgeImage(d.imageURL, ^(__unused UIImage *img) {
            UIView *l = wl;
            if (!l) return;
            objc_setAssociatedObject(l, kNoticeDoneKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            CLDStyleNoticeLabelLater(l);
        });
        return nil;
    }
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *rc) {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:side * 0.22] addClip];
        [pic drawInRect:CGRectMake(0, 0, side, side)];
    }];
}

static NSString *CLDTextOfAny(UIView *l) {
    id t = nil;
    @try { t = [l valueForKey:@"attributedText"]; } @catch (__unused NSException *e) {}
    if ([t isKindOfClass:NSAttributedString.class]) return [(NSAttributedString *)t string];
    @try { t = [l valueForKey:@"text"]; } @catch (__unused NSException *e) {}
    return [t isKindOfClass:NSString.class] ? t : nil;
}

static void CLDStyleNoticeLabel(UIView *l) {
    if (gInNotice || !l.window || ![CLDSettings.shared boolForKey:@"feature.badges"]) return;
    if (!CLDInNoticeRow(l)) return;
    NSString *text = CLDTextOfAny(l);
    if (text.length < 2 || text.length > 200 || [objc_getAssociatedObject(l, kNoticeDoneKey) isEqualToString:text]) return;
    NSAttributedString *was = nil;
    @try { was = [l valueForKey:@"attributedText"]; } @catch (__unused NSException *e) {}
    NSMutableAttributedString *clean = [was isKindOfClass:NSAttributedString.class] ? CLDWithoutOurBadges(was) : nil;
    if (clean) text = clean.string;
    NSString *name = nil, *uid = nil;
    if ((uid = [CLDRegistry.shared uidForDisplayName:text])) name = text;
    NSArray *words = [text componentsSeparatedByString:@" "];
    for (NSUInteger n = MIN(words.count - 1, (NSUInteger)6); !uid && n >= 1; n--) {
        NSString *cand = [[words subarrayWithRange:NSMakeRange(0, n)] componentsJoinedByString:@" "];
        if ((uid = [CLDRegistry.shared uidForDisplayName:cand])) name = cand;
    }
    if (!uid || !CLDInNoticeRow(l)) return;
    CLDUserStyle *style = uid ? [CLDRegistry.shared styleForUID:uid] : nil;
    if (!style || (!style.hasNickColor && !style.badges.count)) return;
    NSMutableAttributedString *out = clean ?: [[NSMutableAttributedString alloc] initWithString:text];
    UIFont *font = [out attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
    if (![font isKindOfClass:UIFont.class]) { @try { font = [l valueForKey:@"font"]; } @catch (__unused NSException *e) {} }
    if (![font isKindOfClass:UIFont.class]) font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    NSRange nr = NSMakeRange(0, name.length);
    UIColor *nick = nil;
    if (style.hasNickColor) {
        CGSize sz = [name sizeWithAttributes:@{NSFontAttributeName: font}];
        UIImage *grad = CLDGradientImage(CGSizeMake(ceil(sz.width) + 600, ceil(MAX(font.lineHeight, l.bounds.size.height))),
                                         style.nickHex, style.nickGradient ? style.nickHex2 : style.nickHex);
        if (grad && style.nickGradient) {
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
            fmt.opaque = NO;
            CGSize gs = grad.size;
            CGFloat nameW = ceil(sz.width);
            uint32_t c1 = style.nickHex, c2 = style.nickHex2;
            grad = [[[UIGraphicsImageRenderer alloc] initWithSize:gs format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *rc) {
                CGFloat comps[8] = { ((c1 >> 16) & 0xFF) / 255.0, ((c1 >> 8) & 0xFF) / 255.0, (c1 & 0xFF) / 255.0, 1,
                                     ((c2 >> 16) & 0xFF) / 255.0, ((c2 >> 8) & 0xFF) / 255.0, (c2 & 0xFF) / 255.0, 1 };
                CGFloat locs[2] = {0, 1};
                CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
                CGGradientRef g = CGGradientCreateWithColorComponents(sp, comps, locs, 2);
                CGContextDrawLinearGradient(rc.CGContext, g, CGPointZero, CGPointMake(nameW, 0), kCGGradientDrawsAfterEndLocation);
                CGGradientRelease(g);
                CGColorSpaceRelease(sp);
            }];
        }
        if (grad) {
            nick = [UIColor colorWithPatternImage:grad];
            [out addAttribute:NSForegroundColorAttributeName value:nick range:nr];
        }
    }
    if (style.badges.count && [l isKindOfClass:UILabel.class]) {
        NSMutableAttributedString *row = [NSMutableAttributedString new];
        CGFloat side = round(font.lineHeight * 0.95);
        NSUInteger k = 0;
        for (CLDBadgeDef *d in style.badges) {
            if (k++ >= 4) break;
            UIImage *img = CLDBadgePicture(d, side, l) ?: CLDBadgeGlyph(d, side);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            if (!img) continue;
            NSTextAttachment *a = [CLDNoticeAttachment new];
            a.image = img;
            a.bounds = CGRectMake(0, font.descender * 0.6, side, side);
            [row appendAttributedString:[[NSAttributedString alloc] initWithString:@" "]];
            [row appendAttributedString:[NSAttributedString attributedStringWithAttachment:a]];
        }
        [out insertAttributedString:row atIndex:NSMaxRange(nr)];
    }
    gInNotice = YES;
    @try { [l setValue:out forKey:@"attributedText"]; } @catch (__unused NSException *e) {}
    objc_setAssociatedObject(l, kNoticeDoneKey, CLDTextOfAny(l), OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(l, kNoticeNickKey, nick ? @[[NSValue valueWithRange:nr], nick] : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gInNotice = NO;
}

static void CLDKeepNoticeNick(UILabel *l) {
    NSArray *nk = objc_getAssociatedObject(l, kNoticeNickKey);
    if (gInNotice || nk.count != 2) return;
    NSRange r = [nk[0] rangeValue];
    NSAttributedString *a = l.attributedText;
    if (NSMaxRange(r) > a.length) return;
    UIColor *now = [a attribute:NSForegroundColorAttributeName atIndex:r.location effectiveRange:NULL];
    if (now == nk[1]) return;
    NSMutableAttributedString *m = [a mutableCopy];
    [m addAttribute:NSForegroundColorAttributeName value:nk[1] range:r];
    gInNotice = YES;
    l.attributedText = m;
    gInNotice = NO;
}

%hook UILabel
- (void)didMoveToWindow {
    %orig;
    @try { CLDStyleNoticeLabel((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setTextColor:(UIColor *)color {
    %orig;
    if (gInNotice || !objc_getAssociatedObject(self, kNoticeNickKey)) return;
    @try { CLDKeepNoticeNick((UILabel *)self); } @catch (__unused NSException *e) {}
}
- (void)setText:(NSString *)t {
    %orig;
    if (gInNotice || !((UIView *)self).window || t.length < 2) return;
    @try { CLDStyleNoticeLabel((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setAttributedText:(NSAttributedString *)t {
    %orig;
    if (gInNotice || !((UIView *)self).window) return;
    @try { CLDStyleNoticeLabel((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook YYLabel
- (void)didMoveToWindow {
    %orig;
    @try { CLDStyleNoticeLabel((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)setAttributedText:(NSAttributedString *)t {
    %orig;
    if (gInNotice || !((UIView *)self).window) return;
    @try { CLDStyleNoticeLabel((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

%hook TTKABTest
+ (long long)enableCommentRepost {
    return [CLDSettings.shared boolForKey:@"comments.repost"] ? 1 : %orig;
}
+ (BOOL)commentRepostEnabledAnyMode {
    return [CLDSettings.shared boolForKey:@"comments.repost"] ? YES : %orig;
}
%end

@interface BDABTestManager : NSObject
+ (id)getExperimentValueForKey:(id)key withExposure:(BOOL)exposure;
@end

static NSMutableDictionary<NSString *, id> *gFlagsSeen;
static NSMutableSet<NSString *> *gFlagsFresh;
static os_unfair_lock gFlagsLock = OS_UNFAIR_LOCK_INIT;
static NSString *CLDFlagsFile(void) {
    return [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"kyotok-flags.plist"];
}
static void CLDFlagsLoad(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSDictionary *saved = [NSDictionary dictionaryWithContentsOfFile:CLDFlagsFile()];
        os_unfair_lock_lock(&gFlagsLock);
        if (!gFlagsSeen) gFlagsSeen = [NSMutableDictionary dictionary];
        if (!gFlagsFresh) gFlagsFresh = [NSMutableSet set];
        if ([saved isKindOfClass:NSDictionary.class])
            for (NSString *k in saved) if ([k isKindOfClass:NSString.class] && !gFlagsSeen[k]) gFlagsSeen[k] = saved[k];
        os_unfair_lock_unlock(&gFlagsLock);
    });
}
static void CLDFlagsSave(void) {
    os_unfair_lock_lock(&gFlagsLock);
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    for (NSString *k in gFlagsSeen) {
        id v = gFlagsSeen[k];
        if (v == NSNull.null) v = @"";
        if ([NSPropertyListSerialization propertyList:v isValidForFormat:NSPropertyListBinaryFormat_v1_0]) out[k] = v;
    }
    os_unfair_lock_unlock(&gFlagsLock);
    [out writeToFile:CLDFlagsFile() atomically:YES];
}
NSDictionary<NSString *, id> *CLDFlagsSeen(void) {
    CLDFlagsLoad();
    os_unfair_lock_lock(&gFlagsLock);
    NSDictionary *d = [gFlagsSeen copy] ?: @{};
    os_unfair_lock_unlock(&gFlagsLock);
    return d;
}
BOOL CLDFlagFresh(NSString *key) {
    os_unfair_lock_lock(&gFlagsLock);
    BOOL f = [gFlagsFresh containsObject:key];
    os_unfair_lock_unlock(&gFlagsLock);
    return f;
}
static id CLDFlagOverride(NSString *key) {
    static NSDictionary *cache; static CFTimeInterval at;
    CFTimeInterval now = CACurrentMediaTime();
    if (!cache || now - at > 2) {
        id o = [CLDSettings.shared objectForKey:@"flags.overrides"];
        cache = [o isKindOfClass:NSDictionary.class] ? o : @{};
        at = now;
    }
    return cache.count ? cache[key] : nil;
}

%hook BDABTestManager
+ (id)getExperimentValueForKey:(id)key withExposure:(BOOL)exposure {
    id v = %orig;
    @try {
        if ([key isKindOfClass:NSString.class]) {
            os_unfair_lock_lock(&gFlagsLock);
            if (!gFlagsSeen) gFlagsSeen = [NSMutableDictionary dictionary];
            if (!gFlagsFresh) gFlagsFresh = [NSMutableSet set];
            if (gFlagsSeen.count < 8000 || gFlagsSeen[key]) { gFlagsSeen[key] = v ?: NSNull.null; [gFlagsFresh addObject:key]; }
            os_unfair_lock_unlock(&gFlagsLock);
            id o = CLDFlagOverride(key);
            if (o) return o;
            if ([key isEqualToString:@"enable_self_repost"]) {
                id on = [CLDSettings.shared objectForKey:@"repost.own"];
                if (!on || [on boolValue]) return @1;
            } else if ([key isEqualToString:@"profile_left_align"] && [CLDSettings.shared boolForKey:@"feature.m3Profile"]) {
                return @1;
            }
        }
        if (![key isKindOfClass:NSString.class] || ![CLDSettings.shared boolForKey:@"comments.repost"]) return v;
        static int logged;
        if ([key isEqualToString:@"tt_comment_repost"]) {
            if ([v respondsToSelector:@selector(integerValue)] && [v integerValue] == 1) return v;
            if (logged++ < 6) CLDLog(@"repost ab: tt_comment_repost asked (TikTok: %@) → 1", v);
            return @1;
        }
        if ([key isEqualToString:@"repost_support_reply"] && [v respondsToSelector:@selector(integerValue)] && [v integerValue] == 1) {
            id inter = [self getExperimentValueForKey:@"tt_comment_repost_interaction" withExposure:NO];
            if ([inter respondsToSelector:@selector(integerValue)] && [inter integerValue] == 1) return v;
            if (logged++ < 6) CLDLog(@"repost ab: repost_support_reply asked (TikTok: 1, interaction %@) → 0", inter);
            return @0;
        }
    } @catch (__unused NSException *e) {}
    return v;
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *n) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ CLDFlagsLoad(); CLDFlagsSave(); });
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
