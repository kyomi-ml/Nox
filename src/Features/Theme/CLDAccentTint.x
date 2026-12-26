// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <os/lock.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDAccentBackdrop.h"
#import "CLDAvatarHook.h"
#import "CLDLogger.h"

static volatile BOOL gTint = NO;
static volatile BOOL gSurf = NO;
static volatile BOOL gText = NO;
static UIColor *CLDTextToneAny(UIColor *c);
static UIColor *gWhiteSurface;
static volatile CGFloat gHue1 = 0.974, gHue2 = 0.974, gSat = 0.64;
static volatile CGFloat gPrimarySaturation = 0.64, gPrimaryBrightness = 0.90;
static volatile BOOL gBeni = NO;
static volatile BOOL gHub = NO;
static __thread BOOL gInTint = NO;

// These are already resolved Control tokens. Re-tinting them as neutral
// TikTok surfaces would turn graphite brown and grey labels peach.
static inline BOOL CLDHubNeutral(CGFloat r, CGFloat g, CGFloat b) {
    if (!gHub) return NO;
    // Keep Control's graphite surfaces, dividers and neutral labels unchanged.
    if (b >= r && b >= g && fabs(g-r) <= .028 && b-r >= .012 && b-r <= .12) return YES;
    if (fabs(r - g) < 0.0001) {
        return (fabs(r - 21.0/255) < 0.0001 && fabs(b - 28.0/255) < 0.0001) ||
               (fabs(r - 29.0/255) < 0.0001 && fabs(b - 38.0/255) < 0.0001) ||
               (fabs(r - 9.0/255) < 0.0001 && fabs(b - 13.0/255) < 0.0001);
    }
    return (fabs(r - 194.0/255) < 0.0001 && fabs(g - 186.0/255) < 0.0001 && fabs(b - 198.0/255) < 0.0001) ||
           (fabs(r - 243.0/255) < 0.0001 && fabs(g - 240.0/255) < 0.0001 && fabs(b - 243.0/255) < 0.0001);
}

static void CLDRGBtoHSB(CGFloat r, CGFloat g, CGFloat b, CGFloat *h, CGFloat *s, CGFloat *v);
static BOOL CLDMapNeutral(CGFloat *r, CGFloat *g, CGFloat *b, CGFloat *a) {
    if (!gSurf || gSat == 0 || CLDHubNeutral(*r, *g, *b)) return NO;
    CGFloat h, s, v;
    CLDRGBtoHSB(*r, *g, *b, &h, &s, &v);
    if (s > (v <= 0.30 ? 0.30 : 0.07)) return NO;
    if (gHub) {
        if (v < .07 || v > .30 || *a <= .5) return NO;
        CGFloat tone = v < .123 ? 24 : v < .19 ? 36 : 52;
        *r = *g = tone/255.0;
        *b = tone/255.0;
        return YES;
    }
    CGFloat ns, nv = v;
    if (v >= 0.86 && v <= 0.985 && *a > 0.3) ns = 0.11;
    else if (v <= 0.03 && *a >= 0.03 && *a <= 0.12) { ns = MIN(0.85, MAX(0.5, gSat)); nv = 0.6; *a = MIN(0.2, *a * 2.2); }
    else if (v >= 0.07 && v <= 0.30 && *a > 0.5) ns = 0.26;
    else return NO;
    UIColor *c = [UIColor colorWithHue:gHue1 saturation:ns brightness:nv alpha:1];
    CGFloat al = 1;
    [c getRed:r green:g blue:b alpha:&al];
    return YES;
}

typedef enum { CLDBandNone = 0, CLDBandRed, CLDBandCyan, CLDBandPurple } CLDBand;

static void CLDRGBtoHSB(CGFloat r, CGFloat g, CGFloat b, CGFloat *h, CGFloat *s, CGFloat *v) {
    CGFloat mx = MAX(r, MAX(g, b)), mn = MIN(r, MIN(g, b)), d = mx - mn;
    *v = mx; *s = mx > 0 ? d / mx : 0;
    if (d <= 0) { *h = 0; return; }
    CGFloat hh = mx == r ? fmod((g - b) / d, 6.0) : mx == g ? (b - r) / d + 2.0 : (r - g) / d + 4.0;
    hh /= 6.0;
    *h = hh < 0 ? hh + 1.0 : hh;
}

static CLDBand CLDBandOf(CGFloat h, CGFloat s, CGFloat v) {
    if (s >= 0.55 && v >= 0.45 && (h >= 0.935 || h <= 0.025)) return CLDBandRed;
    if (s >= 0.50 && v >= 0.50 && h >= 0.47 && h <= 0.55) return CLDBandCyan;
    if (s >= 0.45 && v >= 0.35 && h >= 0.68 && h <= 0.80) return CLDBandPurple;
    return CLDBandNone;
}

static void CLDMapRGB(CGFloat *r, CGFloat *g, CGFloat *b, CLDBand band, CGFloat s, CGFloat v) {
    CGFloat h = band == CLDBandCyan ? gHue2 : gHue1;
    CGFloat ns = gSat == 0 ? 0 : MIN(0.9, MAX(0.45, s * 0.6 + gSat * 0.4));
    CGFloat nv = gSat == 0 && band == CLDBandRed ? MIN(v, 0.42) : MAX(0.5, v);
    if (gBeni && gSat != 0) {
        BOOL secondary = band == CLDBandCyan;
        ns = secondary ? gPrimarySaturation * 0.55 : gPrimarySaturation;
        nv = MIN(v, secondary ? 0.95 : gPrimaryBrightness);
    }
    UIColor *c = [UIColor colorWithHue:h saturation:ns brightness:nv alpha:1];
    CGFloat a = 1;
    [c getRed:r green:g blue:b alpha:&a];
}

