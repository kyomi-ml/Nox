// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDBadgeView.h"
#import "CLDLoc.h"
#import "CLDRegistry.h"
#import "CLDTheme.h"
#import <CommonCrypto/CommonDigest.h>

static UIColor *CLDBadgeSilver(void) { return [CLDTheme colorFromHex:0xD6D8DE]; }
static UIColor *CLDBadgeInk(void) { return [CLDTheme colorFromHex:0x101113]; }
static UIColor *CLDBadgePaper(void) { return [CLDTheme colorFromHex:0xF5F6F8]; }
static UIColor *CLDBadgeMist(void) { return [CLDTheme colorFromHex:0xB6B8C0]; }

static UIColor *CLDBadgeHighlight(UIColor *tint) {
    CGFloat r, g, b, a;
    if (![tint getRed:&r green:&g blue:&b alpha:&a]) return CLDBadgePaper();
    CGFloat light = 0.21 * r + 0.72 * g + 0.07 * b;
    CGFloat mix = MAX(0.10, (0.74 - light) / MAX(0.01, 1 - light));
    return [UIColor colorWithRed:r + (1 - r) * mix green:g + (1 - g) * mix blue:b + (1 - b) * mix alpha:1];
}

void CLDBadgeImage(NSString *url, void (^cb)(UIImage *img)) {
    if (!url.length || !cb) return;
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDBadgeImage(url, cb); });
        return;
    }
    NSURL *target = [NSURL URLWithString:url];
    if (!target.host.length || ![@[@"https", @"http"] containsObject:target.scheme.lowercaseString ?: @""]) return;
    static NSCache<NSString *, UIImage *> *images;
    static NSMutableDictionary<NSString *, NSMutableArray *> *pending;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        images = [NSCache new];
        images.countLimit = 96;
        pending = [NSMutableDictionary dictionary];
    });
    UIImage *cached = [images objectForKey:url];
    if (cached) { cb(cached); return; }
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject
                     stringByAppendingPathComponent:@"kyotok-badges"];
    // Keep distinct URLs distinct on disk, including names that only differ in punctuation.
    NSData *key = [url dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(key.bytes, (CC_LONG)key.length, digest);
    NSMutableString *leaf = [NSMutableString stringWithCapacity:sizeof(digest) * 2];
    for (NSUInteger i = 0; i < sizeof(digest); i++) [leaf appendFormat:@"%02x", digest[i]];
    NSString *file = [dir stringByAppendingPathComponent:leaf];
    UIImage *disk = file ? [UIImage imageWithContentsOfFile:file] : nil;
    if (disk) { [images setObject:disk forKey:url]; cb(disk); return; }
    if (pending[url]) { [pending[url] addObject:[cb copy]]; return; }
    pending[url] = [NSMutableArray arrayWithObject:[cb copy]];
    [[NSURLSession.sharedSession dataTaskWithURL:target completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        UIImage *image = !error && status == 200 && data.length && data.length < 512 * 1024 ? [UIImage imageWithData:data] : nil;
        if (image && file) {
            [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
            [data writeToFile:file atomically:YES];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            NSArray *callbacks = pending[url];
            [pending removeObjectForKey:url];
            if (!image) return;
            [images setObject:image forKey:url];
            for (void (^callback)(UIImage *) in callbacks) callback(image);
        });
    }] resume];
}

typedef NS_ENUM(NSInteger, CLDBadgeMotif) {
    CLDBadgeMotifNone = 0,
#define CLD_BADGE(key, ...) CLDBadgeMotif_##key,
#define CLD_BADGE_ART(key, ...)
#include "CLDBadgeCatalog.inc"
#undef CLD_BADGE
#undef CLD_BADGE_ART
    CLDBadgeMotifSeal,
};

static CLDBadgeMotif CLDBadgeMotifForDef(CLDBadgeDef *def) {
    static NSDictionary<NSString *, NSNumber *> *motifs;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        motifs = @{
#define CLD_BADGE(key, bid, ...) bid: @(CLDBadgeMotif_##key),
#define CLD_BADGE_ART(key, ...)
#include "CLDBadgeCatalog.inc"
#undef CLD_BADGE
#undef CLD_BADGE_ART
        };
    });
    if ([def.symbol isEqualToString:@"cld:custom"]) return CLDBadgeMotifSeal;
    return [motifs[def.bid ?: @""] integerValue];
}

