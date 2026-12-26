// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDProfileWardrobe.h"
#import "CLDAppearanceEditors.h"
#import "CLDAvatarHook.h"
#import "CLDBadgeView.h"
#import "CLDLoc.h"
#import "CLDPreviewArt.h"
#import "CLDRegistry.h"
#import "CLDTheme.h"
#import "CLDAccentBackdrop.h"
#import "CLDSheet.h"
#import <QuartzCore/QuartzCore.h>

UIImage *CLDProfilePreviewImageForUID(NSString *uid, BOOL cover);

NSDictionary *CLDSocialMe(NSString *uid);
void CLDSocialPublishMe(NSDictionary *fields, void (^done)(BOOL ok, NSString *message));
BOOL CLDVerifyAvailable(void);
NSString *CLDVerifyToken(NSString *uid);
void CLDVerifyPresent(UIViewController *presenter, void (^done)(BOOL verified));

static NSString *const CLDWardrobeNoFrame = @"off";
static const NSUInteger CLDWardrobeBadgeLimit = 29;

static UILabel *CLDWardrobeLabel(NSString *text, UIColor *color, CGFloat size, UIFontWeight weight) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    UIFont *font = CLDTheme.shared.hub ? [CLDTheme.shared bodyFontOfSize:size weight:weight] : [UIFont systemFontOfSize:size weight:weight];
    label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody] scaledFontForFont:font];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    return label;
}

static NSArray<CLDBadgeDef *> *CLDWardrobeBadges(NSString *uid, NSArray *order) {
    NSArray<CLDBadgeDef *> *badges = [CLDRegistry.shared badgeDefsForUID:uid];
    if (!order.count) return badges;
    return [badges sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(CLDBadgeDef *a, CLDBadgeDef *b) {
        NSUInteger ai = [order indexOfObject:a.bid], bi = [order indexOfObject:b.bid];
        return ai == bi ? NSOrderedSame : ai < bi ? NSOrderedAscending : NSOrderedDescending;
    }];
}

static NSArray *CLDWardrobeOrder(NSString *uid) {
    id order = CLDSocialMe(uid)[@"order"];
    return [order isKindOfClass:NSArray.class] ? order : @[];
}

static NSSet<NSString *> *CLDWardrobeVisible(NSArray<CLDBadgeDef *> *badges, NSArray *order) {
    BOOL strict = [order containsObject:@"_v"];
    NSMutableSet<NSString *> *visible = [NSMutableSet set];
    for (CLDBadgeDef *badge in badges) {
        BOOL shown = !strict || [order containsObject:badge.bid];
        if (shown) [visible addObject:badge.bid];
    }
    return [visible copy];
}

static NSString *CLDWardrobeFrameTitle(NSString *frame) {
    return [frame isEqualToString:CLDWardrobeNoFrame]
        ? CLDLocalized(@"No frame", @"Без рамки", @"フレームなし")
        : CLDAvatarFrameName(frame);
}

static UIImage *CLDWardrobeFrameThumbnail(NSString *frame) {
    UIImage *art = CLDAvatarFramePreview(CLDAvatarFrameKind(frame));
    if (!art) return [UIImage systemImageNamed:@"circle.slash"];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(36, 36)];
    UIImage *thumbnail = [renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
        [art drawInRect:CGRectMake(0, 0, 36, 36)];
    }];
    return [thumbnail imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

@interface CLDWardrobeCover : UIImageView
@property (nonatomic, strong) CAGradientLayer *fade;
@end

@implementation CLDWardrobeCover
- (instancetype)initWithImage:(UIImage *)image {
    if ((self = [super initWithImage:image])) {
        self.contentMode = UIViewContentModeScaleAspectFill;
        self.clipsToBounds = YES;
        self.isAccessibilityElement = NO;
        _fade = [CAGradientLayer layer];
        _fade.name = @"cld.wardrobe.cover";
        UIColor *ink = [CLDTheme colorFromHex:0x111119];
        _fade.colors = @[(id)[ink colorWithAlphaComponent:0.14].CGColor, (id)[ink colorWithAlphaComponent:0.55].CGColor, (id)ink.CGColor];
        _fade.locations = @[@0, @0.48, @1];
        [self.layer addSublayer:_fade];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _fade.frame = self.bounds;
    [CATransaction commit];
}
@end

@interface CLDWardrobeFrameTile : UIButton
@property (nonatomic, strong) UIImageView *tick;
@end

@implementation CLDWardrobeFrameTile
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.layer.cornerRadius = 18;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.isAccessibilityElement = YES;
        _tick = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
        _tick.tintColor = CLDTheme.shared.accentBright;
        _tick.backgroundColor = CLDTheme.shared.bg;
        _tick.layer.cornerRadius = 9;
        _tick.clipsToBounds = YES;
        _tick.hidden = YES;
        [self addSubview:_tick];
        [self setSelected:NO];
    }
    return self;
}
- (void)setSelected:(BOOL)selected {
    [super setSelected:selected];
    CLDTheme *theme = CLDTheme.shared;
    self.backgroundColor = selected ? [CLDTheme colorFromHex:0x33242a] : theme.surface;
    self.layer.borderColor = (selected ? theme.accentBright : theme.hairline).CGColor;
    self.layer.borderWidth = selected ? 1.5 : 0.5;
    _tick.hidden = !selected;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _tick.frame = CGRectMake(CGRectGetWidth(self.bounds) - 23, 5, 18, 18);
}
@end

static UIImage *CLDWardrobeGradientImage(UIColor *start, UIColor *end, CGSize size) {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CAGradientLayer *layer = [CAGradientLayer layer];
        layer.name = @"cld.wardrobe.swatch";
        layer.frame = (CGRect){CGPointZero, size};
        layer.colors = @[(id)start.CGColor, (id)end.CGColor];
        layer.startPoint = CGPointMake(0, 0.5);
        layer.endPoint = CGPointMake(1, 0.5);
        [layer renderInContext:context.CGContext];
    }];
}

@interface CLDProfileWardrobe : UIViewController
- (instancetype)initWithAvatar:(UIImage *)avatar gradient:(dispatch_block_t)gradient
                         looks:(dispatch_block_t)looks saved:(dispatch_block_t)saved;
@end

