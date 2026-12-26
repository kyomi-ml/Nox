// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <CoreText/CoreText.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDFiles.h"
#import "CLDRebind.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDFontHook.h"
#import "CLDLoc.h"

static BOOL    gEnabled = NO;
static CGFloat gScale   = 1.0;
static int     gFamily  = 0;
static __thread BOOL gReentrant = NO;
static NSString *gCustomName;
static NSString *gCustomBold;
static NSString *gCustomFamily;
static NSMutableDictionary<NSString *, NSString *> *gRegistered;

static BOOL CLDIsScaled(CGFloat size) { return lround(size * 1000.0) % 10 == 3; }

NSString *CLDEmojiFontNameIfLoaded(void);

static BOOL CLDIsTextFont(UIFont *f) {
    static NSArray<NSString *> *iconMarks;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        iconMarks = @[@"icon", @"icomoon", @"iconfont", @"emoji", @"moji", @"glyph",
                      @"material", @"awesome", @"symbol", @"webfont"];
    });
    NSString *name = f.fontName.lowercaseString;
    if (!name.length) return NO;
    NSString *emoji = CLDEmojiFontNameIfLoaded();
    if (emoji && [f.fontName isEqualToString:emoji]) return NO;
    for (NSString *m in iconMarks) if ([name containsString:m]) return NO;
    return YES;
}

static CGFloat CLDWeightOf(UIFont *f) {
    NSDictionary *traits = CFBridgingRelease(CTFontCopyTraits((__bridge CTFontRef)f));
    NSNumber *w = traits[(__bridge NSString *)kCTFontWeightTrait];
    CGFloat weight = w ? w.doubleValue : UIFontWeightRegular;
    NSDictionary *var = CFBridgingRelease(CTFontCopyVariation((__bridge CTFontRef)f));
    for (id k in var) {
        if (![k respondsToSelector:@selector(unsignedIntValue)] || [k unsignedIntValue] != 0x77676874) continue;
        double v = [var[k] doubleValue];
        CGFloat m = v >= 850 ? UIFontWeightBlack : v >= 750 ? UIFontWeightHeavy : v >= 650 ? UIFontWeightBold
                  : v >= 550 ? UIFontWeightSemibold : v >= 450 ? UIFontWeightMedium : v >= 350 ? UIFontWeightRegular : UIFontWeightLight;
        weight = MAX(weight, m);
    }
    NSString *n = f.fontName.lowercaseString;
    if ([n containsString:@"black"] || [n containsString:@"heavy"]) weight = MAX(weight, UIFontWeightHeavy);
    else if ([n containsString:@"semibold"] || [n containsString:@"demibold"]) weight = MAX(weight, UIFontWeightSemibold);
    else if ([n containsString:@"bold"]) weight = MAX(weight, UIFontWeightBold);
    else if ([n containsString:@"medium"]) weight = MAX(weight, UIFontWeightMedium);
    return weight;
}

static UIFont *CLDWithSystemCascade(UIFont *font, UIFont *fallback, NSString *language) {
    if (!font || !fallback) return font ?: fallback;
    NSArray *preferences = [language isEqualToString:@"ja"] ? @[@"ja", @"en", @"ru"] :
                           [language isEqualToString:@"ru"] ? @[@"ru", @"ja", @"en"] : @[@"en", @"ja", @"ru"];
    NSArray *core = CFBridgingRelease(CTFontCopyDefaultCascadeListForLanguages((__bridge CTFontRef)fallback,
                                                                             (__bridge CFArrayRef)preferences));
    if (!core.count) return font;
    NSMutableArray *cascade = [NSMutableArray arrayWithCapacity:core.count];
    for (id value in core) {
        CTFontDescriptorRef descriptor = (__bridge CTFontDescriptorRef)value;
        NSDictionary *attributes = CFBridgingRelease(CTFontDescriptorCopyAttributes(descriptor));
        if (attributes.count) [cascade addObject:[UIFontDescriptor fontDescriptorWithFontAttributes:attributes]];
    }
    if (!cascade.count) return font;
    UIFontDescriptor *descriptor = [font.fontDescriptor fontDescriptorByAddingAttributes:@{UIFontDescriptorCascadeListAttribute:cascade}];
    UIFont *result = [UIFont fontWithDescriptor:descriptor size:font.pointSize];
    return [result.familyName isEqualToString:font.familyName] ? result : font;
}