static void CLDDrawBadgeMotif(CGContextRef context, CLDBadgeMotif motif) {
    CGContextSetLineWidth(context, 1.65);
    CGContextSetLineCap(context, kCGLineCapRound);
    CGContextSetLineJoin(context, kCGLineJoinRound);
    [UIColor.blackColor setStroke];
    CGContextBeginPath(context);
    switch (motif) {
#define CLD_BADGE(key, ...)
#define CLD_BADGE_ART(key, ...) case CLDBadgeMotif_##key: __VA_ARGS__ break;
#include "CLDBadgeCatalog.inc"
#undef CLD_BADGE
#undef CLD_BADGE_ART
        case CLDBadgeMotifSeal:
            CGContextAddRect(context, CGRectMake(4.5, 4.5, 15, 15));
            CGContextMoveToPoint(context, 8, 8);
            CGContextAddLineToPoint(context, 16, 8);
            CGContextAddLineToPoint(context, 16, 16);
            CGContextAddLineToPoint(context, 12, 16);
            CGContextAddLineToPoint(context, 12, 11.5);
            CGContextAddLineToPoint(context, 8, 11.5);
            CGContextAddLineToPoint(context, 8, 16);
            break;
        case CLDBadgeMotifNone:
            break;
    }
    CGContextStrokePath(context);
}

UIImage *CLDBadgeSymbol(CLDBadgeDef *def, CGFloat pointSize) {
    if (!isfinite(pointSize) || pointSize <= 0) return nil;
    CLDBadgeMotif motif = CLDBadgeMotifForDef(def);
    if (!motif) {
        UIImageSymbolConfiguration *configuration = [UIImageSymbolConfiguration configurationWithPointSize:pointSize weight:UIImageSymbolWeightSemibold];
        UIImage *image = [UIImage systemImageNamed:(def.symbol ?: @"seal") withConfiguration:configuration];
        if (!image) image = [UIImage systemImageNamed:@"seal" withConfiguration:configuration];
        return [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; cache.countLimit = 128; });
    CGFloat side = ceil(pointSize);
    NSString *key = [NSString stringWithFormat:@"%ld/%.0f", (long)motif, side];
    UIImage *image = [cache objectForKey:key];
    if (image) return image;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)];
    image = [[renderer imageWithActions:^(UIGraphicsImageRendererContext *render) {
        CGContextScaleCTM(render.CGContext, side / 24, side / 24);
        CLDDrawBadgeMotif(render.CGContext, motif);
    }] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [cache setObject:image forKey:key];
    return image;
}

@interface CLDBadgeSealView : UIView
- (void)applyDefinition:(CLDBadgeDef *)definition;
@end

@implementation CLDBadgeSealView {
    CAGradientLayer *_finish;
    CAGradientLayer *_rim;
    CAShapeLayer *_rimMask;
    UIImageView *_image;
    CLDBadgeDef *_definition;
    NSUInteger _generation;
    BOOL _usesPhoto;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = CLDBadgeInk();
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        _finish = [CAGradientLayer layer];
        _finish.startPoint = CGPointMake(0.1, 0);
        _finish.endPoint = CGPointMake(0.9, 1);
        _finish.locations = @[@0, @0.32, @0.68, @1];
        [self.layer addSublayer:_finish];
        _rim = [CAGradientLayer layer];
        _rim.startPoint = CGPointMake(0.15, 0);
        _rim.endPoint = CGPointMake(0.85, 1);
        _rim.locations = @[@0, @0.23, @0.57, @0.86, @1];
        _rimMask = [CAShapeLayer layer];
        _rimMask.fillColor = UIColor.clearColor.CGColor;
        _rimMask.strokeColor = UIColor.whiteColor.CGColor;
        _rim.mask = _rimMask;
        [self.layer addSublayer:_rim];
        _image = [UIImageView new];
        _image.contentMode = UIViewContentModeScaleAspectFit;
        _image.clipsToBounds = YES;
        _image.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_image];
    }
    return self;
}