static UIColor *CLDTintColor(UIColor *c) {
    if (!gTint || gInTint || !c) return c;
    CGFloat r, g, b, a, h, s, v;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) return c;
    CLDRGBtoHSB(r, g, b, &h, &s, &v);
    CLDBand band = CLDBandOf(h, s, v);
    gInTint = YES;
    BOOL mapped = YES;
    if (band != CLDBandNone) CLDMapRGB(&r, &g, &b, band, s, v);
    else mapped = CLDMapNeutral(&r, &g, &b, &a);
    UIColor *out = mapped ? [UIColor colorWithRed:r green:g blue:b alpha:a] : c;
    gInTint = NO;
    return out;
}

static UIColor *CLDTintAny(UIColor *c) {
    if (!gTint || ![c isKindOfClass:UIColor.class]) return c;
    if ([NSStringFromClass(c.class) containsString:@"Dynamic"]) {
        return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            return CLDTintColor([c resolvedColorWithTraitCollection:tc]);
        }];
    }
    return CLDTintColor(c);
}

static os_unfair_lock gCacheLock = OS_UNFAIR_LOCK_INIT;
static NSMutableDictionary<NSNumber *, UIColor *> *gCGCache;
static CGColorRef CLDTintCG(CGColorRef cg) {
    if (!gTint || gInTint || !cg) return cg;
    if (CGColorSpaceGetModel(CGColorGetColorSpace(cg)) != kCGColorSpaceModelRGB || CGColorGetNumberOfComponents(cg) < 4) return cg;
    const CGFloat *p = CGColorGetComponents(cg);
    CGFloat r = p[0], g = p[1], b = p[2], a = p[3], h, s, v;
    CLDRGBtoHSB(r, g, b, &h, &s, &v);
    CLDBand band = CLDBandOf(h, s, v);
    if (band == CLDBandNone && (!gSurf || s > (v <= 0.30 ? 0.30 : 0.07))) return cg;
    uint32_t key = ((uint32_t)(r * 255) << 24) | ((uint32_t)(g * 255) << 16) | ((uint32_t)(b * 255) << 8) | (uint32_t)(a * 255);
    os_unfair_lock_lock(&gCacheLock);
    UIColor *m = gCGCache[@(key)];
    os_unfair_lock_unlock(&gCacheLock);
    if (!m) {
        gInTint = YES;
        BOOL mapped = YES;
        if (band != CLDBandNone) CLDMapRGB(&r, &g, &b, band, s, v);
        else mapped = CLDMapNeutral(&r, &g, &b, &a);
        m = mapped ? [UIColor colorWithRed:r green:g blue:b alpha:a] : [UIColor colorWithCGColor:cg];
        gInTint = NO;
        os_unfair_lock_lock(&gCacheLock);
        if (gCGCache.count > 512) [gCGCache removeAllObjects];
        gCGCache[@(key)] = m;
        os_unfair_lock_unlock(&gCacheLock);
    }
    return m.CGColor;
}


static const void *kBandKey = &kBandKey;

static CLDBand CLDIconBand(UIImage *img) {
    if (!img || img.renderingMode == UIImageRenderingModeAlwaysTemplate || img.images.count) return CLDBandNone;
    if (!img.imageAsset || img.isSymbolImage) return CLDBandNone;
    NSNumber *cached = objc_getAssociatedObject(img, kBandKey);
    if (cached) return (CLDBand)cached.intValue;
    CLDBand band = CLDBandNone;
    CGImageRef cg = img.CGImage;
    size_t w = cg ? CGImageGetWidth(cg) : 0, hgt = cg ? CGImageGetHeight(cg) : 0;
    if (cg && w && hgt && w <= 320 && hgt <= 320) {
        enum { N = 12 };
        uint8_t px[N * N * 4] = {0};
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(px, N, N, 8, N * 4, sp, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
        CGColorSpaceRelease(sp);
        if (ctx) {
            CGContextDrawImage(ctx, CGRectMake(0, 0, N, N), cg);
            CGContextRelease(ctx);
            int seen = 0, other = 0;
            for (int i = 0; i < N * N; i++) {
                CGFloat a = px[i * 4 + 3] / 255.0;
                if (a < 0.6) continue;
                CGFloat h, sat, v;
                CLDRGBtoHSB(MIN(px[i * 4] / 255.0 / a, 1), MIN(px[i * 4 + 1] / 255.0 / a, 1), MIN(px[i * 4 + 2] / 255.0 / a, 1), &h, &sat, &v);
                CLDBand b = CLDBandOf(h, sat, v);
                if (b == CLDBandNone || (band != CLDBandNone && b != band)) other++;
                else band = b;
                seen++;
            }
            if (!seen || other * 10 > seen) band = CLDBandNone;
        }
    }
    objc_setAssociatedObject(img, kBandKey, @(band), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return band;
}

static UIColor *CLDBandColor(CLDBand band) {
    if (gBeni && gSat != 0) {
        BOOL secondary = band == CLDBandCyan;
        return [UIColor colorWithHue:gHue1 saturation:gPrimarySaturation * (secondary ? 0.55 : 1)
                          brightness:secondary ? 0.95 : gPrimaryBrightness alpha:1];
    }
    return [UIColor colorWithHue:band == CLDBandCyan ? gHue2 : gHue1 saturation:gSat == 0 ? 0 : MIN(0.9, MAX(0.55, gSat))
                      brightness:gSat == 0 && band == CLDBandRed ? 0.42 : 0.95 alpha:1];
}


static UIColor *CLDDarkSurface(UIColor *c) {
    CGFloat r, g, b, a, h, s, v;
    if (gInTint || ![c getRed:&r green:&g blue:&b alpha:&a] || a < 0.5) return c;
    CLDRGBtoHSB(r, g, b, &h, &s, &v);
    if (s > 0.30 || v > 0.30) return c;
    gInTint = YES;
    UIColor *out = gHub ? [CLDTheme colorFromHex:(v < .07 ? 0x000000 : v < .16 ? 0x161616 : 0x242424) alpha:a]
                        : [UIColor colorWithHue:gHue1 saturation:0.34 brightness:MAX(0.12, v + 0.05) alpha:a];
    gInTint = NO;
    return out;
}

#define CLD_TINT_MAX 16
static SEL gTintSel[CLD_TINT_MAX];
static IMP gTintImp[CLD_TINT_MAX];
static unsigned gTintCount = 0;
typedef id (*CLDRegFn)(id, SEL, long, long, long, long, long, long,
                       double, double, double, double, double, double, double, double);

static id CLDTintWrap(id self, SEL _cmd, long a, long b, long c, long d, long e, long f,
                      double d0, double d1, double d2, double d3, double d4, double d5, double d6, double d7) {
    CLDRegFn orig = NULL;
    for (unsigned i = 0; i < gTintCount; i++) if (gTintSel[i] == _cmd) { orig = (CLDRegFn)gTintImp[i]; break; }
    if (!orig) return nil;
    id res = CLDTintAny(orig(self, _cmd, a, b, c, d, e, f, d0, d1, d2, d3, d4, d5, d6, d7));
    if (gSurf && gSat != 0 && [NSStringFromSelector(_cmd) containsString:@"olorName"] && [res isKindOfClass:UIColor.class]) {
        id name = (__bridge id)(void *)a;
        if ([name isKindOfClass:NSString.class] && [(NSString *)name hasPrefix:@"BG"]) {
            UIColor *base = res;
            res = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
                UIColor *r = [base resolvedColorWithTraitCollection:tc];
                return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? CLDDarkSurface(r) : r;
            }];
        }
    }
    return res;
}

