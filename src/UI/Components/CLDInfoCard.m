// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDInfoCard.h"
#import "CLDTheme.h"
#import "CLDLoc.h"

@interface CLDInfoCardView : UIView
@end
@implementation CLDInfoCardView {
    UIView *_dim;
    UIScrollView *_card;
    UIImageView *_picture;
    UILabel *_title, *_body, *_details;
    UIButton *_ok;
    BOOL _closing;
}
- (instancetype)initWithFrame:(CGRect)f icon:(UIImage *)icon tint:(UIColor *)tint title:(NSString *)title body:(NSString *)body details:(NSArray<NSString *> *)details {
    if ((self = [super initWithFrame:f])) {
        CLDTheme *t = CLDTheme.shared;
        self.accessibilityViewIsModal = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _dim = [[UIView alloc] initWithFrame:self.bounds];
        _dim.autoresizingMask = self.autoresizingMask;
        _dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.6];
        [_dim addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismiss)]];
        [self addSubview:_dim];
        _card = [UIScrollView new];
        _card.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        _card.backgroundColor = t.surface;
        _card.layer.cornerRadius = t.hub ? 19 : 28;
        _card.layer.borderWidth = 1;
        _card.layer.borderColor = t.hairline.CGColor;
        _card.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_card];
        _title = [UILabel new];
        _title.text = title;
        _title.font = [t displayFontOfSize:24 weight:t.hub ? UIFontWeightBold : UIFontWeightRegular];
        _title.textColor = t.textPrimary;
        _title.numberOfLines = 2;
        _body = [UILabel new];
        _body.text = body;
        _body.font = [t bodyFontOfSize:14 weight:UIFontWeightRegular];
        _body.textColor = t.textMuted;
        _body.numberOfLines = 0;
        _details = [UILabel new];
        _details.text = [details componentsJoinedByString:@"\n"];
        _details.font = [t bodyFontOfSize:13 weight:UIFontWeightRegular];
        _details.textColor = t.textMuted;
        _details.numberOfLines = 0;
        _picture = [[UIImageView alloc] initWithImage:icon];
        _picture.contentMode = UIViewContentModeScaleAspectFit;
        _picture.tintColor = tint ?: t.accentBright;
        _picture.hidden = icon == nil;
        _ok = [UIButton buttonWithType:UIButtonTypeSystem];
        [_ok setTitle:CLDL(@"Понятно") forState:UIControlStateNormal];
        _ok.titleLabel.font = [t bodyFontOfSize:14 weight:UIFontWeightMedium];
        [_ok setTitleColor:t.controlOnFg forState:UIControlStateNormal];
        _ok.backgroundColor = t.controlOn;
        _ok.layer.cornerCurve = kCACornerCurveContinuous;
        [_ok addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
        for (UIView *v in @[_title, _body, _details, _picture, _ok]) [_card addSubview:v];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = MIN(320, self.bounds.size.width * 0.86), pad = 24, inner = W - pad * 2, y = pad;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    CGFloat th = ceil([_title sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
    _title.frame = CGRectMake(pad, y, inner, th);
    y += th + 8;
    if (_body.text.length) {
        CGFloat h = ceil([_body sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
        _body.frame = CGRectMake(pad, y, inner, h); y += h + 6;
    }
    if (_details.text.length) {
        CGFloat h = ceil([_details sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
        _details.frame = CGRectMake(pad, y, inner, h); y += h + 6;
    }
    if (!_picture.hidden) {
        y += 10;
        _picture.frame = CGRectMake((W - 96) / 2, y, 96, 96);
        y += 96;
    }
    y += 16;
    _ok.frame = CGRectMake(pad, y, inner, 44);
    _ok.layer.cornerRadius = CLDTheme.shared.hub ? 11 : 22;
    y += 44 + 20;
    UIEdgeInsets sa = self.safeAreaInsets;
    CGFloat H = self.bounds.size.height - sa.top - sa.bottom;
    _card.bounds = CGRectMake(0, _card.contentOffset.y, W, MIN(y, H - 24));
    _card.contentSize = CGSizeMake(W, y);
    _card.center = CGPointMake(self.bounds.size.width / 2, sa.top + H / 2);
}
- (void)present {
    [self layoutIfNeeded];
    _dim.alpha = 0;
    _card.alpha = 0;
    if (!CLDTheme.shared.reduceMotion) _card.transform = CGAffineTransformMakeScale(0.92, 0.92);
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self->_dim.alpha = 1;
        self->_card.alpha = 1;
    } completion:nil];
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.82 initialSpringVelocity:0.3
                        options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_card.transform = CGAffineTransformIdentity;
    } completion:nil];
}
- (void)dismiss {
    if (_closing) return;
    _closing = YES;
    self.userInteractionEnabled = NO;
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState animations:^{
        self->_dim.alpha = 0;
        self->_card.alpha = 0;
        if (!CLDTheme.shared.reduceMotion) self->_card.transform = CGAffineTransformMakeScale(0.95, 0.95);
    } completion:^(__unused BOOL f) { [self removeFromSuperview]; }];
}
@end

@implementation CLDInfoCard
+ (void)showWithIcon:(UIImage *)icon tint:(UIColor *)tint title:(NSString *)title body:(NSString *)body details:(NSArray<NSString *> *)details {
    UIWindow *win = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class] || s.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) if (w.isKeyWindow) win = w;
    }
    if (!win) return;
    CLDInfoCardView *v = [[CLDInfoCardView alloc] initWithFrame:win.bounds icon:icon tint:tint title:title body:body details:details];
    [win addSubview:v];
    [v present];
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