static UIFont *CLDRestyle(UIFont *f, CGFloat size, NSString *language) {
    if (gFamily == 0) return f;
    CGFloat weight = CLDWeightOf(f);
    if (gFamily == 4) {
        BOOL bold = weight >= UIFontWeightSemibold;
        NSString *name = bold && gCustomBold.length ? gCustomBold : gCustomName;
        UIFont *c = name ? [UIFont fontWithName:name size:size] : nil;
        if (c && [gCustomFamily isEqualToString:@"Onest"]) {
            // The bundled Onest face exposes its weights on the OpenType wght axis.
            NSInteger w = weight >= UIFontWeightBlack ? 900 : weight >= UIFontWeightHeavy ? 800 :
                weight >= UIFontWeightBold ? 700 : bold ? 600 : weight >= UIFontWeightMedium ? 500 :
                weight >= UIFontWeightRegular ? 400 : weight >= UIFontWeightLight ? 300 : 200;
            UIFontDescriptor *descriptor = [c.fontDescriptor fontDescriptorByAddingAttributes:@{
                (__bridge NSString *)kCTFontVariationAttribute:@{@(0x77676874):@(w)}
            }];
            c = [UIFont fontWithDescriptor:descriptor size:size] ?: c;
        } else if (c && bold && !gCustomBold.length) {
            UIFontDescriptor *bd = [c.fontDescriptor fontDescriptorWithSymbolicTraits:UIFontDescriptorTraitBold];
            UIFont *b = bd ? [UIFont fontWithDescriptor:bd size:size] : nil;
            if ([b.familyName isEqualToString:c.familyName]) c = b;
        }
        return c ? CLDWithSystemCascade(c, f, language) : f;
    }
    UIFontDescriptorSystemDesign design = gFamily == 1 ? UIFontDescriptorSystemDesignRounded
                                        : gFamily == 2 ? UIFontDescriptorSystemDesignSerif
                                                       : UIFontDescriptorSystemDesignMonospaced;
    UIFontDescriptor *d = [[UIFont systemFontOfSize:size weight:weight].fontDescriptor fontDescriptorWithDesign:design];
    UIFont *out = d ? [UIFont fontWithDescriptor:d size:size] : nil;
    return out ?: f;
}

static BOOL CLDIsOurFace(UIFont *f) {
    if (gFamily == 0) return YES;
    if (gFamily == 4) return gCustomFamily && [f.familyName isEqualToString:gCustomFamily];
    return [f.fontName hasPrefix:@"."];
}

static UIFont *CLDAdjust(UIFont *f) {
    if (!gEnabled || gReentrant || ![f isKindOfClass:UIFont.class]) return f;
    CGFloat size = f.pointSize;
    BOOL scaled = CLDIsScaled(size);
    if (size <= 0 || (scaled && CLDIsOurFace(f))) return f;
    static NSCache<NSString *, UIFont *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 512; });
    NSString *language = gFamily == 4 ? CLDLang() : @"";
    NSString *key = [NSString stringWithFormat:@"%@|%.3f|%d|%.3f|%@|%@", f.fontName, size, gFamily, gScale,
                     gCustomName ?: @"", language];
    if ([gCustomFamily isEqualToString:@"Onest"] || [f.fontName rangeOfString:@"VF"].location != NSNotFound || [f.fontName.lowercaseString containsString:@"variable"])
        key = [key stringByAppendingFormat:@"|%.2f", CLDWeightOf(f)];
    UIFont *hit = [cache objectForKey:key];
    if (hit) return hit;
    if (!CLDIsTextFont(f)) return f;
    gReentrant = YES;
    if (gScale != 1.0 && !scaled) {
        size = round(size * gScale * 100.0) / 100.0 + 0.003;
        f = [f fontWithSize:size] ?: f;
    }
    UIFont *out = CLDRestyle(f, size, language);
    gReentrant = NO;
    if (out) [cache setObject:out forKey:key];
    return out;
}