static BOOL CLDForwardable(Method m) {
    char ret[64] = {0};
    method_getReturnType(m, ret, sizeof ret);
    if (ret[0] != '@') return NO;
    unsigned n = method_getNumberOfArguments(m), ints = 0, fps = 0;
    for (unsigned i = 2; i < n; i++) {
        char t[64] = {0};
        method_getArgumentType(m, i, t, sizeof t);
        const char *p = t;
        while (*p == 'r' || *p == 'n' || *p == 'N' || *p == 'o' || *p == 'O' || *p == 'R' || *p == 'V') p++;
        switch (*p) {
            case 'd': case 'f': fps++; break;
            case '@': case '#': case ':': case '*': case '^': case 'q': case 'Q': case 'l': case 'L':
            case 'i': case 'I': case 's': case 'S': case 'c': case 'C': case 'B': ints++; break;
            default: return NO;
        }
    }
    return ints <= 6 && fps <= 8;
}

static void CLDInstallColorFactories(void) {
#if defined(__arm64__)
    Class meta = object_getClass(UIColor.class);
    for (NSString *name in @[@"tux_colorName:theme:", @"tux_colorName:theme:p3:", @"colorWithHex:", @"colorWithHex:andAlpha:",
                             @"tux_experiment_acc_colorWithColorName:", @"tux_experiment_acc_dynamicColorWithColorName:"]) {
        Method m = class_getClassMethod(UIColor.class, NSSelectorFromString(name));
        if (!m || !CLDForwardable(m) || gTintCount >= CLD_TINT_MAX) continue;
        unsigned cnt = 0; BOOL own = NO;
        Method *list = class_copyMethodList(meta, &cnt);
        for (unsigned i = 0; i < cnt; i++) if (list[i] == m) { own = YES; break; }
        free(list);
        if (!own) continue;
        gTintSel[gTintCount] = method_getName(m);
        gTintImp[gTintCount] = method_getImplementation(m);
        gTintCount++;
        method_setImplementation(m, (IMP)CLDTintWrap);
    }
    CLDLog(@"Accent tint: wrapped %u TikTok colour factories", gTintCount);
#endif
}

static BOOL CLDIsDynamicColor(UIColor *c) {
    NSString *n = NSStringFromClass(c.class);
    return [n containsString:@"Dynamic"] || [n containsString:@"Provider"];
}

static BOOL CLDCGRGBA(CGColorRef c, CGFloat out[4]);
static UIColor *CLDDarkChrome(CGColorRef color, id delegate);
static BOOL CLDIsPageChrome(UIView *v);
static BOOL CLDInBanner(UIView *v);

static BOOL CLDIsOLEDCanvas(UIView *view) {
    if ([view isKindOfClass:UIWindow.class]) return YES;
    UIResponder *responder = view.nextResponder;
    if ([responder isKindOfClass:UIViewController.class] &&
        ((UIViewController *)responder).viewIfLoaded == view) return YES;
    if (![view isKindOfClass:UIScrollView.class] || [view isKindOfClass:UITextView.class]) return NO;
    UIWindow *window = view.window;
    return window && view.bounds.size.width >= window.bounds.size.width * 0.90 &&
        view.bounds.size.height >= window.bounds.size.height * 0.65;
}

