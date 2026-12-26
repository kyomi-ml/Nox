// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDControlSheets.h"
#import "CLDAccentBackdrop.h"
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDSettings.h"

typedef NS_ENUM(NSInteger, CLDPanelKind) { CLDIconPanel, CLDTrackPanel, CLDPartyPanel };
static UIColor *ink(unsigned rgb) { return [CLDTheme colorFromHex:rgb]; }
static UIColor *accentInk(void) { return ink(0xD4D4D4); }
static void roundView(UIView *v, CGFloat r) {
    v.clipsToBounds = YES;
    v.layer.cornerRadius = r;
    v.layer.cornerCurve = kCACornerCurveContinuous;
}
static UILabel *label(UIView *host, CGRect frame, NSString *s, CGFloat pt, BOOL bold, UIColor *color) {
    UILabel *l = [[UILabel alloc] initWithFrame:frame];
    l.font = [CLDTheme.shared bodyFontOfSize:pt weight:bold ? UIFontWeightSemibold : UIFontWeightRegular];
    l.text = s;
    l.textColor = color ?: ink(0xFFFFFF);
    l.adjustsFontSizeToFitWidth = YES;
    l.minimumScaleFactor = .72;
    [host addSubview:l];
    return l;
}
static UIImageView *art(UIView *host, CGRect frame, UIImage *image, CGFloat radius) {
    UIImageView *v = [[UIImageView alloc] initWithImage:image];
    v.contentMode = UIViewContentModeScaleAspectFill;
    v.frame = frame;
    roundView(v,radius);
    [host addSubview:v];
    return v;
}
static void track(UIView *v, CGRect rect, NSInteger style, BOOL moving, BOOL marks, CGFloat fraction, BOOL playing) {
    UIView *clip = [[UIView alloc] initWithFrame:rect];
    clip.clipsToBounds = YES;
    [v addSubview:clip];
    CGFloat width = rect.size.width;
    CGFloat cut = moving ? floor(width * fraction) : width;
    UIColor *color = style < 0 ? UIColor.whiteColor : style == 2 ? ink(0x79CDB2) : accentInk();
    if (moving) {
        UIView *base = [[UIView alloc] initWithFrame:CGRectMake(cut,11,width-cut,2)];
        base.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:.52];
        [clip addSubview:base];
        if (marks && style >= 0) for (int i=1;i<=3;i++) {
            UIView *tick = [[UIView alloc] initWithFrame:CGRectMake(width*i/4,8,1,8)];
            tick.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:.85];
            [clip addSubview:tick];
        }
    }
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0,0,cut,24)];
    line.clipsToBounds = YES;
    [clip addSubview:line];
    UIBezierPath *path = UIBezierPath.bezierPath;
    CGFloat period = moving ? 24 : 28;
    for (int x=0;x<=ceil(width+period);x++) {
        CGPoint p = CGPointMake(x,12+((style==0 || style==1) ? 5*sin(x*2*M_PI/period) : 0));
        if (x==0) [path moveToPoint:p]; else [path addLineToPoint:p];
    }
    CAShapeLayer *wave = CAShapeLayer.layer;
    wave.path = path.CGPath;
    wave.strokeColor = color.CGColor;
    wave.fillColor = UIColor.clearColor.CGColor;
    wave.lineWidth = 2.6;
    [line.layer addSublayer:wave];
    if (playing && moving && style == 0 && !UIAccessibilityIsReduceMotionEnabled() &&
        ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] && !NSProcessInfo.processInfo.isLowPowerModeEnabled) {
        CABasicAnimation *shift = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
        shift.fromValue = @0;
        shift.toValue = @(-period);
        shift.duration = 1.15;
        shift.repeatCount = HUGE_VALF;
        [wave addAnimation:shift forKey:@"flow"];
    }
    if (moving) {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(cut-6,6,12,12)];
        dot.backgroundColor = color;
        roundView(dot,6);
        [clip addSubview:dot];
    }
}

@interface CLDControlPanel : UIViewController
@property(nonatomic) CLDPanelKind kind;
@property(nonatomic,copy) NSArray<NSString *> *names;
@property(nonatomic,copy) NSArray<UIImage *> *images;
@property(nonatomic,copy) NSString *code;
@property(nonatomic,copy) void (^pick)(NSInteger);
@property(nonatomic,copy) dispatch_block_t changed;
@property(nonatomic) NSInteger choice;
@property(nonatomic) BOOL enabled, ticks;
@end

