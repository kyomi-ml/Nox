// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import "CLDSharedThemes.h"
#import "CLDAccentBackdrop.h"
#import "CLDDownloadHUD.h"
#import "CLDLoc.h"
#import "CLDPickerHost.h"
#import "CLDProfileExtras.h"
#import "CLDServerConfig.h"
#import "CLDSettings.h"
#import "CLDSheet.h"
#import "CLDTheme.h"

void CLDVerifyPresent(UIViewController *from, void (^done)(BOOL verified));

static NSArray<NSString *> *CLDSharedPaletteKeys(void) {
    return @[@"primary", @"primaryContainer", @"onPrimaryContainer", @"background", @"surface", @"surfaceVariant"];
}

static NSDictionary *CLDSharedPalette(id raw) {
    NSArray<NSString *> *keys = CLDSharedPaletteKeys();
    if (![raw isKindOfClass:NSDictionary.class] || [raw count] != keys.count) return nil;
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEFabcdef"].invertedSet;
    NSMutableDictionary *palette = [NSMutableDictionary dictionaryWithCapacity:keys.count];
    for (NSString *key in keys) {
        NSString *hex = raw[key];
        if (![hex isKindOfClass:NSString.class] || hex.length != 7 || ![hex hasPrefix:@"#"] ||
            [[hex substringFromIndex:1] rangeOfCharacterFromSet:bad].location != NSNotFound) return nil;
        palette[key] = hex.uppercaseString;
    }
    return palette;
}

static NSDictionary *CLDSharedCurrentPalette(void) {
    CLDTheme *theme = CLDTheme.shared;
    NSArray<UIColor *> *colors = @[theme.accentBright, theme.accentPillBg, theme.accentPillFg, theme.bg, theme.surface, theme.surface2];
    NSArray<NSString *> *keys = CLDSharedPaletteKeys();
    NSMutableDictionary *palette = [NSMutableDictionary dictionaryWithCapacity:keys.count];
    CGFloat bgRed = 0, bgGreen = 0, bgBlue = 0;
    if (![theme.bg getRed:&bgRed green:&bgGreen blue:&bgBlue alpha:NULL]) return nil;
    for (NSUInteger index = 0; index < keys.count; index++) {
        CGFloat r = 0, g = 0, b = 0, alpha = 0;
        if (![colors[index] getRed:&r green:&g blue:&b alpha:&alpha]) return nil;
        r = r * alpha + bgRed * (1 - alpha);
        g = g * alpha + bgGreen * (1 - alpha);
        b = b * alpha + bgBlue * (1 - alpha);
        palette[keys[index]] = [NSString stringWithFormat:@"#%02X%02X%02X", (unsigned)lround(MIN(1, MAX(0, r)) * 255),
            (unsigned)lround(MIN(1, MAX(0, g)) * 255), (unsigned)lround(MIN(1, MAX(0, b)) * 255)];
    }
    return CLDSharedPalette(palette);
}

static void CLDSharedShowCode(UIViewController *host, BOOL gallery, NSString *code) {
    UIAlertController *dialog = [UIAlertController alertControllerWithTitle:CLDL(@"Код темы")
        message:gallery ? [NSString stringWithFormat:CLDL(@"Тема на проверке · %@"), code] : code
        preferredStyle:UIAlertControllerStyleAlert];
    [dialog addAction:[UIAlertAction actionWithTitle:CLDL(@"Скопировать код") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) { UIPasteboard.generalPasteboard.string = code; }]];
    [dialog addAction:[UIAlertAction actionWithTitle:CLDL(@"Готово") style:UIAlertActionStyleCancel handler:nil]];
    [CLDPickerHost present:dialog from:host];
}

