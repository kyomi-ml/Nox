// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDMorphLoader.h"
#import "CLDTheme.h"
#import <math.h>

static CGPoint CLDLoaderPoint(CGPoint center, CGFloat radius, CGFloat angle) {
    return CGPointMake(center.x + radius * cos(angle), center.y + radius * sin(angle));
}

static UIBezierPath *CLDLoaderSumiPetals(CGPoint center, CGFloat radius) {
    UIBezierPath *path = [UIBezierPath bezierPath];
    CGFloat petalAngle = M_PI / 7.0;
    for (NSUInteger i = 0; i < 5; i++) {
        CGFloat heading = -M_PI_2 + i * (2 * M_PI / 5.0);
        CGPoint base = CLDLoaderPoint(center, radius * 0.17, heading);
        CGPoint tip = CLDLoaderPoint(center, radius * 0.82, heading);
        [path moveToPoint:base];
        [path addQuadCurveToPoint:tip controlPoint:CLDLoaderPoint(center, radius * 0.91, heading - petalAngle)];
        [path addQuadCurveToPoint:base controlPoint:CLDLoaderPoint(center, radius * 0.91, heading + petalAngle)];
        [path closePath];
    }
    return path;
}

@implementation CLDMorphLoader {
    CALayer *_rotor;
    CAShapeLayer *_guide, *_mark, *_pips;
    CGFloat _diameter;
    CGSize _drawnSize;
    BOOL _active;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.isAccessibilityElement = NO;
        self.accessibilityElementsHidden = YES;
        self.backgroundColor = UIColor.clearColor;
        _guide = [CAShapeLayer layer];
        _guide.name = @"cld.loaderGuide";
        _guide.fillColor = UIColor.clearColor.CGColor;
        _guide.lineCap = kCALineCapRound;
        _rotor = [CALayer layer];
        _mark = [CAShapeLayer layer];
        _mark.name = @"cld.loaderMark";
        _mark.fillColor = UIColor.clearColor.CGColor;
        _mark.lineCap = kCALineCapRound;
        _mark.lineJoin = kCALineJoinRound;
        _pips = [CAShapeLayer layer];
        _pips.name = @"cld.loaderPips";
        [self.layer addSublayer:_guide];
        [self.layer addSublayer:_rotor];
        [_rotor addSublayer:_mark];
        [_rotor addSublayer:_pips];
    }
    return self;
}

- (BOOL)isRenderable { return _diameter >= 12; }

- (void)setStyle:(CLDMorphLoaderStyle)style {
    CLDMorphLoaderStyle value = style == CLDMorphLoaderJade ? CLDMorphLoaderJade : CLDMorphLoaderSumi;
    if (_style == value) return;
    _style = value;
    _drawnSize = CGSizeZero;
    [_rotor removeAnimationForKey:@"kyotok.loader.rotation"];
    [self setNeedsLayout];
}

- (void)setReduceMotion:(BOOL)reduceMotion {
    if (_reduceMotion == reduceMotion) return;
    _reduceMotion = reduceMotion;
    [self syncAnimation];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    if (!CGSizeEqualToSize(_drawnSize, size)) {
        _drawnSize = size;
        [self rebuildArtwork];
    }
    [self refreshColor];
    [self syncAnimation];
}

