// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

CALayer *CLDDustBurst(UIView *host, UIView *ghost, double speed) {
    if (!host || !ghost || ghost.bounds.size.width < 1 || ghost.bounds.size.height < 1) return nil;
    CGSize sz = ghost.bounds.size;
    const CGFloat scale = 2.0;
    size_t pw = (size_t)ceil(sz.width * scale), ph = (size_t)ceil(sz.height * scale);
    if (pw > 1800 || ph > 800 || pw * ph > 900 * 220) return nil;
    uint8_t *px = calloc(pw * ph, 4);
    if (!px) return nil;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(px, pw, ph, 8, pw * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) { free(px); return nil; }
    CGContextTranslateCTM(ctx, 0, ph);
    CGContextScaleCTM(ctx, scale, -scale);
    UIGraphicsPushContext(ctx);
    [ghost.layer renderInContext:ctx];
    UIGraphicsPopContext();

    const CGFloat cell = 1.7;
    size_t step = (size_t)MAX(1.0, round(cell * scale));
    typedef struct { CGFloat x, y; uint8_t r, g, b, a; } Speck;
    size_t cap = (pw / step + 1) * (ph / step + 1);
    Speck *sp = malloc(cap * sizeof(Speck));
    size_t n = 0;
    for (size_t y = step / 2; y < ph && sp; y += step)
        for (size_t x = step / 2; x < pw; x += step) {
            uint8_t *p = px + (y * pw + x) * 4;
            if (p[3] < 90) continue;
            CGFloat a = p[3] / 255.0;
            sp[n++] = (Speck){ x / scale, y / scale, (uint8_t)MIN(255, p[0] / a), (uint8_t)MIN(255, p[1] / a), (uint8_t)MIN(255, p[2] / a), p[3] };
        }
    CGContextRelease(ctx);
    free(px);
    if (!sp || !n) { free(sp); return nil; }

    CGRect frame = [ghost.superview convertRect:ghost.frame toView:host];
    CALayer *box = [CALayer layer];
    box.frame = frame;
    box.masksToBounds = NO;
    [host.layer addSublayer:box];
    const size_t count = MIN(n, 160);
    double dur = 0.72 / MAX(0.25, speed), sweep = MIN(0.32, 0.05 + sz.width / 900.0) / MAX(0.25, speed);
    CFTimeInterval t0 = [box convertTime:CACurrentMediaTime() fromLayer:nil];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    double longest = 0;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    for (size_t i = 0; i < count; i++) {
        size_t first = i * n / count, end = (i + 1) * n / count;
        Speck s = sp[first + arc4random_uniform((uint32_t)(end - first))];
        CGFloat r = s.r / 255.0, g = s.g / 255.0, b = s.b / 255.0;
        if (arc4random_uniform(4) == 0) {
            r = 0.42 * r + 0.58 * (71.0 / 255.0);
            g = 0.42 * g + 0.58 * (167.0 / 255.0);
            b = 0.42 * b + 0.58 * (106.0 / 255.0);
        }
        CALayer *d = [CALayer layer];
        CGFloat side = cell * (0.7 + arc4random_uniform(50) / 100.0);
        d.bounds = CGRectMake(0, 0, side, side);
        d.cornerRadius = side / 2;
        d.position = CGPointMake(s.x, s.y);
        d.backgroundColor = [UIColor colorWithRed:r green:g blue:b alpha:1].CGColor;
        d.opacity = 0;
        double u = s.x / MAX(1.0, sz.width);
        double begin = u * sweep + arc4random_uniform(60) / 1000.0;
        double life = dur * (0.65 + arc4random_uniform(45) / 100.0);
        CGFloat dx = 10 + arc4random_uniform(34) + u * 10, dy = -14.0 + arc4random_uniform(22);
        CABasicAnimation *move = [CABasicAnimation animationWithKeyPath:@"position"];
        move.duration = life;
        move.fromValue = [NSValue valueWithCGPoint:d.position];
        move.toValue = [NSValue valueWithCGPoint:CGPointMake(s.x + dx, s.y + dy)];
        move.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.2 :0.6 :0.35 :1.0];
        CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
        fade.duration = life;
        fade.values = @[@1, @0.9, @0];
        fade.keyTimes = @[@0, @0.35, @1];
        CABasicAnimation *shrink = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
        shrink.duration = life;
        shrink.fromValue = @1;
        shrink.toValue = @0.35;
        CAAnimationGroup *grp = [CAAnimationGroup animation];
        grp.animations = @[move, fade, shrink];
        grp.beginTime = t0 + begin;
        grp.duration = life;
        grp.fillMode = kCAFillModeBoth;
        grp.removedOnCompletion = NO;
        [d addAnimation:grp forKey:@"cld.dust"];
        [box addSublayer:d];
        longest = MAX(longest, begin + life);
    }
    [CATransaction commit];
    free(sp);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((longest + 0.05) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [box removeFromSuperlayer];
    });
    return box;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
