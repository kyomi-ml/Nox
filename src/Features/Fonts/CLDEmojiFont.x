// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <CoreText/CoreText.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDFiles.h"
#import "CLDSettings.h"
#import "CLDLogger.h"

static UIFontDescriptor *gEmojiDesc;
static NSString *gEmojiPS;
static __thread BOOL gInEmoji = NO;

NSURL *CLDEmojiDir(void) {
    return CLDFilesDir(@"fonts");
}

NSURL *CLDEmojiFileFor(NSString *name) {
    for (NSString *ext in @[@"ttf", @"otf", @"ttc", @"otc"]) {
        NSURL *u = [CLDEmojiDir() URLByAppendingPathComponent:[NSString stringWithFormat:@"emoji-%@.%@", name, ext]];
        if ([NSFileManager.defaultManager fileExistsAtPath:u.path]) return u;
    }
    return nil;
}

BOOL CLDFontIsOldConversion(NSData *font);
NSData *CLDEmojiFixSpacing(NSData *font);

static UIImage *CLDDrawSmiley(CTFontRef f, CGFloat side, NSUInteger *inkOut) {
    UniChar ch[2] = {0xD83D, 0xDE00};
    CGGlyph g[2] = {0, 0};
    if (!f || !CTFontGetGlyphsForCharacters(f, ch, g, 2) || !g[0]) return nil;
    size_t W = (size_t)side;
    uint8_t *px = calloc(W * W * 4, 1);
    CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(px, W, W, 8, W * 4, sp, kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(sp);
    UIImage *img = nil;
    NSUInteger ink = 0;
    if (ctx) {
        CGPoint at = CGPointMake(side * 0.08, side * 0.22);
        CTFontDrawGlyphs(f, g, &at, 1, ctx);
        for (size_t k = 0; k < W * W; k++) if (px[k * 4 + 3] > 24) ink++;
        CGImageRef cg = CGBitmapContextCreateImage(ctx);
        if (cg) { img = [UIImage imageWithCGImage:cg scale:1 orientation:UIImageOrientationUp]; CGImageRelease(cg); }
        CGContextRelease(ctx);
    }
    free(px);
    if (inkOut) *inkOut = ink;
    return img;
}

static UIImage *CLDEmojiRender(NSURL *url, CGFloat side, NSUInteger *inkOut) {
    CFArrayRef descs = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);
    if (!descs) return nil;
    UIImage *img = nil;
    for (CFIndex i = 0; i < CFArrayGetCount(descs) && !img; i++) {
        CTFontRef f = CTFontCreateWithFontDescriptor((CTFontDescriptorRef)CFArrayGetValueAtIndex(descs, i), side * 0.78, NULL);
        img = CLDDrawSmiley(f, side, inkOut);
        if (f) CFRelease(f);
    }
    CFRelease(descs);
    return img;
}

UIImage *CLDEmojiSystemPreview(void) {
    CTFontRef f = CTFontCreateWithName(CFSTR("AppleColorEmoji"), 90 * 0.78, NULL);
    UIImage *img = CLDDrawSmiley(f, 90, NULL);
    if (f) CFRelease(f);
    return img;
}

UIImage *CLDEmojiPreview(NSURL *url) {
    NSUInteger ink = 0;
    UIImage *img = url ? CLDEmojiRender(url, 90, &ink) : nil;
    return ink > 40 ? img : nil;
}

BOOL CLDEmojiFileUsable(NSURL *url) {
    NSData *d = [NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:nil];
    if (!d || CLDFontIsOldConversion(d)) return NO;
    NSUInteger ink = 0;
    CLDEmojiRender(url, 64, &ink);
    CLDLog(@"emoji font: %@ paints %lu px of 😀", url.lastPathComponent, (unsigned long)ink);
    return ink > 40;
}

static void CLDEmojiLoad(void) {
    NSString *name = [CLDSettings.shared objectForKey:@"emoji.font"];
    if (![name isKindOfClass:NSString.class] || !name.length) return;
    NSURL *url = CLDEmojiFileFor(name);
    if (!url) return;
    NSData *d = [NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:nil];
    if (d && CLDFontIsOldConversion(d)) {
        [NSFileManager.defaultManager removeItemAtURL:url error:nil];
        CLDLog(@"emoji font: %@ was made by the old converter — removed, pick it again", url.lastPathComponent);
        return;
    }
    NSData *spaced = d ? CLDEmojiFixSpacing(d) : nil;
    if (spaced && [spaced writeToURL:url atomically:YES]) CLDLog(@"emoji font: %@ — joiner / space widths fixed", url.lastPathComponent);
    CFErrorRef err = NULL;
    BOOL reg = CTFontManagerRegisterFontsForURL((__bridge CFURLRef)url, kCTFontManagerScopeProcess, &err);
    NSString *regErr = err ? [(__bridge NSError *)err localizedDescription] : nil;
    if (err) CFRelease(err);
    CFArrayRef descs = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);
    if (descs && CFArrayGetCount(descs)) {
        CTFontDescriptorRef d = (CTFontDescriptorRef)CFArrayGetValueAtIndex(descs, 0);
        gEmojiDesc = (__bridge UIFontDescriptor *)d;
        gEmojiPS = [gEmojiDesc.postscriptName copy];
    }
    if (descs) CFRelease(descs);
    UIFont *probe = gEmojiDesc ? [UIFont fontWithDescriptor:gEmojiDesc size:17] : nil;
    CLDLog(@"emoji font: %@ → %@ (file %@, %llu B, registered %d%@)", name, probe.fontName ?: @"NOT LOADED", url.lastPathComponent,
           (unsigned long long)d.length, reg, regErr ? [@" — " stringByAppendingString:regErr] : @"");
    if (probe && ![probe.fontName isEqualToString:gEmojiDesc.postscriptName ?: probe.fontName]) {
        CLDLog(@"emoji font: made %@ instead of %@ — not used", probe.fontName, gEmojiDesc.postscriptName);
        gEmojiDesc = nil;
        gEmojiPS = nil;
    }
}

