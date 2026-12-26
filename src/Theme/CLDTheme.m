// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDTheme.h"
#import "CLDAccentBackdrop.h"
#import <objc/message.h>
#import <objc/runtime.h>
#include <math.h>
#import "CLDFontHook.h"
#import "CLDLoc.h"

@interface CLDGlassBackdrop : UIVisualEffectView
@property (nonatomic, strong) UIColor *baseTint;
- (void)press;
- (void)releasePress;
- (void)applyTint:(UIColor *)tint;
@end

@implementation CLDGlassBackdrop {
    BOOL _pressed;
}

- (void)refreshEffectAnimated:(BOOL)animated {
    UIColor *tint = _pressed
        ? [(self.baseTint ?: CLDTheme.shared.accentBright) colorWithAlphaComponent:.52]
        : self.baseTint;
    UIVisualEffect *effect = [CLDTheme glassEffectTint:tint clear:YES interactive:YES];
    if (animated && !CLDTheme.shared.reduceMotion) {
        [UIView animateWithDuration:_pressed ? .12 : .29 delay:0
                            options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                         animations:^{ self.effect = effect; } completion:nil];
    } else {
        self.effect = effect;
    }
}

- (void)applyTint:(UIColor *)tint {
    if (self.effect && (self.baseTint == tint || [self.baseTint isEqual:tint])) return;
    self.baseTint = tint;
    [self refreshEffectAnimated:self.effect != nil];
}

- (void)press { _pressed = YES; [self refreshEffectAnimated:YES]; }
- (void)releasePress { _pressed = NO; [self refreshEffectAnimated:YES]; }
@end

static char kCLDGlassBackdrop, kCLDGlassRadius;

