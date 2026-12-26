// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDProfileBannerPreview.h"
#import "CLDProfileBannerModel.h"
#import "CLDLoc.h"
#import "CLDRegistry.h"
#import "CLDRowView.h"
#import "CLDTheme.h"
#import <QuartzCore/QuartzCore.h>

// CLDProfileLook only returns a loaded poster from the signed-in user's own header.
UIImage *CLDProfilePreviewImageForUID(NSString *uid, BOOL cover);

@interface CLDSettingsViewController (CLDBannerRowBuilders)
- (CLDRowView *)groupRow:(NSString *)name;
- (CLDRowView *)choiceRow:(NSString *)symbol title:(NSString *)title key:(NSString *)key labels:(NSArray<NSString *> *)labels;
@end

static CLDBannerLook CLDReadBannerLook(void) {
    CLDSettings *settings = CLDSettings.shared;
    return CLDBannerLookMake([settings integerForKey:@"profile.bannerFit"],
                             [settings integerForKey:@"profile.bannerShade"]);
}

// Deliberately taller than the viewport, so both fitting modes are recognizable.
static UIImage *CLDBannerSample(void) {
    static UIImage *sample;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = 2;
        format.opaque = YES;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(360, 240) format:format];
        sample = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
            CGContextRef c = context.CGContext;
            CGColorSpaceRef space = CGColorSpaceCreateDeviceGray();
            CGFloat stops[] = {0.06, 1, 0.30, 1, 0.86, 1};
            CGGradientRef sky = CGGradientCreateWithColorComponents(space, stops, NULL, 3);
            CGContextDrawLinearGradient(c, sky, CGPointZero, CGPointMake(0, 170), kCGGradientDrawsAfterEndLocation);
            CGGradientRelease(sky);
            CGColorSpaceRelease(space);
            CGContextSetGrayFillColor(c, 1, 0.93);
            CGContextFillEllipseInRect(c, CGRectMake(233, 50, 55, 55));
            const CGPoint peaks[][5] = {
                {{0,135},{90,102},{165,129},{277,90},{360,121}},
                {{0,90},{106,125},{180,165},{274,131},{360,152}},
                {{0,150},{89,175},{188,160},{297,134},{360,96}}
            };
            const CGFloat luminance[] = {0.58, 0.39, 0.23};
            for (int i = 0; i < 3; i++) {
                CGContextSetGrayFillColor(c, luminance[i], 1);
                CGContextBeginPath(c);
                CGContextAddLines(c, peaks[i], 5);
                CGContextAddLineToPoint(c, 360, 240);
                CGContextAddLineToPoint(c, 0, 240);
                CGContextClosePath(c);
                CGContextFillPath(c);
            }
        }];
    });
    return sample;
}

@interface CLDBannerFrame : UIImageView
- (void)applyLook:(CLDBannerLook)look;
@end

@implementation CLDBannerFrame {
    CAGradientLayer *_fade;
    CLDBannerShade _shade;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.clipsToBounds = YES;
        _fade = [CAGradientLayer layer];
        _fade.locations = @[@0, @0.24, @0.76, @1];
        [self.layer addSublayer:_fade];
    }
    return self;
}
- (void)applyLook:(CLDBannerLook)look {
    self.contentMode = look.fit ? UIViewContentModeScaleAspectFit : UIViewContentModeScaleAspectFill;
    UIColor *ground = CLDTheme.shared.bg;
    self.backgroundColor = ground;
    _shade = CLDBannerShadeForLook(look);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _fade.colors = @[(__bridge id)[ground colorWithAlphaComponent:0].CGColor,
                     (__bridge id)[ground colorWithAlphaComponent:_shade.firstAlpha].CGColor,
                     (__bridge id)[ground colorWithAlphaComponent:_shade.secondAlpha].CGColor,
                     (__bridge id)ground.CGColor];
    [CATransaction commit];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = CGRectGetHeight(self.bounds);
    CGFloat fade = MIN(h * _shade.extent, _shade.heightLimit);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _fade.frame = CGRectMake(0, h - fade, CGRectGetWidth(self.bounds), fade);
    [CATransaction commit];
}
@end

@interface CLDBannerComparisonView : UIView <UIGestureRecognizerDelegate>
@end