static void CLDSharedPublish(UIViewController *host, BOOL gallery) {
    NSDictionary *palette = CLDSharedCurrentPalette();
    if (!palette) { [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Не удалось сохранить тему")]; return; }
    UIAlertController *form = [UIAlertController alertControllerWithTitle:CLDL(@"Название темы")
        message:CLDL(@"В код попадут только шесть цветов интерфейса.") preferredStyle:UIAlertControllerStyleAlert];
    [form addTextFieldWithConfigurationHandler:^(UITextField *text) { text.placeholder = CLDL(@"Моя тема"); }];
    [form addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakForm = form;
    [form addAction:[UIAlertAction actionWithTitle:CLDL(@"Получить код") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *name = [weakForm.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (name.length < 2 || name.length > 42) { [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Название должно содержать от 2 до 42 символов")]; return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (!host.view.window) return;
            CLDVerifyPresent(host, ^(BOOL verified) {
                if (!verified) return;
                CLDProfileRequest(@"/community/themes", @{@"palette":palette, @"name":name,
                    @"visibility":gallery ? @"gallery" : @"unlisted"}, ^(NSInteger status, NSDictionary *json) {
                    NSString *code = [json[@"code"] isKindOfClass:NSString.class] ? json[@"code"] : nil;
                    if (status == 201 && code.length) { if (host.view.window) CLDSharedShowCode(host, gallery, code); }
                    else [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Не удалось сохранить тему")];
                });
            });
        });
    }]];
    [CLDPickerHost present:form from:host];
}

static NSArray<NSString *> *CLDLookKeys(void) {
    return @[@"accent.scene", @"accent.saturation", @"accent.custom", @"cld.accent", @"theme.custom",
        @"appearance.mediaAccent", @"ui.tileSize", @"cld.compactOLED", @"tabbar.layout", @"tabbar.plus",
        @"tabbar.glassMotion", @"profile.bannerFit", @"profile.bannerShade", @"profile.tabsStyle",
        @"feature.seekWave", @"seekWave.style", @"seekWave.ticks", @"feature.accentSurfaces"];
}
static NSDictionary *CLDCurrentLook(void) {
    NSDictionary *exported = CLDSettings.shared.exportAll;
    NSMutableDictionary *look = [NSMutableDictionary dictionary];
    for (NSString *key in CLDLookKeys()) if (exported[key]) look[key] = exported[key];
    return look;
}
static void CLDApplyLook(NSDictionary *look, dispatch_block_t applied) {
    if (!look.count) return;
    CLDSettings *s = CLDSettings.shared;
    [s setObject:CLDCurrentLook() forKey:@"local.previousLook"];
    [s replaceLook:look keys:CLDLookKeys()];
    CLDThemeSetLiveAccent(nil);
    [NSNotificationCenter.defaultCenter postNotificationName:CLDDesignDidChangeNotification object:nil];
    if (applied) applied();
}
void CLDShowLooks(UIViewController *host, dispatch_block_t applied) {
    CLDSettings *settings = CLDSettings.shared;
    NSArray *looks = [settings objectForKey:@"local.looks"] ?: @[];
    NSDictionary *last = [settings objectForKey:@"local.previousLook"];
    UIAlertController *list = [UIAlertController alertControllerWithTitle:CLDLocalized(@"My looks", @"Мои оформления", @"マイスタイル")
        message:CLDLocalized(@"Saved on this iPhone", @"Сохранено на этом iPhone", @"このiPhoneに保存") preferredStyle:UIAlertControllerStyleActionSheet];
    if (looks.count < 12) [list addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Save current look", @"Сохранить текущий вид", @"現在のスタイルを保存") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *item) {
        UIAlertController *form = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Name", @"Название", @"名前") message:nil preferredStyle:UIAlertControllerStyleAlert];
        [form addTextFieldWithConfigurationHandler:nil];
        [form addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
        [form addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Save", @"Сохранить", @"保存") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            NSString *title = [form.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (!title.length || title.length > 48) {
                [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Use 1–48 characters", @"Укажи от 1 до 48 знаков", @"1〜48文字で入力")];
                return;
            }
            [settings setObject:[looks arrayByAddingObject:@{@"name":title,@"values":CLDCurrentLook()}] forKey:@"local.looks"];
            [settings flush];
        }]];
        [CLDPickerHost present:form from:host];
    }]];
    if (last.count) [list addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Restore previous look", @"Вернуть прошлый вид", @"前のスタイルに戻す") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *item) {
        CLDApplyLook(last,applied);
    }]];
    for (NSDictionary *entry in looks) {
        [list addAction:[UIAlertAction actionWithTitle:entry[@"name"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *item) {
            [CLDSheet showActionsFrom:host title:entry[@"name"] subtitle:nil actions:@[CLDL(@"Применить"),CLDL(@"Удалить")]
                symbols:@[@"checkmark",@"trash"] destructive:1 onPick:^(NSInteger index) {
                    if (index == 0) CLDApplyLook(entry[@"values"],applied);
                    if (index == 1) {
                        NSMutableArray *kept = [looks mutableCopy];
                        [kept removeObjectIdenticalTo:entry];
                        [settings setObject:kept forKey:@"local.looks"];
                    }
                }];
        }]];
    }
    [list addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    list.popoverPresentationController.sourceView = host.view;
    list.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(host.view.bounds),CGRectGetMidY(host.view.bounds),1,1);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [CLDPickerHost present:list from:host];
}