// Give the optical renderer the actual contour. Masking a rectangle after
// rendering clips away its refracting edge. A negative radius is a capsule.
void CLDGlassCorners(UIView *view, CGFloat radius) {
    if (!view) return;
    NSNumber *last = objc_getAssociatedObject(view, &kCLDGlassRadius);
    if (last && last.doubleValue == radius) return;
    objc_setAssociatedObject(view, &kCLDGlassRadius, @(radius), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    view.layer.cornerCurve = kCACornerCurveContinuous;
    Class config = NSClassFromString(@"UICornerConfiguration");
    Class fixed = NSClassFromString(@"UICornerRadius");
    SEL setter = NSSelectorFromString(@"setCornerConfiguration:");
    SEL capsule = NSSelectorFromString(@"capsuleConfiguration");
    SEL corners = NSSelectorFromString(@"configurationWithRadius:");
    SEL make = NSSelectorFromString(@"fixedRadius:");
    id value = nil;
    if (radius < 0 && [config respondsToSelector:capsule])
        value = ((id (*)(id,SEL))objc_msgSend)(config, capsule);
    else if (radius >= 0 && [fixed respondsToSelector:make] && [config respondsToSelector:corners]) {
        id r = ((id (*)(id,SEL,CGFloat))objc_msgSend)(fixed, make, radius);
        value = ((id (*)(id,SEL,id))objc_msgSend)(config, corners, r);
    }
    if (value && [view respondsToSelector:setter])
        ((void (*)(id,SEL,id))objc_msgSend)(view, setter, value);
    else {
        view.layer.cornerRadius = radius < 0 ? MIN(view.bounds.size.width, view.bounds.size.height) * .5 : radius;
        view.clipsToBounds = YES;
    }
}

void CLDRemoveGlassBackdrop(UIView *host) {
    CLDGlassBackdrop *glass = host ? objc_getAssociatedObject(host, &kCLDGlassBackdrop) : nil;
    if (!glass) return;
    if ([host isKindOfClass:UIControl.class])
        [(UIControl *)host removeTarget:glass action:NULL forControlEvents:UIControlEventAllEvents];
    [glass removeFromSuperview];
    objc_setAssociatedObject(host, &kCLDGlassBackdrop, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

UIVisualEffectView *CLDApplyGlassBackdrop(UIView *host, CGRect frame, CGFloat radius, UIColor *tint) {
    if (!host) return nil;
    if (CLDTheme.shared.design != CLDDesignGlass || UIAccessibilityIsReduceTransparencyEnabled()) {
        CLDRemoveGlassBackdrop(host);
        return nil;
    }
    CLDGlassBackdrop *glass = objc_getAssociatedObject(host, &kCLDGlassBackdrop);
    if (!glass) {
        glass = [[CLDGlassBackdrop alloc] initWithEffect:nil];
        glass.userInteractionEnabled = NO;
        glass.accessibilityElementsHidden = YES;
        glass.clipsToBounds = NO;
        glass.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(host, &kCLDGlassBackdrop, glass, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [host insertSubview:glass atIndex:0];
        if ([host isKindOfClass:UIControl.class]) {
            UIControl *control = (UIControl *)host;
            [control addTarget:glass action:@selector(press) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
            [control addTarget:glass action:@selector(releasePress) forControlEvents:UIControlEventTouchUpInside |
                UIControlEventTouchUpOutside | UIControlEventTouchDragExit | UIControlEventTouchCancel];
        }
    }
    if (glass.superview != host) [host insertSubview:glass atIndex:0];
    if (!CGRectEqualToRect(glass.frame, frame)) glass.frame = frame;
    CLDGlassCorners(glass, radius);
    [glass applyTint:tint];
    return glass;
}

typedef struct {
    uint32_t accentBright, pillBg, pillFg, bg0, surface, surface2;
} CLDAccentTokens;

static uint32_t CLDHexHSB(CGFloat h, CGFloat s, CGFloat b) {
    CGFloat r = 0, g = 0, bl = 0, al = 1;
    [[UIColor colorWithHue:h saturation:MIN(MAX(s, 0), 1) brightness:MIN(MAX(b, 0), 1) alpha:1] getRed:&r green:&g blue:&bl alpha:&al];
    return ((uint32_t)lround(r * 255) << 16) | ((uint32_t)lround(g * 255) << 8) | (uint32_t)lround(bl * 255);
}

static CLDAccentTokens TokensFromColor(UIColor *c) {
    CGFloat h = 0, s = 0, b = 0, a = 1;
    [c getHue:&h saturation:&s brightness:&b alpha:&a];
    BOOL grey = s < 0.08;
    if (grey) s = 0;
    if (grey && b < 0.15) return (CLDAccentTokens){ 0xD4D4D8, 0x2A2A2A, 0x111111, 0x000000, 0x0A0A0A, 0x141414 };
    return (CLDAccentTokens){ CLDHexHSB(h, grey ? 0 : MAX(s, 0.25), MAX(b, 0.6)), CLDHexHSB(h, s * 0.32, 0.95), CLDHexHSB(h, MIN(1, s + 0.2), 0.24),
                              0x000000, CLDHexHSB(h, s * 0.35, 0.06), CLDHexHSB(h, s * 0.30, 0.11) };
}

static CLDAccentTokens CustomTokens(void) {
    unsigned hex = 0xE65269;
    id v = [CLDSettings.shared objectForKey:@"accent.custom"];
    if ([v isKindOfClass:NSString.class]) [[NSScanner scannerWithString:v] scanHexInt:&hex];
    return TokensFromColor([CLDTheme colorFromHex:hex]);
}

static UIColor *gLiveAccent;
static CLDAccentTokens gLiveTokens;
void CLDThemeSetLiveAccent(UIColor *c) {
    gLiveAccent = c;
    if (c) gLiveTokens = TokensFromColor(c);
}
UIColor *CLDThemeLiveAccent(void) { return gLiveAccent; }

static CLDAccentTokens ThemeTokens(void);

static CLDAccentTokens TokensFor(CLDAccent a) {
    if (CLDHubAccentEnabled()) {
        CLDAccentTokens hub = {0xD4D4D4, 0xD4D4D4, 0x000000, 0x000000, 0x121212, 0x232323};
        if (gLiveAccent) {
            // The silver scene follows the lightness of media, never its hue.
            CGFloat r = 0, g = 0, b = 0;
            if ([gLiveAccent getRed:&r green:&g blue:&b alpha:NULL]) {
                uint32_t level = (uint32_t)round(196 + 42 * MIN(1, MAX(0, .2126*r + .7152*g + .0722*b)));
                hub.pillBg = hub.accentBright = level * 0x010101;
            }
        }
        return hub;
    }
    int32_t rgb = CLDConfiguredCornerRGB();
    if (rgb >= 0) {
        static __thread int32_t previousRGB = -1;
        static __thread CLDAccentTokens cornerTokens;
        if (previousRGB != rgb) {
            cornerTokens = TokensFromColor([CLDTheme colorFromHex:(uint32_t)rgb]);
            previousRGB = rgb;
        }
        return cornerTokens;
    }
    if (gLiveAccent) return gLiveTokens;
    switch (a) {
        case CLDAccentTheme:    return ThemeTokens();
        case CLDAccentCustom:   return CustomTokens();
        case CLDAccentPurple:   return (CLDAccentTokens){0xC4A7FF,0xE7DBFF,0x221242,0x000000,0x0A0810,0x13101D};
        case CLDAccentBlue:     return (CLDAccentTokens){0xA9D7F0,0xCBE6F6,0x103142,0x000000,0x080D12,0x101820};
        case CLDAccentAmber:    return (CLDAccentTokens){0xE8CE9A,0xEBD9AF,0x3A2C12,0x000000,0x0F0C06,0x18130A};
        case CLDAccentCloud:    return (CLDAccentTokens){0x6F9FF4,0xB6E4FC,0x0F2A4D,0x000000,0x080C14,0x101724};
        case CLDAccentGraphite: return (CLDAccentTokens){0x8B8F96,0xC9CCD1,0x1C1E22,0x000000,0x0B0B0C,0x141416};
        case CLDAccentSakura:   return (CLDAccentTokens){0xFF7EB6,0xFFD6E8,0x3D0E24,0x000000,0x0F070C,0x180C13};
        case CLDAccentGreen:    return (CLDAccentTokens){0x47A76A,0xA9DEB7,0x102D1A,0x000000,0x08110B,0x14261B};
        case CLDAccentBeni:
        default:                return (CLDAccentTokens){0xE65269,0xF8ADBA,0x2C080F,0x000000,0x12090C,0x211015};
    }
}


#pragma mark - Custom Material 3 theme (0.70)

static NSDictionary *CLDThemeDict(void) {
    id v = [CLDSettings.shared objectForKey:@"theme.custom"];
    return [v isKindOfClass:NSDictionary.class] ? v : nil;
}

static BOOL CLDParseHex(id v, uint32_t *rgb, CGFloat *alpha) {
    if (![v isKindOfClass:NSString.class]) return NO;
    NSString *s = [[(NSString *)v stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet] uppercaseString];
    if ([s hasPrefix:@"#"]) s = [s substringFromIndex:1];
    if ([s hasPrefix:@"0X"]) s = [s substringFromIndex:2];
    NSCharacterSet *bad = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEF"] invertedSet];
    if (!s.length || [s rangeOfCharacterFromSet:bad].location != NSNotFound) return NO;
    if (s.length == 3) s = [NSString stringWithFormat:@"%C%C%C%C%C%C", [s characterAtIndex:0], [s characterAtIndex:0],
                            [s characterAtIndex:1], [s characterAtIndex:1], [s characterAtIndex:2], [s characterAtIndex:2]];
    if (s.length != 6 && s.length != 8) return NO;
    unsigned long long x = 0;
    [[NSScanner scannerWithString:s] scanHexLongLong:&x];
    if (s.length == 8) { if (rgb) *rgb = (uint32_t)(x >> 8); if (alpha) *alpha = (x & 0xFF) / 255.0; }
    else { if (rgb) *rgb = (uint32_t)x; if (alpha) *alpha = 1; }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    return YES;
}

static uint32_t CLDThemeRGB(NSString *key, uint32_t fallback) {
    uint32_t c = fallback;
    return CLDParseHex(CLDThemeDict()[key], &c, NULL) ? c : fallback;
}

static CLDAccentTokens ThemeTokens(void) {
    CLDAccentTokens d = TokensFor(CLDAccentBeni);
    return (CLDAccentTokens){ CLDThemeRGB(@"primary", d.accentBright), CLDThemeRGB(@"primaryContainer", d.pillBg),
                              CLDThemeRGB(@"onPrimaryContainer", d.pillFg), CLDThemeRGB(@"background", d.bg0),
                              CLDThemeRGB(@"surface", d.surface), CLDThemeRGB(@"surfaceVariant", d.surface2) };
}

NSString * const CLDDesignDidChangeNotification = @"CLDDesignDidChangeNotification";

@implementation CLDTheme

+ (instancetype)shared {
    static CLDTheme *t;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ t = [CLDTheme new]; });
    return t;
}

- (CLDMode)mode     { return CLDSettings.shared.mode; }
- (CLDAccent)accent { return CLDSettings.shared.accent; }
- (BOOL)usesBlur { return NO; }
- (BOOL)hub { return CLDHubAccentEnabled(); }
- (BOOL)reduceMotion {
    return UIAccessibilityIsReduceMotionEnabled() || [CLDSettings.shared boolForKey:@"cld.reduceMotion"] || CLDPerfMode();
}
- (CLDDesign)design {
    return self.hub && [CLDTheme hasNativeGlass] && !UIAccessibilityIsReduceTransparencyEnabled()
        ? CLDDesignGlass : CLDDesignMaterial;
}
- (NSString *)designName { return self.hub ? @"Nox" : @"Material 3"; }
- (BOOL)nothingLight { return NO; }
- (UIColor *)nothingRed { return [CLDTheme colorFromHex:0xD71921]; }
- (UIColor *)controlOn { return self.hub ? self.accentPillBg : self.accentBright; }
- (UIColor *)controlOnFg { return self.hub ? self.accentPillFg : [CLDTheme foregroundForFill:self.controlOn]; }

+ (BOOL)hasNativeGlass { return NSClassFromString(@"UIGlassEffect") != nil; }

+ (UIVisualEffect *)glassEffectTint:(UIColor *)tint clear:(BOOL)clear interactive:(BOOL)interactive {
    Class g = NSClassFromString(@"UIGlassEffect");
    if (g) {
        UIVisualEffect *e = nil;
        SEL withStyle = NSSelectorFromString(@"effectWithStyle:");
        if ([g respondsToSelector:withStyle]) e = ((UIVisualEffect *(*)(id, SEL, NSInteger))objc_msgSend)(g, withStyle, clear ? 1 : 0);
        if (!e) e = [g new];
        SEL setInteractive = NSSelectorFromString(@"setInteractive:"), setTint = NSSelectorFromString(@"setTintColor:");
        if ([e respondsToSelector:setInteractive]) ((void (*)(id, SEL, BOOL))objc_msgSend)(e, setInteractive, interactive);
        if (tint && [e respondsToSelector:setTint]) ((void (*)(id, SEL, id))objc_msgSend)(e, setTint, tint);
        if (e) return e;
    }
    return [UIBlurEffect effectWithStyle:clear ? UIBlurEffectStyleSystemUltraThinMaterialDark : UIBlurEffectStyleSystemThinMaterialDark];
}

+ (UIImage *)dotMatrixText:(NSString *)text height:(CGFloat)height color:(UIColor *)color {
    if (!text.length || height < 4) return nil;
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 120; });
    CGFloat r = 0, g = 0, b = 0, a = 1;
    [color getRed:&r green:&g blue:&b alpha:&a];
    NSString *key = [NSString stringWithFormat:@"%@|%.1f|%.2f%.2f%.2f%.2f", text, height, r, g, b, a];
    UIImage *hit = [cache objectForKey:key];
    if (hit) return hit;
    const int rows = 13;
    UIFont *f = [UIFont systemFontOfSize:12.5 weight:UIFontWeightBold];
    NSDictionary *at = @{ NSFontAttributeName: f, NSForegroundColorAttributeName: UIColor.whiteColor, NSKernAttributeName: @1.2 };
    CGSize ts = [text sizeWithAttributes:at];
    int cols = (int)ceil(ts.width) + 2;
    if (cols < 2 || cols > 1200) return nil;
    uint8_t *px = calloc((size_t)cols * rows, 1);
    CGColorSpaceRef sp = CGColorSpaceCreateDeviceGray();
    CGContextRef cx = CGBitmapContextCreate(px, cols, rows, 8, cols, sp, kCGImageAlphaNone);
    CGColorSpaceRelease(sp);
    if (!cx) { free(px); return nil; }
    UIGraphicsPushContext(cx);
    CGContextTranslateCTM(cx, 0, rows);
    CGContextScaleCTM(cx, 1, -1);
    CGContextSetShouldAntialias(cx, YES);
    [text drawAtPoint:CGPointMake(1, (rows - f.lineHeight) / 2.0 + 0.5) withAttributes:at];
    UIGraphicsPopContext();
    CGContextRelease(cx);
    CGFloat cell = height / rows;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(cols * cell, height) format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        [color setFill];
        for (int y = 0; y < rows; y++) for (int x = 0; x < cols; x++) {
            uint8_t v = px[y * cols + x];
            if (v < 110) continue;
            CGFloat d = cell * (v > 200 ? 0.82 : 0.62);
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x * cell + (cell - d) / 2, y * cell + (cell - d) / 2, d, d)] fill];
        }
    }];
    free(px);
    if (img) [cache setObject:img forKey:key];
    return img;
}

