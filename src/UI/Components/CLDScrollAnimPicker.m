// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import "CLDTheme.h"
#import "CLDAccentBackdrop.h"
#import "CLDLoc.h"
#import "CLDSettings.h"

BOOL CLDScrollAnimEffect(NSInteger mode, CGFloat fraction, CGFloat height,
                         CATransform3D *transform, CGFloat *depth, CGFloat *shade, CGFloat *jade);
CAGradientLayer *CLDScrollAnimJadeLayer(void);

NSString *CLDScrollAnimName(NSInteger mode) {
    switch (mode) {
        case 1: return CLDLocalized(@"Stack", @"Стопка", @"重なり");
        case 2: return CLDLocalized(@"Cube", @"Куб", @"キューブ");
        case 3: return CLDLocalized(@"Jade slide", @"Нефритовый сдвиг", @"翡翠のスライド");
        default: return CLDLocalized(@"Standard", @"Обычная", @"標準");
    }
}

static NSString *CLDScrollAnimHint(NSInteger mode) {
    switch (mode) {
        case 1: return CLDLocalized(@"The current video recedes beneath the next one.", @"Текущий ролик уходит под следующий.", @"今の動画が次の動画の下に重なります。");
        case 2: return CLDLocalized(@"Videos turn like the faces of a cube.", @"Ролики поворачиваются как грани куба.", @"動画がキューブの面のように回転します。");
        case 3: return CLDLocalized(@"A short slide with a soft jade edge.", @"Короткий сдвиг с мягкой нефритовой подсветкой.", @"短いスライドに翡翠色の光が添わります。");
        default: return CLDLocalized(@"Use the app’s standard transition.", @"Штатный переход TikTok.", @"アプリ標準の切り替えです。");
    }
}

static BOOL CLDScrollPreviewMotion(void) {
    return !UIAccessibilityIsReduceMotionEnabled() && ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] &&
           ![CLDSettings.shared perfMode];
}

@interface CLDScrollPreviewPage : UIView
@property (nonatomic, strong) CAGradientLayer *paint;
@property (nonatomic, strong) UIImageView *glyph;
@property (nonatomic, strong) CALayer *shade;
@property (nonatomic, strong) CAGradientLayer *jade;
- (void)resetEffect;
@end

@implementation CLDScrollPreviewPage
- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.paint.frame = self.bounds;
    self.shade.frame = self.bounds;
    self.jade.frame = self.bounds;
    [CATransaction commit];
    self.glyph.center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
}

- (void)resetEffect {
    self.layer.transform = CATransform3DIdentity;
    self.layer.zPosition = 0;
    self.shade.opacity = 0;
    self.jade.opacity = 0;
}
@end

@interface CLDScrollAnimPicker : UIViewController <UIScrollViewDelegate>
+ (void)showFrom:(UIViewController *)host selected:(NSInteger)mode onPick:(void (^)(NSInteger mode))onPick;
@end

@implementation CLDScrollAnimPicker {
    NSInteger _mode;
    void (^_onPick)(NSInteger);
    UIScrollView *_feed;
    NSArray<CLDScrollPreviewPage *> *_pages;
    NSArray<UIButton *> *_buttons;
    UILabel *_description;
    CGSize _pageSize;
    BOOL _configuring;
}

+ (void)showFrom:(UIViewController *)host selected:(NSInteger)mode onPick:(void (^)(NSInteger))onPick {
    if (!host) return;
    CLDScrollAnimPicker *picker = [CLDScrollAnimPicker new];
    picker->_mode = mode >= 0 && mode <= 3 ? mode : 0;
    picker->_onPick = [onPick copy];
    picker.modalPresentationStyle = UIModalPresentationPageSheet;
    [host presentViewController:picker animated:CLDScrollPreviewMotion() completion:nil];
}

- (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.textAlignment = NSTextAlignmentCenter;
    label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]
                  scaledFontForFont:[CLDTheme.shared bodyFontOfSize:size weight:weight]];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    return label;
}