UIFont *CLDFontAdjusted(UIFont *f) { return CLDAdjust(f); }

UIFont *CLDModFont(CGFloat size, UIFontWeight weight) {
    if (!gEnabled) return nil;
    BOOL was = gReentrant;
    gReentrant = YES;
    UIFont *base = [UIFont systemFontOfSize:size weight:weight];
    gReentrant = was;
    return CLDAdjust(base);
}

void CLDSetTypefacePreview(UILabel *label, NSInteger family, CGFontRef regular, CGFontRef bold,
                           CGFloat size, UIFontWeight weight, NSString *language) {
    BOOL was = gReentrant;
    gReentrant = YES;
    @try {
        UIFont *base = [UIFont systemFontOfSize:size weight:weight];
        if (regular && family == 4) {
            BOOL heavy = weight >= UIFontWeightSemibold;
            CTFontRef face = CTFontCreateWithGraphicsFont(heavy && bold ? bold : regular, size, NULL, NULL);
            if (face && heavy && !bold) {
                CTFontRef variant = CTFontCreateCopyWithSymbolicTraits(face, size, NULL, kCTFontBoldTrait, kCTFontBoldTrait);
                if (variant) {
                    if ([((__bridge UIFont *)face).familyName isEqualToString:((__bridge UIFont *)variant).familyName]) {
                        CFRelease(face);
                        face = variant;
                    } else CFRelease(variant);
                }
            }
            label.font = face ? CLDWithSystemCascade(CFBridgingRelease(face), base, language) : base;
        } else {
            NSArray *designs = @[UIFontDescriptorSystemDesignDefault, UIFontDescriptorSystemDesignRounded,
                                 UIFontDescriptorSystemDesignSerif, UIFontDescriptorSystemDesignMonospaced];
            UIFontDescriptor *descriptor = family >= 0 && family < (NSInteger)designs.count ?
                [base.fontDescriptor fontDescriptorWithDesign:designs[family]] : nil;
            label.font = descriptor ? [UIFont fontWithDescriptor:descriptor size:size] : base;
        }
    } @finally { gReentrant = was; }
}

void CLDSetPreviewFont(UILabel *label, NSInteger family, CGFontRef graphicsFont, CGFloat size, UIFontWeight weight) {
    CLDSetTypefacePreview(label, family, graphicsFont, NULL, size, weight, CLDLang());
}

static NSString *CLDRegisterFontAtURL(NSURL *url) {
    if (!url) return nil;
    if (!gRegistered) gRegistered = [NSMutableDictionary dictionary];
    NSString *path = url.path;
    NSString *name = gRegistered[path];
    if (name) return name;
    NSArray *descs = CFBridgingRelease(CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url));
    if (descs.count)
        name = CFBridgingRelease(CTFontDescriptorCopyAttribute((__bridge CTFontDescriptorRef)descs.firstObject, kCTFontNameAttribute));
    if (!name) { CLDLog(@"Font: can't read %@", url.lastPathComponent); return nil; }
    CFErrorRef err = NULL;
    if (!CTFontManagerRegisterFontsForURL((__bridge CFURLRef)url, kCTFontManagerScopeProcess, &err)) {
        NSError *e = CFBridgingRelease(err);
        if (e.code != kCTFontManagerErrorAlreadyRegistered) {
            CLDLog(@"Font: register %@ failed: %@", url.lastPathComponent, e);
            return nil;
        }
    }
    gRegistered[path] = name;
    return name;
}

