// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDRegistry.h"
#import "CLDBadgeView.h"

static BOOL CLDFXAllowed(void) {
    return !NSProcessInfo.processInfo.isLowPowerModeEnabled && !UIAccessibilityIsReduceMotionEnabled() &&
        ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] && UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
}
static BOOL CLDFXKey(NSString *k) {
    id v = [CLDSettings.shared objectForKey:k];
    return v ? [v boolValue] : YES;
}

#pragma mark - sheen

static char kSheenEffect;
static const void *kSheenBoxKey = &kSheenBoxKey;
static const void *kSheenTextKey = &kSheenTextKey;
static const void *kSheenTriesKey = &kSheenTriesKey;
static NSHashTable<UIView *> *gSheenLabels;
static NSTimer *gSheenTimer;

static NSString *CLDLabelText(UIView *l) {
    if ([l respondsToSelector:@selector(text)]) { id t = [(id)l text]; if ([t isKindOfClass:NSString.class]) return t; }
    if ([l respondsToSelector:@selector(attributedText)]) { id t = [(id)l attributedText]; if ([t isKindOfClass:NSAttributedString.class]) return [t string]; }
    return @"";
}

static BOOL CLDHasInk(CGImageRef img) {
    uint8_t px[32 * 8] = {0};
    CGContextRef c = CGBitmapContextCreate(px, 32, 8, 8, 32, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
    if (!c) return YES;
    CGContextDrawImage(c, CGRectMake(0, 0, 32, 8), img);
    CGContextRelease(c);
    int ink = 0, solid = 0;
    for (int i = 0; i < 32 * 8; i++) { if (px[i] > 24) ink++; if (px[i] > 230) solid++; }
    return ink > 0 && solid < 32 * 8 * 0.8;
}

static BOOL CLDSheenMask(UIView *label, CALayer *box) {
    CGSize sz = label.bounds.size;
    if (sz.width < 4 || sz.height < 4 || sz.width * sz.height > 600 * 80) return NO;
    BOOL wasHidden = box.hidden;
    box.hidden = YES;
    CGColorRef fill = label.layer.backgroundColor;
    if (fill) CGColorRetain(fill);
    label.layer.backgroundColor = NULL;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:sz format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [label.layer renderInContext:c.CGContext];
    }];
    label.layer.backgroundColor = fill;
    if (fill) CGColorRelease(fill);
    box.hidden = wasHidden;
    if (!img.CGImage || !CLDHasInk(img.CGImage)) return NO;
    CALayer *m = box.mask ?: [CALayer layer];
    m.frame = box.bounds;
    m.contents = (__bridge id)img.CGImage;
    m.contentsScale = img.scale;
    box.mask = m;
    return YES;
}