@implementation CLDProfileWardrobe {
    UIImage *_avatarImage;
    NSString *_uid, *_frame, *_originalFrame;
    NSArray<NSString *> *_frames;
    NSArray<CLDBadgeDef *> *_badges;
    NSSet<NSString *> *_originalVisible;
    NSMutableSet<NSString *> *_visible;
    dispatch_block_t _manageGradient, _appearancePresets, _didSave;
    UIScrollView *_scroll;
    CLDAvatarArt *_avatar;
    CLDBadgeView *_badgePreview;
    UIView *_badgeLine;
    NSLayoutConstraint *_badgeWidth;
    UILabel *_frameCaption, *_badgeCaption, *_status;
    NSArray<UIControl *> *_footer;
    NSMutableArray<UIButton *> *_frameButtons;
    NSMutableArray<UISwitch *> *_badgeSwitches;
    UIStackView *_frameCollection;
    NSArray<NSString *> *_lockedFrames;
    BOOL _busy, _hub, _gradientOn, _originalGradientOn;
    NSString *_palette, *_originalPalette;
    UIStackView *_badgeList;
    UILabel *_nickLabel, *_badgeCount;
    UIImageView *_gradientPreview, *_badgeDisclosure;
    UIButton *_badgeToggle, *_gradientToggle;
    UIScrollView *_frameStrip;
}

- (instancetype)initWithAvatar:(UIImage *)avatar gradient:(dispatch_block_t)gradient
                         looks:(dispatch_block_t)looks saved:(dispatch_block_t)saved {
    if ((self = [super init])) {
        _avatarImage = avatar;
        _manageGradient = [gradient copy];
        _appearancePresets = [looks copy];
        _didSave = [saved copy];
        _uid = [CLDRegistry.shared.currentUID copy];
        _hub = CLDTheme.shared.hub;
        if (_hub && _uid.length) {
            _avatarImage = CLDProfilePreviewImageForUID(_uid, NO) ?: avatar ?: [UIImage imageNamed:@"cld_logo"];
            _gradientOn = _originalGradientOn = CLDRegistry.shared.nickGradientOn;
            _palette = _originalPalette = [CLDRegistry.shared.pickedGradient copy] ?: @"";
        }
        _frames = [@[CLDWardrobeNoFrame] arrayByAddingObjectsFromArray:[CLDRegistry.shared frameIDsForUID:_uid]];
        _lockedFrames = [CLDAvatarExclusiveFrameIDs() filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *frame, __unused NSDictionary *bindings) {
            return ![self->_frames containsObject:frame];
        }]];
        _originalFrame = [CLDRegistry.shared frameIDForUID:_uid] ?: CLDWardrobeNoFrame;
        _frame = _originalFrame;
        NSArray *order = _uid.length ? CLDWardrobeOrder(_uid) : @[];
        _badges = _uid.length ? CLDWardrobeBadges(_uid, order) : @[];
        _originalVisible = CLDWardrobeVisible(_badges, order);
        _visible = [_originalVisible mutableCopy];
        _frameButtons = [NSMutableArray array];
        _badgeSwitches = [NSMutableArray array];
    }
    return self;
}

- (UILayoutGuide *)installHubChrome {
    CLDTheme *theme = CLDTheme.shared;
    UIView *view = self.view;
    view.backgroundColor = theme.bg;
    view.accessibilityViewIsModal = YES;
    CLDInstallAccentBackdrop(view);
    UILabel *title = CLDWardrobeLabel(self.title, theme.textPrimary, 19, UIFontWeightSemibold);
    title.numberOfLines = 1;
    title.textAlignment = NSTextAlignmentCenter;
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.76;
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    [back setImage:[UIImage systemImageNamed:@"chevron.backward"] forState:UIControlStateNormal];
    back.tintColor = theme.textPrimary;
    back.accessibilityLabel = CLDLocalized(@"Back", @"Назад", @"戻る");
    [back addTarget:self action:@selector(cancel) forControlEvents:UIControlEventTouchUpInside];
    UIButton *reset = [UIButton buttonWithType:UIButtonTypeSystem];
    [reset setImage:[UIImage systemImageNamed:@"arrow.counterclockwise"] forState:UIControlStateNormal];
    reset.tintColor = theme.accentBright;
    reset.accessibilityLabel = CLDLocalized(@"Reset", @"Сбросить", @"リセット");
    [reset addTarget:self action:@selector(reset) forControlEvents:UIControlEventTouchUpInside];
    UIButton *save = [UIButton buttonWithType:UIButtonTypeCustom];
    save.layer.cornerRadius = 16;
    save.layer.cornerCurve = kCACornerCurveContinuous;
    save.clipsToBounds = YES;
    [save setBackgroundImage:CLDWardrobeGradientImage([CLDTheme colorFromHex:0xffb294], [CLDTheme colorFromHex:0xff897b], CGSizeMake(300, 50)) forState:UIControlStateNormal];
    [save setTitle:CLDLocalized(@"Save changes", @"Сохранить", @"保存") forState:UIControlStateNormal];
    [save setTitleColor:[CLDTheme colorFromHex:0x180f16] forState:UIControlStateNormal];
    save.titleLabel.font = [theme bodyFontOfSize:17 weight:UIFontWeightSemibold];
    [save addTarget:self action:@selector(apply) forControlEvents:UIControlEventTouchUpInside];
    _footer = @[back, reset, save];
    for (UIView *part in @[back, title, reset, save]) {
        part.translatesAutoresizingMaskIntoConstraints = NO;
        [view addSubview:part];
    }
    UILayoutGuide *safe = view.safeAreaLayoutGuide, *area = [UILayoutGuide new];
    [view addLayoutGuide:area];
    [NSLayoutConstraint activateConstraints:@[
        [back.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [back.topAnchor constraintEqualToAnchor:safe.topAnchor constant:2],
        [back.widthAnchor constraintEqualToConstant:44], [back.heightAnchor constraintEqualToConstant:44],
        [reset.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [reset.topAnchor constraintEqualToAnchor:back.topAnchor],
        [reset.widthAnchor constraintEqualToConstant:44], [reset.heightAnchor constraintEqualToConstant:44],
        [title.leadingAnchor constraintEqualToAnchor:back.trailingAnchor],
        [title.trailingAnchor constraintEqualToAnchor:reset.leadingAnchor],
        [title.centerYAnchor constraintEqualToAnchor:back.centerYAnchor],
        [save.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:19],
        [save.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-19],
        [save.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-10],
        [save.heightAnchor constraintEqualToConstant:52],
        [area.topAnchor constraintEqualToAnchor:back.bottomAnchor constant:10],
        [area.bottomAnchor constraintEqualToAnchor:save.topAnchor constant:-10],
        [area.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [area.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
    ]];
    return area;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = CLDLocalized(@"Profile wardrobe", @"Гардероб профиля", @"プロフィール装飾");
    NSArray<UIControl *> *footer = nil;
    UILayoutGuide *area = _hub ? [self installHubChrome] : CLDEditorChrome(self, self.title,
        @[CLDLocalized(@"Cancel", @"Отмена", @"キャンセル"), CLDLocalized(@"Reset", @"Сбросить", @"リセット"),
          CLDLocalized(@"Apply", @"Применить", @"適用")],
        @[@"cancel", @"reset", @"apply"], &footer);
    if (!_hub) _footer = footer;
    CGFloat inset = _hub ? 19 : 16;

    UIScrollView *scroll = _scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:scroll];
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:area.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:area.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:area.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:area.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:inset],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-inset],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-10],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-inset * 2],
    ]];

    [stack addArrangedSubview:[self makePreview]];
    _status = CLDWardrobeLabel(nil, CLDTheme.shared.textMuted, 14, UIFontWeightMedium);
    _status.hidden = YES;
    [stack addArrangedSubview:_status];

    if (!_uid.length) {
        [stack addArrangedSubview:CLDWardrobeLabel(CLDLocalized(@"Sign in to TikTok to see your profile cosmetics.",
            @"Войди в TikTok, чтобы увидеть косметику профиля.", @"TikTokにログインするとプロフィール装飾を確認できます。"),
            CLDTheme.shared.textMuted, 14, UIFontWeightRegular)];
    } else if (_hub) {
        [self addHubFrames:stack];
        [self addHubStyles:stack];
    } else {
        [self addFramesTo:stack];
        [self addBadgesTo:stack];
        if (_lockedFrames.count) [self addFrameCollectionTo:stack];
    }
    if (!_hub && _manageGradient && [CLDRegistry.shared nicknamePalettesForUID:_uid].count) [stack addArrangedSubview:[self buttonWithTitle:
        CLDLocalized(@"Nickname gradient", @"Градиент ника", @"名前のグラデーション")
        image:[UIImage systemImageNamed:@"paintpalette"] action:@selector(openGradient)]];
    if (!_hub && _appearancePresets) [stack addArrangedSubview:[self buttonWithTitle:
        CLDLocalized(@"Appearance presets", @"Образы", @"外観プリセット")
        image:[UIImage systemImageNamed:@"rectangle.stack"] action:@selector(openLooks)]];
    [self updatePreview];
}