NSArray<NSString *> *CLDBundledFontNames(void) {
    NSMutableArray<NSString *> *available = [NSMutableArray array];
    for (NSString *name in @[@"Manrope", @"Onest", @"Rubik", @"Zen Maru Gothic", @"Shippori Mincho"])
        if ([NSBundle.mainBundle URLForResource:name withExtension:@"ttf"]) [available addObject:name];
    return available;
}

NSURL *CLDFontURLForFile(NSString *file, BOOL bold) {
    if (![file isKindOfClass:NSString.class] || !file.length || ![file.lastPathComponent isEqualToString:file]) return nil;
    NSString *ext = file.pathExtension.lowercaseString;
    if (![@[@"ttf", @"otf"] containsObject:ext]) return nil;
    if ([file hasPrefix:@"KyoTok-"]) {
        NSString *name = [file.stringByDeletingPathExtension substringFromIndex:7];
        if ([CLDBundledFontNames() containsObject:name]) {
            NSString *resource = bold ? [name stringByAppendingString:@" Bold"] : name;
            NSURL *url = [NSBundle.mainBundle URLForResource:resource withExtension:@"ttf"];
            if (bold || url) return url;
        }
    }
    if (bold) return nil;
    NSURL *url = [CLDFilesDir(@"fonts") URLByAppendingPathComponent:file];
    NSNumber *regular, *link;
    if (![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
        ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue) return nil;
    return url;
}

NSString *CLDFontDisplayName(NSString *file) {
    NSString *name = file.stringByDeletingPathExtension;
    if ([name hasPrefix:@"KyoTok-"]) return [name substringFromIndex:7];
    NSRange importPrefix = [name rangeOfString:@"^import-[a-f0-9]{64}-" options:NSRegularExpressionSearch];
    return importPrefix.location == 0 ? [name substringFromIndex:importPrefix.length] : name;
}

BOOL CLDApplyFontSelection(NSInteger family, NSString *file, NSInteger percent) {
    if (family < 0 || family > 4 || percent < 50 || percent > 200) return NO;
    NSMutableDictionary *changes = [@{@"font.family": @(family), @"font.scalePct": @(percent), @"feature.globalFont": @YES} mutableCopy];
    if (family == 4) {
        NSURL *url = CLDFontURLForFile(file, NO);
        if (!url) return NO;
        NSArray *descs = CFBridgingRelease(CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url));
        if (!descs.count) return NO;
        NSCharacterSet *characters = CFBridgingRelease(CTFontDescriptorCopyAttribute((__bridge CTFontDescriptorRef)descs.firstObject,
                                                                                   kCTFontCharacterSetAttribute));
        changes[@"font.custom"] = file;
        changes[@"font.customCyrillic"] = @([characters isKindOfClass:NSCharacterSet.class] &&
                                           [characters characterIsMember:0x0430] && [characters characterIsMember:0x044F]);
    }
    [CLDSettings.shared importAll:changes];
    [CLDSettings.shared flush];
    return YES;
}

static void CLDNunitoByDefault(CLDSettings *s) {
    if ([s boolForKey:@"font.nunitoDefault"]) return;
    NSString *src = [NSBundle.mainBundle pathForResource:@"cld_nunito" ofType:@"ttf"];
    if (!src) return;
    [s setBool:YES forKey:@"font.nunitoDefault"];
    NSString *dst = [CLDFilesDir(@"fonts").path stringByAppendingPathComponent:@"Nunito.ttf"];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm fileExistsAtPath:dst]) {
        [fm createDirectoryAtPath:dst.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
        if (![fm copyItemAtPath:src toPath:dst error:nil]) return;
    }
    [s setObject:@"Nunito.ttf" forKey:@"font.custom"];
    [s setInteger:4 forKey:@"font.family"];
    [s setBool:YES forKey:@"feature.globalFont"];
    CLDLog(@"Font: Nunito set as the app-wide font");
}

