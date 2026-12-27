// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import "CLDReleaseReport.h"
#import "CLDAppearanceEditors.h"
#import "CLDDownloadHUD.h"
#import "CLDLoc.h"
#import "CLDPickerHost.h"
#import "CLDRegistry.h"
#import "CLDReportScreenshot.h"
#import "CLDServerConfig.h"
#import "CLDTheme.h"
#import "CLDVersion.h"

NSString *CLDVerifyToken(NSString *uid);
void CLDVerifyPresent(UIViewController *presenter, void (^done)(BOOL verified));

static const NSUInteger CLDReportScreenLimit = 70;
static const NSUInteger CLDReportStepsLimit = 600;

static NSString *CLDReportTrim(NSString *text) {
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

static UILabel *CLDReportLabel(NSString *text, UIColor *color, CGFloat size, UIFontWeight weight) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]
                  scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    return label;
}

@interface CLDReleaseReportForm : UIViewController <UITextViewDelegate, UITextFieldDelegate>
@property(nonatomic, copy) NSString *uid;
@property(nonatomic, strong) UIImage *screenshot;
@end

@implementation CLDReleaseReportForm {
    UIScrollView *_viewport;
    UITextField *_screen;
    UITextView *_steps;
    UILabel *_count, *_status;
    UIControl *_cancel, *_send;
    UIButton *_share;
    UIStackView *_attachment;
    NSData *_encodedScreenshot;
    BOOL _busy;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = CLDL(@"Отчёт по релизу");
    CLDTheme *theme = CLDTheme.shared;
    NSArray<UIControl *> *buttons;
    UILayoutGuide *area = CLDEditorChrome(self, self.title,
        @[CLDL(@"Отмена"), CLDL(@"Отправить в KyoTok")], @[@"cancel", @"submit"], &buttons);
    _cancel = buttons[0];
    _send = buttons[1];

    UIScrollView *scroll = [UIScrollView new];
    _viewport = scroll;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:scroll];
    UIStackView *body = [UIStackView new];
    body.axis = UILayoutConstraintAxisVertical;
    body.spacing = 10;
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:area.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:area.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:area.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:area.trailingAnchor],
        [body.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [body.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-8],
        [body.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],
        [body.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
    ]];

    NSString *version = [NSString stringWithFormat:@"Nox %@ · %@", CLDVersionString(), CLD_RELEASE_ID];
    [body addArrangedSubview:CLDReportLabel(version, theme.textMuted, 13, UIFontWeightSemibold)];
    NSString *screenTitle = CLDL(@"Экран или функция");
    [body addArrangedSubview:CLDReportLabel(screenTitle, theme.textPrimary, 15, UIFontWeightSemibold)];
    _screen = [UITextField new];
    _screen.accessibilityLabel = screenTitle;
    _screen.borderStyle = UITextBorderStyleRoundedRect;
    _screen.backgroundColor = theme.surface;
    _screen.textColor = theme.textPrimary;
    _screen.font = [theme bodyFontOfSize:16 weight:UIFontWeightRegular];
    _screen.returnKeyType = UIReturnKeyNext;
    _screen.inputAccessoryView = [self inputToolbar];
    _screen.delegate = self;
    [_screen addTarget:self action:@selector(fieldsChanged) forControlEvents:UIControlEventEditingChanged];
    [body addArrangedSubview:_screen];
    [_screen.heightAnchor constraintGreaterThanOrEqualToConstant:48].active = YES;

    NSString *stepsTitle = CLDL(@"Шаги и результат");
    [body addArrangedSubview:CLDReportLabel(stepsTitle, theme.textPrimary, 15, UIFontWeightSemibold)];
    _steps = [UITextView new];
    _steps.accessibilityLabel = stepsTitle;
    _steps.backgroundColor = theme.surface;
    _steps.textColor = theme.textPrimary;
    _steps.font = [theme bodyFontOfSize:16 weight:UIFontWeightRegular];
    _steps.textContainerInset = UIEdgeInsetsMake(12, 12, 12, 12);
    _steps.layer.cornerRadius = 16;
    _steps.delegate = self;
    _steps.inputAccessoryView = [self inputToolbar];
    [body addArrangedSubview:_steps];
    [_steps.heightAnchor constraintGreaterThanOrEqualToConstant:124].active = YES;
    _count = CLDReportLabel(nil, theme.textMuted, 12, UIFontWeightMedium);
    [body addArrangedSubview:_count];

    if (self.screenshot) {
        UIImageView *thumbnail = [[UIImageView alloc] initWithImage:self.screenshot];
        thumbnail.contentMode = UIViewContentModeScaleAspectFit;
        thumbnail.backgroundColor = theme.surface;
        thumbnail.layer.cornerRadius = 16;
        thumbnail.clipsToBounds = YES;
        thumbnail.isAccessibilityElement = YES;
        thumbnail.accessibilityLabel = CLDLocalized(@"Edited attachment", @"Обработанный снимок", @"編集後の添付画像");
        [thumbnail.heightAnchor constraintEqualToConstant:145].active = YES;
        UIButton *remove = [UIButton buttonWithType:UIButtonTypeSystem];
        [remove setTitle:CLDL(@"Убрать снимок") forState:UIControlStateNormal];
        [remove addTarget:self action:@selector(removeAttachment) forControlEvents:UIControlEventTouchUpInside];
        _attachment = [[UIStackView alloc] initWithArrangedSubviews:@[thumbnail, remove]];
        _attachment.axis = UILayoutConstraintAxisVertical;
        _attachment.spacing = 4;
        [body addArrangedSubview:_attachment];
    }

    _status = CLDReportLabel(nil, theme.textMuted, 14, UIFontWeightMedium);
    [body addArrangedSubview:_status];
    _share = [UIButton buttonWithType:UIButtonTypeSystem];
    [_share setTitle:CLDL(@"Поделиться") forState:UIControlStateNormal];
    [_share addTarget:self action:@selector(shareDraft) forControlEvents:UIControlEventTouchUpInside];
    [body addArrangedSubview:_share];
    [self fieldsChanged];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(revealInput:)
                                              name:UIKeyboardDidChangeFrameNotification object:nil];
}