static UIColor *CLDSwatch(NSString *hex) {
    unsigned rgb = 0;
    if (hex.length == 7) [[NSScanner scannerWithString:[hex substringFromIndex:1]] scanHexInt:&rgb];
    return [CLDTheme colorFromHex:rgb];
}
@interface CLDLookSample : UIViewController
@property(nonatomic,copy) NSDictionary *palette;
@property(nonatomic,copy) dispatch_block_t applied;
@end
@implementation CLDLookSample {
    UIStackView *_rows;
    UISegmentedControl *_compare;
    UIScrollView *_scroll;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    _scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_scroll];
    _rows = [UIStackView new];
    _rows.axis = UILayoutConstraintAxisVertical;
    _rows.spacing = 12;
    _rows.translatesAutoresizingMaskIntoConstraints = NO;
    [_scroll addSubview:_rows];
    [NSLayoutConstraint activateConstraints:@[
        [_rows.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:20],
        [_rows.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-20],
        [_rows.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor constant:18],
        [_rows.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor constant:-18],
        [_rows.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-36]]];
    _compare = [[UISegmentedControl alloc] initWithItems:@[CLDLocalized(@"Before", @"Было", @"変更前"),self.title ?: @"Nox"]];
    _compare.selectedSegmentIndex = 1;
    [_compare addTarget:self action:@selector(paint) forControlEvents:UIControlEventValueChanged];
    [self paint];
}
- (void)paint {
    for (UIView *view in _rows.arrangedSubviews) [view removeFromSuperview];
    NSDictionary *colors = _compare.selectedSegmentIndex ? _palette : CLDSharedCurrentPalette();
    self.view.backgroundColor = CLDSwatch(colors[@"background"]);
    [_rows addArrangedSubview:_compare];
    NSArray *names = @[CLDLocalized(@"Feed", @"Лента", @"フィード"),CLDL(@"Профиль"),CLDL(@"Комментарии")];
    NSArray *glyphs = @[@"play.circle.fill",@"person.crop.circle",@"bubble.left.and.bubble.right"];
    for (NSInteger i=0;i<3;i++) {
        UIView *card = [UIView new];
        card.layer.name = @"cld.palette";
        card.backgroundColor = CLDSwatch(colors[i == 2 ? @"surfaceVariant" : @"surface"]);
        card.layer.cornerRadius = 21;
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:glyphs[i]]];
        icon.frame = CGRectMake(20,18,31,31);
        icon.tintColor = CLDSwatch(colors[@"primary"]);
        [card addSubview:icon];
        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(62,18,216,30)];
        title.textColor = [CLDTheme foregroundForFill:card.backgroundColor];
        title.text = names[i];
        title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
        [card addSubview:title];
        UILabel *sample = [[UILabel alloc] initWithFrame:CGRectMake(20,64,200,34)];
        sample.layer.masksToBounds = YES;
        sample.layer.cornerRadius = 15;
        sample.textAlignment = NSTextAlignmentCenter;
        sample.backgroundColor = CLDSwatch(colors[@"primaryContainer"]);
        sample.textColor = CLDSwatch(colors[@"onPrimaryContainer"]);
        sample.text = i==0 ? @"▶   0:12   ━━━●──" : i==1 ? @"@Nox" : CLDLocalized(@"Reply", @"Ответить", @"返信");
        [card addSubview:sample];
        [card.heightAnchor constraintEqualToConstant:116].active = YES;
        [_rows addArrangedSubview:card];
    }
    for (NSInteger i = 0; i < 2; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        [btn setTitle:i ? CLDL(@"Отмена") : CLDL(@"Применить") forState:UIControlStateNormal];
        btn.layer.cornerRadius = 23;
        btn.backgroundColor = i ? UIColor.darkGrayColor : CLDTheme.shared.accentBright;
        [btn setTitleColor:[CLDTheme foregroundForFill:btn.backgroundColor] forState:UIControlStateNormal];
        [btn.heightAnchor constraintEqualToConstant:48].active = YES;
        [btn addTarget:self action:i ? @selector(cancel) : @selector(apply) forControlEvents:UIControlEventTouchUpInside];
        [_rows addArrangedSubview:btn];
    }
}
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)apply {
    NSMutableDictionary *next = [CLDCurrentLook() mutableCopy];
    next[@"theme.custom"] = self.palette;
    next[@"cld.accent"] = @(CLDAccentTheme);
    next[@"accent.scene"] = @{@"mode":@0};
    CLDApplyLook(next,self.applied);
    [self cancel];
}
@end