- (UIView *)makePreview {
    CLDTheme *theme = CLDTheme.shared;
    UIStackView *card = [UIStackView new];
    card.axis = UILayoutConstraintAxisVertical;
    card.spacing = 4;
    card.layoutMarginsRelativeArrangement = YES;
    card.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(14, 14, 14, 14);
    card.backgroundColor = theme.surface;
    card.layer.cornerRadius = _hub ? 23 : 24;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = [theme.accentBright colorWithAlphaComponent:0.36].CGColor;
    card.layer.borderWidth = 1 / MAX(1, UIScreen.mainScreen.scale);

    UILabel *title = CLDWardrobeLabel(CLDLocalized(@"Profile preview", @"Предпросмотр профиля", @"プロフィールのプレビュー"),
                                           theme.textMuted, 13, UIFontWeightSemibold);
    title.textAlignment = NSTextAlignmentCenter;
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    if (_hub) {
        card.clipsToBounds = YES;
        card.spacing = 3;
        card.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(28, 12, 21, 12);
        UIImage *art = CLDProfilePreviewImageForUID(_uid, YES) ?: [UIImage imageNamed:@"KyoTokArt/fuji.png"];
        CLDWardrobeCover *cover = [[CLDWardrobeCover alloc] initWithImage:art];
        cover.translatesAutoresizingMaskIntoConstraints = NO;
        [cover setContentCompressionResistancePriority:1 forAxis:UILayoutConstraintAxisVertical];
        [cover setContentCompressionResistancePriority:1 forAxis:UILayoutConstraintAxisHorizontal];
        [card insertSubview:cover atIndex:0];
        [NSLayoutConstraint activateConstraints:@[
            [cover.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
            [cover.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
            [cover.topAnchor constraintEqualToAnchor:card.topAnchor],
            [cover.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        ]];
    } else [card addArrangedSubview:title];
    _avatar = [CLDAvatarArt art];
    _avatar.picture = _avatarImage;
    _avatar.isAccessibilityElement = NO;
    [card addArrangedSubview:_avatar];
    [_avatar.heightAnchor constraintEqualToConstant:_hub ? 96 : 156].active = YES;
    NSString *nickname = _uid.length ? [CLDRegistry.shared nickForUID:_uid] : nil;
    if (!nickname.length) nickname = CLDRegistry.shared.currentUsername;
    NSString *handle = _uid.length && _hub ? CLDRegistry.shared.currentUsername : nil;
    if (handle.length) nickname = [handle hasPrefix:@"@"] ? handle : [@"@" stringByAppendingString:handle];
    CLDUserStyle *style = _uid.length ? [CLDRegistry.shared styleForUID:_uid] : nil;
    UIColor *nicknameColor = style.hasNickColor ? [CLDTheme colorFromHex:style.nickHex] : theme.textPrimary;
    UILabel *name = CLDWardrobeLabel(nickname.length ? nickname : CLDLocalized(@"Your profile", @"Твой профиль", @"自分のプロフィール"),
                                          nicknameColor, 20, UIFontWeightBold);
    _nickLabel = name;
    if (_hub) {
        name.font = [theme bodyFontOfSize:19 weight:UIFontWeightSemibold];
        name.numberOfLines = 1;
        name.adjustsFontSizeToFitWidth = YES;
        name.minimumScaleFactor = 0.72;
    }
    name.textAlignment = NSTextAlignmentCenter;
    [card addArrangedSubview:name];
    _badgeLine = [UIView new];
    _badgePreview = [[CLDBadgeView alloc] initWithFrame:CGRectZero];
    _badgePreview.translatesAutoresizingMaskIntoConstraints = NO;
    [_badgeLine addSubview:_badgePreview];
    _badgeWidth = [_badgePreview.widthAnchor constraintEqualToConstant:0];
    NSLayoutConstraint *badgeHeight = [_badgeLine.heightAnchor constraintEqualToConstant:32];
    badgeHeight.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        badgeHeight,
        [_badgePreview.centerYAnchor constraintEqualToAnchor:_badgeLine.centerYAnchor],
        [_badgePreview.centerXAnchor constraintEqualToAnchor:_badgeLine.centerXAnchor],
        [_badgePreview.heightAnchor constraintEqualToConstant:22],
        _badgeWidth,
    ]];
    [card addArrangedSubview:_badgeLine];
    if (_hub) return card;
    _badgeCaption = CLDWardrobeLabel(nil, theme.textMuted, 12, UIFontWeightRegular);
    _badgeCaption.textAlignment = NSTextAlignmentCenter;
    [card addArrangedSubview:_badgeCaption];
    _frameCaption = CLDWardrobeLabel(nil, theme.textMuted, 12, UIFontWeightRegular);
    _frameCaption.textAlignment = NSTextAlignmentCenter;
    [card addArrangedSubview:_frameCaption];
    return card;
}

- (UIButton *)buttonWithTitle:(NSString *)title image:(UIImage *)image action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *configuration = [UIButtonConfiguration tintedButtonConfiguration];
    configuration.title = title;
    configuration.image = image;
    configuration.imagePadding = 12;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(12, 14, 12, 14);
    configuration.baseForegroundColor = CLDTheme.shared.textPrimary;
    configuration.baseBackgroundColor = CLDTheme.shared.surface2;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    button.configuration = configuration;
    button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:46].active = YES;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (UILabel *)hubHeader:(NSString *)text {
    UILabel *label = CLDWardrobeLabel(text, CLDTheme.shared.textMuted, 13, UIFontWeightSemibold);
    label.accessibilityTraits |= UIAccessibilityTraitHeader;
    return label;
}