static BOOL CLDShouldUseOLEDCanvas(UIView *view, const CGFloat components[4]) {
    if (!gSurf || gHub || components[3] < 0.99) return NO;
    CGFloat max = MAX(components[0], MAX(components[1], components[2]));
    CGFloat min = MIN(components[0], MIN(components[1], components[2]));
    return max <= 0.24 && max - min <= max * 0.38 + 0.004 &&
        view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark &&
        CLDIsOLEDCanvas(view) && CLDIsPageChrome(view) && !CLDInBanner(view);
}

static NSArray *CLDDarkGradientColors(NSArray *colors, CALayer *layer);
static NSUInteger CLDResyncTree(UIView *v, int depth) {
    NSUInteger fixed = 0;
    if ([v.layer.name hasPrefix:@"cld."]) return fixed;
    UIColor *bg = v.backgroundColor;
    if (bg && CLDIsDynamicColor(bg)) {
        UIColor *resolved = [bg resolvedColorWithTraitCollection:v.traitCollection];
        CGColorRef current = v.layer.backgroundColor;
        if (!current || !CGColorEqualToColor(current, resolved.CGColor)) {
            v.layer.backgroundColor = resolved.CGColor;
            fixed++;
        }
    }
    if (v.window && v.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark) {
        NSMutableArray<CALayer *> *gl = [NSMutableArray arrayWithObject:v.layer];
        if (v.layer.sublayers.count) [gl addObjectsFromArray:v.layer.sublayers];
        for (CALayer *l in gl) {
            if (![l isKindOfClass:CAGradientLayer.class] || [l.name hasPrefix:@"cld."]) continue;
            NSArray *cols = ((CAGradientLayer *)l).colors;
            NSArray *dark = CLDDarkGradientColors(cols, l);
            if (dark) { ((CAGradientLayer *)l).colors = dark; fixed++; }
        }
    }
    if (v.window && v.layer.backgroundColor && v.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark) {
        CGFloat c[4];
        if (CLDCGRGBA(v.layer.backgroundColor, c)) {
            UIColor *dark = CLDShouldUseOLEDCanvas(v, c) ? UIColor.blackColor : CLDDarkChrome(v.layer.backgroundColor, v);
            if (dark && !CGColorEqualToColor(v.layer.backgroundColor, dark.CGColor)) {
                v.layer.backgroundColor = dark.CGColor;
                fixed++;
            }
        }
    }
    if (v.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark && v.layer.backgroundColor &&
        v.bounds.size.width >= UIScreen.mainScreen.bounds.size.width * 0.85 && v.bounds.size.height >= 60) {
        CGColorRef cg = v.layer.backgroundColor;
        if (CGColorSpaceGetModel(CGColorGetColorSpace(cg)) == kCGColorSpaceModelRGB && CGColorGetNumberOfComponents(cg) >= 4) {
            const CGFloat *p = CGColorGetComponents(cg);
            CGFloat h, sat, val;
            CLDRGBtoHSB(p[0], p[1], p[2], &h, &sat, &val);
            if (val >= 0.85 && sat <= 0.2 && p[3] > 0.9) {
                v.layer.backgroundColor = UIColor.blackColor.CGColor;
                fixed++;
            }
        }
    }
    if (depth > 0) for (UIView *s in v.subviews) fixed += CLDResyncTree(s, depth - 1);
    return fixed;
}

extern BOOL CLDSystemSheetUp(void);
static void CLDResyncBackgrounds(NSString *why, BOOL force) {
    if (CLDSystemSheetUp()) return;
    if ((!gTint && !force) || UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) return;
    NSUInteger fixed = 0;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (w.hidden || [NSStringFromClass(w.class) containsString:@"Keyboard"] || [NSStringFromClass(w.class) containsString:@"TextEffects"]) continue;
            @try { fixed += CLDResyncTree(w, 60); } @catch (__unused NSException *e) {}
        }
    }
    static int logged;
    if (fixed && logged++ < 6) CLDLog(@"accent: re-synced %lu backgrounds (%@)", (unsigned long)fixed, why);
}

static void CLDResyncSoon(NSString *why) {
    static BOOL pendingSoon, pendingLate;
    if (!pendingSoon) {
        pendingSoon = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            pendingSoon = NO;
            CLDResyncBackgrounds(why, NO);
        });
    }
    if (!pendingLate) {
        pendingLate = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            pendingLate = NO;
            CLDResyncBackgrounds(why, NO);
        });
    }
}

static void CLDAccentTintRefresh(void) {
    id on = [CLDSettings.shared objectForKey:@"feature.accentTint"];
    gTint = on ? [on boolValue] : YES;
    id surf = [CLDSettings.shared objectForKey:@"feature.accentSurfaces"];
    gSurf = gTint && (surf ? [surf boolValue] : YES);
    id txt = [CLDSettings.shared objectForKey:@"feature.accentText"];
    gText = gTint && (txt ? [txt boolValue] : YES);
    CGFloat h = 0, s = 0, b = 0, a = 0;
    gInTint = YES;
    [CLDTheme.shared.accentBright getHue:&h saturation:&s brightness:&b alpha:&a];
    gInTint = NO;
    gBeni = CLDTheme.shared.accent == CLDAccentBeni && !CLDMultiAccentEnabled() && CLDThemeLiveAccent() == nil;
    gHub = CLDHubAccentEnabled();
    gHue1 = h;
    gHue2 = gBeni || gHub ? h : fmod(h + 40.0 / 360.0, 1.0);
    gPrimarySaturation = s;
    gPrimaryBrightness = b;
    gSat = s < 0.08 ? 0 : MAX(0.5, s);
    os_unfair_lock_lock(&gCacheLock);
    [gCGCache removeAllObjects];
    os_unfair_lock_unlock(&gCacheLock);
    gWhiteSurface = nil;
}