static void CLDSharedImport(UIViewController *host, dispatch_block_t applied) {
    UIAlertController *form = [UIAlertController alertControllerWithTitle:CLDL(@"Код темы")
        message:CLDL(@"Вставь код из каталога или от друга.") preferredStyle:UIAlertControllerStyleAlert];
    [form addTextFieldWithConfigurationHandler:^(UITextField *text) {
        text.placeholder = @"A1B2C3D4E5";
        text.autocorrectionType = UITextAutocorrectionTypeNo;
        text.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    }];
    [form addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakForm = form;
    [form addAction:[UIAlertAction actionWithTitle:CLDL(@"Открыть тему") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *code = [[weakForm.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] uppercaseString];
        NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEF"].invertedSet;
        if (code.length != 10 || [code rangeOfCharacterFromSet:bad].location != NSNotFound) {
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Неверный код темы")];
            return;
        }
        NSURL *url = [NSURL URLWithString:CLDServerURL([@"/community/themes/" stringByAppendingString:code])];
        NSURLRequest *request = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:10];
        CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *response, NSError *error) {
            NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            id body = status == 200 && data && !error ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSDictionary *palette = [body isKindOfClass:NSDictionary.class] ? CLDSharedPalette(body[@"palette"]) : nil;
            NSString *name = [body isKindOfClass:NSDictionary.class] && [body[@"name"] isKindOfClass:NSString.class] ? body[@"name"] : nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!host.view.window) return;
                if (!palette || !name.length) {
                    [[CLDDownloadHUD showInKeyWindow] failWithTitle:status == 404 ? CLDL(@"Тема не найдена") : CLDL(@"Не удалось открыть тему")];
                    return;
                }
                CLDLookSample *sample = [CLDLookSample new];
                sample.palette = palette;
                sample.title = name;
                sample.applied = applied;
                [CLDPickerHost present:sample from:host];
            });
        });
    }]];
    [CLDPickerHost present:form from:host];
}

void CLDSharedThemesShow(UIViewController *host, dispatch_block_t applied) {
    if (!host) return;
    __weak UIViewController *weakHost = host;
    [CLDSheet showActionsFrom:host title:CLDL(@"Обмен темами")
                     subtitle:CLDL(@"Делись палитрой, не передавая косметику профиля.")
                      actions:@[CLDL(@"Ввести код темы"), CLDL(@"Поделиться палитрой"), CLDL(@"Предложить в каталог"), CLDL(@"Открыть каталог тем")]
                      symbols:@[@"number", @"square.and.arrow.up", @"sparkles", @"safari"] destructive:-1
                       onPick:^(NSInteger index) {
        UIViewController *current = weakHost;
        if (!current) return;
        if (index == 0) CLDSharedImport(current, applied);
        else if (index == 1 || index == 2) CLDSharedPublish(current, index == 2);
        else if (index == 3) [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://edge.yukihoshi.online:60000/#themes"] options:@{} completionHandler:nil];
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