- (void)addHubFrames:(UIStackView *)stack {
    [stack setCustomSpacing:19 afterView:stack.arrangedSubviews.firstObject];
    [stack addArrangedSubview:[self hubHeader:CLDLocalized(@"Your frames", @"Твои рамки", @"所持フレーム")]];
    _frameStrip = [UIScrollView new];
    _frameStrip.showsHorizontalScrollIndicator = NO;
    _frameStrip.directionalLockEnabled = YES;
    _frameStrip.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [stack addArrangedSubview:_frameStrip];
    UIStackView *strip = [UIStackView new];
    strip.translatesAutoresizingMaskIntoConstraints = NO;
    strip.spacing = 10;
    [_frameStrip addSubview:strip];
    UILayoutGuide *bounds = _frameStrip.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_frameStrip.heightAnchor constraintEqualToConstant:85],
        [strip.leadingAnchor constraintEqualToAnchor:bounds.leadingAnchor],
        [strip.trailingAnchor constraintEqualToAnchor:bounds.trailingAnchor],
        [strip.topAnchor constraintEqualToAnchor:bounds.topAnchor],
        [strip.bottomAnchor constraintEqualToAnchor:bounds.bottomAnchor],
        [strip.heightAnchor constraintEqualToAnchor:_frameStrip.frameLayoutGuide.heightAnchor],
    ]];
    for (NSUInteger i = 0; i < _frames.count + (_lockedFrames.count ? 1 : 0); i++) {
        BOOL locked = i == _frames.count;
        CLDWardrobeFrameTile *tile = [[CLDWardrobeFrameTile alloc] initWithFrame:CGRectZero];
        [strip addArrangedSubview:tile];
        NSLayoutConstraint *width = [tile.widthAnchor constraintEqualToAnchor:_frameStrip.frameLayoutGuide.widthAnchor
                                                                    multiplier:0.25 constant:-7.5];
        width.priority = UILayoutPriorityDefaultHigh;
        [NSLayoutConstraint activateConstraints:@[width, [tile.widthAnchor constraintGreaterThanOrEqualToConstant:66],
                                                  [tile.widthAnchor constraintLessThanOrEqualToConstant:94]]];
        if (locked) {
            [tile setImage:[UIImage systemImageNamed:@"lock"] forState:UIControlStateNormal];
            tile.tintColor = CLDTheme.shared.textMuted;
            tile.accessibilityLabel = CLDLocalized(@"Frame collection", @"Коллекция рамок", @"フレームコレクション");
            [tile addTarget:self action:@selector(toggleFrameCollection:) forControlEvents:UIControlEventTouchUpInside];
            continue;
        }
        NSString *frame = _frames[i];
        CLDAvatarArt *art = [CLDAvatarArt art];
        art.picture = _avatarImage;
        art.frameKind = CLDAvatarFrameKind(frame);
        art.userInteractionEnabled = NO;
        art.isAccessibilityElement = NO;
        art.translatesAutoresizingMaskIntoConstraints = NO;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        [tile insertSubview:art belowSubview:tile.tick];
        [NSLayoutConstraint activateConstraints:@[
            [art.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
            [art.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
            [art.widthAnchor constraintEqualToAnchor:tile.widthAnchor],
            [art.heightAnchor constraintEqualToConstant:72],
        ]];
        tile.tag = (NSInteger)i;
        tile.accessibilityLabel = CLDWardrobeFrameTitle(frame);
        [tile addTarget:self action:@selector(pickFrame:) forControlEvents:UIControlEventTouchUpInside];
        [_frameButtons addObject:tile];
    }
    if (_lockedFrames.count) {
        _frameCollection = [UIStackView new];
        _frameCollection.axis = UILayoutConstraintAxisVertical;
        _frameCollection.spacing = 8;
        _frameCollection.hidden = YES;
        [stack addArrangedSubview:_frameCollection];
    }
}

- (UIButton *)hubRow:(NSString *)title icon:(NSString *)symbol detail:(UIView *)detail action:(SEL)action {
    CLDTheme *theme = CLDTheme.shared;
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.accessibilityLabel = title;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    UIView *plate = [UIView new];
    plate.layer.cornerRadius = 13;
    plate.backgroundColor = [theme.accentBright colorWithAlphaComponent:0.10];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    icon.tintColor = theme.accentBright;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [plate addSubview:icon];
    UILabel *label = CLDWardrobeLabel(title, theme.textPrimary, 16, UIFontWeightSemibold);
    [label setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [detail setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIImageView *disclosure = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.forward"
        withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightMedium]]];
    disclosure.tintColor = theme.textMuted;
    disclosure.contentMode = UIViewContentModeScaleAspectFit;
    if (action == @selector(toggleBadges)) _badgeDisclosure = disclosure;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[plate, label, detail, disclosure]];
    row.spacing = 12;
    row.userInteractionEnabled = NO;
    row.alignment = UIStackViewAlignmentCenter;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [button addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [plate.widthAnchor constraintEqualToConstant:40], [plate.heightAnchor constraintEqualToConstant:40],
        [disclosure.widthAnchor constraintEqualToConstant:14],
        [disclosure.heightAnchor constraintEqualToConstant:14],
        [icon.centerXAnchor constraintEqualToAnchor:plate.centerXAnchor], [icon.centerYAnchor constraintEqualToAnchor:plate.centerYAnchor],
        [row.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:14],
        [row.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-16],
        [row.topAnchor constraintEqualToAnchor:button.topAnchor constant:12],
        [row.bottomAnchor constraintEqualToAnchor:button.bottomAnchor constant:-12],
    ]];
    return button;
}

