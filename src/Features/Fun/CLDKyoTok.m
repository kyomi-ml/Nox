// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDKyoTok.h"
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDSheet.h"

BOOL CLDModDisabled(void);

BOOL CLDKyoTokEnabled(void) {
    return !CLDModDisabled() && [CLDSettings.shared boolForKey:@"feature.kyotok"];
}

void CLDKyoTokInit(void) {
}

UIView *CLDKyoTokHeroBanner(void) {
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 74)];
    card.backgroundColor = [UIColor colorWithRed:0.04 green:0.03 blue:0.06 alpha:1.0];
    card.layer.cornerRadius = 18;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [UIColor colorWithRed:0.77 green:0.65 blue:1.0 alpha:0.55].CGColor;

    UIImageView *badge = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"crown.fill"]];
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    badge.tintColor = [UIColor colorWithRed:0.77 green:0.65 blue:1.0 alpha:1.0];

    UILabel *title = [[UILabel alloc] init];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"KyoTok • Haimyia Senpai";
    title.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    title.textColor = UIColor.whiteColor;

    UILabel *sub = [[UILabel alloc] init];
    sub.translatesAutoresizingMaskIntoConstraints = NO;
    sub.text = CLDL(@"Главный герой: Haimyia семпай · все модули активны");
    sub.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    sub.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];

    [card addSubview:badge];
    [card addSubview:title];
    [card addSubview:sub];

    [NSLayoutConstraint activateConstraints:@[
        [badge.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [badge.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [badge.widthAnchor constraintEqualToConstant:26],
        [badge.heightAnchor constraintEqualToConstant:26],
        [title.leadingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:12],
        [title.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [title.topAnchor constraintEqualToAnchor:card.topAnchor constant:15],
        [sub.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [sub.trailingAnchor constraintEqualToAnchor:title.trailingAnchor],
        [sub.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:4],
    ]];
    return card;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