+ (NSString *)styled:(NSString *)text { return text; }

#pragma mark - Colours

+ (CGFloat)accentSaturation {
    id v = [CLDSettings.shared objectForKey:@"accent.saturation"];
    if (![v respondsToSelector:@selector(doubleValue)]) return 1.0;
    CGFloat f = [v doubleValue];
    return MIN(2.0, MAX(0.0, f));
}

+ (UIColor *)adjustSaturation:(UIColor *)c by:(CGFloat)factor {
    if (factor == 1.0 || !c) return c;
    CGFloat h = 0, s = 0, b = 0, a = 1;
    if (![c getHue:&h saturation:&s brightness:&b alpha:&a]) return c;
    return [UIColor colorWithHue:h saturation:MIN(1.0, MAX(0.0, s * factor)) brightness:b alpha:a];
}

- (UIColor *)bg {
    return [CLDTheme colorFromHex:TokensFor(self.accent).bg0];
}
- (UIColor *)surface {
    return [CLDTheme colorFromHex:TokensFor(self.accent).surface];
}
- (UIColor *)surface2 {
    return [CLDTheme colorFromHex:TokensFor(self.accent).surface2];
}
- (UIColor *)accentBright { return [CLDTheme adjustSaturation:[CLDTheme colorFromHex:TokensFor(self.accent).accentBright] by:[CLDTheme accentSaturation]]; }
- (UIColor *)accentPillBg { return [CLDTheme adjustSaturation:[CLDTheme colorFromHex:TokensFor(self.accent).pillBg] by:[CLDTheme accentSaturation]]; }
- (UIColor *)accentPillFg { return [CLDTheme adjustSaturation:[CLDTheme colorFromHex:TokensFor(self.accent).pillFg] by:[CLDTheme accentSaturation]]; }
- (UIColor *)glow {
    return [self.accentBright colorWithAlphaComponent:0.20];
}
- (BOOL)themed {
    return self.accent == CLDAccentTheme && !CLDMultiAccentEnabled() && CLDThemeDict() != nil;
}
- (UIColor *)textPrimary  {
    if (self.hub) return [CLDTheme colorFromHex:0xFFFFFF];
    return [CLDTheme colorFromHex:self.themed ? CLDThemeRGB(@"onSurface", 0xF9EEEF) : 0xF9EEEF];
}
- (UIColor *)textMuted    {
    if (self.hub) return [CLDTheme colorFromHex:0xB8B8B8];
    return [CLDTheme colorFromHex:self.themed ? CLDThemeRGB(@"onSurfaceVariant", 0xC0ABAE) : 0xC0ABAE];
}
- (UIColor *)hairline {
    if (self.hub) return [CLDTheme colorFromHex:0xFFFFFF alpha:0.15];
    uint32_t c = 0xFFFFFF; CGFloat a = 0.07;
    if (self.themed && CLDParseHex(CLDThemeDict()[@"outline"], &c, &a)) return [CLDTheme colorFromHex:c alpha:a];
    return [self.textPrimary colorWithAlphaComponent:0.13];
}