- (void)addHubStyles:(UIStackView *)stack {
    [stack setCustomSpacing:19 afterView:_frameStrip];
    [stack addArrangedSubview:[self hubHeader:CLDLocalized(@"Name style", @"Оформление ника", @"名前のスタイル")]];
    CLDTheme *theme = CLDTheme.shared;
    UIStackView *group = [UIStackView new];
    group.axis = UILayoutConstraintAxisVertical;
    group.backgroundColor = theme.surface;
    group.layer.cornerRadius = 21;
    group.layer.cornerCurve = kCACornerCurveContinuous;
    group.layer.borderColor = theme.hairline.CGColor;
    group.layer.borderWidth = 0.5;
    [stack addArrangedSubview:group];
    _badgeCount = CLDWardrobeLabel(@"0", theme.textMuted, 14, UIFontWeightMedium);
    _badgeToggle = [self hubRow:CLDLocalized(@"Visible badges", @"Видимые бейджи", @"表示するバッジ")
        icon:@"sparkles" detail:_badgeCount action:@selector(toggleBadges)];
    [group addArrangedSubview:_badgeToggle];
    _badgeList = [UIStackView new];
    _badgeList.axis = UILayoutConstraintAxisVertical;
    _badgeList.spacing = 4;
    _badgeList.layoutMarginsRelativeArrangement = YES;
    _badgeList.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(2, 10, 12, 10);
    [self addBadgesTo:_badgeList];
    _badgeList.hidden = YES;
    [group addArrangedSubview:_badgeList];
    UIView *divider = [UIView new];
    divider.backgroundColor = theme.hairline;
    [divider.heightAnchor constraintEqualToConstant:0.5].active = YES;
    [group addArrangedSubview:divider];
    _gradientPreview = [UIImageView new];
    _gradientPreview.layer.cornerRadius = 7.5;
    _gradientPreview.clipsToBounds = YES;
    [_gradientPreview.widthAnchor constraintEqualToConstant:45].active = YES;
    [_gradientPreview.heightAnchor constraintEqualToConstant:15].active = YES;
    _gradientToggle = [self hubRow:CLDLocalized(@"Nickname gradient", @"Градиент ника", @"名前のグラデーション")
        icon:@"paintbrush" detail:_gradientPreview action:@selector(choosePalette)];
    [group addArrangedSubview:_gradientToggle];
    if (_appearancePresets) [stack addArrangedSubview:[self buttonWithTitle:
        CLDLocalized(@"Appearance presets", @"Образы", @"外観プリセット")
        image:[UIImage systemImageNamed:@"rectangle.stack"] action:@selector(openLooks)]];
}

- (void)toggleBadges {
    _badgeList.hidden = !_badgeList.hidden;
    _badgeDisclosure.transform = _badgeList.hidden ? CGAffineTransformIdentity : CGAffineTransformMakeRotation(M_PI_2);
    [self updatePreview];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, _badgeToggle);
}

- (void)choosePalette {
    if (_busy || ![_uid isEqualToString:CLDRegistry.shared.currentUID]) return;
    NSArray<CLDBadgeDef *> *defs = [CLDRegistry.shared nicknamePalettesForUID:_uid];
    if (!defs.count) {
        [self showStatus:CLDLocalized(@"You have no granted nickname palettes yet.",
            @"Тебе пока не выдали палитры для ника.", @"名前のパレットはまだ付与されていません。")];
        return;
    }
    NSMutableArray *titles = [@[CLDLocalized(@"Automatic", @"Автоматически", @"自動"),
                                CLDLocalized(@"Off", @"Выключить", @"オフ")] mutableCopy];
    NSMutableArray *images = [@[[UIImage systemImageNamed:@"wand.and.stars"], [UIImage systemImageNamed:@"circle.slash"]] mutableCopy];
    NSInteger selection = _gradientOn ? 0 : 1;
    for (CLDBadgeDef *d in defs) {
        if (_gradientOn && [d.bid isEqualToString:_palette]) selection = (NSInteger)titles.count;
        [titles addObject:d.title ?: d.bid];
        [images addObject:CLDWardrobeGradientImage([CLDTheme colorFromHex:d.c1], [CLDTheme colorFromHex:d.c2], CGSizeMake(30, 20))];
    }
    __weak CLDProfileWardrobe *weakSelf = self;
    [CLDSheet showOptionsFrom:self title:_gradientToggle.accessibilityLabel options:titles images:images selected:selection
                       onPick:^(NSInteger i) {
        CLDProfileWardrobe *self = weakSelf;
        if (!self || i < 0 || (NSUInteger)i >= titles.count || ![self->_uid isEqualToString:CLDRegistry.shared.currentUID]) return;
        self->_gradientOn = i != 1;
        if (i != 1) self->_palette = i == 0 ? @"" : defs[(NSUInteger)i - 2].bid;
        [self showStatus:nil];
        [self updatePreview];
    }];
}

