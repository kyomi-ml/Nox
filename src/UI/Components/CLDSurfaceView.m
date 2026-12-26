// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDSurfaceView.h"
#import "CLDTheme.h"

@implementation CLDSurfaceView {
    UIView *_content;
    UIVisualEffectView *_glass;
    CAGradientLayer *_glassFill;
    CAGradientLayer *_rim;
    CAShapeLayer *_rimMask;
    NSInteger _builtFor;
    BOOL _glassHidden;
}
@synthesize contentView = _content;

- (instancetype)initWithRadius:(CGFloat)radius {
    if ((self = [super initWithFrame:CGRectZero])) {
        _radius = radius;
        _builtFor = -1;
        _content = [[UIView alloc] init];
        _content.backgroundColor = UIColor.clearColor;
        _content.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_content];
        [NSLayoutConstraint activateConstraints:@[
            [_content.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_content.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_content.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_content.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        ]];
        [self applyTheme];
    }
    return self;
}

- (void)setRadius:(CGFloat)radius { _radius = radius; [self setNeedsLayout]; [self applyTheme]; }
- (void)setElevated:(BOOL)elevated { _elevated = elevated; [self applyTheme]; }

- (void)setLight:(BOOL)light {
    if (_light == light) return;
    _light = light;
    [self dropGlass];
    [self applyTheme];
}
- (void)setBare:(BOOL)bare { _bare = bare; [self applyTheme]; }

- (void)setGlassVisible:(BOOL)visible {
    if (_glassHidden == !visible) return;
    _glassHidden = !visible;
    _glass.effect = visible ? [CLDTheme glassEffectTint:nil clear:_light interactive:NO] : nil;
}

- (void)dropGlass {
    [_glassFill removeFromSuperlayer]; _glassFill = nil;
    [_glass removeFromSuperview]; _glass = nil;
    [_rim removeFromSuperlayer]; _rim = nil; _rimMask = nil;
}

- (CGFloat)shownRadius {
    if (_bare || CLDTheme.shared.design != CLDDesignGlass) return _radius;
    CGFloat r = _radius;
    CGFloat h = self.bounds.size.height;
    return h > 1 ? MIN(r, h / 2) : r;
}

- (void)applyTheme {
    CLDTheme *t = CLDTheme.shared;
    CLDDesign d = _bare ? CLDDesignMaterial : t.design;
    self.layer.cornerRadius = [self shownRadius];
    self.layer.cornerCurve = kCACornerCurveContinuous;
    if (d != CLDDesignGlass) [self dropGlass];
    if (d == CLDDesignGlass && _light && ![CLDTheme hasNativeGlass]) {
        [_glass removeFromSuperview]; _glass = nil;
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        self.layer.shadowOpacity = 0;
        if (!_glassFill) {
            _glassFill = [CAGradientLayer layer];
            _glassFill.startPoint = CGPointMake(0, 0);
            _glassFill.endPoint = CGPointMake(1, 1);
            [self.layer insertSublayer:_glassFill atIndex:0];
        }
        CGFloat ink = 1;
        [t.textPrimary getWhite:&ink alpha:NULL];
        BOOL lightUI = ink < 0.5;
        _glassFill.colors = lightUI
            ? @[ (id)[UIColor colorWithWhite:1 alpha:0.55].CGColor, (id)[UIColor colorWithWhite:1 alpha:0.55].CGColor ]
            : @[ (id)[UIColor colorWithWhite:1 alpha:0.09].CGColor, (id)[UIColor colorWithWhite:1 alpha:0.09].CGColor ];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        _glassFill.cornerRadius = [self shownRadius];
        _glassFill.cornerCurve = kCACornerCurveContinuous;
        [_rim removeFromSuperlayer]; _rim = nil; _rimMask = nil;

    } else if (d == CLDDesignGlass) {
        [_glassFill removeFromSuperlayer]; _glassFill = nil;
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        if (!_glass) {
            UIVisualEffect *effect = _glassHidden ? nil : [CLDTheme glassEffectTint:nil clear:_light interactive:NO];
            _glass = [[UIVisualEffectView alloc] initWithEffect:effect];
            _glass.userInteractionEnabled = NO;
            _glass.clipsToBounds = NO;
            _glass.layer.cornerCurve = kCACornerCurveContinuous;
            [self insertSubview:_glass atIndex:0];
        }
        [_rim removeFromSuperlayer]; _rim = nil; _rimMask = nil;
        CLDGlassCorners(_glass, [self shownRadius]);
        self.layer.shadowOpacity = _elevated ? 0.22 : 0.0;
        if (_elevated) {
            self.layer.shadowColor = UIColor.blackColor.CGColor;
            self.layer.shadowRadius = 22;
            self.layer.shadowOffset = CGSizeMake(0, 10);
        }
    } else if (d == CLDDesignNothing) {
        self.backgroundColor = t.surface;
        self.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale * 1.5;
        self.layer.borderColor = t.hairline.CGColor;
        self.layer.shadowOpacity = _elevated ? 0.12 : 0.0;
        if (_elevated) {
            self.layer.shadowColor = UIColor.blackColor.CGColor;
            self.layer.shadowRadius = 10;
            self.layer.shadowOffset = CGSizeMake(0, 4);
        }
    } else if (_bare) {
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        self.layer.shadowOpacity = 0;
    } else if (t.hub) {
        self.backgroundColor = UIAccessibilityIsReduceTransparencyEnabled() ? t.surface :
            [t.surface colorWithAlphaComponent:_elevated ? .99 : .95];
        self.layer.borderColor = t.hairline.CGColor;
        self.layer.borderWidth = 1;
        self.layer.shadowOpacity = _elevated ? .24 : 0;
        self.layer.shadowColor = UIColor.blackColor.CGColor;
        self.layer.shadowRadius = 14;
        self.layer.shadowOffset = CGSizeMake(0, 6);
    } else {
        self.backgroundColor = t.surface;
        self.layer.borderWidth = 0;
        self.layer.shadowOpacity = _elevated ? 0.30 : 0.0;
        if (_elevated) {
            self.layer.shadowColor = UIColor.blackColor.CGColor;
            self.layer.shadowRadius = 16;
            self.layer.shadowOffset = CGSizeMake(0, 8);
        }
    }
    _builtFor = d;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (_builtFor != (_bare ? CLDDesignMaterial : CLDTheme.shared.design)) [self applyTheme];
    CGFloat R = [self shownRadius];
    if (fabs(self.layer.cornerRadius - R) > 0.1) { self.layer.cornerRadius = R; CLDGlassCorners(_glass, R); _glassFill.cornerRadius = R; }
    if (self.layer.shadowOpacity > 0)
        self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:R].CGPath;
    if (_glassFill) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _glassFill.frame = self.bounds;
        _rim.frame = self.bounds;
        _rimMask.frame = self.bounds;
        _rimMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.6, 0.6) cornerRadius:MAX(0, R - 0.6)].CGPath;
        [CATransaction commit];
    }
    if (_glass) {
        if (!CGRectEqualToRect(_glass.frame, self.bounds)) _glass.frame = self.bounds;
        if (self.subviews.firstObject != _glass) [self sendSubviewToBack:_glass];
    }
    if (self.subviews.lastObject != _content) [self bringSubviewToFront:_content];
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