#pragma mark - Metrics

- (CGFloat)cardRadius  {
    if (self.hub) return 22;
    id v = self.themed ? CLDThemeDict()[@"card"] : nil; return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : 26; }
- (CGFloat)groupRadius {
    if (self.hub) return 17;
    id v = self.themed ? CLDThemeDict()[@"group"] : nil; return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : 18; }
- (CGFloat)rowHeight   { return [CLDSettings.shared boolForKey:@"cld.compactOLED"] ? 49 : 58; }
- (CGFloat)chipSize    { return [CLDSettings.shared boolForKey:@"cld.compactOLED"] ? 34 : 40; }

#pragma mark - Type

- (UIFont *)displayFontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    UIFont *mod = CLDModFont(size, weight);
    if (mod) return mod;
    UIFont *base = [UIFont systemFontOfSize:size weight:weight];
    if (self.hub || size < 22) return base;
    if ([CLDLang() isEqualToString:@"ja"]) {
        UIFont *mincho = [UIFont fontWithName:(weight >= UIFontWeightSemibold ? @"HiraMinProN-W6" : @"HiraMinProN-W3") size:size];
        if (mincho) return mincho;
    }
    UIFontDescriptor *d = [base.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignSerif];
    return d ? [UIFont fontWithDescriptor:d size:size] : base;
}