- (void)addFramesTo:(UIStackView *)stack {
    CLDTheme *theme = CLDTheme.shared;
    UILabel *heading = CLDWardrobeLabel(CLDLocalized(@"Your frames", @"Твои рамки", @"所持フレーム"), theme.textPrimary, 17, UIFontWeightSemibold);
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    [stack addArrangedSubview:heading];
    if (_frames.count == 1) {
        [stack addArrangedSubview:CLDWardrobeLabel(CLDLocalized(@"You haven't unlocked a frame yet.",
            @"У тебя пока нет рамок.", @"まだフレームを所持していません。"),
            theme.textMuted, 14, UIFontWeightRegular)];
        return;
    }
    for (NSUInteger i = 0; i < _frames.count; i++) {
        NSString *frame = _frames[i];
        UIButton *button = [self buttonWithTitle:CLDWardrobeFrameTitle(frame) image:CLDWardrobeFrameThumbnail(frame) action:@selector(pickFrame:)];
        button.tag = (NSInteger)i;
        [stack addArrangedSubview:button];
        [_frameButtons addObject:button];
    }
}

- (void)addFrameCollectionTo:(UIStackView *)stack {
    UIButton *toggle = [self buttonWithTitle:CLDLocalized(@"Frame collection", @"Коллекция рамок", @"フレームコレクション")
                                        image:[UIImage systemImageNamed:@"chevron.right"] action:@selector(toggleFrameCollection:)];
    [stack addArrangedSubview:toggle];
    _frameCollection = [UIStackView new];
    _frameCollection.axis = UILayoutConstraintAxisVertical;
    _frameCollection.spacing = 8;
    _frameCollection.hidden = YES;
    [stack addArrangedSubview:_frameCollection];
}

- (void)toggleFrameCollection:(UIButton *)button {
    if (!_frameCollection.arrangedSubviews.count) {
        CLDTheme *theme = CLDTheme.shared;
        UILabel *hint = CLDWardrobeLabel(CLDLocalized(@"Earn a frame for contributions or check /shop in the KyoTok Telegram bot to support the project.",
            @"Рамки можно получить за заслуги или за поддержку проекта через /shop в Telegram-боте KyoTok.",
            @"フレームは貢献への授与、またはKyoTokのTelegramボットの /shop からプロジェクトを支援すると入手できます。"),
            theme.textMuted, 14, UIFontWeightRegular);
        [_frameCollection addArrangedSubview:hint];
        for (NSString *frame in _lockedFrames) {
            UIImageView *art = [[UIImageView alloc] initWithImage:CLDWardrobeFrameThumbnail(frame)];
            art.contentMode = UIViewContentModeScaleAspectFit;
            [art.widthAnchor constraintEqualToConstant:36].active = YES;
            [art.heightAnchor constraintEqualToConstant:36].active = YES;
            UILabel *name = CLDWardrobeLabel(CLDAvatarFrameName(frame), theme.textPrimary, 15, UIFontWeightMedium);
            UIImageView *lock = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock"]];
            lock.tintColor = theme.textMuted;
            [lock setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
            UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[art, name, lock]];
            row.alignment = UIStackViewAlignmentCenter;
            row.spacing = 12;
            row.isAccessibilityElement = YES;
            row.accessibilityLabel = name.text;
            row.accessibilityValue = CLDLocalized(@"Locked", @"Закрыта", @"未所持");
            [_frameCollection addArrangedSubview:row];
        }
    }
    _frameCollection.hidden = !_frameCollection.hidden;
    if (_hub) {
        [button setImage:[UIImage systemImageNamed:_frameCollection.hidden ? @"lock" : @"chevron.down"] forState:UIControlStateNormal];
    } else {
        UIButtonConfiguration *configuration = button.configuration;
        configuration.image = [UIImage systemImageNamed:_frameCollection.hidden ? @"chevron.right" : @"chevron.down"];
        button.configuration = configuration;
    }
    button.accessibilityValue = _frameCollection.hidden ? CLDLocalized(@"Collapsed", @"Свёрнута", @"折りたたみ")
        : CLDLocalized(@"Expanded", @"Развёрнута", @"展開中");
}