- (void)rebuildArtwork {
    CGSize size = self.bounds.size;
    _diameter = MIN(MIN(size.width, size.height), 44);
    CGFloat radius = MAX(0, _diameter * 0.5 - MAX(1.0, _diameter * 0.045));
    CGPoint center = CGPointMake(size.width * 0.5, size.height * 0.5);
    CGRect local = (CGRect){CGPointZero, size};
    UIBezierPath *rim = [UIBezierPath bezierPathWithArcCenter:center radius:radius startAngle:0 endAngle:2 * M_PI clockwise:YES];
    UIBezierPath *pips = [UIBezierPath bezierPath];
    CGFloat dot = MAX(1.1, radius * 0.125);
    UIBezierPath *mark;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (_style == CLDMorphLoaderJade) {
        mark = [UIBezierPath bezierPathWithArcCenter:center radius:radius * 0.82 startAngle:-M_PI_2 endAngle:M_PI_2 * 1.18 clockwise:YES];
        CGPoint first = CLDLoaderPoint(center, radius * 0.82, -M_PI_2);
        CGPoint second = CLDLoaderPoint(center, radius * 0.82, M_PI * 1.17);
        [pips appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(first.x - dot, first.y - dot, 2 * dot, 2 * dot)]];
        [pips appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(second.x - dot * 0.68, second.y - dot * 0.68, dot * 1.36, dot * 1.36)]];
    } else {
        mark = CLDLoaderSumiPetals(center, radius);
        [pips appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(center.x - dot * 0.75, center.y - dot * 0.75, dot * 1.5, dot * 1.5)]];
    }

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _guide.frame = _rotor.frame = local;
    _mark.frame = _pips.frame = local;
    _guide.lineWidth = MAX(0.7, radius * 0.055);
    _guide.path = rim.CGPath;
    _mark.lineWidth = MAX(0.95, radius * 0.105);
    _mark.path = mark.CGPath;
    _pips.path = pips.CGPath;
    [CATransaction commit];
}

- (BOOL)darkBackdrop {
    for (UIView *view = self.superview; view; view = view.superview) {
        UIColor *candidate = [view.backgroundColor resolvedColorWithTraitCollection:self.traitCollection];
        CGFloat r, g, b, alpha;
        if ([candidate getRed:&r green:&g blue:&b alpha:&alpha] && alpha >= 0.5)
            return (0.2126 * r + 0.7152 * g + 0.0722 * b) < 0.50;
    }
    return self.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
}

- (void)refreshColor {
    BOOL dark = self.darkBackdrop;
    UIColor *rim, *stroke, *pips;
    if (_style == CLDMorphLoaderJade) {
        rim = [CLDTheme colorFromHex:dark ? 0x47A76A : 0x246840];
        stroke = [CLDTheme colorFromHex:dark ? 0x89D9A4 : 0x25633D];
        pips = [CLDTheme colorFromHex:dark ? 0xBDF1CC : 0x174C2B];
    } else {
        CLDTheme *theme = CLDTheme.shared;
        CGFloat hue = 0, saturation = 0, brightness = 0;
        [theme.accentBright getHue:&hue saturation:&saturation brightness:&brightness alpha:NULL];
        rim = dark ? theme.accentBright : [UIColor colorWithHue:hue saturation:saturation brightness:MIN(brightness, 0.45) alpha:1];
        stroke = [UIColor colorWithHue:hue saturation:dark ? saturation * 0.72 : saturation
                            brightness:dark ? MAX(brightness, 0.8) : MIN(brightness, 0.40) alpha:1];
        pips = [UIColor colorWithHue:hue saturation:dark ? saturation * 0.48 : saturation
                          brightness:dark ? 0.96 : MIN(brightness, 0.32) alpha:1];
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _guide.strokeColor = [rim colorWithAlphaComponent:dark ? 0.5 : 0.52].CGColor;
    _mark.strokeColor = stroke.CGColor;
    _pips.fillColor = pips.CGColor;
    [CATransaction commit];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self syncAnimation];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self refreshColor];
}

- (void)syncAnimation {
    NSString *key = @"kyotok.loader.rotation";
    BOOL reduced = self.reduceMotion || UIAccessibilityIsReduceMotionEnabled();
    if (!_active || !self.window || !self.renderable || reduced) {
        [_rotor removeAnimationForKey:key];
        return;
    }
    if ([_rotor animationForKey:key]) return;
    CABasicAnimation *rotation = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    rotation.fromValue = @0;
    rotation.toValue = @(2.0 * M_PI);
    rotation.duration = _style == CLDMorphLoaderJade ? 1.6 : 3.2;
    rotation.repeatCount = HUGE_VALF;
    rotation.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
    [_rotor addAnimation:rotation forKey:key];
}

- (void)startAnimating {
    _active = YES;
    [self syncAnimation];
}

- (void)stopAnimating {
    _active = NO;
    [self syncAnimation];
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