static void CLDEmojiEnsure(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ CLDEmojiLoad(); });
}

NSString *CLDEmojiFontNameIfLoaded(void) { return gEmojiPS; }

BOOL CLDEmojiActive(void) {
    CLDEmojiEnsure();
    return gEmojiDesc != nil;
}

BOOL CLDEmojiChosenButNotLoaded(void) {
    NSString *name = [CLDSettings.shared objectForKey:@"emoji.font"];
    return [name isKindOfClass:NSString.class] && name.length && !CLDEmojiActive();
}

static NSCache<NSString *, UIFont *> *gEmojiCache;

static const void *kEmojiAppliedKey = &kEmojiAppliedKey;
UIFont *CLDEmojiApply(UIFont *f) {
    if (!gEmojiDesc || gInEmoji || ![f isKindOfClass:UIFont.class]) return f;
    UIFont *known = objc_getAssociatedObject(f, kEmojiAppliedKey);
    if (known) return known;
    NSString *name = f.fontName;
    if ([name isEqualToString:gEmojiDesc.postscriptName]) return f;
    NSString *key = [NSString stringWithFormat:@"%@|%.3f", name, f.pointSize];
    UIFont *hit = [gEmojiCache objectForKey:key];
    if (hit) {
        objc_setAssociatedObject(f, kEmojiAppliedKey, hit, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return hit;
    }
    NSArray *cascade = f.fontDescriptor.fontAttributes[UIFontDescriptorCascadeListAttribute] ?: @[];
    UIFontDescriptor *first = cascade.firstObject;
    if ([first isKindOfClass:UIFontDescriptor.class] && [first.postscriptName isEqualToString:gEmojiDesc.postscriptName]) return f;
    gInEmoji = YES;
    UIFont *out = nil;
    @try {
        if ([name hasPrefix:@".AppleColorEmoji"] || [name hasPrefix:@"AppleColorEmoji"])
            out = [UIFont fontWithDescriptor:gEmojiDesc size:f.pointSize];
        else
            out = [UIFont fontWithDescriptor:[f.fontDescriptor fontDescriptorByAddingAttributes:@{
                       UIFontDescriptorCascadeListAttribute: [@[gEmojiDesc] arrayByAddingObjectsFromArray:cascade] }]
                                        size:f.pointSize];
    } @catch (__unused NSException *e) { out = nil; }
    gInEmoji = NO;
    out = out ?: f;
    [gEmojiCache setObject:out forKey:key];
    if (out != f) {
        objc_setAssociatedObject(f, kEmojiAppliedKey, out, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(out, kEmojiAppliedKey, out, OBJC_ASSOCIATION_ASSIGN);
    }
    return out;
}

static BOOL CLDHasEmoji(NSString *s) {
    if (![s isKindOfClass:NSString.class]) return NO;
    CFIndex n = MIN((CFIndex)s.length, (CFIndex)400);
    if (!n) return NO;
    UniChar buf[400];
    CFStringGetCharacters((__bridge CFStringRef)s, CFRangeMake(0, n), buf);
    for (CFIndex i = 0; i < n; i++) {
        UniChar c = buf[i];
        if (c < 0x2600) continue;
        if ((c >= 0xD83C && c <= 0xD83E) || (c >= 0x2600 && c <= 0x27BF) || c == 0xFE0F) return YES;
    }
    return NO;
}

static UIFont *CLDEmojiFontAt(CGFloat size) {
    static NSCache<NSNumber *, UIFont *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; });
    if (!gEmojiDesc || size <= 0) return nil;
    NSNumber *k = @(round(size * 4) / 4);
    UIFont *f = [cache objectForKey:k];
    if (!f) {
        gInEmoji = YES;
        f = [UIFont fontWithDescriptor:gEmojiDesc size:k.doubleValue];
        gInEmoji = NO;
        if (f) [cache setObject:f forKey:k];
    }
    return f;
}