static void CLDAccentTintChanged(void) {
    CGFloat h1 = gHue1, s1 = gPrimarySaturation, b1 = gPrimaryBrightness;
    BOOL t = gTint, sf = gSurf, tx = gText, beni = gBeni, hub = gHub;
    CLDAccentTintRefresh();
    BOOL off = t && !gTint;
    if (fabs(h1 - gHue1) > 0.001 || fabs(s1 - gPrimarySaturation) > 0.001 || fabs(b1 - gPrimaryBrightness) > 0.001 ||
        t != gTint || sf != gSurf || tx != gText || beni != gBeni || hub != gHub) dispatch_async(dispatch_get_main_queue(), ^{
        if (off) CLDResyncBackgrounds(@"tint off", YES);
        else CLDResyncSoon(@"settings");
    });
}

static BOOL CLDAccentPage(UIViewController *controller) {
    NSString *name = NSStringFromClass(controller.class);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    return [name hasSuffix:@"TTKProfileHomeViewController"] || [name hasSuffix:@"TTKProfileOtherViewController"] ||
        [name hasSuffix:@"AWEIMChatRoomTabContainerViewController"] || [name hasSuffix:@"ChatRoomFeaturePagerViewController"];
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    gCGCache = [NSMutableDictionary dictionary];
    CLDAccentTintRefresh();
    CLDInstallColorFactories();
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:nil
                                                usingBlock:^(__unused NSNotification *n) { CLDAccentTintChanged(); }];
    [NSNotificationCenter.defaultCenter addObserverForName:@"CLDAdaptiveDidChangeNotification" object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) { CLDAccentTintRefresh(); }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) { CLDResyncSoon(@"back in the app"); }];
}

%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    @try {
        UIViewController *vc = (UIViewController *)self;
        if (CLDAccentPage(vc)) CLDUpdateNativeAccentBackdrop(vc.viewIfLoaded, YES);
        if (gTint && vc.isViewLoaded && vc.view.window && vc.view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark)
            CLDResyncSoon(@"screen");
    } @catch (__unused NSException *e) {}
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    UIViewController *vc = (UIViewController *)self;
    if (CLDAccentPage(vc)) CLDUpdateNativeAccentBackdrop(vc.viewIfLoaded, NO);
}
%end

%hook AWEIMInboxChatCollectionView
- (void)didMoveToWindow {
    %orig;
    UIView *feed = (UIView *)self;
    CLDUpdateNativeAccentBackdrop(feed, feed.window != nil);
}
%end

%hook UIWindow
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    %orig;
    @try {
        UIWindow *w = (UIWindow *)self;
        if (previous && previous.userInterfaceStyle != w.traitCollection.userInterfaceStyle &&
            UIApplication.sharedApplication.applicationState == UIApplicationStateActive) CLDResyncSoon(@"theme switch");
    } @catch (__unused NSException *e) {}
}
%end

%hook UIColor
+ (UIColor *)colorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha {
    UIColor *c = %orig;
    return CLDTintColor(c);
}
%end

static inline BOOL CLDOwnLayer(CALayer *l) { return [l.name hasPrefix:@"cld."]; }

static BOOL CLDInArtworkContext(UIView *v);
static UIView *CLDHostView(CALayer *l);
static BOOL CLDShapeIsArtwork(CALayer *l) {
    UIView *h = l.superlayer ? CLDHostView(l) : nil;
    return h && CLDInArtworkContext(h);
}
%hook CAShapeLayer
- (void)setFillColor:(CGColorRef)color {
    %orig(CLDOwnLayer((CALayer *)self) || CLDShapeIsArtwork((CALayer *)self) ? color : CLDTintCG(color));
}
- (void)setStrokeColor:(CGColorRef)color {
    %orig(CLDOwnLayer((CALayer *)self) || CLDShapeIsArtwork((CALayer *)self) ? color : CLDTintCG(color));
}
%end

static id CLDTintAnimValue(id v) {
    if (!v || CFGetTypeID((__bridge CFTypeRef)v) != CGColorGetTypeID()) return v;
    return (__bridge id)CLDTintCG((__bridge CGColorRef)v);
}

static BOOL CLDIsColorKey(NSString *k) {
    return [k isEqualToString:@"fillColor"] || [k isEqualToString:@"strokeColor"] || [k isEqualToString:@"backgroundColor"];
}

static CGColorRef CLDTintSurfaceCG(CGColorRef cg) {
    if (!gSurf || gSat == 0 || gInTint || !cg) return CLDTintCG(cg);
    if (CGColorSpaceGetModel(CGColorGetColorSpace(cg)) == kCGColorSpaceModelRGB && CGColorGetNumberOfComponents(cg) >= 4) {
        const CGFloat *p = CGColorGetComponents(cg);
        if (p[0] > 0.985 && p[1] > 0.985 && p[2] > 0.985 && p[3] > 0.999) {
            if (!gWhiteSurface) {
                gInTint = YES;
                gWhiteSurface = gHub ? [CLDTheme colorFromHex:0xFFFFFF] : [UIColor colorWithHue:gHue1 saturation:0.14 brightness:1.0 alpha:1];
                gInTint = NO;
            }
            return gWhiteSurface.CGColor;
        }
    }
    return CLDTintCG(cg);
}