- (void)applyDefinition:(CLDBadgeDef *)definition {
    NSUInteger generation = ++_generation;
    _definition = definition;
    _usesPhoto = NO;
    UIColor *tint = [CLDTheme colorFromHex:definition.c1];
    UIColor *edge = [CLDTheme colorFromHex:definition.c2];
    UIColor *highlight = CLDBadgeHighlight(tint);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _finish.colors = @[(id)[highlight colorWithAlphaComponent:0.33].CGColor,
                       (id)[tint colorWithAlphaComponent:0.16].CGColor,
                       (id)[edge colorWithAlphaComponent:0.06].CGColor,
                       (id)[tint colorWithAlphaComponent:0.24].CGColor];
    _rim.colors = @[(id)UIColor.whiteColor.CGColor, (id)highlight.CGColor,
                    (id)[edge colorWithAlphaComponent:0.40].CGColor, (id)tint.CGColor, (id)highlight.CGColor];
    [CATransaction commit];
    _image.tintColor = highlight;
    _image.image = CLDBadgeSymbol(definition, 68);
    NSString *url = [definition.imageURL copy];
    if (url.length) {
        __weak CLDBadgeSealView *weakSelf = self;
        CLDBadgeImage(url, ^(UIImage *image) {
            CLDBadgeSealView *self = weakSelf;
            if (!self || self->_generation != generation || self->_definition != definition ||
                ![definition.imageURL isEqualToString:url]) return;
            self->_usesPhoto = YES;
            self->_image.image = [image imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
            [self setNeedsLayout];
        });
    }
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat side = MIN(self.bounds.size.width, self.bounds.size.height);
    if (side <= 0) return;
    self.layer.cornerRadius = side * 0.30;
    CGFloat line = MIN(1.6, MAX(0.72, side * 0.035));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _finish.frame = _rim.frame = _rimMask.frame = self.bounds;
    _rimMask.lineWidth = line;
    _rimMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, line / 2, line / 2)
                                             cornerRadius:MAX(0, self.layer.cornerRadius - line / 2)].CGPath;
    [CATransaction commit];
    CGFloat inset = side * (_usesPhoto ? 0.075 : 0.10);
    _image.layer.cornerRadius = _usesPhoto ? MAX(0, self.layer.cornerRadius - inset) : 0;
    _image.frame = CGRectInset(self.bounds, inset, inset);
}

@end

@interface CLDBadgeButton : UIButton
@end

@implementation CLDBadgeButton
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    CGFloat slop = MAX(0, (44 - self.bounds.size.height) / 2);
    return CGRectContainsPoint(CGRectInset(self.bounds, 0, -slop), point);
}
@end

static CGFloat CLDBadgeSpacing(CGFloat side) { return MAX(2, floor(side * 0.20)); }

static NSUInteger CLDBadgeSlots(NSUInteger count, CGFloat side, CGFloat width) {
    if (side <= 0 || width < side) return 0;
    CGFloat gap = CLDBadgeSpacing(side);
    CGFloat capacity = floor((width + gap) / (side + gap));
    return (NSUInteger)MIN((CGFloat)MIN(count, 4), capacity);
}

static BOOL CLDBadgeDefinitionsMatch(CLDBadgeDef *a, CLDBadgeDef *b) {
    return a == b || ([a.bid isEqualToString:b.bid] && [a.title isEqualToString:b.title] &&
           a.c1 == b.c1 && a.c2 == b.c2 &&
           (a.symbol == b.symbol || [a.symbol isEqualToString:b.symbol]) &&
           (a.imageURL == b.imageURL || [a.imageURL isEqualToString:b.imageURL]));
}

void CLDBadgeParticles(UIView *row, NSArray<CLDBadgeDef *> *defs);

@implementation CLDBadgeView {
    NSArray<CLDBadgeDef *> *_defs;
    NSMutableArray<CLDBadgeButton *> *_buttons;
    CLDBadgeButton *_overflow;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _buttons = [NSMutableArray array];
        _overflow = [CLDBadgeButton new];
        _overflow.backgroundColor = CLDBadgeInk();
        _overflow.layer.borderColor = [CLDBadgeSilver() colorWithAlphaComponent:0.72].CGColor;
        _overflow.layer.cornerCurve = kCACornerCurveContinuous;
        [_overflow setTitleColor:CLDBadgePaper() forState:UIControlStateNormal];
        _overflow.titleLabel.adjustsFontSizeToFitWidth = YES;
        _overflow.titleLabel.minimumScaleFactor = 0.65;
        [_overflow addTarget:self action:@selector(openBadge:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_overflow];
    }
    return self;
}