static BOOL CLDSeqIsEmoji(NSString *s) {
    if (!s.length) return NO;
    unichar c = [s characterAtIndex:0];
    if (c >= 0xD83C && c <= 0xD83E) return YES;
    for (NSUInteger i = 1; i < s.length; i++) if ([s characterAtIndex:i] == 0xFE0F) return YES;
    static const unichar pres[] = { 0x231A, 0x231B, 0x23E9, 0x23EA, 0x23EB, 0x23EC, 0x23F0, 0x23F3, 0x25FD, 0x25FE, 0x2614, 0x2615,
        0x2648, 0x2649, 0x264A, 0x264B, 0x264C, 0x264D, 0x264E, 0x264F, 0x2650, 0x2651, 0x2652, 0x2653, 0x267F, 0x2693, 0x26A1,
        0x26AA, 0x26AB, 0x26BD, 0x26BE, 0x26C4, 0x26C5, 0x26CE, 0x26D4, 0x26EA, 0x26F2, 0x26F3, 0x26F5, 0x26FA, 0x26FD, 0x2705,
        0x270A, 0x270B, 0x2728, 0x274C, 0x274E, 0x2753, 0x2754, 0x2755, 0x2757, 0x2795, 0x2796, 0x2797, 0x27B0, 0x27BF, 0x2B1B,
        0x2B1C, 0x2B50, 0x2B55 };
    for (size_t i = 0; i < sizeof pres / sizeof pres[0]; i++) if (c == pres[i]) return YES;
    return NO;
}

static NSAttributedString *CLDEmojiRefont(NSAttributedString *t) {
    if (![t isKindOfClass:NSAttributedString.class] || !CLDHasEmoji(t.string)) return t;
    __block NSMutableAttributedString *m = nil;
    [t enumerateAttribute:NSFontAttributeName inRange:NSMakeRange(0, t.length) options:0 usingBlock:^(id f, NSRange r, __unused BOOL *stop) {
        UIFont *g = [f isKindOfClass:UIFont.class] ? CLDEmojiApply(f) : nil;
        if (!g || g == f) return;
        if (!m) m = [t mutableCopy];
        [m addAttribute:NSFontAttributeName value:g range:r];
    }];
    NSAttributedString *src = m ?: t;
    NSString *s = src.string;
    [s enumerateSubstringsInRange:NSMakeRange(0, s.length) options:NSStringEnumerationByComposedCharacterSequences
                       usingBlock:^(NSString *seq, NSRange r, __unused NSRange er, __unused BOOL *stop) {
        if (!CLDSeqIsEmoji(seq)) return;
        UIFont *cur = [src attribute:NSFontAttributeName atIndex:r.location effectiveRange:NULL];
        CGFloat size = [cur isKindOfClass:UIFont.class] ? cur.pointSize : 17;
        if ([cur isKindOfClass:UIFont.class] && [cur.fontName isEqualToString:gEmojiDesc.postscriptName]) return;
        UIFont *ef = CLDEmojiFontAt(size);
        if (!ef) return;
        if ([cur isKindOfClass:UIFont.class] && ef.lineHeight > cur.lineHeight * 1.01 && ef.lineHeight > 0) {
            UIFont *fit = CLDEmojiFontAt(size * cur.lineHeight / ef.lineHeight);
            if (fit) ef = fit;
        }
        if (!m) m = [t mutableCopy];
        [m addAttribute:NSFontAttributeName value:ef range:r];
    }];
    return m ?: t;
}

static NSAttributedString *CLDEmojiAttributed(NSString *text, UIFont *font, UIColor *color, NSTextAlignment align, NSLineBreakMode lb) {
    if (!text.length || !font) return nil;
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.alignment = align;
    p.lineBreakMode = lb;
    NSMutableDictionary *a = [NSMutableDictionary dictionaryWithObjectsAndKeys:font, NSFontAttributeName, p, NSParagraphStyleAttributeName, nil];
    if (color) a[NSForegroundColorAttributeName] = color;
    return CLDEmojiRefont([[NSAttributedString alloc] initWithString:text attributes:a]);
}

static UIImage *CLDEmojiPicture(NSString *s, CGSize size) {
    if (!gEmojiDesc || !CLDSeqIsEmoji(s) || s.length > 16 || size.width < 4 || size.height < 4) return nil;
    static NSCache<NSString *, UIImage *> *pics;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ pics = [NSCache new]; pics.countLimit = 300; });
    NSString *key = [NSString stringWithFormat:@"%@|%.0fx%.0f", s, size.width, size.height];
    UIImage *hit = [pics objectForKey:key];
    if (hit) return hit;
    UIFont *f = CLDEmojiFontAt(MIN(size.width, size.height) * 0.84);
    if (!f) return nil;
    NSAttributedString *a = [[NSAttributedString alloc] initWithString:s attributes:@{ NSFontAttributeName: f }];
    CGRect br = [a boundingRectWithSize:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin context:nil];
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        [a drawAtPoint:CGPointMake((size.width - br.size.width) / 2, (size.height - br.size.height) / 2)];
    }];
    if (img) [pics setObject:img forKey:key];
    return img;
}