static BOOL CLDIsPageChrome(UIView *v);
static BOOL CLDCGRGBA(CGColorRef c, CGFloat out[4]);

static UIView *CLDHostView(CALayer *l) {
    for (int i = 0; l && i < 8; i++, l = l.superlayer)
        if ([l.delegate isKindOfClass:UIView.class]) return (UIView *)l.delegate;
    return nil;
}

static BOOL CLDInBanner(UIView *v) {
    static Class banner;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ banner = objc_getClass("_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView"); });
    for (UIView *view = v; view; view = view.superview)
        if (banner && [view isKindOfClass:banner]) return YES;
    return NO;
}

static NSArray *CLDDarkGradientColors(NSArray *colors, CALayer *layer) {
    if (!gSurf || gSat == 0 || gInTint || ![colors isKindOfClass:NSArray.class] || !layer) return nil;
    BOOL anyBlack = NO;
    for (id c in colors) {
        CGFloat k[4];
        if (CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID() && CLDCGRGBA((__bridge CGColorRef)c, k) &&
            MAX(k[0], MAX(k[1], k[2])) <= 0.14 && MAX(k[0], MAX(k[1], k[2])) - MIN(k[0], MIN(k[1], k[2])) <= 0.05 && k[3] > 0.01) { anyBlack = YES; break; }
    }
    if (!anyBlack) return nil;
    UIView *v = CLDHostView(layer);
    if (!v || CLDInBanner(v) || v.traitCollection.userInterfaceStyle != UIUserInterfaceStyleDark || !CLDIsPageChrome(v)) return nil;
    NSMutableArray *out = [colors mutableCopy];
    gInTint = YES;
    for (NSUInteger i = 0; i < out.count; i++) {
        CGFloat k[4];
        id c = out[i];
        if (CFGetTypeID((__bridge CFTypeRef)c) != CGColorGetTypeID() || !CLDCGRGBA((__bridge CGColorRef)c, k)) continue;
        if (MAX(k[0], MAX(k[1], k[2])) <= 0.14 && MAX(k[0], MAX(k[1], k[2])) - MIN(k[0], MIN(k[1], k[2])) <= 0.05)
            out[i] = (__bridge id)(gHub ? [CLDTheme colorFromHex:0x000000 alpha:k[3]] : [UIColor colorWithHue:gHue1 saturation:0.34 brightness:0.11 alpha:k[3]]).CGColor;
    }
    gInTint = NO;
    return out;
}

static NSArray *CLDTintGradientColors(NSArray *colors) {
    if (!gSurf || gSat == 0 || gInTint || ![colors isKindOfClass:NSArray.class]) return colors;
    NSMutableArray *out = nil;
    for (NSUInteger i = 0; i < colors.count; i++) {
        id c = colors[i];
        if (CFGetTypeID((__bridge CFTypeRef)c) != CGColorGetTypeID()) continue;
        CGColorRef cg = (__bridge CGColorRef)c;
        if (CGColorSpaceGetModel(CGColorGetColorSpace(cg)) != kCGColorSpaceModelRGB || CGColorGetNumberOfComponents(cg) < 4) continue;
        const CGFloat *p = CGColorGetComponents(cg);
        if (!(p[0] > 0.985 && p[1] > 0.985 && p[2] > 0.985)) continue;
        if (!out) out = [colors mutableCopy];
        gInTint = YES;
        out[i] = (__bridge id)(gHub ? [CLDTheme colorFromHex:0xFFFFFF alpha:p[3]] : [UIColor colorWithHue:gHue1 saturation:0.14 brightness:1.0 alpha:p[3]]).CGColor;
        gInTint = NO;
    }
    return out ?: colors;
}

%hook CAGradientLayer
- (void)setColors:(NSArray *)colors {
    if (CLDOwnLayer((CALayer *)self) ||
        (gSurf && gSat != 0 && CLDInBanner(CLDHostView((CALayer *)self)))) {
        %orig;
        return;
    }
    NSArray *dark = nil;
    @try { dark = CLDDarkGradientColors(colors, (CALayer *)self); } @catch (__unused NSException *e) {}
    %orig(dark ?: CLDTintGradientColors(colors));
}
%end

static BOOL CLDCGRGBA(CGColorRef c, CGFloat out[4]) {
    if (!c) return NO;
    CGColorSpaceModel m = CGColorSpaceGetModel(CGColorGetColorSpace(c));
    size_t n = CGColorGetNumberOfComponents(c);
    const CGFloat *p = CGColorGetComponents(c);
    if (m == kCGColorSpaceModelRGB && n >= 4) { out[0] = p[0]; out[1] = p[1]; out[2] = p[2]; out[3] = p[3]; return YES; }
    if (m == kCGColorSpaceModelMonochrome && n >= 2) { out[0] = out[1] = out[2] = p[0]; out[3] = p[1]; return YES; }
    return NO;
}

static const void *kChromeKey = &kChromeKey;
static BOOL CLDIsPageChrome(UIView *v) {
    NSNumber *known = objc_getAssociatedObject(v, kChromeKey);
    if (known) return known.boolValue;
    static NSArray<NSString *> *media;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        media = @[@"Feed", @"Aweme", @"Play", @"Video", @"Live", @"Camera", @"Story", @"Photo", @"Media", @"Preview",
                  @"Record", @"Studio", @"Player", @"Splash", @"Keyboard", @"CLD", @"Effect", @"Album"];
    });
    static NSArray<NSString *> *pages;
    static dispatch_once_t once2;
    dispatch_once(&once2, ^{ pages = @[@"Inbox", @"Skylight", @"Profile", @"Notice", @"Notification", @"Setting", @"IMImpl", @"AWEIM"]; });
    BOOL page = NO, isMedia = NO;
    for (UIView *u = v; u && !page; u = u.superview) {
        NSString *n = NSStringFromClass(u.class);
        for (NSString *m in pages) if ([n containsString:m]) { page = YES; break; }
        if (!page && !isMedia) for (NSString *m in media) if ([n containsString:m]) { isMedia = YES; break; }
    }
    BOOL ok = page || !isMedia;
    if (v.window) objc_setAssociatedObject(v, kChromeKey, @(ok), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return ok;
}