void CLDFontHookRefresh(void) {
    CLDSettings *s = CLDSettings.shared;
    CLDNunitoByDefault(s);
    NSInteger pct = [s integerForKey:@"font.scalePct"];
    if (pct < 50 || pct > 200) pct = 100;
    int family = (int)[s integerForKey:@"font.family"];
    if (family < 0 || family > 4) family = 0;
    if (family == 4) {
        NSString *file = [s objectForKey:@"font.custom"];
        gCustomName = CLDRegisterFontAtURL(CLDFontURLForFile(file, NO));
        gCustomBold = gCustomName ? CLDRegisterFontAtURL(CLDFontURLForFile(file, YES)) : nil;
        BOOL was = gReentrant;
        gReentrant = YES;
        gCustomFamily = gCustomName ? [UIFont fontWithName:gCustomName size:12].familyName : nil;
        if (gCustomBold && ![[UIFont fontWithName:gCustomBold size:12].familyName isEqualToString:gCustomFamily]) gCustomBold = nil;
        gReentrant = was;
        if (!gCustomName) family = 0;
    } else {
        gCustomName = nil;
        gCustomBold = nil;
        gCustomFamily = nil;
    }
    gScale   = pct / 100.0;
    gFamily  = family;
    gEnabled = [s boolForKey:@"feature.globalFont"];
}

#define CLD_TUX_MAX 96
static SEL gTuxSel[CLD_TUX_MAX];
static IMP gTuxImp[CLD_TUX_MAX];
static unsigned gTuxCount = 0;
typedef id (*CLDRegFn)(id, SEL, long, long, long, long, long, long,
                       double, double, double, double, double, double, double, double);

static id CLDTuxWrap(id self, SEL _cmd, long a, long b, long c, long d, long e, long f,
                     double d0, double d1, double d2, double d3, double d4, double d5, double d6, double d7) {
    CLDRegFn orig = NULL;
    for (unsigned i = 0; i < gTuxCount; i++) if (gTuxSel[i] == _cmd) { orig = (CLDRegFn)gTuxImp[i]; break; }
    if (!orig) return nil;
    id r = orig(self, _cmd, a, b, c, d, e, f, d0, d1, d2, d3, d4, d5, d6, d7);
    return CLDAdjust(r);
}

static BOOL CLDRegisterForwardable(Method m) {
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
            case '@': case '#': case ':': case '*': case '^':
            case 'q': case 'Q': case 'l': case 'L': case 'i': case 'I':
            case 's': case 'S': case 'c': case 'C': case 'B': ints++; break;
            default: return NO;
        }
    }
    return ints <= 6 && fps <= 8;
}

static void CLDInstallTuxHooks(void) {
#if defined(__arm64__)
    Class meta = object_getClass(UIFont.class);
    unsigned count = 0;
    Method *list = class_copyMethodList(meta, &count);
    unsigned wrapped = 0;
    for (unsigned i = 0; i < count; i++) {
        NSString *name = NSStringFromSelector(method_getName(list[i]));
        if (!([name hasPrefix:@"tux_"] || [name hasPrefix:@"_tux_"] || [name hasPrefix:@"tuxui_"] || [name hasPrefix:@"Ugen_"])) continue;
        if ([name containsString:@"Attributes"] || [name containsString:@"configurationFrom"]) continue;
        if (!CLDRegisterForwardable(list[i]) || gTuxCount >= CLD_TUX_MAX) continue;
        gTuxSel[gTuxCount] = method_getName(list[i]);
        gTuxImp[gTuxCount] = method_getImplementation(list[i]);
        gTuxCount++;
        method_setImplementation(list[i], (IMP)CLDTuxWrap);
        wrapped++;
    }
    free(list);
    CLDLog(@"Font: wrapped %u TikTok font factories", wrapped);
#endif
}