static NSMutableDictionary<NSString *, NSString *> *CLDEmojiURLMap(void) {
    static NSMutableDictionary *m;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSDictionary *saved = [NSUserDefaults.standardUserDefaults dictionaryForKey:@"cld.emoji.urlMap"];
        m = saved ? [saved mutableCopy] : [NSMutableDictionary dictionary];
    });
    return m;
}
static NSString *CLDEmojiURLKey(NSURL *u) {
    if (![u isKindOfClass:NSURL.class]) return nil;
    NSString *p = u.path.lastPathComponent;
    return p.length ? p : u.absoluteString;
}
static NSString *CLDEmojiFromURLName(NSURL *u) {
    NSString *name = [u.path.lastPathComponent stringByRemovingPercentEncoding] ?: u.path.lastPathComponent;
    if (!name.length) return nil;
    if (CLDSeqIsEmoji(name.stringByDeletingPathExtension)) return name.stringByDeletingPathExtension;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"(?<![0-9a-fA-F])(1f[0-9a-fA-F]{3}|2[0-9a-fA-F]{3}|fe0f|200d)(?![0-9a-fA-F])" options:0 error:nil];
    NSMutableString *out = [NSMutableString string];
    BOOL pictograph = NO;
    for (NSTextCheckingResult *mm in [re matchesInString:name options:0 range:NSMakeRange(0, name.length)]) {
        unsigned cp = 0;
        [[NSScanner scannerWithString:[name substringWithRange:mm.range]] scanHexInt:&cp];
        if (cp >= 0x1F000 || (cp >= 0x2190 && cp <= 0x2BFF)) pictograph = YES;
        if (cp >= 0x10000) { cp -= 0x10000; unichar pr[2] = { (unichar)(0xD800 + (cp >> 10)), (unichar)(0xDC00 + (cp & 0x3FF)) }; [out appendString:[NSString stringWithCharacters:pr length:2]]; }
        else { unichar c = (unichar)cp; [out appendString:[NSString stringWithCharacters:&c length:1]]; }
    }
    if (pictograph && CLDSeqIsEmoji(out)) return out;
    static int logged;
    if (logged++ < 6) CLDLog(@"emoji font: reaction picture not mapped: %@", name);
    return nil;
}

static void CLDLearnEmojiURL(NSURL *u, NSString *emoji) {
    NSString *k = CLDEmojiURLKey(u);
    if (!k || !CLDSeqIsEmoji(emoji)) return;
    NSMutableDictionary *m = CLDEmojiURLMap();
    if ([m[k] isEqualToString:emoji]) return;
    m[k] = emoji;
    if (m.count > 600) [m removeAllObjects];
    [NSUserDefaults.standardUserDefaults setObject:m forKey:@"cld.emoji.urlMap"];
}

static BOOL CLDPlainLabel(UILabel *l) {
    static CFMutableDictionaryRef cache;
    static dispatch_once_t once;
    static IMP baseText, baseAttr;
    dispatch_once(&once, ^{
        cache = CFDictionaryCreateMutable(NULL, 0, NULL, NULL);
        baseText = class_getMethodImplementation(UILabel.class, @selector(setText:));
        baseAttr = class_getMethodImplementation(UILabel.class, @selector(setAttributedText:));
    });
    Class c = object_getClass(l);
    const void *v = CFDictionaryGetValue(cache, (__bridge const void *)c);
    if (v) return v == (const void *)2;
    BOOL plain = class_getMethodImplementation(c, @selector(setText:)) == baseText &&
                 class_getMethodImplementation(c, @selector(setAttributedText:)) == baseAttr;
    CFDictionarySetValue(cache, (__bridge const void *)c, plain ? (const void *)2 : (const void *)1);
    return plain;
}