- (UIToolbar *)inputToolbar {
    UIToolbar *bar = [UIToolbar new];
    bar.items = @[[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil],
                  [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(finishInput)]];
    [bar sizeToFit];
    return bar;
}

- (void)finishInput { [self.view endEditing:YES]; }

- (void)revealInput:(__unused NSNotification *)note {
    UIView *field = _steps.isFirstResponder ? (UIView *)_steps : _screen;
    if (!field.isFirstResponder || !self.view.window) return;
    CGRect rect = [field convertRect:field.bounds toView:_viewport];
    [_viewport scrollRectToVisible:CGRectInset(rect, 0, -6) animated:!UIAccessibilityIsReduceMotionEnabled()];
}

- (void)textViewDidBeginEditing:(__unused UITextView *)textView { [self revealInput:nil]; }
- (void)textFieldDidBeginEditing:(__unused UITextField *)textField { [self revealInput:nil]; }

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField == _screen) [_steps becomeFirstResponder];
    return NO;
}
- (void)textViewDidChange:(__unused UITextView *)textView { [self fieldsChanged]; }

- (void)fieldsChanged {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    NSUInteger screen = CLDReportTrim(_screen.text).length, steps = CLDReportTrim(_steps.text).length;
    _count.text = [NSString stringWithFormat:CLDLocalized(@"Screen %lu/%lu · Steps %lu/%lu",
        @"Экран %lu/%lu · Шаги %lu/%lu", @"画面 %lu/%lu・手順 %lu/%lu"), (unsigned long)screen,
        (unsigned long)CLDReportScreenLimit, (unsigned long)steps, (unsigned long)CLDReportStepsLimit];
    BOOL withinLimits = screen <= CLDReportScreenLimit && steps <= CLDReportStepsLimit;
    _count.textColor = withinLimits ? CLDTheme.shared.textMuted : UIColor.systemOrangeColor;
    _send.enabled = !_busy && withinLimits && screen > 0 && steps > 0;
    _send.alpha = _send.enabled ? 1 : 0.55;
    _send.accessibilityTraits = UIAccessibilityTraitButton | (_send.enabled ? 0 : UIAccessibilityTraitNotEnabled);
    _share.enabled = !_busy && (screen || steps);
}

- (void)setStatus:(NSString *)message busy:(BOOL)busy {
    _busy = busy;
    _status.text = message;
    _status.hidden = !message.length;
    _screen.enabled = !busy;
    _steps.editable = !busy;
    _cancel.enabled = !busy;
    _attachment.userInteractionEnabled = !busy;
    [self fieldsChanged];
}

- (void)removeAttachment {
    if (_busy) return;
    self.screenshot = nil;
    _encodedScreenshot = nil;
    _attachment.hidden = YES;
}

- (void)shareDraft {
    if (_busy) return;
    [self.view endEditing:YES];
    NSString *text = [NSString stringWithFormat:@"Nox %@ · %@ · TikTok %@\n%@\n\n%@", CLDVersionString(),
        CLD_RELEASE_ID, CLDActualTikTokVersion(), CLDReportTrim(_screen.text), CLDReportTrim(_steps.text)];
    NSArray *items = self.screenshot ? @[text, self.screenshot] : @[text];
    [CLDPickerHost present:[[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil] from:self];
}

- (void)cancel {
    if (_busy) return;
    if (!CLDReportTrim(_screen.text).length && !CLDReportTrim(_steps.text).length) {
        [self dismissViewControllerAnimated:YES completion:nil];
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Discard the report draft?",
        @"Закрыть черновик отчёта?", @"レポートの下書きを破棄しますか？") message:nil preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Keep editing", @"Продолжить редактирование", @"編集を続ける")
                                               style:UIAlertActionStyleCancel handler:nil]];
    [sheet addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Discard draft", @"Удалить черновик", @"下書きを破棄")
        style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
            [self dismissViewControllerAnimated:YES completion:nil];
        }]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (BOOL)hasOriginalAccount {
    if ([self.uid isEqualToString:CLDRegistry.shared.currentUID]) return YES;
    [self setStatus:CLDLocalized(@"TikTok account changed. You can still share this draft.",
        @"Аккаунт TikTok сменился. Черновиком всё ещё можно поделиться.",
        @"TikTokアカウントが切り替わりました。下書きは共有できます。") busy:NO];
    return NO;
}