- (UIFont *)bodyFontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    return CLDModFont(size, weight) ?: [UIFont systemFontOfSize:size weight:weight];
}

#pragma mark - Hex

+ (UIColor *)colorFromHex:(uint32_t)hex { return [self colorFromHex:hex alpha:1]; }
+ (UIColor *)colorFromHex:(uint32_t)hex alpha:(CGFloat)alpha {
    return [[UIColor alloc] initWithRed:((hex >> 16) & 0xFF) / 255.0
                                  green:((hex >>  8) & 0xFF) / 255.0
                                   blue:( hex        & 0xFF) / 255.0
                                  alpha:alpha];
}

static CGFloat CLDLinearRGB(CGFloat component) {
    CGFloat channel = MIN(1, MAX(0, component));
    return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4);
}

+ (UIColor *)foregroundForFill:(UIColor *)fill {
    CGFloat r = 0, g = 0, b = 0;
    if (![fill getRed:&r green:&g blue:&b alpha:NULL]) return UIColor.whiteColor;
    CGFloat luminance = 0.2126 * CLDLinearRGB(r) + 0.7152 * CLDLinearRGB(g) + 0.0722 * CLDLinearRGB(b);
    return luminance >= 0.179 ? UIColor.blackColor : UIColor.whiteColor;
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
