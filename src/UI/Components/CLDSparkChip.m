// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDSparkChip.h"
#import "CLDTheme.h"
#import "CLDShapes.h"

@implementation CLDSparkChip {
    CAShapeLayer *_mask;
    CAShapeLayer *_ring;
    UIImageView *_glyph;
}
@synthesize glyph = _glyph;

- (instancetype)initWithSymbol:(NSString *)symbol soft:(BOOL)soft {
    if ((self = [super initWithFrame:CGRectZero])) {
        _soft = soft;
        _mask = [CAShapeLayer layer];
        _mask.name = @"cld.chipMask";
        self.layer.mask = _mask;
        _ring = [CAShapeLayer layer];
        _ring.fillColor = UIColor.clearColor.CGColor;
        _ring.name = @"cld.chipRing";
        [self.layer addSublayer:_ring];
        _glyph = [[UIImageView alloc] init];
        _glyph.contentMode = UIViewContentModeScaleAspectFit;
        UIImage *symImg = [UIImage systemImageNamed:symbol ?: @"circle"];
        if (!symImg) symImg = [UIImage systemImageNamed:@"circle"];
        _glyph.image = [symImg imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        [self addSubview:_glyph];
        [self applyTheme];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applyTheme) name:@"CLDSettingsDidChangeNotification" object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applyTheme) name:@"CLDAdaptiveDidChangeNotification" object:nil];
    }
    return self;
}

- (void)setSoft:(BOOL)soft { _soft = soft; [self applyTheme]; }
- (void)setShapeKind:(NSInteger)k { _shapeKind = k; [self setNeedsLayout]; }

- (void)applyTheme {
    CLDTheme *t = CLDTheme.shared;
    if (t.hub) {
        self.backgroundColor = _soft ? UIColor.clearColor : [t.accentBright colorWithAlphaComponent:.13];
        _glyph.tintColor = t.accentBright;
        _ring.lineWidth = 0;
        [self setNeedsLayout];
        return;
    }
    switch (t.design) {
        case CLDDesignGlass:
            self.backgroundColor = [t.accentBright colorWithAlphaComponent:_soft ? 0.22 : 0.42];
            _glyph.tintColor = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight) ? t.textPrimary : UIColor.whiteColor;
            _ring.strokeColor = [UIColor colorWithWhite:1 alpha:0.35].CGColor;
            _ring.lineWidth = 1;
            break;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        case CLDDesignNothing:
            self.backgroundColor = _soft ? UIColor.clearColor : [t.textPrimary colorWithAlphaComponent:0.06];
            _glyph.tintColor = t.textPrimary;
            _ring.strokeColor = t.hairline.CGColor;
            _ring.lineWidth = 1.2;
            break;
        default: {
            CGFloat r = 0, g = 0, b = 0;
            [t.accentBright getRed:&r green:&g blue:&b alpha:NULL];
            CGFloat lum = 0.299 * r + 0.587 * g + 0.114 * b;
            if (lum < 0.25) {
                self.backgroundColor = [t.textPrimary colorWithAlphaComponent:_soft ? 0.12 : 0.22];
                _glyph.tintColor = t.textPrimary;
            } else {
                self.backgroundColor = _soft ? [t.accentBright colorWithAlphaComponent:0.32] : t.accentBright;
                _glyph.tintColor     = _soft ? t.textPrimary : t.accentPillFg;
            }
            _ring.lineWidth = 0;
            _ring.strokeColor = UIColor.clearColor.CGColor;
            break;
        }
    }
    [self setNeedsLayout];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window) [self applyTheme];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CLDDesign d = CLDTheme.shared.design;
    UIBezierPath *shape = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.bounds, 2, 2)];
    if (CLDTheme.shared.hub) {
        shape = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 1, 1)
                                          cornerRadius:self.bounds.size.width * .26];
    } else if (d == CLDDesignMaterial) {
        static const NSInteger lobes[] = { 8, 9, 4, 8, 6, 12 };
        static const CGFloat amps[] = { 0.09, 0.06, 0.11, 0.08, 0.09, 0.045 };
        NSInteger k = _shapeKind >= 0 && _shapeKind <= 5 ? _shapeKind : 0;
        CGRect r = CGRectInset(self.bounds, 1.5, 1.5);
        shape = k == 0 ? [CLDShapes chipSparkInRect:r] : [CLDShapes sparkPathInRect:r lobes:lobes[k] amplitude:amps[k]];
    }
    _mask.frame = self.bounds;
    _mask.path = shape.CGPath;
    _ring.frame = self.bounds;
    _ring.path = d == CLDDesignMaterial ? nil : [UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.bounds, 2.6, 2.6)].CGPath;
    CGFloat g = self.bounds.size.width * (d == CLDDesignNothing ? 0.44 : d == CLDDesignMaterial ? 0.42 : 0.5);
    if (CLDTheme.shared.hub) g = self.bounds.size.width * (_soft ? .75 : .56);
    _glyph.frame = CGRectMake((self.bounds.size.width - g) / 2, (self.bounds.size.height - g) / 2, g, g);
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