static UIColor *CLDDarkChrome(CGColorRef color, id delegate) {
    if (!gSurf || gSat == 0 || ![delegate isKindOfClass:UIView.class]) return nil;
    CGFloat c[4];
    if (!CLDCGRGBA(color, c)) return nil;
    BOOL black = c[3] > 0.99 && c[0] < 0.04 && c[1] < 0.04 && c[2] < 0.04;
    BOOL faint = c[3] >= 0.05 && c[3] <= 0.30 && c[0] > 0.95 && c[1] > 0.95 && c[2] > 0.95;
    if (!black && !faint) return nil;
    UIView *v = (UIView *)delegate;
    if (v.traitCollection.userInterfaceStyle != UIUserInterfaceStyleDark || !CLDIsPageChrome(v)) return nil;
    if (gHub) return black ? [CLDTheme colorFromHex:0x000000] : [CLDTheme colorFromHex:0xFFFFFF alpha:c[3]];
    if (black && CLDIsOLEDCanvas(v)) return UIColor.blackColor;
    gInTint = YES;
    UIColor *out = black ? [UIColor colorWithHue:gHue1 saturation:0.34 brightness:0.11 alpha:1]
                         : [UIColor colorWithHue:gHue1 saturation:MIN(0.6, MAX(0.35, gSat)) brightness:0.95 alpha:MIN(0.32, c[3] * 1.5)];
    gInTint = NO;
    return out;
}

%hook CALayer
- (void)setBackgroundColor:(CGColorRef)color {
    if (CLDOwnLayer((CALayer *)self)) {
        %orig(color);
        return;
    }
    if (gSurf && color) {
        id d = ((CALayer *)self).delegate;
        CGFloat c[4];
        if (CLDCGRGBA(color, c)) {
            if (CLDHubNeutral(c[0], c[1], c[2])) {
                %orig(color);
                return;
            }
            UIColor *dark = [d isKindOfClass:UIView.class] && CLDShouldUseOLEDCanvas(d, c) ? UIColor.blackColor :
                ((c[0] < 0.04 || c[0] > 0.95) ? CLDDarkChrome(color, d) : nil);
            if (dark) {
                CGColorRef use = dark.CGColor;
                %orig(use);
                return;
            }
            if (c[3] > 0.999 && c[0] > 0.985 && c[1] > 0.985 && c[2] > 0.985 && [d isKindOfClass:UIView.class] &&
                ((UIView *)d).traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark) {
                %orig(CLDTintCG(color));
                return;
            }
        }
    }
    %orig(CLDTintSurfaceCG(color));
}
- (void)addAnimation:(CAAnimation *)anim forKey:(NSString *)key {
    if (gTint && [anim isKindOfClass:CAPropertyAnimation.class] && CLDIsColorKey(((CAPropertyAnimation *)anim).keyPath) &&
        !CLDOwnLayer((CALayer *)self) && !CLDShapeIsArtwork((CALayer *)self)) {
        @try {
            CAPropertyAnimation *a = [anim copy];
            if ([a isKindOfClass:CAKeyframeAnimation.class]) {
                NSMutableArray *vals = [NSMutableArray array];
                for (id v in ((CAKeyframeAnimation *)a).values) [vals addObject:CLDTintAnimValue(v) ?: v];
                ((CAKeyframeAnimation *)a).values = vals;
            } else if ([a isKindOfClass:CABasicAnimation.class]) {
                CABasicAnimation *ba = (CABasicAnimation *)a;
                ba.fromValue = CLDTintAnimValue(ba.fromValue);
                ba.toValue = CLDTintAnimValue(ba.toValue);
                ba.byValue = CLDTintAnimValue(ba.byValue);
            }
            anim = a;
        } @catch (__unused NSException *e) {}
    }
    %orig(anim, key);
}
%end

static const void *kOrigImgKey = &kOrigImgKey;
static const void *kNoTintKey = &kNoTintKey;

static BOOL CLDInArtworkContext(UIView *v) {
    static NSArray<NSString *> *marks;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        marks = @[@"Emoji", @"Emoticon", @"Reaction", @"Sticker", @"AWEIM", @"TTKIM", @"TikTokIMImpl", @"IESIM",
                  @"ChatRoom", @"Message"];
    });
    for (int i = 0; v && i < 14; i++, v = v.superview) {
        NSString *n = NSStringFromClass(v.class);
        for (NSString *m in marks) if ([n containsString:m]) return YES;
    }
    return NO;
}