- (void)addBadgesTo:(UIStackView *)stack {
    CLDTheme *theme = CLDTheme.shared;
    if (!_hub) {
        UILabel *heading = CLDWardrobeLabel(CLDLocalized(@"Visible badges", @"Видимые бейджи", @"表示するバッジ"), theme.textPrimary, 17, UIFontWeightSemibold);
        heading.accessibilityTraits |= UIAccessibilityTraitHeader;
        [stack addArrangedSubview:heading];
    }
    if (!_badges.count) {
        [stack addArrangedSubview:CLDWardrobeLabel(CLDLocalized(@"You have no granted badges yet.",
            @"Тебе пока не выдали бейджи.", @"授与されたバッジはまだありません。"), theme.textMuted, 14, UIFontWeightRegular)];
        return;
    }
    for (NSUInteger i = 0; i < _badges.count; i++) {
        CLDBadgeDef *badge = _badges[i];
        UIStackView *row = [UIStackView new];
        row.layoutMarginsRelativeArrangement = YES;
        row.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(8, 12, 8, 12);
        row.backgroundColor = theme.surface;
        row.layer.cornerRadius = 12;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 10;
        UIImageView *symbol = [[UIImageView alloc] initWithImage:CLDBadgeSymbol(badge, 24)];
        symbol.tintColor = [CLDTheme colorFromHex:badge.c1];
        symbol.contentMode = UIViewContentModeScaleAspectFit;
        [row addArrangedSubview:symbol];
        [symbol.widthAnchor constraintEqualToConstant:24].active = YES;
        [symbol.heightAnchor constraintEqualToConstant:24].active = YES;
        UILabel *title = CLDWardrobeLabel(badge.title, theme.textPrimary, 15, UIFontWeightMedium);
        title.isAccessibilityElement = NO;
        [row addArrangedSubview:title];
        UISwitch *control = [UISwitch new];
        control.onTintColor = theme.accentBright;
        control.accessibilityLabel = badge.title;
        control.tag = (NSInteger)i;
        [control setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [control setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [control addTarget:self action:@selector(changeBadge:) forControlEvents:UIControlEventValueChanged];
        [row addArrangedSubview:control];
        [_badgeSwitches addObject:control];
        [stack addArrangedSubview:row];
    }
}

- (BOOL)paletteChanged {
    return _hub && _uid.length && (_gradientOn != _originalGradientOn || ![_palette isEqualToString:_originalPalette]);
}

- (BOOL)hasChanges {
    return ![_frame isEqualToString:_originalFrame] || ![_visible isEqualToSet:_originalVisible] || self.paletteChanged;
}

- (void)refreshHubRows {
    _badgeCount.text = [NSString stringWithFormat:@"%lu", (unsigned long)_visible.count];
    _badgeToggle.accessibilityValue = [NSString stringWithFormat:@"%@, %@", _badgeCount.text,
        _badgeList.hidden ? CLDLocalized(@"Collapsed", @"Свёрнута", @"折りたたみ")
                          : CLDLocalized(@"Expanded", @"Развёрнута", @"展開中")];
    _gradientToggle.enabled = _badgeToggle.enabled = !_busy;
    CLDBadgeDef *selected = nil, *latest = nil, *issued = nil;
    for (CLDBadgeDef *d in [CLDRegistry.shared nicknamePalettesForUID:_uid]) {
        if ([d.bid isEqualToString:_palette]) selected = d;
        if ([d.bid isEqualToString:@"_issued"]) issued = d;
        if (!latest || [d.grantedAt ?: NSDate.distantPast compare:latest.grantedAt ?: NSDate.distantPast] != NSOrderedAscending) latest = d;
    }
    CLDBadgeDef *palette = _gradientOn ? (selected ?: issued ?: latest) : nil;
    UIColor *a = palette ? [CLDTheme colorFromHex:palette.c1] : CLDTheme.shared.surface2;
    UIColor *b = palette ? [CLDTheme colorFromHex:palette.c2] : CLDTheme.shared.surface2;
    _gradientPreview.image = CLDWardrobeGradientImage(a, b, CGSizeMake(45, 15));
    _gradientToggle.accessibilityValue = palette.title ?: CLDLocalized(@"Off", @"Выключено", @"オフ");
    _nickLabel.textColor = palette ? a : CLDTheme.shared.textPrimary;
}

- (void)updatePreview {
    _avatar.frameKind = CLDAvatarFrameKind(_frame);
    _frameCaption.text = CLDWardrobeFrameTitle(_frame);
    NSArray<CLDBadgeDef *> *visible = [_badges filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(CLDBadgeDef *badge, __unused NSDictionary *bindings) {
        return [self->_visible containsObject:badge.bid];
    }]];
    [_badgePreview applyBadges:visible];
    _badgeLine.hidden = !visible.count;
    _badgeWidth.constant = [_badgePreview widthForHeight:22 maxWidth:104];
    _badgeCaption.text = visible.count
        ? [NSString stringWithFormat:CLDLocalized(@"Visible badges · %lu", @"Видимые бейджи · %lu", @"表示バッジ · %lu"), (unsigned long)visible.count]
        : CLDLocalized(@"No visible badges", @"Нет видимых бейджей", @"表示するバッジはありません");
    for (UIButton *button in _frameButtons) {
        BOOL selected = [_frames[(NSUInteger)button.tag] isEqualToString:_frame];
        if (!_hub) {
            UIButtonConfiguration *configuration = button.configuration;
            configuration.baseForegroundColor = selected ? CLDTheme.shared.accentPillFg : CLDTheme.shared.textPrimary;
            configuration.baseBackgroundColor = selected ? CLDTheme.shared.accentPillBg : CLDTheme.shared.surface2;
            button.configuration = configuration;
        }
        button.selected = selected;
        button.accessibilityTraits = selected ? (button.accessibilityTraits | UIAccessibilityTraitSelected)
            : (button.accessibilityTraits & ~UIAccessibilityTraitSelected);
        button.enabled = !_busy;
    }
    for (UISwitch *control in _badgeSwitches) {
        control.on = [_visible containsObject:_badges[(NSUInteger)control.tag].bid];
        control.enabled = !_busy;
    }
    if (_hub && _uid.length) [self refreshHubRows];
    NSArray<NSNumber *> *states = @[@(!_busy), @(!_busy && self.hasChanges), @(!_busy && self.hasChanges && _uid.length)];
    for (NSUInteger i = 0; i < _footer.count; i++) {
        UIControl *control = _footer[i];
        control.enabled = states[i].boolValue;
        control.alpha = control.enabled ? 1 : 0.45;
    }
}

- (void)pickFrame:(UIButton *)button {
    _frame = _frames[(NSUInteger)button.tag];
    [self showStatus:nil];
    [self updatePreview];
}

- (void)changeBadge:(UISwitch *)control {
    NSString *bid = _badges[(NSUInteger)control.tag].bid;
    if (control.isOn && _visible.count >= CLDWardrobeBadgeLimit) {
        [self showStatus:CLDLocalized(@"Show up to 29 badges at once.", @"Можно показывать до 29 бейджей.", @"表示できるバッジは最大29個です。")];
    } else {
        if (control.isOn) [_visible addObject:bid];
        else [_visible removeObject:bid];
        [self showStatus:nil];
    }
    [self updatePreview];
}

- (void)showStatus:(NSString *)message {
    _status.text = message;
    _status.hidden = !message.length;
    if (message.length) {
        [self.view layoutIfNeeded];
        [_scroll scrollRectToVisible:[_status convertRect:_status.bounds toView:_scroll] animated:!UIAccessibilityIsReduceMotionEnabled()];
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);
    }
}

- (void)reset {
    _frame = _originalFrame;
    _palette = _originalPalette;
    _gradientOn = _originalGradientOn;
    _visible = [_originalVisible mutableCopy];
    [self showStatus:nil];
    [self updatePreview];
}