@implementation CLDControlPanel {
    UIScrollView *_scroll;
    UIView *_content;
    CGFloat _width;
    UIImageView *_hero;
    UIView *_meter;
    NSTimer *_demoTimer;
    UIButton *_play;
    UILabel *_clock;
    CGFloat _seconds;
    CFTimeInterval _started;
    UISlider *_scrub;
    NSMutableArray<UIButton *> *_options;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = ink(_kind==CLDPartyPanel ? 0x151515 : 0x000000);
    if (_kind!=CLDPartyPanel) CLDInstallAccentBackdrop(self.view);
    _scroll = [UIScrollView new];
    _scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:_scroll];
}
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)done {
    if (_kind==CLDTrackPanel) {
        [CLDSettings.shared importAll:@{@"feature.seekWave":@(_enabled),@"seekWave.ticks":@(_ticks),@"seekWave.style":@(_choice)}];
        [CLDSettings.shared flush];
        [self dismissViewControllerAnimated:YES completion:_changed];
    } else {
        NSInteger i = _choice;
        void (^pick)(NSInteger) = _pick;
        [self dismissViewControllerAnimated:YES completion:^{ if (pick) pick(i); }];
    }
}
- (void)choose:(UIButton *)b {
    _choice = b.tag;
    if (_kind==CLDPartyPanel) { [self done]; return; }
    [[UISelectionFeedbackGenerator new] selectionChanged];
    [self refresh];
}
- (void)toggle:(UISwitch *)s {
    if (s.tag) _ticks = s.on; else _enabled = s.on;
    [self refresh];
}
- (void)updateDemo {
    if (_demoTimer) _seconds = fmod(CACurrentMediaTime() - _started, 18);
    _clock.text = [NSString stringWithFormat:@"0:%02d", (int)_seconds];
    _scrub.value = _seconds;
    _scrub.accessibilityValue = _clock.text;
    CGFloat cut = _seconds * _meter.bounds.size.width / 18;
    UIView *clip = _meter.subviews.firstObject;
    if (clip.subviews.count < 3) return;
    UIView *line = clip.subviews[clip.subviews.count - 2];
    line.frame = CGRectMake(0,0,cut,24);
    clip.subviews.firstObject.frame = CGRectMake(cut,11,MAX(0,clip.bounds.size.width-cut),2);
    clip.subviews.lastObject.center = CGPointMake(cut,12);
}
- (void)configureMeter {
    for (UIView *v in _meter.subviews) [v removeFromSuperview];
    track(_meter,_meter.bounds,_enabled && [CLDSettings.shared boolForKey:@"feature.accentTint"] ? _choice : -1,YES,_ticks,_seconds/18,_demoTimer != nil);
    [_play setImage:[UIImage systemImageNamed:_demoTimer ? @"pause.circle.fill" : @"play.circle.fill"] forState:UIControlStateNormal];
    _play.accessibilityLabel = _demoTimer ? CLDLocalized(@"Pause", @"Пауза", @"一時停止") : CLDLocalized(@"Play sample", @"Запустить пример", @"サンプル再生");
    [self updateDemo];
}
- (void)seekDemo:(UISlider *)slider {
    _seconds = slider.value;
    _started = CACurrentMediaTime() - _seconds;
    [self updateDemo];
}
- (void)toggleDemo {
    if (_demoTimer) { [_demoTimer invalidate]; _demoTimer = nil; }
    else {
        _started = CACurrentMediaTime() - _seconds;
        __weak typeof(self) weakSelf = self;
        _demoTimer = [NSTimer scheduledTimerWithTimeInterval:1.0/20 repeats:YES block:^(NSTimer *timer) {
            if (!weakSelf) { [timer invalidate]; return; }
            [weakSelf updateDemo];
        }];
    }
    [self configureMeter];
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (_demoTimer) [self toggleDemo];
}
- (void)refresh {
    if (_kind==CLDIconPanel && _choice>=0 && _choice<(NSInteger)_images.count) _hero.image = _images[_choice];
    if (_kind == CLDTrackPanel) [self configureMeter];
    for (UIButton *b in _options) {
        BOOL selected = b.tag == _choice;
        b.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
        b.layer.borderWidth = selected && _kind==CLDIconPanel ? 1.5 : 0;
        b.layer.borderColor = accentInk().CGColor;
        b.backgroundColor = selected ? ink(0x303030) : ink(0x151515);
        UIImageView *check = (UIImageView *)[b viewWithTag:91];
        check.image = [UIImage systemImageNamed:selected ? @"checkmark.circle.fill" : @"circle"];
        check.tintColor = selected ? accentInk() : ink(0x757575);
        check.hidden = !selected && _kind==CLDIconPanel;
    }
}
- (UIButton *)button:(CGRect)frame title:(NSString *)title action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = frame;
    b.accessibilityLabel = title;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [_content addSubview:b];
    return b;
}
- (CGFloat)party:(CGFloat)w {
    CGFloat h = 146;
    art(_content,CGRectMake(0,0,w,h),[UIImage imageNamed:@"KyoTokArt/fuji.png"],20);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    art(_content,CGRectMake(14,h-54,44,44),[UIImage imageNamed:@"cld_logo"],12);
    UIButton *x = [self button:CGRectMake(w-51,7,44,44) title:CLDLocalized(@"Close",@"Закрыть",@"閉じる") action:@selector(close)];
    [x setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    x.tintColor = UIColor.whiteColor;
    x.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:.4];
    roundView(x,22);
    label(_content,CGRectMake(2,h+9,w-4,38),@"Watch Party",29,YES,nil);
    NSString *desc = _code ? [CLDLocalized(@"Join room ",@"Войти в комнату ",@"ルームに参加 ") stringByAppendingString:_code] :
      CLDLocalized(@"Watch together and take turns choosing the next video.",@"Смотрите ролики в одной комнате и выбирайте следующее видео по очереди.",@"一緒に動画を見て、次の動画を交代で選びましょう。");
    UILabel *sub = label(_content,CGRectMake(2,h+50,w-4,52),desc,15,NO,ink(0xC4C4C4));
    sub.numberOfLines = 0;
    [sub sizeToFit];
    CGFloat y = CGRectGetMaxY(sub.frame)+18;
    NSArray *titles = _code ? @[CLDLocalized(@"Join",@"Присоединиться",@"参加する")] :
        @[CLDLocalized(@"Create a room",@"Создать комнату",@"ルームを作成"),CLDLocalized(@"Join with a code",@"Присоединиться по коду",@"コードで参加")];
    for (NSString *s in titles) {
        NSInteger i = [titles indexOfObject:s];
        UIButton *b = [self button:CGRectMake(0,y,w,52) title:s action:@selector(choose:)];
        b.tag = i;
        b.backgroundColor = i ? ink(0x242424) : accentInk();
        roundView(b,16);
        UIColor *tint = i ? UIColor.whiteColor : ink(0x101010);
        art(b,CGRectMake(16,16,20,20),[UIImage systemImageNamed:i || _code ? @"link" : @"plus"],0).tintColor = tint;
        label(b,CGRectMake(43,0,w-86,52),s,16,YES,tint).textAlignment = NSTextAlignmentCenter;
        y += 62;
    }
    return y;
}
- (CGFloat)editor:(CGFloat)w {
    BOOL icons = _kind==CLDIconPanel;
    _options = [NSMutableArray array];
    UIButton *back = [self button:CGRectMake(0,0,44,44) title:CLDLocalized(@"Back",@"Назад",@"戻る") action:@selector(close)];
    [back setImage:[UIImage systemImageNamed:@"chevron.left"] forState:UIControlStateNormal];
    back.tintColor = UIColor.whiteColor;
    roundView(back,22);
    back.backgroundColor = ink(0x202020);
    NSString *title = icons ? CLDL(@"Иконка приложения") : CLDLocalized(@"Video progress",@"Шкала видео",@"再生バー");
    label(_content,CGRectMake(48,0,w-96,44),title,19,YES,nil).textAlignment = NSTextAlignmentCenter;
    CGFloat h = icons ? 204 : 185;
    UIImageView *cover = art(_content,CGRectMake(0,62,w,h),icons ? nil : [UIImage imageNamed:@"KyoTokArt/fuji.png"],23);
    if (icons) {
        CAGradientLayer *tint = [CAGradientLayer layer];
        tint.frame = cover.bounds;
        tint.colors = @[(id)ink(0x404040).CGColor, (id)ink(0x202020).CGColor, (id)ink(0x101010).CGColor];
        tint.startPoint = CGPointMake(.24,0);
        tint.endPoint = CGPointMake(.78,1);
        [cover.layer insertSublayer:tint atIndex:0];
    }
    UIView *shade = [[UIView alloc] initWithFrame:cover.bounds];
    shade.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:icons ? .18 : .35];
    [cover addSubview:shade];
    if (icons) {
        _hero = art(cover,CGRectMake((w-92)/2,42,92,92),nil,21);
        label(cover,CGRectMake(0,141,w,25),@"Nox",15,YES,nil).textAlignment = NSTextAlignmentCenter;
    } else {
        cover.userInteractionEnabled = YES;
        _play = [UIButton buttonWithType:UIButtonTypeSystem];
        _play.frame = CGRectMake(w/2-26,49,52,52);
        _play.tintColor = UIColor.whiteColor;
        _play.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:.52];
        roundView(_play,26);
        [_play setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:30] forImageInState:UIControlStateNormal];
        [_play addTarget:self action:@selector(toggleDemo) forControlEvents:UIControlEventTouchUpInside];
        [cover addSubview:_play];
        _seconds = 12;
        _clock = label(cover,CGRectMake(16,h-53,60,20),@"0:12",13,YES,nil);
        label(cover,CGRectMake(w-76,h-53,60,20),@"0:18",13,NO,nil).textAlignment=NSTextAlignmentRight;
        _meter = [[UIView alloc] initWithFrame:CGRectMake(16,h-31,w-32,24)];
        [cover addSubview:_meter];
        _scrub = [[UISlider alloc] initWithFrame:CGRectMake(0,h-44,w,44)];
        _scrub.maximumValue = 18;
        _scrub.minimumTrackTintColor = _scrub.maximumTrackTintColor = _scrub.thumbTintColor = UIColor.clearColor;
        _scrub.accessibilityLabel = CLDLocalized(@"Seek", @"Перемотка", @"再生位置");
        [_scrub addTarget:self action:@selector(seekDemo:) forControlEvents:UIControlEventValueChanged];
        [cover addSubview:_scrub];
    }
    CGFloat y = 62+h+20;
    NSString *section = icons ? CLDLocalized(@"Icon options",@"Варианты иконки",@"アイコンの種類") : CLDLocalized(@"Progress style",@"Стиль шкалы",@"バーの外観");
    label(_content,CGRectMake(2,y,w-4,28),section,19,YES,nil);
    y += 38;
    CGFloat col = (w-18)/3;
    for (NSInteger i=0;i<(NSInteger)_names.count;i++) {
        CGRect frame = icons ? CGRectMake((col+9)*(i%3),y+126*(i/3),col,117) : CGRectMake(0,y+i*59,w,58);
        NSString *s = _names[i];
        UIButton *b = [self button:frame title:s action:@selector(choose:)];
        b.tag = i;
        roundView(b,icons ? 17 : 15);
        [_options addObject:b];
        if (icons) {
            art(b,CGRectMake((col-63)/2,12,63,63),_images[i],14);
            UILabel *l = label(b,CGRectMake(3,78,col-6,34),s,13,YES,nil);
            l.textAlignment = NSTextAlignmentCenter;
            l.numberOfLines = 2;
        } else {
            track(b,CGRectMake(13,17,55,24),i,NO,NO,1,NO);
            label(b,CGRectMake(79,0,w-125,58),s,16,YES,nil);
            b.layer.maskedCorners = i==0 ? kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner :
                 i+1==(NSInteger)_names.count ? kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner : 0;
        }
        UIImageView *tick = art(b,icons ? CGRectMake(col-25,5,20,20) : CGRectMake(w-36,18,22,22),nil,0);
        tick.contentMode = UIViewContentModeScaleAspectFit;
        tick.tag = 91;
    }
    y += icons ? ((_names.count+2)/3)*126 : 59*_names.count;
    if (!icons) {
        y += 10;
        NSArray *switches = @[CLDLocalized(@"Custom track",@"Своя шкала",@"カスタムバー"),CLDLocalized(@"Quarter marks",@"Отметки четвертей",@"4分割の目盛り")];
        for (NSInteger i=0; i<2; i++) {
            UIView *row = [[UIView alloc] initWithFrame:CGRectMake(0,y,w,50)];
            row.backgroundColor = ink(0x151515);
            roundView(row,15);
            [_content addSubview:row];
            UILabel *name = label(row,CGRectMake(15,0,w-89,50),switches[i],15,YES,nil);
            name.isAccessibilityElement = NO;
            UISwitch *sw = [UISwitch new];
            sw.center = CGPointMake(w-40,25);
            sw.accessibilityLabel = switches[i];
            sw.onTintColor = accentInk();
            sw.on = i ? _ticks : _enabled;
            sw.tag = i;
            [sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
            [row addSubview:sw];
            y += 55;
        }
        if (![CLDSettings.shared boolForKey:@"feature.accentTint"]) {
            UILabel *warning = label(_content,CGRectMake(4,y,w-8,43),CLDLocalized(@"Turn on accent tint to use a custom track.",@"Чтобы изменить шкалу, включите акцентный цвет.",@"バーを変更するにはアクセントカラーを有効にしてください。"),14,NO,accentInk());
            warning.numberOfLines = 2;
            y += 46;
        }
    }
    [self refresh];
    UIButton *apply = [self button:CGRectMake(0,y+14,w,52) title:CLDL(@"Готово") action:@selector(done)];
    [apply setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
    [apply setTitleColor:ink(0x101010) forState:UIControlStateNormal];
    apply.titleLabel.font = [CLDTheme.shared bodyFontOfSize:17 weight:UIFontWeightSemibold];
    apply.backgroundColor = accentInk();
    roundView(apply,16);
    return y+82;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect safe = self.view.safeAreaLayoutGuide.layoutFrame;
    CGFloat w = MIN(530,CGRectGetWidth(safe)-32);
    if (w<200) return;
    CGFloat top = _kind==CLDPartyPanel ? 22 : 6;
    _scroll.frame = CGRectMake(CGRectGetMidX(safe)-w/2,CGRectGetMinY(safe)+top,w,MAX(0,CGRectGetHeight(safe)-top));
    if (_width==w) return;
    _width = w;
    [_content removeFromSuperview];
    _content = [UIView new];
    [_scroll addSubview:_content];
    CGFloat height = _kind==CLDPartyPanel ? [self party:w] : [self editor:w];
    _content.frame = CGRectMake(0,0,w,height);
    _scroll.contentSize = CGSizeMake(w,height);
}
@end

static void presentPanel(UIViewController *host, CLDControlPanel *p) {
    if (!host.viewIfLoaded.window || host.presentedViewController) return;
    p.modalPresentationStyle = p.kind==CLDPartyPanel ? UIModalPresentationPageSheet : UIModalPresentationFullScreen;
    if (p.kind==CLDPartyPanel) {
        UISheetPresentationController *sheet = p.sheetPresentationController;
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28;
        if ([UISheetPresentationControllerDetent respondsToSelector:@selector(customDetentWithIdentifier:resolver:)]) {
            CGFloat height = p.code ? 354 : 448;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
            sheet.detents = @[[UISheetPresentationControllerDetent customDetentWithIdentifier:@"party" resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> context) {
                return MIN(context.maximumDetentValue, height);
            }], UISheetPresentationControllerDetent.largeDetent];
#pragma clang diagnostic pop
        } else sheet.detents = @[UISheetPresentationControllerDetent.mediumDetent,UISheetPresentationControllerDetent.largeDetent];
    }
    [host presentViewController:p animated:YES completion:nil];
}
void CLDShowIconGallery(UIViewController *host, NSArray<NSString *> *names, NSArray<UIImage *> *images, NSInteger selected, void (^apply)(NSInteger)) {
    if (!images.count || names.count!=images.count) return;
    CLDControlPanel *p = [CLDControlPanel new];
    p.kind = CLDIconPanel;
    p.names = names;
    p.images = images;
    p.choice = selected>=0 && selected<(NSInteger)names.count ? selected : 0;
    p.pick = apply;
    presentPanel(host,p);
}
void CLDShowTrackEditor(UIViewController *host, NSArray<NSString *> *styles, dispatch_block_t changed) {
    CLDControlPanel *p = [CLDControlPanel new];
    p.kind = CLDTrackPanel;
    p.names = styles;
    p.changed = changed;
    p.choice = [CLDSettings.shared integerForKey:@"seekWave.style"];
    if (p.choice<0 || p.choice>=(NSInteger)styles.count) p.choice = 0;
    p.ticks = [CLDSettings.shared storedBoolForKey:@"seekWave.ticks"];
    p.enabled = [CLDSettings.shared storedBoolForKey:@"feature.seekWave"];
    presentPanel(host,p);
}
void CLDShowPartySheet(UIViewController *host, NSString *code, void (^pick)(NSInteger)) {
    CLDControlPanel *p = [CLDControlPanel new];
    p.kind = CLDPartyPanel;
    p.code = code;
    p.pick = pick;
    presentPanel(host,p);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