@implementation CLDBannerComparisonView {
    CLDBannerComparison _comparison;
    UIView *_viewport, *_clip, *_divider;
    CLDBannerFrame *_before, *_after;
    UIImageView *_handle;
    UISegmentedControl *_modes;
    UILabel *_hint;
    BOOL _started;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _viewport = [UIView new];
        _viewport.layer.cornerRadius = 16;
        _viewport.layer.cornerCurve = kCACornerCurveContinuous;
        _viewport.clipsToBounds = YES;
        _viewport.layer.borderWidth = 0.5;
        _viewport.isAccessibilityElement = YES;
        [self addSubview:_viewport];
        _after = [[CLDBannerFrame alloc] initWithFrame:CGRectZero];
        [_viewport addSubview:_after];
        _clip = [UIView new];
        _clip.clipsToBounds = YES;
        [_viewport addSubview:_clip];
        _before = [[CLDBannerFrame alloc] initWithFrame:CGRectZero];
        [_clip addSubview:_before];
        _divider = [UIView new];
        _divider.backgroundColor = UIColor.whiteColor;
        [_viewport addSubview:_divider];
        _handle = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.left.and.right"]];
        _handle.contentMode = UIViewContentModeCenter;
        _handle.tintColor = UIColor.blackColor;
        _handle.backgroundColor = UIColor.whiteColor;
        _handle.layer.cornerRadius = 16;
        [_viewport addSubview:_handle];
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(drag:)];
        pan.delegate = self;
        pan.maximumNumberOfTouches = 1;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        [_viewport addGestureRecognizer:pan];
        _hint = [UILabel new];
        _hint.textAlignment = NSTextAlignmentCenter;
        _hint.numberOfLines = 2;
        _hint.adjustsFontSizeToFitWidth = YES;
        _hint.minimumScaleFactor = 0.82;
        _hint.font = [CLDTheme.shared bodyFontOfSize:13 weight:UIFontWeightMedium];
        _hint.text = CLDLocalized(@"Change fit or shading to compare", @"Измени кадрирование или затемнение для сравнения",
                                 @"表示範囲や暗さを変えて比較できます");
        [self addSubview:_hint];
        _modes = [[UISegmentedControl alloc] initWithItems:@[
            CLDLocalized(@"Before", @"До", @"変更前"), CLDLocalized(@"Compare", @"Сравнить", @"比較"),
            CLDLocalized(@"After", @"После", @"変更後")]];
        _modes.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
        [_modes addTarget:self action:@selector(pickMode:) forControlEvents:UIControlEventValueChanged];
        [self addSubview:_modes];
    }
    return self;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center removeObserver:self];
    if (!self.window) {
        [self clearPoster:nil];
        return;
    }
    if (!_started) {
        _comparison = CLDBannerComparisonStart(CLDReadBannerLook());
        _started = YES;
    }
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIApplicationDidBecomeActiveNotification,
                                      UIApplicationProtectedDataDidBecomeAvailable]) {
        [center addObserver:self selector:@selector(refresh:) name:name object:nil];
    }
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationProtectedDataWillBecomeUnavailable]) {
        [center addObserver:self selector:@selector(clearPoster:) name:name object:nil];
    }
    [self refresh:nil];
}

- (void)clearPoster:(__unused NSNotification *)note {
    _before.image = _after.image = nil;
}

- (void)refresh:(__unused NSNotification *)note {
    if (!NSThread.isMainThread) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf refresh:nil]; });
        return;
    }
    if (!self.window) return;
    UIApplication *app = UIApplication.sharedApplication;
    UIImage *poster = nil;
    if (app.applicationState == UIApplicationStateActive && app.protectedDataAvailable) {
        NSString *uid = CLDCurrentTikTokUID();
        if (uid.length) poster = CLDProfilePreviewImageForUID(uid, YES);
    }
    if (poster.images.count) poster = poster.images.firstObject;
    _before.image = _after.image = poster ?: CLDBannerSample();
    _viewport.accessibilityLabel = poster ? CLDLocalized(@"Your banner", @"Твой баннер", @"自分のバナー")
                                          : CLDLocalized(@"Sample banner", @"Пример баннера", @"サンプルバナー");
    CLDBannerCompare(&_comparison, CLDReadBannerLook());
    [_before applyLook:_comparison.original];
    [_after applyLook:_comparison.current];
    CLDTheme *theme = CLDTheme.shared;
    _viewport.layer.borderColor = theme.hairline.CGColor;
    _hint.textColor = theme.textMuted;
    _modes.backgroundColor = theme.surface2;
    _modes.selectedSegmentTintColor = theme.accentBright;
    [_modes setTitleTextAttributes:@{NSForegroundColorAttributeName:theme.textPrimary} forState:UIControlStateNormal];
    [_modes setTitleTextAttributes:@{NSForegroundColorAttributeName:[CLDTheme foregroundForFill:theme.accentBright]}
                          forState:UIControlStateSelected];
    [self reveal:_comparison.originalFraction];
}