static void CLDSheenPass(UIView *label) {
    CALayer *box = objc_getAssociatedObject(label, kSheenBoxKey);
    if (!box || !label.window || label.hidden || label.alpha < 0.05) return;
    CGRect onScreen = [label convertRect:label.bounds toView:nil];
    if (!CGRectIntersectsRect(onScreen, label.window.bounds)) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    box.frame = label.bounds;
    NSString *key = [NSString stringWithFormat:@"%@|%.0fx%.0f", CLDLabelText(label), label.bounds.size.width, label.bounds.size.height];
    NSInteger tries = [objc_getAssociatedObject(label, kSheenTriesKey) integerValue];
    if (![key isEqualToString:objc_getAssociatedObject(label, kSheenTextKey)] || tries < 2) {
        if (!CLDSheenMask(label, box)) {
            objc_setAssociatedObject(label, kSheenTextKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            [CATransaction commit];
            return;
        }
        objc_setAssociatedObject(label, kSheenTextKey, key, OBJC_ASSOCIATION_COPY_NONATOMIC);
        objc_setAssociatedObject(label, kSheenTriesKey, @(tries + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!box.mask) { [CATransaction commit]; return; }
    box.opacity = 1;
    CAGradientLayer *band = (CAGradientLayer *)box.sublayers.firstObject;
    CGFloat W = MAX(box.bounds.size.width, 8), H = box.bounds.size.height;
    CGFloat period = MAX(40, W * 0.9);
    band.bounds = CGRectMake(0, 0, period * 3, H);
    band.anchorPoint = CGPointMake(0, 0.5);
    band.position = CGPointMake(-period, H / 2);
    [CATransaction commit];
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position.x"];
    a.fromValue = @(-period);
    a.toValue = @0;
    NSString *effect = objc_getAssociatedObject(label, &kSheenEffect);
    a.duration = [effect isEqual:@"aurora"] ? 3.4 : [effect isEqual:@"prism"] ? 2.9 :
        [effect isEqual:@"ember"] ? 2.1 : [effect isEqual:@"wave"] ? 3.1 : [effect isEqual:@"stars"] ? 3.6 : 2.6;
    if ([effect isEqual:@"wave"] || [effect isEqual:@"aurora"]) {
        a.fromValue = @0;
        a.toValue = @(-period);
    }
    band.startPoint = CGPointMake(0, [effect isEqual:@"ember"] ? 1 : 0.5);
    band.endPoint = CGPointMake(1, [effect isEqual:@"ember"] ? 0 : 0.5);
    a.beginTime = CACurrentMediaTime() + fmod(MAX(0, CGRectGetMinX(onScreen)), 320) / 320.0 * 0.35;
    a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    a.removedOnCompletion = YES;
    [band addAnimation:a forKey:@"cld.sheen"];
}

static void CLDSheenTick(void) {
    if (!gSheenLabels.count) {
        [gSheenTimer invalidate];
        gSheenTimer = nil;
        return;
    }
    if (!CLDFXAllowed() || !CLDFXKey(@"nick.shimmer")) return;
    for (UIView *l in gSheenLabels.allObjects) CLDSheenPass(l);
}

void CLDNickSheen(UIView *label, BOOL want, NSArray<NSNumber *> *stops, NSString *effect) {
    if (![label isKindOfClass:UIView.class]) return;
    CALayer *box = objc_getAssociatedObject(label, kSheenBoxKey);
    want = want && CLDFXKey(@"nick.shimmer") && CLDFXAllowed();
    objc_setAssociatedObject(label, &kSheenEffect, want ? effect : nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (!want) {
        if (box) { [box removeFromSuperlayer]; objc_setAssociatedObject(label, kSheenBoxKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        [gSheenLabels removeObject:label];
        return;
    }
    if (!gSheenLabels) gSheenLabels = [NSHashTable weakObjectsHashTable];
    if (!box) {
        box = [CALayer layer];
        box.name = @"cld.sheen";
        box.masksToBounds = YES;
        CAGradientLayer *band = [CAGradientLayer layer];
        band.startPoint = CGPointMake(0, 0.5);
        band.endPoint = CGPointMake(1, 0.5);
        [box addSublayer:band];
        [label.layer addSublayer:box];
        objc_setAssociatedObject(label, kSheenBoxKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if (box.superlayer != label.layer) [label.layer addSublayer:box];
    CAGradientLayer *band = (CAGradientLayer *)box.sublayers.firstObject;
    NSMutableArray *cycle = [NSMutableArray array];
    for (NSNumber *n in stops.count >= 2 ? stops : @[]) {
        uint32_t c = n.unsignedIntValue;
        CGFloat comp[4] = { ((c >> 16) & 0xFF) / 255.0, ((c >> 8) & 0xFF) / 255.0, (c & 0xFF) / 255.0, 1 };
        CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
        CGColorRef cg = CGColorCreate(sp, comp);
        CGColorSpaceRelease(sp);
        if (cg) { [cycle addObject:(__bridge_transfer id)cg]; }
    }
    if (cycle.count < 2) { [box removeFromSuperlayer]; objc_setAssociatedObject(label, kSheenBoxKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); [gSheenLabels removeObject:label]; return; }
    NSMutableArray *strip = [NSMutableArray array];
    for (int k = 0; k < 3; k++) [strip addObjectsFromArray:cycle];
    [strip addObject:cycle.firstObject];
    if (![band.colors isEqualToArray:strip]) {
        [band removeAnimationForKey:@"cld.sheen"];
        band.colors = strip;
        box.mask = nil;
        box.opacity = 0;
        objc_setAssociatedObject(label, kSheenTextKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
        objc_setAssociatedObject(label, kSheenTriesKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    BOOL fresh = ![gSheenLabels containsObject:label];
    [gSheenLabels addObject:label];
    if (fresh && CLDFXAllowed()) {
        __weak UIView *wl = label;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIView *l = wl;
            CALayer *b = l ? objc_getAssociatedObject(l, kSheenBoxKey) : nil;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            if (b && CLDFXAllowed() && ![b.sublayers.firstObject animationForKey:@"cld.sheen"]) CLDSheenPass(l);
        });
    }
    if (!gSheenTimer) {
        gSheenTimer = [NSTimer timerWithTimeInterval:4.2 repeats:YES block:^(__unused NSTimer *t) { CLDSheenTick(); }];
        gSheenTimer.tolerance = 0.6;
        [NSRunLoop.mainRunLoop addTimer:gSheenTimer forMode:NSRunLoopCommonModes];
    }
}

#pragma mark - particles

static const void *kEmitterKey = &kEmitterKey;
static const void *kEmitterSigKey = &kEmitterSigKey;

static UIImage *CLDDot(UIImage *glyph, uint32_t hex) {
    CGFloat S = 18;
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIColor *c = [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0 green:((hex >> 8) & 0xFF) / 255.0 blue:(hex & 0xFF) / 255.0 alpha:1];
    return [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(S, S) format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *rc) {
        if (glyph) {
            UIImage *g = glyph.renderingMode == UIImageRenderingModeAlwaysOriginal ? glyph : [glyph imageWithTintColor:c renderingMode:UIImageRenderingModeAlwaysOriginal];
            CGSize gs = g.size;
            CGFloat k = MIN(S / MAX(1, gs.width), S / MAX(1, gs.height));
            CGSize d = CGSizeMake(gs.width * k, gs.height * k);
            [g drawInRect:CGRectMake((S - d.width) / 2, (S - d.height) / 2, d.width, d.height)];
        } else {
            [c setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(5, 5, 8, 8)] fill];
        }
    }];
}

static CAEmitterCell *CLDCell(UIImage *img) {
    CAEmitterCell *c = [CAEmitterCell emitterCell];
    c.contents = (__bridge id)img.CGImage;
    c.contentsScale = img.scale;
    c.birthRate = 0.45;
    c.lifetime = 2.0; c.lifetimeRange = 0.5;
    c.velocity = 11; c.velocityRange = 5;
    c.emissionLongitude = -M_PI_2; c.emissionRange = M_PI / 3;
    c.yAcceleration = -3;
    c.scale = 0.42; c.scaleRange = 0.12; c.scaleSpeed = -0.12;
    c.alphaSpeed = -0.5;
    c.spin = 0; c.spinRange = 1.2;
    return c;
}

void CLDBadgeParticles(UIView *row, NSArray<CLDBadgeDef *> *defs) {
    if (![row isKindOfClass:UIView.class]) return;
    CAEmitterLayer *em = objc_getAssociatedObject(row, kEmitterKey);
    BOOL want = defs.count && CLDFXKey(@"nick.particles") && CLDFXAllowed();
    if (!want) {
        if (em) { [em removeFromSuperlayer]; objc_setAssociatedObject(row, kEmitterKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        objc_setAssociatedObject(row, kEmitterSigKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    NSMutableArray *ids = [NSMutableArray array];
    for (CLDBadgeDef *d in defs) [ids addObject:[NSString stringWithFormat:@"%@:%x:%@", d.bid, d.c1, d.imageURL ?: @""]];
    NSString *sig = [ids componentsJoinedByString:@","];
    if (!em) {
        em = [CAEmitterLayer layer];
        em.name = @"cld.particles";
        em.emitterShape = kCAEmitterLayerRectangle;
        em.emitterMode = kCAEmitterLayerSurface;
        em.renderMode = kCAEmitterLayerUnordered;
        [row.layer insertSublayer:em atIndex:0];
        objc_setAssociatedObject(row, kEmitterKey, em, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGRect b = row.bounds;
    em.frame = b;
    em.emitterPosition = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
    em.emitterSize = CGSizeMake(MAX(4, b.size.width), MAX(4, b.size.height * 0.6));
    [CATransaction commit];
    if ([sig isEqualToString:objc_getAssociatedObject(row, kEmitterSigKey)]) return;
    objc_setAssociatedObject(row, kEmitterSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
    NSMutableArray<CAEmitterCell *> *cells = [NSMutableArray array];
    NSUInteger n = MIN(defs.count, (NSUInteger)3);
    for (NSUInteger i = 0; i < n; i++) {
        CLDBadgeDef *d = defs[i];
        [cells addObject:CLDCell(CLDDot(CLDBadgeSymbol(d, 18), d.c1))];
    }
    for (CAEmitterCell *c in cells) c.birthRate = 0.9 / MAX(1, cells.count);
    em.emitterCells = cells;
    __weak CAEmitterLayer *wem = em;
    __weak UIView *wrow = row;
    for (NSUInteger i = 0; i < n; i++) {
        CLDBadgeDef *d = defs[i];
        if (!d.imageURL.length) continue;
        CLDBadgeImage(d.imageURL, ^(UIImage *img) {
            CAEmitterLayer *e = wem;
            if (!img || !e || ![sig isEqualToString:objc_getAssociatedObject(wrow, kEmitterSigKey)] || i >= e.emitterCells.count) return;
            UIImage *pic = CLDDot([img imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal], d.c1);
            NSMutableArray<CAEmitterCell *> *cs = [e.emitterCells mutableCopy];
            CAEmitterCell *c = CLDCell(pic);
            c.birthRate = cs[i].birthRate;
            cs[i] = c;
            e.emitterCells = cs;
        });
    }
}

static const void *kNickEmitterKey = &kNickEmitterKey;
static const void *kNickEmitterSigKey = &kNickEmitterSigKey;
void CLDNickParticles(UIView *label, BOOL want, NSArray<NSNumber *> *stops) {
    if (![label isKindOfClass:UIView.class]) return;
    CAEmitterLayer *em = objc_getAssociatedObject(label, kNickEmitterKey);
    UIView *host = label.superview;
    want = want && host && stops.count >= 2 && CLDFXKey(@"nick.particles") && CLDFXAllowed() && label.bounds.size.width > 8;
    if (!want) {
        if (em) { [em removeFromSuperlayer]; objc_setAssociatedObject(label, kNickEmitterKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        objc_setAssociatedObject(label, kNickEmitterSigKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!em) {
        em = [CAEmitterLayer layer];
        em.name = @"cld.nickParticles";
        em.emitterShape = kCAEmitterLayerLine;
        em.emitterMode = kCAEmitterLayerOutline;
        em.renderMode = kCAEmitterLayerUnordered;
        objc_setAssociatedObject(label, kNickEmitterKey, em, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (em.superlayer != host.layer) [host.layer insertSublayer:em above:label.layer];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGRect b = label.bounds;
    CGFloat tw = [label respondsToSelector:@selector(sizeThatFits:)] ? MIN(b.size.width, [label sizeThatFits:CGSizeMake(CGFLOAT_MAX, b.size.height)].width) : b.size.width;
    em.frame = label.frame;
    NSTextAlignment al = [label isKindOfClass:UILabel.class] ? ((UILabel *)label).textAlignment : NSTextAlignmentLeft;
    CGFloat mx = al == NSTextAlignmentCenter ? b.size.width / 2 : al == NSTextAlignmentRight ? b.size.width - tw / 2 : tw / 2;
    em.emitterPosition = CGPointMake(mx, b.size.height * 0.35);
    em.emitterSize = CGSizeMake(MAX(4, tw), 1);
    [CATransaction commit];
    NSString *sig = [stops componentsJoinedByString:@","];
    if ([sig isEqualToString:objc_getAssociatedObject(label, kNickEmitterSigKey)]) return;
    objc_setAssociatedObject(label, kNickEmitterSigKey, sig, OBJC_ASSOCIATION_COPY_NONATOMIC);
    NSMutableArray<CAEmitterCell *> *cells = [NSMutableArray array];
    NSUInteger n = MIN(stops.count, (NSUInteger)3);
    for (NSUInteger i = 0; i < n; i++) {
        CAEmitterCell *c = CLDCell(CLDDot(nil, stops[i].unsignedIntValue));
        c.scale = 0.32; c.scaleRange = 0.08;
        c.velocity = 9; c.lifetime = 1.6;
        [cells addObject:c];
    }
    BOOL stars = [objc_getAssociatedObject(label, &kSheenEffect) isEqual:@"stars"];
    for (CAEmitterCell *c in cells) {
        c.birthRate = (stars ? 2.8 : 0.65) / MAX(1, cells.count);
        if (stars) { c.scaleRange = 0.19; c.velocityRange = 8; c.alphaSpeed = -0.55; }
    }
    em.emitterCells = cells;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