- (UIStackView *)row:(NSArray<UIView *> *)items {
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:items];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 8;
    return row;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *theme = CLDTheme.shared;
    self.view.backgroundColor = theme.bg;
    if (theme.hub) CLDInstallAccentBackdrop(self.view);
    UIScrollView *body = [UIScrollView new];
    body.translatesAutoresizingMaskIntoConstraints = NO;
    body.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    body.showsVerticalScrollIndicator = NO;
    [self.view addSubview:body];

    UILabel *title = [self label:CLDLocalized(@"Scroll animation", @"Анимация листания", @"スクロールアニメーション")
                            size:22 weight:UIFontWeightBold color:theme.textPrimary];
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    UILabel *hint = [self label:CLDLocalized(@"Swipe the preview to see the transition.", @"Листай предпросмотр пальцем.", @"プレビューをスワイプして確認できます。")
                           size:13 weight:UIFontWeightRegular color:theme.textMuted];
    UIView *display = [UIView new];
    display.backgroundColor = UIColor.blackColor;
    display.layer.cornerRadius = 24;
    display.layer.cornerCurve = kCACornerCurveContinuous;
    display.layer.borderColor = [theme.accentBright colorWithAlphaComponent:0.31].CGColor;
    display.layer.borderWidth = 1;
    display.clipsToBounds = YES;

    _feed = [UIScrollView new];
    _feed.translatesAutoresizingMaskIntoConstraints = NO;
    _feed.pagingEnabled = YES;
    _feed.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _feed.showsVerticalScrollIndicator = NO;
    _feed.delegate = self;
    _feed.accessibilityLabel = CLDLocalized(@"Swipe preview", @"Предпросмотр листания", @"切り替えプレビュー");
    [display addSubview:_feed];

    NSArray<NSString *> *symbols = @[@"play.fill", @"leaf.fill", @"music.note", @"sparkles"];
    NSArray<NSNumber *> *palette = @[@(0x356A51), @(0x4A507A), @(0x815666), @(0x446876)];
    NSMutableArray<CLDScrollPreviewPage *> *pages = [NSMutableArray arrayWithCapacity:symbols.count];
    for (NSUInteger index = 0; index < symbols.count; index++) {
        CLDScrollPreviewPage *page = [CLDScrollPreviewPage new];
        page.accessibilityElementsHidden = YES;
        page.paint = [CAGradientLayer layer];
        UIColor *tone = [CLDTheme colorFromHex:palette[index].unsignedIntValue];
        page.paint.colors = @[(__bridge id)tone.CGColor, (__bridge id)[CLDTheme colorFromHex:0x101815].CGColor];
        page.paint.startPoint = CGPointMake(0.10, 0.09);
        page.paint.endPoint = CGPointMake(0.8, 1);
        [page.layer addSublayer:page.paint];

        UIImageSymbolConfiguration *configuration = [UIImageSymbolConfiguration configurationWithPointSize:25 weight:UIImageSymbolWeightMedium];
        page.glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbols[index] withConfiguration:configuration]];
        page.glyph.tintColor = [UIColor.whiteColor colorWithAlphaComponent:0.85];
        [page.glyph sizeToFit];
        [page addSubview:page.glyph];
        page.shade = [CALayer layer];
        page.shade.backgroundColor = UIColor.blackColor.CGColor;
        page.shade.opacity = 0;
        [page.layer addSublayer:page.shade];
        page.jade = CLDScrollAnimJadeLayer();
        [page.layer addSublayer:page.jade];
        [_feed addSubview:page];
        [pages addObject:page];
    }
    _pages = pages;

    NSMutableArray<UIButton *> *buttons = [NSMutableArray arrayWithCapacity:4];
    for (NSInteger mode = 0; mode < 4; mode++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.tag = mode;
        [button setTitle:CLDScrollAnimName(mode) forState:UIControlStateNormal];
        button.titleLabel.font = [theme bodyFontOfSize:14 weight:UIFontWeightSemibold];
        button.titleLabel.adjustsFontSizeToFitWidth = YES;
        button.titleLabel.minimumScaleFactor = 0.78;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        button.titleLabel.numberOfLines = 2;
        button.titleLabel.textAlignment = NSTextAlignmentCenter;
        button.layer.cornerRadius = theme.hub ? 10 : 16;
        button.layer.cornerCurve = kCACornerCurveContinuous;
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        [button addTarget:self action:@selector(choose:) forControlEvents:UIControlEventTouchUpInside];
        [buttons addObject:button];
    }
    _buttons = buttons;
    _description = [self label:nil size:13 weight:UIFontWeightRegular color:theme.textMuted];

    UIStackView *options = [[UIStackView alloc] initWithArrangedSubviews:@[[self row:@[_buttons[0], _buttons[1]]],
                                                                        [self row:@[_buttons[2], _buttons[3]]]]];
    options.axis = UILayoutConstraintAxisVertical;
    options.spacing = 8;
    UIView *previewSlot = [UIView new];
    display.translatesAutoresizingMaskIntoConstraints = NO;
    [previewSlot addSubview:display];

    UIStackView *contents = [[UIStackView alloc] initWithArrangedSubviews:@[title, hint, previewSlot, options, _description]];
    contents.axis = UILayoutConstraintAxisVertical;
    contents.spacing = 10;
    contents.translatesAutoresizingMaskIntoConstraints = NO;
    [body addSubview:contents];
    UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
    [done setTitle:CLDLocalized(@"Done", @"Готово", @"完了") forState:UIControlStateNormal];
    [done setTitleColor:theme.controlOnFg ?: UIColor.whiteColor forState:UIControlStateNormal];
    done.titleLabel.font = [theme bodyFontOfSize:16 weight:UIFontWeightSemibold];
    done.backgroundColor = theme.controlOn ?: theme.accentBright;
    done.layer.cornerRadius = theme.hub ? 11 : 20;
    done.layer.cornerCurve = kCACornerCurveContinuous;
    done.translatesAutoresizingMaskIntoConstraints = NO;
    [done addTarget:self action:@selector(done) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:done];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    NSLayoutConstraint *suggestedHeight = [previewSlot.heightAnchor constraintEqualToAnchor:body.frameLayoutGuide.heightAnchor multiplier:0.53];
    suggestedHeight.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [body.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [body.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [body.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [body.bottomAnchor constraintEqualToAnchor:done.topAnchor constant:-8],
        [contents.topAnchor constraintEqualToAnchor:body.contentLayoutGuide.topAnchor constant:17],
        [contents.leadingAnchor constraintEqualToAnchor:body.contentLayoutGuide.leadingAnchor constant:17],
        [contents.trailingAnchor constraintEqualToAnchor:body.contentLayoutGuide.trailingAnchor constant:-17],
        [contents.bottomAnchor constraintEqualToAnchor:body.contentLayoutGuide.bottomAnchor constant:-8],
        [contents.widthAnchor constraintEqualToAnchor:body.frameLayoutGuide.widthAnchor constant:-34],
        [previewSlot.heightAnchor constraintGreaterThanOrEqualToConstant:156],
        [previewSlot.heightAnchor constraintLessThanOrEqualToConstant:342],
        suggestedHeight,
        [display.centerXAnchor constraintEqualToAnchor:previewSlot.centerXAnchor],
        [display.topAnchor constraintEqualToAnchor:previewSlot.topAnchor],
        [display.bottomAnchor constraintEqualToAnchor:previewSlot.bottomAnchor],
        [display.widthAnchor constraintEqualToAnchor:display.heightAnchor multiplier:0.53],
        [_feed.leadingAnchor constraintEqualToAnchor:display.leadingAnchor],
        [_feed.trailingAnchor constraintEqualToAnchor:display.trailingAnchor],
        [_feed.topAnchor constraintEqualToAnchor:display.topAnchor],
        [_feed.bottomAnchor constraintEqualToAnchor:display.bottomAnchor],
        [done.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:17],
        [done.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-17],
        [done.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-9],
        [done.heightAnchor constraintGreaterThanOrEqualToConstant:46],
    ]];

    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshForAccessibility:)
                                                 name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshForAccessibility:)
                                                 name:CLDSettingsDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshForAccessibility:)
                                                 name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(resetPreview:)
                                                 name:UIApplicationWillResignActiveNotification object:nil];
    [self refreshChips];
}