static const void *kSingleDoneKey = &kSingleDoneKey;
static void CLDRefreshSingleEmoji(UIView *v) {
    @try {
        NSObject *me = (NSObject *)v;
        NSString *e = [me valueForKey:@"emoji"];
        if (!CLDSeqIsEmoji(e)) return;
        UIImageView *iv = [me valueForKey:@"imageView"];
        NSString *sig = [NSString stringWithFormat:@"%@|%.0f", e, iv.bounds.size.width];
        if ([objc_getAssociatedObject(v, kSingleDoneKey) isEqualToString:sig] && (!iv || iv.image == objc_getAssociatedObject(iv, kSingleDoneKey))) return;
        objc_setAssociatedObject(v, kSingleDoneKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
        UILabel *l = [me valueForKey:@"emojiLabel"];
        if ([l isKindOfClass:UILabel.class]) { UIFont *ef = CLDEmojiFontAt(l.font.pointSize > 4 ? l.font.pointSize : 28); if (ef && l.font != ef) l.font = ef; }
        if ([iv isKindOfClass:UIImageView.class]) {
            CGSize sz = iv.bounds.size.width > 4 ? iv.bounds.size : CGSizeMake(64, 64);
            UIImage *mine = CLDEmojiPicture(e, sz);
            if (mine) { iv.image = mine; objc_setAssociatedObject(iv, kSingleDoneKey, mine, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        }
    } @catch (__unused NSException *x) {}
}

static Class CLDIMEmojiClass(void) {
    return objc_getClass("_TtC15TikTokIMSticker14AWEIMEmojiView") ?: objc_getClass("_TtC15TikTokIMSticker22AWEIMOfficialEmojiView")
        ?: objc_getClass("UIView");
}

static const void *kBaseFontKey = &kBaseFontKey;
static void CLDUndoEmojiFont(UILabel *l) {
    UIFont *f = l.font;
    if (!gEmojiDesc || ![f.fontName isEqualToString:gEmojiDesc.postscriptName]) return;
    UIFont *base = objc_getAssociatedObject(l, kBaseFontKey);
    l.font = base ?: [UIFont systemFontOfSize:f.pointSize weight:UIFontWeightSemibold];
}

static BOOL CLDIsEmojiFont(UIFont *f) {
    return gEmojiDesc && [f isKindOfClass:UIFont.class] && [f.fontName isEqualToString:gEmojiDesc.postscriptName];
}
static UIFont *CLDLabelBase(id label, UIFont *f) {
    if (!CLDIsEmojiFont(f)) {
        if ([f isKindOfClass:UIFont.class]) objc_setAssociatedObject(label, kBaseFontKey, f, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return f;
    }
    UIFont *base = objc_getAssociatedObject(label, kBaseFontKey);
    return base ?: [UIFont systemFontOfSize:f.pointSize weight:UIFontWeightSemibold];
}

%group EmojiFont
%hook TUXLabel
+ (id)findPrimaryFontForText:(id)text defaultFont:(UIFont *)def {
    id f = %orig;
    return CLDIsEmojiFont(f) && def && !CLDIsEmojiFont(def) ? def : f;
}
+ (id)perfFindPrimaryFontForText:(id)text defaultFont:(UIFont *)def {
    id f = %orig;
    return CLDIsEmojiFont(f) && def && !CLDIsEmojiFont(def) ? def : f;
}
- (void)setFont:(UIFont *)f {
    %orig(CLDLabelBase(self, f));
}
- (void)setOriginalFont:(UIFont *)f {
    %orig(CLDLabelBase(self, f));
}
%end
%hook UILabel
- (void)setText:(NSString *)t {
    if (!CLDHasEmoji(t)) {
        @try { CLDUndoEmojiFont((UILabel *)self); } @catch (__unused NSException *e) {}
        %orig;
        return;
    }
    UILabel *l = (UILabel *)self;
    if (!CLDPlainLabel(l)) {
        %orig;
        UIFont *f = l.font, *g = CLDEmojiApply(f);
        if (g && g != f) l.font = g;
        return;
    }
    NSAttributedString *a = CLDEmojiAttributed(t, CLDEmojiApply(l.font), l.textColor, l.textAlignment, l.lineBreakMode);
    if (a) l.attributedText = a;
    else %orig;
}
- (void)setFont:(UIFont *)f {
    UILabel *l = (UILabel *)self;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    BOOL emoji = f && CLDHasEmoji(l.text);
    if (emoji) f = CLDEmojiApply(f);
    %orig(f);
    if (emoji && l.attributedText.length && CLDPlainLabel(l)) l.attributedText = CLDEmojiRefont(l.attributedText);
}
- (void)setAttributedText:(NSAttributedString *)t {
    NSAttributedString *u = CLDEmojiRefont(t);
    if (u != t && t.length) {
        UIFont *f0 = [t attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
        if ([f0 isKindOfClass:UIFont.class] && ![f0.fontName isEqualToString:gEmojiDesc.postscriptName])
            objc_setAssociatedObject(self, kBaseFontKey, f0, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    %orig(u);
    if (u == t && t.length && !CLDHasEmoji(t.string)) { @try { CLDUndoEmojiFont((UILabel *)self); } @catch (__unused NSException *e) {} }
}
%end
%hook UITextView
- (void)setFont:(UIFont *)f {
    if (f && CLDHasEmoji(((UITextView *)self).text)) f = CLDEmojiApply(f);
    %orig(f);
}
- (void)setText:(NSString *)t {
    %orig;
    if (!CLDHasEmoji(t)) return;
    UIFont *f = ((UITextView *)self).font, *g = CLDEmojiApply(f);
    if (g && g != f) ((UITextView *)self).font = g;
}
- (void)setAttributedText:(NSAttributedString *)t {
    NSAttributedString *u = CLDEmojiRefont(t);
    %orig(u);
}
%end
%hook UIButton
- (void)setTitle:(NSString *)t forState:(UIControlState)state {
    %orig;
    if (!CLDHasEmoji(t)) return;
    UILabel *l = ((UIButton *)self).titleLabel;
    UIFont *f = l.font, *g = CLDEmojiApply(f);
    if (g && g != f) l.font = g;
}
- (void)setAttributedTitle:(NSAttributedString *)t forState:(UIControlState)state {
    NSAttributedString *u = CLDEmojiRefont(t);
    %orig(u, state);
}
%end
%hook UITextField
- (void)setFont:(UIFont *)f {
    UIFont *g = CLDEmojiApply(f);
    %orig(g);
}
%end
%hook YYLabel
- (void)setAttributedText:(NSAttributedString *)t {
    NSAttributedString *u = CLDEmojiRefont(t);
    %orig(u);
}
- (void)setText:(NSString *)t {
    %orig;
    if (!CLDHasEmoji(t)) return;
    id me = (id)self;
    NSAttributedString *a = [me respondsToSelector:@selector(attributedText)] ? [me attributedText] : nil;
    NSAttributedString *u = CLDEmojiRefont(a);
    if (u && u != a) [me setAttributedText:u];
}
- (void)setFont:(UIFont *)f {
    UIFont *g = CLDEmojiApply(f);
    %orig(g);
}
%end
%hook ABTestCodeGen
- (NSDictionary *)imNewPlatformEmojiSystemEmojiToOfficialEmojiIDMap {
    return @{};
}
%end
%hook TTKABTest
+ (NSDictionary *)imNewPlatformEmojiSystemEmojiToOfficialEmojiIDMap {
    return @{};
}
%end
%hook TTKInAppPushOfficialEmojiSupport
+ (BOOL)isEnabled {
    return NO;
}
%end
%hook TTKNoticeOfficialEmojiSupport
+ (BOOL)isEnabled {
    return NO;
}
%end
%hook AWEIMMessageReactionBarContainerView
- (BOOL)shouldTryRenderSystemAsOfficialEmojis {
    return NO;
}
- (void)setShouldTryRenderSystemAsOfficialEmojis:(BOOL)on {
    %orig(NO);
}
%end
%hook AWEIMQuickEmojiReactionView
- (id)initWithEmojiViewDimension:(double)d horizontalSpacing:(double)h inset:(double)i officialEmojiEnabled:(BOOL)on {
    return %orig(d, h, i, NO);
}
- (BOOL)officialEmojiEnabled {
    return NO;
}
%end
%hook AWEIMDirectTranspondEmojiView
- (BOOL)p_officialEmojiEnabled {
    return NO;
}
%end
%hook AWEIMHalfPageReplyPresenter
- (BOOL)p_officialEmojiEnabled {
    return NO;
}
%end
%hook AWEIMHalfPageReplyViewControllerConfig
- (BOOL)enableOfficialEmoji {
    return NO;
}
%end
%hook TTKQuickDirectMessageBox
- (BOOL)officialEmojiEnabled {
    return NO;
}
%end
%hook AWEIMTextMessageCellViewModel
- (BOOL)shouldAnimateBigOfficialEmojis {
    return NO;
}
%end
%hook CLDIMEmojiView
- (void)configureWithStaticURL:(NSURL *)url {
    NSString *e = CLDEmojiURLMap()[CLDEmojiURLKey(url) ?: @""];
    if (!e.length) e = CLDEmojiFromURLName(url);
    if (e.length) {
        CGFloat h = ((UIView *)self).bounds.size.height;
        ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(self, @selector(configureWithSystemEmoji:font:officialEmojiEnabled:), e,
                                                       [UIFont systemFontOfSize:h > 4 ? h * 0.8 : 17], NO);
        return;
    }
    %orig;
}
- (void)configureWithAnimatedURL:(NSURL *)url onAnimationStart:(id)start {
    NSString *e = CLDEmojiURLMap()[CLDEmojiURLKey(url) ?: @""];
    if (!e.length) e = CLDEmojiFromURLName(url);
    if (e.length) {
        CGFloat h = ((UIView *)self).bounds.size.height;
        ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(self, @selector(configureWithSystemEmoji:font:officialEmojiEnabled:), e,
                                                       [UIFont systemFontOfSize:h > 4 ? h * 0.8 : 17], NO);
        return;
    }
    %orig;
}
- (void)configureWithSystemEmoji:(id)emoji font:(UIFont *)font officialEmojiEnabled:(BOOL)on {
    UIFont *ef = [emoji isKindOfClass:NSString.class] && CLDSeqIsEmoji(emoji) ? CLDEmojiFontAt(font.pointSize > 4 ? font.pointSize : 20) : nil;
    %orig(emoji, ef ?: CLDEmojiApply(font), NO);
}
- (void)configureWithQuickEmoji:(id)emoji font:(UIFont *)font officialEmojiEnabled:(BOOL)on {
    %orig(emoji, CLDEmojiApply(font), NO);
}
- (void)configureWithSystemEmoji:(id)emoji font:(UIFont *)font {
    %orig(emoji, CLDEmojiApply(font));
}
%end
%hook AWEIMMessageReactionBarEmojiCellModel
- (id)initWithEmoji:(NSString *)emoji officialEmojiStaticURL:(NSURL *)url isSelected:(BOOL)sel {
    CLDLearnEmojiURL(url, emoji);
    return %orig;
}
%end
%hook AWEIMMessageReactionBarEmojiCell
- (void)configWithCellModel:(id)model {
    %orig;
    @try {
        NSString *e = [model respondsToSelector:@selector(emoji)] ? [model valueForKey:@"emoji"] : nil;
        id v = [(NSObject *)self valueForKey:@"emojiView"];
        if (CLDSeqIsEmoji(e) && [v respondsToSelector:@selector(configureWithSystemEmoji:font:officialEmojiEnabled:)]) {
            CGFloat h = ((UIView *)v).bounds.size.height;
            ((void (*)(id, SEL, id, id, BOOL))objc_msgSend)(v, @selector(configureWithSystemEmoji:font:officialEmojiEnabled:), e,
                                                           [UIFont systemFontOfSize:h > 4 ? h * 0.8 : 24], NO);
        }
    } @catch (__unused NSException *x) {}
}
%end
static UIResponder<UITextInput> *CLDFocusedTextInput(void) {
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (!w.isKeyWindow) continue;
            NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:w];
            for (int n = 0; q.count && n < 3000; n++) {
                UIView *v = q.firstObject; [q removeObjectAtIndex:0];
                if (v.isFirstResponder && [v conformsToProtocol:@protocol(UITextInput)]) return (UIResponder<UITextInput> *)v;
                [q addObjectsFromArray:v.subviews];
            }
        }
    }
    return nil;
}
static void CLDRefontField(id fr) {
    if (![fr respondsToSelector:@selector(attributedText)] || ![fr respondsToSelector:@selector(setAttributedText:)]) return;
    NSAttributedString *a = [fr attributedText];
    NSAttributedString *u = CLDEmojiRefont(a);
    if (!u || u == a) return;
    NSRange sel = [fr respondsToSelector:@selector(selectedRange)] ? ((NSRange (*)(id, SEL))objc_msgSend)(fr, @selector(selectedRange)) : NSMakeRange(NSNotFound, 0);
    [fr setAttributedText:u];
    if (sel.location != NSNotFound && [fr respondsToSelector:@selector(setSelectedRange:)])
        ((void (*)(id, SEL, NSRange))objc_msgSend)(fr, @selector(setSelectedRange:), sel);
}

%hook TTKCommentSingleEmojiView
- (id)initWithEmojiText:(NSString *)text emojiImage:(UIImage *)image position:(NSInteger)pos needTapAnimation:(BOOL)anim tapBlock:(id)tap {
    UIImage *mine = CLDEmojiPicture(text, image.size.width > 4 ? image.size : CGSizeMake(64, 64));
    id useTap = tap;
    if (gEmojiDesc && tap && CLDSeqIsEmoji(text)) {
        void (^orig)(id, id, id) = [tap copy];
        NSString *t = [text copy];
        useTap = [^(id a1, id a2, id a3) {
            UIResponder<UITextInput> *fr = nil;
            @try { fr = CLDFocusedTextInput(); } @catch (__unused NSException *e) {}
            if (fr) {
                [fr insertText:t];
                @try { CLDRefontField(fr); } @catch (__unused NSException *e) {}
                return;
            }
            orig(a1, a2, a3);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                @try { id f2 = CLDFocusedTextInput(); if (f2) CLDRefontField(f2); } @catch (__unused NSException *e) {}
            });
        } copy];
    }
    return %orig(text, mine ?: image, pos, anim, useTap);
}
- (void)setupUI {
    %orig;
    CLDRefreshSingleEmoji((UIView *)self);
}
- (void)layoutSubviews {
    %orig;
    CLDRefreshSingleEmoji((UIView *)self);
    @try {
        UIView *ev = [(id)self valueForKey:@"emojiView"];
        if ([ev isKindOfClass:UIView.class] && CGAffineTransformIsIdentity(ev.transform)) ev.transform = CGAffineTransformMakeScale(1.25, 1.25);
    } @catch (__unused NSException *e) {}
}
- (void)emojiViewTapped:(id)g {
    NSString *t = nil;
    @try { t = [(id)self valueForKey:@"emoji"]; } @catch (__unused NSException *e) {}
    if (gEmojiDesc && [t isKindOfClass:NSString.class] && CLDSeqIsEmoji(t)) {
        UIResponder<UITextInput> *fr = nil;
        @try { fr = CLDFocusedTextInput(); } @catch (__unused NSException *e) {}
        if (fr) {
            [fr insertText:t];
            @try { CLDRefontField(fr); } @catch (__unused NSException *e) {}
            UIView *v = (UIView *)self;
            [UIView animateWithDuration:0.1 animations:^{ v.transform = CGAffineTransformMakeScale(0.85, 0.85); } completion:^(__unused BOOL f) {
                [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.5 initialSpringVelocity:0.8 options:UIViewAnimationOptionAllowUserInteraction
                                 animations:^{ v.transform = CGAffineTransformIdentity; } completion:nil];
            }];
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
            return;
        }
    }
    %orig;
}
%end
%hook TTKCommentEmojiRenderer
+ (BOOL)canRenderOfficialEmojiForEmojiId:(id)emojiId systemEmoji:(NSString *)e {
    if (CLDSeqIsEmoji(e)) return NO;
    return %orig;
}
+ (void)loadRecommendImageIntoImageView:(UIImageView *)iv forEmojiId:(id)emojiId systemEmoji:(NSString *)e placeholder:(UIImage *)ph completion:(id)done {
    if ([iv isKindOfClass:UIImageView.class] && CLDSeqIsEmoji(e)) {
        CGSize sz = iv.bounds.size.width > 4 ? iv.bounds.size : CGSizeMake(64, 64);
        UIImage *mine = CLDEmojiPicture(e, sz);
        if (mine) { iv.image = mine; return; }
    }
    %orig;
}
%end
static NSString *CLDBarElementText(id el) {
    if ([el isKindOfClass:NSString.class]) return el;
    for (NSString *k in @[@"emoji", @"text", @"emojiText", @"content", @"systemEmoji"]) {
        @try { id v = [el valueForKey:k]; if ([v isKindOfClass:NSString.class] && [v length]) return v; } @catch (__unused NSException *e) {}
    }
    return nil;
}
static NSString *CLDBarEmojiAt(id bar, NSUInteger i) {
    NSArray *els = nil;
    @try { els = [bar valueForKey:@"elements"]; } @catch (__unused NSException *e) {}
    if (![els isKindOfClass:NSArray.class] || i >= els.count) return nil;
    NSString *t = CLDBarElementText(els[i]);
    return t && CLDSeqIsEmoji(t) ? t : nil;
}
static NSUInteger CLDBarIndexOf(id bar, UIView *v) {
    NSArray *buttons = nil;
    @try { buttons = [bar valueForKey:@"buttons"]; } @catch (__unused NSException *e) {}
    if (![buttons isKindOfClass:NSArray.class]) return NSNotFound;
    for (UIView *x = v; x && x != bar; x = x.superview) {
        NSUInteger i = [buttons indexOfObjectIdenticalTo:x];
        if (i != NSNotFound) return i;
    }
    return NSNotFound;
}
static void CLDBarRepaint(id bar) {
    NSArray *buttons = nil;
    @try { buttons = [bar valueForKey:@"buttons"]; } @catch (__unused NSException *e) {}
    if (![buttons isKindOfClass:NSArray.class]) return;
    for (NSUInteger i = 0; i < buttons.count; i++) {
        NSString *t = CLDBarEmojiAt(bar, i);
        UIView *b = buttons[i];
        if (!t || ![b isKindOfClass:UIView.class]) continue;
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:b];
        for (int n = 0; q.count && n < 12; n++) {
            UIView *x = q.firstObject; [q removeObjectAtIndex:0];
            if ([x isKindOfClass:UIImageView.class] && x.bounds.size.width > 4) {
                UIImageView *iv = (UIImageView *)x;
                if (objc_getAssociatedObject(iv, kSingleDoneKey) == iv.image && iv.image) break;
                UIImage *mine = CLDEmojiPicture(t, iv.bounds.size);
                if (mine) { iv.image = mine; objc_setAssociatedObject(iv, kSingleDoneKey, mine, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
                break;
            }
            [q addObjectsFromArray:x.subviews];
        }
    }
}
%hook TTKCommentEmoticonsBar
- (void)onTapAction:(id)sender {
    UIView *v = [sender isKindOfClass:UIGestureRecognizer.class] ? ((UIGestureRecognizer *)sender).view : ([sender isKindOfClass:UIView.class] ? sender : nil);
    NSUInteger i = v ? CLDBarIndexOf(self, v) : NSNotFound;
    NSString *t = i != NSNotFound ? CLDBarEmojiAt(self, i) : nil;
    UIResponder<UITextInput> *fr = nil;
    if (t) { @try { fr = CLDFocusedTextInput(); } @catch (__unused NSException *e) {} }
    if (!fr) { %orig; return; }
    [fr insertText:t];
    @try { CLDRefontField(fr); } @catch (__unused NSException *e) {}
    NSArray *buttons = [(id)self valueForKey:@"buttons"];
    UIView *b = i < buttons.count ? buttons[i] : v;
    [UIView animateWithDuration:0.1 animations:^{ b.transform = CGAffineTransformMakeScale(0.85, 0.85); } completion:^(__unused BOOL f) {
        [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.5 initialSpringVelocity:0.8 options:UIViewAnimationOptionAllowUserInteraction
                         animations:^{ b.transform = CGAffineTransformIdentity; } completion:nil];
    }];
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
}
- (void)layoutSubviews {
    %orig;
    @try { CLDBarRepaint(self); } @catch (__unused NSException *e) {}
}
%end
%hook AWEIMQuickEmojiReactionView
- (UIView *)p_emojiViewWithText:(NSString *)text index:(NSInteger)i {
    UIView *v = %orig;
    @try {
        NSMutableArray *q = [NSMutableArray arrayWithObject:v ?: [UIView new]];
        for (int n = 0; q.count && n < 40; n++) {
            UIView *x = q.firstObject; [q removeObjectAtIndex:0];
            if ([x isKindOfClass:UILabel.class] && CLDHasEmoji(((UILabel *)x).text)) {
                UIFont *ef = CLDEmojiFontAt(((UILabel *)x).font.pointSize ?: 24);
                if (ef) ((UILabel *)x).font = ef;
            }
            [q addObjectsFromArray:x.subviews];
        }
    } @catch (__unused NSException *e) {}
    return v;
}
%end
%hook AWEPlayInteractionCommentEmojiSubstituteGenerator
- (UIImage *)imageWithEmoji:(NSString *)emoji inRect:(CGRect)rect {
    UIImage *mine = CLDEmojiPicture(emoji, rect.size);
    return mine ?: %orig;
}
%end

%hook YYTextLayout
+ (id)layoutWithContainer:(id)container text:(NSAttributedString *)text range:(NSRange)range {
    return %orig(container, CLDEmojiRefont(text), range);
}
+ (id)layoutWithContainers:(NSArray *)containers text:(NSAttributedString *)text range:(NSRange)range {
    return %orig(containers, CLDEmojiRefont(text), range);
}
%end

%hook UIFont
+ (UIFont *)systemFontOfSize:(CGFloat)size {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
+ (UIFont *)boldSystemFontOfSize:(CGFloat)size {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
+ (UIFont *)systemFontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
+ (UIFont *)fontWithName:(NSString *)name size:(CGFloat)size {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
+ (UIFont *)preferredFontForTextStyle:(UIFontTextStyle)style {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
+ (UIFont *)fontWithDescriptor:(UIFontDescriptor *)descriptor size:(CGFloat)size {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
- (UIFont *)fontWithSize:(CGFloat)size {
    UIFont *f = %orig;
    return CLDEmojiApply(f);
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    @autoreleasepool {
        gEmojiCache = [NSCache new];
        CLDEmojiEnsure();
        if (gEmojiDesc) %init(EmojiFont, CLDIMEmojiView = CLDIMEmojiClass());
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