static CTFontRef (*gCTWithName)(CFStringRef, CGFloat, const CGAffineTransform *);
static CTFontRef (*gCTWithNameOpt)(CFStringRef, CGFloat, const CGAffineTransform *, CTFontOptions);
static CTFontRef (*gCTWithDesc)(CTFontDescriptorRef, CGFloat, const CGAffineTransform *);
static CTFontRef (*gCTWithDescOpt)(CTFontDescriptorRef, CGFloat, const CGAffineTransform *, CTFontOptions);
static CTFontRef (*gCTCopyAttrs)(CTFontRef, CGFloat, const CGAffineTransform *, CTFontDescriptorRef);

UIFont *CLDEmojiApply(UIFont *f);
BOOL CLDEmojiActive(void);

static CTFontRef CLDAdjustCT(CTFontRef f) {
    if (!f || gReentrant) return f;
    UIFont *in = (__bridge UIFont *)f;
    UIFont *out = gEnabled ? CLDAdjust(in) : in;
    out = CLDEmojiApply(out);
    if (!out || out == in) return f;
    CTFontRef r = (CTFontRef)CFBridgingRetain(out);
    CFRelease(f);
    return r;
}

static CTFontRef cld_CTFontCreateWithName(CFStringRef n, CGFloat s, const CGAffineTransform *m) {
    return CLDAdjustCT(gCTWithName(n, s, m));
}
static CTFontRef cld_CTFontCreateWithNameAndOptions(CFStringRef n, CGFloat s, const CGAffineTransform *m, CTFontOptions o) {
    return CLDAdjustCT(gCTWithNameOpt(n, s, m, o));
}
static CTFontRef cld_CTFontCreateWithFontDescriptor(CTFontDescriptorRef d, CGFloat s, const CGAffineTransform *m) {
    return CLDAdjustCT(gCTWithDesc(d, s, m));
}
static CTFontRef cld_CTFontCreateWithFontDescriptorAndOptions(CTFontDescriptorRef d, CGFloat s, const CGAffineTransform *m, CTFontOptions o) {
    return CLDAdjustCT(gCTWithDescOpt(d, s, m, o));
}
static CTFontRef cld_CTFontCreateCopyWithAttributes(CTFontRef f, CGFloat s, const CGAffineTransform *m, CTFontDescriptorRef a) {
    return CLDAdjustCT(gCTCopyAttrs(f, s, m, a));
}

static void CLDInstallCoreTextRebinds(void) {
    if (!gEnabled && !CLDEmojiActive()) return;
    gCTWithName    = CTFontCreateWithName;
    gCTWithNameOpt = CTFontCreateWithNameAndOptions;
    gCTWithDesc    = CTFontCreateWithFontDescriptor;
    gCTWithDescOpt = CTFontCreateWithFontDescriptorAndOptions;
    gCTCopyAttrs   = CTFontCreateCopyWithAttributes;
    CLDRebinding rb[] = {
        { "CTFontCreateWithName",                    (void *)cld_CTFontCreateWithName,                    NULL },
        { "CTFontCreateWithNameAndOptions",          (void *)cld_CTFontCreateWithNameAndOptions,          NULL },
        { "CTFontCreateWithFontDescriptor",          (void *)cld_CTFontCreateWithFontDescriptor,          NULL },
        { "CTFontCreateWithFontDescriptorAndOptions",(void *)cld_CTFontCreateWithFontDescriptorAndOptions,NULL },
        { "CTFontCreateCopyWithAttributes",          (void *)cld_CTFontCreateCopyWithAttributes,          NULL },
    };
    const char *app = NSBundle.mainBundle.bundlePath.fileSystemRepresentation;
    int n = CLDRebindSymbols(rb, sizeof rb / sizeof rb[0], app, "KyoTok.dylib");
    CLDLog(@"Font: CoreText rebinds in TikTok images: %d", n);
}

void CLDFontHookInit(void) {
    CLDFontHookRefresh();
    CLDInstallTuxHooks();
    CLDInstallCoreTextRebinds();
}

