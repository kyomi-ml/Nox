// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDDownloadHUD.h"
#import "CLDTheme.h"
#import "CLDSettings.h"
#import "CLDSurfaceView.h"
#import "CLDSparkChip.h"
#import <math.h>

@interface CLDDownloadHUD ()
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) CLDSurfaceView *card;
@property (nonatomic, strong) CLDSparkChip *chip;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *percentLabel;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, copy) NSString *headline;
@property (nonatomic, copy) NSString *detail;
@property (nonatomic) BOOL terminal;
@end

@implementation CLDDownloadHUD

+ (instancetype)showInKeyWindow {
    CLDDownloadHUD *hud = [CLDDownloadHUD new];
    if (NSThread.isMainThread) [hud build];
    else dispatch_async(dispatch_get_main_queue(), ^{ [hud build]; });
    return hud;
}

- (UIWindowScene *)foregroundScene {
    UIWindowScene *visible = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *window in windowScene.windows) if (window.isKeyWindow) return windowScene;
            visible = windowScene;
        } else if (!visible && scene.activationState == UISceneActivationStateForegroundInactive) {
            visible = windowScene;
        }
    }
    return visible;
}

- (UILabel *)labelWithFont:(UIFont *)font color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 2;
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}

- (void)build {
    if (self.window || self.terminal) return;
    UIWindowScene *scene = [self foregroundScene];
    if (!scene) return;
    CLDTheme *theme = CLDTheme.shared;
    self.window = [[UIWindow alloc] initWithWindowScene:scene];
    self.window.windowLevel = UIWindowLevelAlert + 1;
    self.window.backgroundColor = UIColor.clearColor;
    self.window.userInteractionEnabled = NO;
    self.window.rootViewController = [UIViewController new];
    UIView *root = self.window.rootViewController.view;
    root.backgroundColor = UIColor.clearColor;

    self.card = [[CLDSurfaceView alloc] initWithRadius:20];
    self.card.elevated = YES;
    self.card.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self.card];
    UIView *body = self.card.contentView;

    self.chip = [[CLDSparkChip alloc] initWithSymbol:@"arrow.down.to.line" soft:YES];
    self.chip.translatesAutoresizingMaskIntoConstraints = NO;
    self.chip.accessibilityElementsHidden = YES;
    [body addSubview:self.chip];
    self.titleLabel = [self labelWithFont:[theme bodyFontOfSize:15 weight:UIFontWeightSemibold] color:theme.textPrimary];
    self.subtitleLabel = [self labelWithFont:[theme bodyFontOfSize:12 weight:UIFontWeightRegular] color:theme.textMuted];
    self.titleLabel.text = self.headline;
    self.subtitleLabel.text = self.detail;
    self.subtitleLabel.hidden = !self.detail.length;
    self.percentLabel = [self labelWithFont:[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold]
                                    color:theme.accentBright];
    self.percentLabel.numberOfLines = 1;
    self.percentLabel.textAlignment = NSTextAlignmentRight;
    self.percentLabel.hidden = YES;
    [self.percentLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *headline = [[UIStackView alloc] initWithArrangedSubviews:@[self.titleLabel, self.percentLabel]];
    headline.axis = UILayoutConstraintAxisHorizontal;
    headline.alignment = UIStackViewAlignmentFirstBaseline;
    headline.spacing = 12;

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.progressTintColor = theme.accentBright;
    self.progressView.trackTintColor = [theme.accentBright colorWithAlphaComponent:0.19];
    self.progressView.isAccessibilityElement = NO;
    NSLayoutConstraint *trackHeight = [self.progressView.heightAnchor constraintEqualToConstant:3];
    trackHeight.priority = UILayoutPriorityRequired - 1;
    trackHeight.active = YES;
    UIStackView *contents = [[UIStackView alloc] initWithArrangedSubviews:@[headline, self.subtitleLabel, self.progressView]];
    contents.axis = UILayoutConstraintAxisVertical;
    contents.spacing = 5;
    contents.translatesAutoresizingMaskIntoConstraints = NO;
    [body addSubview:contents];

    UILayoutGuide *safe = root.safeAreaLayoutGuide;
    NSLayoutConstraint *fill = [self.card.widthAnchor constraintEqualToAnchor:safe.widthAnchor constant:-28];
    fill.priority = UILayoutPriorityDefaultHigh;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [NSLayoutConstraint activateConstraints:@[
        fill,
        [self.card.widthAnchor constraintLessThanOrEqualToConstant:420],
        [self.card.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [self.card.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-59],
        [self.chip.leadingAnchor constraintEqualToAnchor:body.leadingAnchor constant:13],
        [self.chip.centerYAnchor constraintEqualToAnchor:body.centerYAnchor],
        [self.chip.widthAnchor constraintEqualToConstant:35],
        [self.chip.heightAnchor constraintEqualToAnchor:self.chip.widthAnchor],
        [contents.leadingAnchor constraintEqualToAnchor:self.chip.trailingAnchor constant:11],
        [contents.trailingAnchor constraintEqualToAnchor:body.trailingAnchor constant:-14],
        [contents.topAnchor constraintEqualToAnchor:body.topAnchor constant:12],
        [contents.bottomAnchor constraintEqualToAnchor:body.bottomAnchor constant:-12],
        [body.heightAnchor constraintGreaterThanOrEqualToConstant:64],
    ]];

    self.window.hidden = NO;
    if ([self reducesMotion]) return;
    self.card.alpha = 0;
    self.card.transform = CGAffineTransformMakeTranslation(0, 8);
    [UIView animateWithDuration:0.20 animations:^{
        self.card.alpha = 1;
        self.card.transform = CGAffineTransformIdentity;
    }];
}

- (BOOL)reducesMotion {
    return UIAccessibilityIsReduceMotionEnabled() || [CLDSettings.shared boolForKey:@"cld.reduceMotion"];
}

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self setTitle:title subtitle:subtitle]; });
        return;
    }
    if (self.terminal) return;
    self.headline = title;
    self.detail = subtitle;
    if (!self.window) [self build];
    self.titleLabel.text = title;
    self.subtitleLabel.text = subtitle;
    self.subtitleLabel.hidden = !subtitle.length;
}

