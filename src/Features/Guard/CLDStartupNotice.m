// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDStartupNotice.h"
#import "CLDTheme.h"
#import "CLDVersion.h"

@interface CLDNoticeBackground : UIView
@end

@implementation CLDNoticeBackground
+ (Class)layerClass { return CAGradientLayer.class; }
@end

static UILabel *CLDNoticeLabel(NSString *text, UIFontTextStyle style, UIColor *color) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.font = [UIFont preferredFontForTextStyle:style];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    [label setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    return label;
}

static UIButton *CLDNoticeButton(NSString *title, UIColor *accent, BOOL filled, dispatch_block_t action) {
    UIButtonConfiguration *style = filled ? UIButtonConfiguration.filledButtonConfiguration : UIButtonConfiguration.tintedButtonConfiguration;
    style.title = title;
    style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    style.baseForegroundColor = filled ? [CLDTheme colorFromHex:0x07130B] : [CLDTheme colorFromHex:0xE2F4E7];
    style.baseBackgroundColor = filled ? accent : [CLDTheme colorFromHex:0x20382A];
    style.contentInsets = NSDirectionalEdgeInsetsMake(13, 16, 13, 16);
    UIButton *button = [UIButton buttonWithConfiguration:style primaryAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        if (action) action();
    }]];
    button.titleLabel.numberOfLines = 0;
    button.titleLabel.textAlignment = NSTextAlignmentCenter;
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:48].active = YES;
    return button;
}

static UIWindowScene *CLDNoticeScene(void) {
    UIWindowScene *available = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        for (UIWindow *window in windowScene.windows) if (window.isKeyWindow) return windowScene;
        available = windowScene;
    }
    return available;
}

UIWindow *CLDMakeStartupNotice(CGFloat level, NSString *symbol, NSString *title, NSString *message,
                              NSString *primaryTitle, dispatch_block_t primary,
                              NSString *secondaryTitle, dispatch_block_t secondary) {
    UIWindowScene *scene = CLDNoticeScene();
    if (!scene) return nil;
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    window.windowLevel = level;
    window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    UIViewController *controller = [UIViewController new];
    window.rootViewController = controller;

    UIColor *accent = CLDTheme.shared.accentBright;
    CLDNoticeBackground *background = [CLDNoticeBackground new];
    controller.view = background;
    background.accessibilityViewIsModal = YES;
    CAGradientLayer *ink = (CAGradientLayer *)background.layer;
    ink.type = kCAGradientLayerRadial;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    ink.startPoint = CGPointMake(0.5, 0.39);
    ink.endPoint = CGPointMake(1, 0.88);
    ink.colors = @[(__bridge id)[accent colorWithAlphaComponent:0.19].CGColor,
                   (__bridge id)UIColor.blackColor.CGColor];

    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [background addSubview:scroll];
    UIView *content = [UIView new];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:content];

    UIVisualEffectView *card = [[UIVisualEffectView alloc] initWithEffect:[CLDTheme glassEffectTint:accent clear:NO interactive:NO]];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = 30;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = [accent colorWithAlphaComponent:0.38].CGColor;
    card.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    card.clipsToBounds = YES;
    [content addSubview:card];

    UIImageSymbolConfiguration *markStyle = [UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightMedium];
    UIImageView *mark = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:markStyle]];
    mark.tintColor = accent;
    mark.contentMode = UIViewContentModeScaleAspectFit;
    mark.isAccessibilityElement = NO;
    [mark.heightAnchor constraintEqualToConstant:44].active = YES;
    UILabel *heading = CLDNoticeLabel(title, UIFontTextStyleTitle2, [CLDTheme colorFromHex:0xEDF9F0]);
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    UILabel *body = CLDNoticeLabel(message, UIFontTextStyleBody, [CLDTheme colorFromHex:0xBED1C3]);
    UILabel *version = CLDNoticeLabel(CLDCurrentReleaseLabel(), UIFontTextStyleFootnote, [CLDTheme colorFromHex:0xA9DEB7]);

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[mark, heading, body, version,
        CLDNoticeButton(primaryTitle, accent, YES, primary)]];
    if (secondaryTitle.length) [stack addArrangedSubview:CLDNoticeButton(secondaryTitle, accent, NO, secondary)];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    [stack setCustomSpacing:21 afterView:version];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card.contentView addSubview:stack];

    UILayoutGuide *safe = background.safeAreaLayoutGuide;
    NSLayoutConstraint *height = [content.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor];
    height.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *width = [card.widthAnchor constraintEqualToAnchor:content.widthAnchor constant:-32];
    width.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor], [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor], [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [content.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [content.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [content.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
        [content.heightAnchor constraintGreaterThanOrEqualToAnchor:scroll.frameLayoutGuide.heightAnchor], height,
        [card.centerXAnchor constraintEqualToAnchor:content.centerXAnchor], [card.centerYAnchor constraintEqualToAnchor:content.centerYAnchor],
        [card.topAnchor constraintGreaterThanOrEqualToAnchor:content.topAnchor constant:16],
        [card.bottomAnchor constraintLessThanOrEqualToAnchor:content.bottomAnchor constant:-16],
        [card.widthAnchor constraintLessThanOrEqualToAnchor:content.widthAnchor constant:-32],
        [card.widthAnchor constraintLessThanOrEqualToConstant:448], width,
        [stack.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:24],
        [stack.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:22],
        [stack.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-22],
    ]];
    return window;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