- (void)resetPreview:(__unused NSNotification *)note {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CLDScrollPreviewPage *page in _pages) [page resetEffect];
    [CATransaction commit];
}

- (void)refreshForAccessibility:(__unused NSNotification *)note {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshForAccessibility:nil]; });
        return;
    }
    [self refreshChips];
    [self applyPreview];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize size = _feed.bounds.size;
    if (size.width < 1 || size.height < 1) return;
    if (!CGSizeEqualToSize(_pageSize, size)) {
        NSInteger old = _pageSize.height > 0 ? (NSInteger)lround(_feed.contentOffset.y / _pageSize.height) : 0;
        old = MAX(0, MIN(old, (NSInteger)_pages.count - 1));
        _configuring = YES;
        _pageSize = size;
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        for (NSUInteger index = 0; index < _pages.count; index++) {
            CLDScrollPreviewPage *page = _pages[index];
            [page resetEffect];
            page.frame = CGRectMake(0, size.height * index, size.width, size.height);
        }
        [CATransaction commit];
        _feed.contentSize = CGSizeMake(size.width, size.height * _pages.count);
        [_feed setContentOffset:CGPointMake(0, old * size.height) animated:NO];
        _configuring = NO;
    }
    [self applyPreview];
}

- (void)applyPreview {
    if (_configuring || _pageSize.height < 1) return;
    NSInteger mode = CLDScrollPreviewMotion() && UIApplication.sharedApplication.applicationState == UIApplicationStateActive ? _mode : 0;
    CGFloat height = _pageSize.height;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (NSUInteger index = 0; index < _pages.count; index++) {
        CATransform3D transform;
        CGFloat depth, shade, jade;
        CLDScrollAnimEffect(mode, (index * height - _feed.contentOffset.y) / height, height, &transform, &depth, &shade, &jade);
        CLDScrollPreviewPage *page = _pages[index];
        page.layer.transform = transform;
        page.layer.zPosition = depth;
        page.shade.opacity = shade;
        page.jade.opacity = jade;
    }
    [CATransaction commit];
}