static NSAttributedString *CLDRefont(NSAttributedString *s) {
    if (!gEnabled || gReentrant || ![s isKindOfClass:NSAttributedString.class] || !s.length) return s;
    __block NSMutableAttributedString *m = nil;
    [s enumerateAttribute:NSFontAttributeName inRange:NSMakeRange(0, s.length) options:0
               usingBlock:^(id value, NSRange range, __unused BOOL *stop) {
        if (![value isKindOfClass:UIFont.class]) return;
        UIFont *f = CLDAdjust(value);
        if (f == value || ([f.fontName isEqualToString:((UIFont *)value).fontName] && fabs(f.pointSize - ((UIFont *)value).pointSize) < 0.01)) return;
        if (!m) m = [s mutableCopy];
        [m addAttribute:NSFontAttributeName value:f range:range];
    }];
    return m ?: s;
}

%hook UIFont

+ (UIFont *)systemFontOfSize:(CGFloat)fontSize {
    return CLDAdjust(%orig(fontSize));
}

+ (UIFont *)systemFontOfSize:(CGFloat)fontSize weight:(UIFontWeight)weight {
    return CLDAdjust(%orig(fontSize, weight));
}

+ (UIFont *)boldSystemFontOfSize:(CGFloat)fontSize {
    return CLDAdjust(%orig(fontSize));
}

+ (UIFont *)fontWithName:(NSString *)fontName size:(CGFloat)fontSize {
    return CLDAdjust(%orig(fontName, fontSize));
}

+ (UIFont *)fontWithDescriptor:(UIFontDescriptor *)descriptor size:(CGFloat)pointSize {
    return CLDAdjust(%orig(descriptor, pointSize));
}

%end

%hook UILabel
- (void)setFont:(UIFont *)font {
    %orig(CLDAdjust(font));
}
- (void)setAttributedText:(NSAttributedString *)text {
    %orig(CLDRefont(text));
}
%end

%hook UITextView
- (void)setFont:(UIFont *)font {
    %orig(CLDAdjust(font));
}
%end

%hook UITextField
- (void)setFont:(UIFont *)font {
    %orig(CLDAdjust(font));
}
%end

%hook YYTextLayout
+ (id)layoutWithContainer:(id)container text:(NSAttributedString *)text range:(NSRange)range {
    return %orig(container, CLDRefont(text), range);
}
+ (id)layoutWithContainer:(id)container text:(NSAttributedString *)text {
    return %orig(container, CLDRefont(text));
}
%end

static id CLDRefontLayout(id layout) {
    if (!gEnabled || !layout) return layout;
    NSAttributedString *text = nil;
    id container = nil;
    @try { text = [layout valueForKey:@"text"]; container = [layout valueForKey:@"container"]; } @catch (__unused NSException *e) { return layout; }
    if (![text isKindOfClass:NSAttributedString.class] || !container) return layout;
    NSAttributedString *re = CLDRefont(text);
    static int seen = 0;
    if (seen++ < 3 && text.length)
        CLDLog(@"Font: YYLabel text font=%@ %@", [[text attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] fontName],
               re == text ? @"(already ours or untouched)" : @"(re-fonting)");
    if (re == text) return layout;
    SEL make = NSSelectorFromString(@"layoutWithContainer:text:");
    Class yy = [layout class];
    if (![yy respondsToSelector:make]) return layout;
    id fresh = ((id (*)(id, SEL, id, id))objc_msgSend)(yy, make, container, re);
    static int logged = 0;
    if (fresh && logged++ < 3)
        CLDLog(@"Font: YYLabel layout re-fonted (%@)", [[text attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] fontName]);
    return fresh ?: layout;
}

%hook YYLabel
- (void)setTextLayout:(id)layout {
    id use = layout;
    @try { use = CLDRefontLayout(layout); } @catch (__unused NSException *e) {}
    %orig(use);
}
- (void)setFont:(UIFont *)font {
    %orig(CLDAdjust(font));
}
- (void)setAttributedText:(NSAttributedString *)text {
    %orig(CLDRefont(text));
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