- (void)applyBadges:(NSArray<CLDBadgeDef *> *)defs {
    NSUInteger n = MIN(defs.count, 4);
    BOOL same = n == _buttons.count;
    for (NSUInteger i = 0; same && i < n; i++) same = CLDBadgeDefinitionsMatch(defs[i], _defs[i]);
    BOOL differentCount = defs.count != _defs.count;
    _defs = [defs copy];
    self.hidden = (defs.count == 0);
    if (!same) {
        for (CLDBadgeButton *button in _buttons) [button removeFromSuperview];
        [_buttons removeAllObjects];
        for (NSUInteger i = 0; i < n; i++) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            CLDBadgeDef *d = _defs[i];
            CLDBadgeButton *button = [CLDBadgeButton new];
            CLDBadgeSealView *seal = [[CLDBadgeSealView alloc] initWithFrame:button.bounds];
            seal.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            [seal applyDefinition:d];
            [button addSubview:seal];
            button.tag = (NSInteger)i;
            button.accessibilityLabel = d.title;
            [button addTarget:self action:@selector(openBadge:) forControlEvents:UIControlEventTouchUpInside];
            [self addSubview:button];
            [_buttons addObject:button];
        }
    }
    if (!same || differentCount) [self setNeedsLayout];
    CLDBadgeParticles(self, defs);
}

- (CGFloat)widthForHeight:(CGFloat)height maxWidth:(CGFloat)maxWidth {
    NSUInteger slots = CLDBadgeSlots(_defs.count, height, maxWidth);
    return slots ? slots * height + (slots - 1) * CLDBadgeSpacing(height) : 0;
}

- (CGFloat)widthForHeight:(CGFloat)height { return [self widthForHeight:height maxWidth:CGFLOAT_MAX]; }

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat height = self.bounds.size.height;
    CGFloat step = height + CLDBadgeSpacing(height);
    NSUInteger slots = CLDBadgeSlots(_defs.count, height, self.bounds.size.width + 0.01);
    BOOL overflow = slots && _defs.count > slots;
    NSUInteger visible = overflow ? slots - 1 : slots;
    for (NSUInteger i = 0; i < _buttons.count; i++) {
        CLDBadgeButton *button = _buttons[i];
        button.hidden = i >= visible;
        if (!button.hidden) button.frame = CGRectMake(i * step, 0, height, height);
    }
    _overflow.hidden = !overflow;
    if (overflow) {
        NSUInteger more = _defs.count - visible;
        [_overflow setTitle:[NSString stringWithFormat:@"+%lu", (unsigned long)more] forState:UIControlStateNormal];
        _overflow.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:MAX(8, height * 0.47) weight:UIFontWeightSemibold];
        _overflow.accessibilityLabel = [NSString stringWithFormat:CLDLocalized(@"Show all badges (%lu)", @"Все бейджи (%lu)", @"すべてのバッジ（%lu）"), (unsigned long)_defs.count];
        _overflow.tag = (NSInteger)visible;
        _overflow.frame = CGRectMake(visible * step, 0, height, height);
        _overflow.layer.cornerRadius = height * 0.30;
        _overflow.layer.borderWidth = 1 / MAX(1, self.traitCollection.displayScale);
    }
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    CGFloat slop = MAX(0, (44 - self.bounds.size.height) / 2);
    return CGRectContainsPoint(CGRectInset(self.bounds, 0, -slop), point);
}

- (void)openBadge:(CLDBadgeButton *)button { [CLDBadgeCard showBadges:_defs startingAt:(NSUInteger)button.tag]; }

@end

static UILabel *CLDBadgeLabel(UIColor *color, CGFloat size, UIFontWeight weight, UIFontTextStyle style) {
    UILabel *label = [UILabel new];
    label.textColor = color;
    UIFont *font = [UIFont systemFontOfSize:size weight:weight];
    label.font = [[UIFontMetrics metricsForTextStyle:style] scaledFontForFont:font];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    return label;
}

@interface CLDBadgeGallery : UIView
- (instancetype)initWithBadges:(NSArray<CLDBadgeDef *> *)badges index:(NSUInteger)index frame:(CGRect)frame;
- (void)show;
@end

@implementation CLDBadgeGallery {
    NSArray<CLDBadgeDef *> *_badges;
    NSUInteger _index;
    UIView *_scrim, *_card;
    UIScrollView *_scroll;
    CLDBadgeSealView *_seal;
    UILabel *_title, *_inscription, *_provenance, *_position;
    UIButton *_close, *_back, *_next;
    BOOL _closing;
}