- (void)submit {
    if (_busy || !_send.enabled || ![self hasOriginalAccount]) return;
    NSString *screen = CLDReportTrim(_screen.text), *steps = CLDReportTrim(_steps.text);
    [self.view endEditing:YES];
    [self setStatus:CLDLocalized(@"Preparing report…", @"Подготавливаю отчёт…", @"レポートを準備中…") busy:YES];
    UIImage *image = self.screenshot;
    NSData *cached = _encodedScreenshot;
    __weak typeof(self) owner = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *jpeg = cached ?: CLDReportScreenshotJPEG(image);
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDReleaseReportForm *form = owner;
            if (!form.viewIfLoaded.window || ![form hasOriginalAccount]) return;
            if (image && !jpeg) { [form setStatus:CLDL(@"Не удалось подготовить снимок") busy:NO]; return; }
            form->_encodedScreenshot = jpeg;
            CLDVerifyPresent(form, ^(BOOL verified) {
                CLDReleaseReportForm *current = owner;
                if (!current.viewIfLoaded.window || ![current hasOriginalAccount]) return;
                NSString *proof = verified ? CLDVerifyToken(current.uid) : nil;
                if (!proof.length) {
                    [current setStatus:CLDLocalized(@"Confirm your TikTok account to send.",
                        @"Для отправки подтверди аккаунт TikTok.", @"送信するにはTikTokアカウントを確認してください。") busy:NO];
                    return;
                }
                [current uploadScreen:screen steps:steps proof:proof];
            });
        });
    });
}

- (void)uploadScreen:(NSString *)screen steps:(NSString *)steps proof:(NSString *)proof {
    NSMutableDictionary *payload = [@{@"uid":self.uid, @"releaseId":CLD_RELEASE_ID, @"tiktok":CLDActualTikTokVersion(),
        @"screen":screen, @"steps":steps} mutableCopy];
    if (_encodedScreenshot) payload[@"screenshot"] = [_encodedScreenshot base64EncodedStringWithOptions:0];
    NSData *body = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    NSURL *url = [NSURL URLWithString:CLDServerURL(@"/reports")];
    if (!body.length || !url) { [self setStatus:CLDL(@"Отчёт не отправлен") busy:NO]; return; }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:18];
    request.HTTPMethod = @"POST";
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
    request.HTTPBody = body;
    [self setStatus:CLDLocalized(@"Sending report…", @"Отправляю отчёт…", @"レポートを送信中…") busy:YES];
    __weak typeof(self) owner = self;
    CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *reply, NSError *error) {
        NSInteger code = [reply isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)reply).statusCode : 0;
        id result = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        BOOL accepted = code == 201 && [result isKindOfClass:NSDictionary.class] && [result[@"ok"] isEqual:@YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDReleaseReportForm *form = owner;
            if (!form.viewIfLoaded.window || ![form hasOriginalAccount]) return;
            if (accepted) {
                [form dismissViewControllerAnimated:YES completion:^{
                    [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDL(@"Отчёт принят") subtitle:CLD_RELEASE_ID];
                }];
                return;
            }
            NSString *message;
            switch (code) {
                case 400: message = CLDLocalized(@"Check the report details and attachment.",
                    @"Проверь поля отчёта и снимок.", @"入力内容と添付画像を確認してください。"); break;
                case 403: message = CLDLocalized(@"The current build or account cannot submit to Hub. You can share the draft.",
                    @"Эта сборка или аккаунт не могут отправить отчёт в Hub. Черновиком можно поделиться.",
                    @"このビルドまたはアカウントからはHubに送信できません。下書きは共有できます。"); break;
                case 429: message = CLDLocalized(@"Too many reports. Try again in a minute.",
                    @"Слишком много отчётов. Повтори через минуту.", @"送信回数が多すぎます。1分後に再試行してください。"); break;
                default: message = error ? CLDLocalized(@"Connection interrupted. Your draft is still here.",
                    @"Связь прервалась. Черновик остался в форме.", @"通信が中断しました。下書きは残っています。") : CLDL(@"Отчёт не отправлен");
            }
            [form setStatus:message busy:NO];
        });
    });
}
@end

void CLDPresentReleaseReport(UIViewController *presenter, UIImage *screenshot) {
    if (!presenter) return;
    NSString *uid = CLDRegistry.shared.currentUID;
    if (!uid.length) { [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Войдите в аккаунт TikTok")]; return; }
    CLDReleaseReportForm *form = [CLDReleaseReportForm new];
    form.uid = uid;
    form.screenshot = screenshot;
    CLDPresentEditor(form, presenter);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