- (void)setProgress:(double)fraction {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self setProgress:fraction]; });
        return;
    }
    if (self.terminal) return;
    if (!self.window) [self build];
    if (!isfinite(fraction) || fraction < 0) {
        self.percentLabel.hidden = YES;
        [self.progressView setProgress:0 animated:NO];
        return;
    }
    float progress = (float)MIN(1, fraction);
    if (!self.percentLabel.hidden && fabs(self.progressView.progress - progress) < 0.006) return;
    self.percentLabel.hidden = NO;
    self.percentLabel.text = [NSString stringWithFormat:@"%d%%", (int)lround(progress * 100)];
    [self.progressView setProgress:progress animated:![self reducesMotion] && progress >= self.progressView.progress];
}

- (void)finishWithTitle:(NSString *)title subtitle:(NSString *)subtitle {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self finishWithTitle:title subtitle:subtitle]; });
        return;
    }
    [self finish:YES title:title subtitle:subtitle];
}

- (void)failWithTitle:(NSString *)title {
    [self failWithTitle:title subtitle:nil];
}

- (void)failWithTitle:(NSString *)title subtitle:(NSString *)subtitle {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self failWithTitle:title subtitle:subtitle]; });
        return;
    }
    [self finish:NO title:title subtitle:subtitle];
}

- (void)hideForShareSheet {
    self.window.hidden = YES;
}

- (void)finish:(BOOL)success title:(NSString *)title subtitle:(NSString *)subtitle {
    if (self.terminal) return;
    [self setTitle:title subtitle:subtitle];
    self.window.hidden = NO;
    self.terminal = YES;
    self.chip.glyph.image = [UIImage systemImageNamed:success ? @"checkmark" : @"exclamationmark.triangle"];
    self.percentLabel.hidden = YES;
    self.progressView.hidden = !success;
    if (success) [self.progressView setProgress:1 animated:![self reducesMotion]];
    if (UIAccessibilityIsVoiceOverRunning() && self.window) {
        NSString *announcement = subtitle.length ? [NSString stringWithFormat:@"%@. %@", title, subtitle] : title;
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, announcement);
    }
    NSTimeInterval delay = success ? 1.5 : 1.65;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        void (^remove)(void) = ^{ self.window.hidden = YES; self.window = nil; };
        if ([self reducesMotion]) { remove(); return; }
        [UIView animateWithDuration:0.18 animations:^{ self.card.alpha = 0; }
                          completion:^(__unused BOOL completed) { remove(); }];
    });
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