- (void)reveal:(CGFloat)fraction {
    CLDBannerReveal(&_comparison, fraction);
    BOOL changed = CLDBannerChanged(_comparison);
    NSInteger selected = _comparison.originalFraction == 0 ? 2 : _comparison.originalFraction == 1 ? 0 : 1;
    _hint.hidden = changed;
    _modes.hidden = !changed;
    _divider.hidden = _handle.hidden = selected != 1;
    _clip.hidden = selected == 2;
    if (_modes.selectedSegmentIndex != selected) _modes.selectedSegmentIndex = selected;
    _viewport.accessibilityValue = changed ? [_modes titleForSegmentAtIndex:selected] : nil;
    [self setNeedsLayout];
}

- (void)pickMode:(UISegmentedControl *)sender {
    [self reveal:sender.selectedSegmentIndex == 0 ? 1 : sender.selectedSegmentIndex == 1 ? 0.5 : 0];
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer {
    if (!CLDBannerChanged(_comparison) || ![recognizer isKindOfClass:UIPanGestureRecognizer.class]) return NO;
    CGPoint v = [(UIPanGestureRecognizer *)recognizer velocityInView:_viewport];
    return fabs(v.x) > fabs(v.y);
}

- (void)drag:(UIPanGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan && gesture.state != UIGestureRecognizerStateChanged) return;
    CGFloat width = CGRectGetWidth(_viewport.bounds);
    if (width > 0) [self reveal:[gesture locationInView:_viewport].x / width];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds), h = MAX(0, CGRectGetHeight(self.bounds) - 52);
    _viewport.frame = CGRectMake(0, 0, w, h);
    _hint.frame = _modes.frame = CGRectMake(0, h + 8, w, 44);
    _after.frame = _before.frame = _viewport.bounds;
    CGFloat x = round(w * _comparison.originalFraction);
    _clip.frame = CGRectMake(0, 0, x, h);
    _divider.frame = CGRectMake(x - 0.5, 0, 1, h);
    _handle.frame = CGRectMake(MAX(0, MIN(w - 32, x - 16)), round(h / 2) - 16, 32, 32);
}
@end

@implementation CLDSettingsViewController (CLDProfileBannerPreview)
- (NSArray<CLDRowView *> *)profileBannerRows {
    CLDRowView *preview = [[CLDRowView alloc] initWithSymbol:nil title:nil subtitle:nil trailing:CLDTrailingNone];
    preview.isAccessibilityElement = NO;
    preview.below = [[CLDBannerComparisonView alloc] initWithFrame:CGRectMake(0, 0, 300, 184)];
    return @[
        [self groupRow:CLDLocalized(@"Profile banner", @"Баннер профиля", @"プロフィールバナー")],
        preview,
        [self choiceRow:@"rectangle.expand.vertical" title:CLDLocalized(@"Banner fit", @"Кадрирование баннера", @"バナーの表示範囲")
                    key:@"profile.bannerFit" labels:@[
            CLDLocalized(@"Fill header", @"Заполнить шапку", @"全体を埋める"),
            CLDLocalized(@"Show full image", @"Показать целиком", @"全体を表示")]],
        [self choiceRow:@"circle.lefthalf.filled" title:CLDLocalized(@"Banner shading", @"Затемнение баннера", @"バナーの暗さ")
                    key:@"profile.bannerShade" labels:@[
            CLDLocalized(@"Balanced", @"Среднее", @"標準"),
            CLDLocalized(@"Light", @"Лёгкое", @"弱"),
            CLDLocalized(@"Deep", @"Глубокое", @"強")]],
        [self choiceRow:@"play.rectangle" title:CLDLocalized(@"Video banner preview", @"Предпросмотр видеобаннера", @"動画バナーのプレビュー")
                    key:@"video.profileBanner.motion" labels:@[
            CLDLocalized(@"Adaptive", @"Авто", @"自動"),
            CLDLocalized(@"Animate", @"Анимация", @"アニメーション"),
            CLDLocalized(@"Still", @"Статичный", @"静止画")]],
    ];
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