- (void)scrollViewDidScroll:(UIScrollView *)scroll {
    if (scroll == _feed) [self applyPreview];
}

- (void)refreshChips {
    CLDTheme *theme = CLDTheme.shared;
    for (UIButton *button in _buttons) {
        BOOL selected = button.tag == _mode;
        button.backgroundColor = selected ? (theme.controlOn ?: theme.accentBright) : theme.surface2;
        [button setTitleColor:selected ? (theme.controlOnFg ?: UIColor.whiteColor) : theme.textPrimary forState:UIControlStateNormal];
        if (selected) button.accessibilityTraits |= UIAccessibilityTraitSelected;
        else button.accessibilityTraits &= ~UIAccessibilityTraitSelected;
    }
    _description.text = _mode > 0 && !CLDScrollPreviewMotion() ?
        CLDLocalized(@"Motion effects are currently limited.", @"Сейчас эффекты движения ограничены.", @"現在は動きの効果が制限されています。") :
        CLDScrollAnimHint(_mode);
}

- (void)choose:(UIButton *)button {
    if (button.tag < 0 || button.tag >= (NSInteger)_buttons.count || button.tag == _mode) return;
    _mode = button.tag;
    [[UISelectionFeedbackGenerator new] selectionChanged];
    [self refreshChips];
    [self applyPreview];
    if (_pageSize.height <= 1 || !CLDScrollPreviewMotion()) return;
    NSInteger page = (NSInteger)lround(_feed.contentOffset.y / _pageSize.height);
    NSInteger next = page + 1 < (NSInteger)_pages.count ? page + 1 : page - 1;
    next = MAX(0, MIN(next, (NSInteger)_pages.count - 1));
    [_feed setContentOffset:CGPointMake(0, next * _pageSize.height) animated:YES];
}

- (void)done {
    void (^callback)(NSInteger) = _onPick;
    _onPick = nil;
    NSInteger mode = _mode;
    [self dismissViewControllerAnimated:CLDScrollPreviewMotion() completion:^{ if (callback) callback(mode); }];
}
@end

void CLDShowScrollAnimPicker(UIViewController *host, NSInteger mode, void (^onPick)(NSInteger)) {
    [CLDScrollAnimPicker showFrom:host selected:mode onPick:onPick];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