- (UIButton *)buttonWithSymbol:(NSString *)symbol label:(NSString *)label action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.tintColor = CLDBadgePaper();
    button.accessibilityLabel = label;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [_card addSubview:button];
    return button;
}

- (instancetype)initWithBadges:(NSArray<CLDBadgeDef *> *)badges index:(NSUInteger)index frame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _badges = [badges copy];
        _index = MIN(index, _badges.count - 1);
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.accessibilityViewIsModal = YES;
        _scrim = [[UIView alloc] initWithFrame:self.bounds];
        _scrim.autoresizingMask = self.autoresizingMask;
        _scrim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.66];
        [_scrim addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismiss)]];
        [self addSubview:_scrim];
        _card = [UIView new];
        _card.backgroundColor = CLDBadgeInk();
        _card.layer.borderColor = [CLDBadgeSilver() colorWithAlphaComponent:0.38].CGColor;
        _card.layer.borderWidth = 1;
        _card.layer.cornerRadius = 27;
        _card.layer.cornerCurve = kCACornerCurveContinuous;
        _card.clipsToBounds = YES;
        [self addSubview:_card];
        _scroll = [UIScrollView new];
        _scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        [_card addSubview:_scroll];
        _seal = [CLDBadgeSealView new];
        _title = CLDBadgeLabel(CLDBadgePaper(), 25, UIFontWeightSemibold, UIFontTextStyleTitle2);
        _title.accessibilityTraits |= UIAccessibilityTraitHeader;
        _inscription = CLDBadgeLabel(CLDBadgePaper(), 15, UIFontWeightRegular, UIFontTextStyleBody);
        _provenance = CLDBadgeLabel(CLDBadgeMist(), 13, UIFontWeightRegular, UIFontTextStyleFootnote);
        for (UIView *view in @[_seal, _title, _inscription, _provenance]) [_scroll addSubview:view];
        _position = CLDBadgeLabel(CLDBadgeMist(), 13, UIFontWeightMedium, UIFontTextStyleFootnote);
        [_card addSubview:_position];
        _close = [self buttonWithSymbol:@"xmark" label:CLDLocalized(@"Close", @"Закрыть", @"閉じる") action:@selector(dismiss)];
        _back = [self buttonWithSymbol:@"chevron.left" label:CLDLocalized(@"Previous badge", @"Предыдущий бейдж", @"前のバッジ") action:@selector(previous)];
        _next = [self buttonWithSymbol:@"chevron.right" label:CLDLocalized(@"Next badge", @"Следующий бейдж", @"次のバッジ") action:@selector(next)];
        for (NSNumber *direction in @[@(UISwipeGestureRecognizerDirectionLeft), @(UISwipeGestureRecognizerDirectionRight)]) {
            UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swipe:)];
            swipe.direction = direction.unsignedIntegerValue;
            [_card addGestureRecognizer:swipe];
        }
        [self fill];
    }
    return self;
}