- (void)cancel { if (!_busy) [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)openGradient { [self leaveFor:_manageGradient]; }
- (void)openLooks { [self leaveFor:_appearancePresets]; }

- (void)leaveFor:(dispatch_block_t)action {
    if (_busy || !action) return;
    if (!self.hasChanges) { [self dismissViewControllerAnimated:YES completion:action]; return; }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Discard preview changes?",
        @"Сбросить изменения предпросмотра?", @"プレビューの変更を破棄しますか？") message:nil preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Keep editing", @"Продолжить редактирование", @"編集を続ける")
                                               style:UIAlertActionStyleCancel handler:nil]];
    [sheet addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Discard", @"Сбросить", @"破棄") style:UIAlertActionStyleDestructive
                                               handler:^(__unused UIAlertAction *item) { [self dismissViewControllerAnimated:YES completion:action]; }]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)apply {
    if (_busy || !self.hasChanges || !_uid.length) return;
    if (![_uid isEqualToString:CLDRegistry.shared.currentUID]) {
        [self showStatus:CLDLocalized(@"Your account changed. Reopen the wardrobe.",
            @"Аккаунт сменился. Открой гардероб заново.", @"アカウントが切り替わりました。装飾画面を開き直してください。")];
        return;
    }
    _busy = YES;
    [self updatePreview];
    BOOL changedFrame = ![_frame isEqualToString:_originalFrame];
    if (!changedFrame && [_visible isEqualToSet:_originalVisible]) {
        [self finish:YES message:nil];
        return;
    }
    if ((changedFrame || CLDVerifyAvailable()) && !CLDVerifyToken(_uid).length) {
        __weak CLDProfileWardrobe *weakSelf = self;
        CLDVerifyPresent(self, ^(BOOL verified) {
            CLDProfileWardrobe *self = weakSelf;
            if (!self) return;
            if (verified) [self publish];
            else { self->_busy = NO; [self updatePreview]; }
        });
    } else [self publish];
}

- (void)publish {
    CLDRegistry *registry = CLDRegistry.shared;
    if (![_uid isEqualToString:registry.currentUID]) {
        [self finish:NO message:CLDLocalized(@"Your account changed. Reopen the wardrobe.",
            @"Аккаунт сменился. Открой гардероб заново.", @"アカウントが切り替わりました。装飾画面を開き直してください。")];
        return;
    }
    NSMutableDictionary *changes = [NSMutableDictionary dictionary];
    if (![_frame isEqualToString:_originalFrame]) {
        if (![_frame isEqualToString:CLDWardrobeNoFrame] && ![[registry frameIDsForUID:_uid] containsObject:_frame]) {
            [self finish:NO message:CLDLocalized(@"This frame is no longer available.", @"Эта рамка больше недоступна.", @"このフレームは利用できなくなりました。")];
            return;
        }
        changes[@"framePick"] = _frame;
    }

    NSMutableSet<NSString *> *shown = [_visible mutableCopy];
    [shown minusSet:_originalVisible];
    NSMutableSet<NSString *> *hidden = [_originalVisible mutableCopy];
    [hidden minusSet:_visible];
    if (shown.count || hidden.count) {
        NSArray *storedOrder = CLDWardrobeOrder(_uid);
        NSArray<CLDBadgeDef *> *live = CLDWardrobeBadges(_uid, storedOrder);
        NSSet *owned = [NSSet setWithArray:[live valueForKey:@"bid"]];
        if (![shown isSubsetOfSet:owned]) {
            [self finish:NO message:CLDLocalized(@"An edited badge is no longer available.", @"Один из выбранных бейджей больше недоступен.", @"変更したバッジを利用できなくなりました。")];
            return;
        }
        NSMutableSet<NSString *> *selected = [CLDWardrobeVisible(live, storedOrder) mutableCopy];
        [selected unionSet:shown];
        [selected minusSet:hidden];
        if (selected.count > CLDWardrobeBadgeLimit) {
            [self finish:NO message:CLDLocalized(@"Show up to 29 badges at once.", @"Можно показывать до 29 бейджей.", @"表示できるバッジは最大29個です。")];
            return;
        }
        NSMutableArray<NSString *> *publishedOrder = [NSMutableArray array];
        for (CLDBadgeDef *badge in live) if ([selected containsObject:badge.bid]) [publishedOrder addObject:badge.bid];
        changes[@"order"] = [publishedOrder arrayByAddingObject:@"_v"];
    }
    [self showStatus:CLDLocalized(@"Applying changes…", @"Применяю изменения…", @"変更を適用中…")];
    __weak CLDProfileWardrobe *weakSelf = self;
    CLDSocialPublishMe(changes, ^(BOOL ok, NSString *message) {
        CLDProfileWardrobe *self = weakSelf;
        if (!self) return;
        if ([self->_uid isEqualToString:registry.currentUID]) [self finish:ok message:message];
        else [self finish:NO message:CLDLocalized(@"Your account changed. Reopen the wardrobe.",
            @"Аккаунт сменился. Открой гардероб заново.", @"アカウントが切り替わりました。装飾画面を開き直してください。")];
    });
}

- (void)finish:(BOOL)ok message:(NSString *)message {
    _busy = NO;
    if (ok && self.paletteChanged) {
        CLDRegistry *registry = CLDRegistry.shared;
        NSArray *palettes = [registry nicknamePalettesForUID:_uid];
        if (![_uid isEqualToString:registry.currentUID] ||
            (_gradientOn && (!palettes.count || (_palette.length && ![[palettes valueForKey:@"bid"] containsObject:_palette])))) {
            ok = NO;
            message = CLDLocalized(@"Palette unavailable. Reopen the wardrobe.",
                @"Палитра недоступна. Открой гардероб заново.", @"パレットが使えません。装飾画面を開き直してください。");
        } else {
            [registry setNicknamePalette:_palette enabled:_gradientOn];
            [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
        }
    }
    if (ok) {
        [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        [self dismissViewControllerAnimated:YES completion:_didSave];
        return;
    }
    [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeError];
    [self showStatus:message.length ? message : CLDLocalized(@"Could not apply changes. Try again.",
        @"Не удалось применить изменения. Попробуй ещё раз.", @"変更を適用できませんでした。もう一度お試しください。")];
    [self updatePreview];
}

@end

void CLDPresentProfileWardrobe(UIViewController *presenter, UIImage *avatar, dispatch_block_t manageGradient,
                              dispatch_block_t appearancePresets, dispatch_block_t didSave) {
    if (!presenter) return;
    CLDProfileWardrobe *editor = [[CLDProfileWardrobe alloc] initWithAvatar:avatar gradient:manageGradient
                                                                    looks:appearancePresets saved:didSave];
    CLDPresentEditor(editor, presenter);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