%hook UIImageView
- (void)setImage:(UIImage *)image {
    CLDBand band = gTint && !objc_getAssociatedObject(self, kNoTintKey) ? CLDIconBand(image) : CLDBandNone;
    UIImage *img = image;
    if (band != CLDBandNone && ((UIView *)self).window && CLDInArtworkContext((UIView *)self)) {
        objc_setAssociatedObject(self, kNoTintKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        band = CLDBandNone;
    }
    objc_setAssociatedObject(self, kOrigImgKey, band != CLDBandNone ? image : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (band != CLDBandNone) {
        ((UIImageView *)self).tintColor = CLDBandColor(band);
        img = [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    %orig(img);
}
- (void)didMoveToWindow {
    %orig;
    UIImage *orig = objc_getAssociatedObject(self, kOrigImgKey);
    if (!orig || !((UIView *)self).window || !CLDInArtworkContext((UIView *)self)) return;
    objc_setAssociatedObject(self, kNoTintKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(self, kOrigImgKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ((UIImageView *)self).image = orig;
}
- (void)setTintColor:(UIColor *)color {
    if (((UIView *)self).traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight) {
        %orig(color);
        return;
    }
    %orig(CLDTextToneAny(color));
}
%end

static id CLDRingColor(id c, CGFloat hue, CGFloat t) {
    UIColor *u = gSat == 0 ? [UIColor colorWithWhite:0.97 - 0.2 * t alpha:1]
                           : [UIColor colorWithHue:hue saturation:MIN(0.85, MAX(0.5, gSat)) brightness:0.95 alpha:1];
    if (c && CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID()) return (__bridge id)u.CGColor;
    return u;
}

static NSArray *CLDRemapRing(NSArray *colors) {
    BOOL colourful = [colors isKindOfClass:NSArray.class] && colors.count >= 2;
    for (id c in colourful ? colors : @[]) {
        UIColor *u = CFGetTypeID((__bridge CFTypeRef)c) == CGColorGetTypeID() ? [UIColor colorWithCGColor:(__bridge CGColorRef)c]
                   : [c isKindOfClass:UIColor.class] ? c : nil;
        CGFloat h = 0, s = 0, v = 0, a = 0;
        if (![u getHue:&h saturation:&s brightness:&v alpha:&a] || s < 0.25 || a < 0.05) { colourful = NO; break; }
    }
    if (!gTint || !colourful) return colors;
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:colors.count];
    for (NSUInteger i = 0; i < colors.count; i++) {
        CGFloat t = (CGFloat)i / (colors.count - 1);
        [out addObject:CLDRingColor(colors[i], fmod(gHue1 + t * 40.0 / 360.0, 1.0), t)];
    }
    return out;
}

%hook TTKAvatarRingView
- (void)setBorderColors:(NSArray *)colors forBorderView:(id)view {
    @try { CLDRingNoteOriginal(view, colors); } @catch (__unused NSException *e) {}
    NSArray *use = colors;
    @try { use = CLDRemapRing(colors); } @catch (__unused NSException *e) {}
    %orig(use, view);
    @try { CLDRingNoteColors(view, use); } @catch (__unused NSException *e) {}
}
%end

%hook TTKStoryGradientBorderView
- (void)setColors:(NSArray *)colors {
    @try { CLDRingNoteOriginal((UIView *)self, colors); } @catch (__unused NSException *e) {}
    NSArray *use = colors;
    @try { use = CLDRemapRing(colors); } @catch (__unused NSException *e) {}
    %orig(use);
}
%end

#pragma mark - text and glyphs (feature.accentText)

static UIColor *CLDTextTone(UIColor *c) {
    if (!gText || gSat == 0 || gInTint || ![c isKindOfClass:UIColor.class]) return c;
    CGFloat r, g, b, a, h, s, v;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) return c;
    if (CLDHubNeutral(r, g, b)) return c;
    CLDRGBtoHSB(r, g, b, &h, &s, &v);
    if (s > 0.12 || a < 0.05) return c;
    if (gHub) {
        if (v < .33 || v > .78) return c;
        return [CLDTheme colorFromHex:(v < .52 ? 0x898989 : 0xB8B8B8) alpha:a];
    }
    gInTint = YES;
    UIColor *out = c;
    if (v <= 0.24) out = [UIColor colorWithHue:gHue1 saturation:MIN(0.6, MAX(0.35, gSat * 0.7)) brightness:MAX(v, 0.17) alpha:a];
    else if (v >= 0.33 && v <= 0.78) out = [UIColor colorWithHue:gHue1 saturation:0.22 brightness:v alpha:a];
    gInTint = NO;
    return out;
}

static UIColor *CLDTextToneAny(UIColor *c) {
    if (!gText || ![c isKindOfClass:UIColor.class]) return c;
    if ([NSStringFromClass(c.class) containsString:@"Dynamic"]) return c;
    return CLDTextTone(c);
}

static NSAttributedString *CLDTextToneAttributed(NSAttributedString *s) {
    if (!gText || ![s isKindOfClass:NSAttributedString.class] || !s.length) return s;
    __block NSMutableAttributedString *m = nil;
    [s enumerateAttribute:NSForegroundColorAttributeName inRange:NSMakeRange(0, s.length) options:0
               usingBlock:^(id value, NSRange range, __unused BOOL *stop) {
        if (![value isKindOfClass:UIColor.class]) return;
        UIColor *mapped = CLDTextToneAny(value);
        if (mapped == value) return;
        if (!m) m = [s mutableCopy];
        [m addAttribute:NSForegroundColorAttributeName value:mapped range:range];
    }];
    return m ?: s;
}

%hook UILabel
- (void)setTextColor:(UIColor *)color {
    %orig(CLDTextToneAny(color));
}
- (void)setAttributedText:(NSAttributedString *)text {
    %orig(CLDTextToneAttributed(text));
}
%end

%hook UIButton
- (void)setTitleColor:(UIColor *)color forState:(UIControlState)state {
    %orig(CLDTextToneAny(color), state);
}
%end

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