- (void)fill {
    CLDBadgeDef *d = _badges[_index];
    [_seal applyDefinition:d];
    _title.text = d.title;
    _inscription.text = d.desc.length ? d.desc : CLDLocalized(@"A custom KyoTok badge.", @"Персональный бейдж KyoTok.", @"KyoTokのカスタムバッジ。");
    NSMutableArray<NSString *> *details = [NSMutableArray array];
    if (d.grantedAt) {
        NSDateFormatter *formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:CLDLang()];
        formatter.dateStyle = NSDateFormatterMediumStyle;
        [details addObject:[NSString stringWithFormat:CLDLocalized(@"Awarded %@", @"Выдан %@", @"授与日：%@"), [formatter stringFromDate:d.grantedAt]]];
    }
    if (d.grantedBy.length) {
        NSString *handle = [d.grantedBy hasPrefix:@"@"] ? d.grantedBy : [@"@" stringByAppendingString:d.grantedBy];
        [details addObject:[NSString stringWithFormat:CLDLocalized(@"Awarded by %@", @"Выдал %@", @"授与者：%@"), handle]];
    }
    if ([d.bid isEqualToString:@"supporter"] && d.grantedAt)
        [details addObject:CLDLocalized(@"Includes the Golden Halo frame.", @"Включает рамку «Золотой ореол».", @"フレーム「金の光輪」が付属します。")];
    _provenance.text = [details componentsJoinedByString:@"\n"];
    BOOL multiple = (_badges.count > 1);
    _back.hidden = _next.hidden = _position.hidden = !multiple;
    _position.text = multiple ? [NSString stringWithFormat:@"%lu / %lu", (unsigned long)(_index + 1), (unsigned long)_badges.count] : nil;
    if (multiple) _position.accessibilityLabel = [NSString stringWithFormat:CLDLocalized(@"Badge %lu of %lu", @"Бейдж %lu из %lu", @"バッジ %lu／%lu"), (unsigned long)(_index + 1), (unsigned long)_badges.count];
    _back.enabled = _index > 0;
    _next.enabled = _index + 1 < _badges.count;
    _back.alpha = _back.enabled ? 1 : 0.35;
    _next.alpha = _next.enabled ? 1 : 0.35;
    [_scroll setContentOffset:CGPointZero animated:NO];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect safe = UIEdgeInsetsInsetRect(self.bounds, self.safeAreaInsets);
    CGFloat width = MIN(360, MAX(0, safe.size.width - 32));
    CGFloat inner = MAX(0, width - 48), y = 42;
    _seal.frame = CGRectMake((width - 72) / 2, y, 72, 72);
    y += 84;
    for (UILabel *label in @[_title, _inscription, _provenance]) {
        CGFloat height = label.text.length ? ceil([label sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height) : 0;
        label.frame = CGRectMake(24, y, inner, height);
        if (height) y += height + 10;
    }
    y += 12;
    CGFloat footer = _badges.count > 1 ? 52 : 8;
    CGFloat scrollHeight = MIN(y, MAX(0, safe.size.height - 24 - footer));
    _card.bounds = CGRectMake(0, 0, width, scrollHeight + footer);
    _card.center = CGPointMake(CGRectGetMidX(safe), CGRectGetMidY(safe));
    _scroll.frame = CGRectMake(0, 0, width, scrollHeight);
    _scroll.contentSize = CGSizeMake(width, y);
    _close.frame = CGRectMake(width - 49, 5, 44, 44);
    _back.frame = CGRectMake(10, scrollHeight + 4, 48, 44);
    _next.frame = CGRectMake(width - 58, scrollHeight + 4, 48, 44);
    _position.frame = CGRectMake(62, scrollHeight, MAX(0, width - 124), footer);
}

- (void)previous { if (_index) [self moveTo:_index - 1]; }
- (void)next { if (_index + 1 < _badges.count) [self moveTo:_index + 1]; }

- (void)swipe:(UISwipeGestureRecognizer *)gesture {
    if (gesture.direction == UISwipeGestureRecognizerDirectionLeft) [self next];
    else [self previous];
}

- (void)moveTo:(NSUInteger)index {
    if (_closing) return;
    _index = index;
    void (^update)(void) = ^{
        [self fill];
        [self layoutIfNeeded];
    };
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (UIAccessibilityIsVoiceOverRunning() || UIAccessibilityIsReduceMotionEnabled()) {
        update();
        if (UIAccessibilityIsVoiceOverRunning())
            UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, _title);
    } else {
        [UIView transitionWithView:_scroll duration:0.18 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionBeginFromCurrentState
                        animations:update completion:nil];
    }
}

- (void)show {
    self.alpha = 0;
    [self layoutIfNeeded];
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.18 animations:^{ self.alpha = 1; }
        completion:^(__unused BOOL finished) { UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self->_title); }];
}

- (BOOL)accessibilityPerformEscape { [self dismiss]; return YES; }

- (void)dismiss {
    if (_closing) return;
    _closing = YES;
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.16 animations:^{ self.alpha = 0; }
        completion:^(__unused BOOL finished) {
            [self removeFromSuperview];
            UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
        }];
}

@end

@implementation CLDBadgeCard

+ (void)showBadges:(NSArray<CLDBadgeDef *> *)defs startingAt:(NSUInteger)index {
    if (!defs.count) return;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow) continue;
            for (UIView *view in window.subviews) if ([view isKindOfClass:CLDBadgeGallery.class]) return;
            CLDBadgeGallery *gallery = [[CLDBadgeGallery alloc] initWithBadges:defs index:index frame:window.bounds];
            [window addSubview:gallery];
            [gallery show];
            return;
        }
    }
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
