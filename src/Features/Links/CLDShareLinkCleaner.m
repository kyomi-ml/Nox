// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDShareLinkCleaner.h"
#import "CLDShareCleanCore.h"
#import "CLDAppearanceEditors.h"
#import "CLDLoc.h"
#import "CLDTheme.h"

static NSString *CLDShareCleanOne(NSString *raw, NSUInteger *removed) {
    if (!raw.length || raw.length > 16384) return raw;
    NSData *encoded = [raw dataUsingEncoding:NSUTF8StringEncoding];
    if (!encoded.length || encoded.length > 16384) return raw;
    NSMutableData *out = [NSMutableData dataWithLength:encoded.length + 1];
    size_t count = CLDShareCleanURLBytes(encoded.bytes, encoded.length, out.mutableBytes, out.length);
    if (!count) return raw;
    NSString *cleaned = [NSString stringWithUTF8String:out.bytes];
    if (!cleaned) return raw;
    if (removed) *removed += count;
    return cleaned;
}

NSString *CLDShareCleanText(NSString *text, BOOL includeEmbedded, NSUInteger *removed) {
    if (removed) *removed = 0;
    if (![text isKindOfClass:NSString.class] || !text.length || text.length > 16384) return text;
    if ([text rangeOfString:@"tiktok.com" options:NSCaseInsensitiveSearch].location == NSNotFound) return text;
    NSCharacterSet *space = NSCharacterSet.whitespaceAndNewlineCharacterSet;
    NSRange start = [text rangeOfCharacterFromSet:space.invertedSet];
    if (start.location == NSNotFound) return text;
    NSRange finish = [text rangeOfCharacterFromSet:space.invertedSet options:NSBackwardsSearch];
    NSRange trimmedRange = NSMakeRange(start.location, NSMaxRange(finish) - start.location);
    NSString *trimmed = [text substringWithRange:trimmedRange];
    NSUInteger count = 0;
    NSString *direct = CLDShareCleanOne(trimmed, &count);
    if (count) {
        if (removed) *removed = count;
        return [text stringByReplacingCharactersInRange:trimmedRange withString:direct];
    }
    if (!includeEmbedded) return text;
    static NSDataDetector *detector;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:nil]; });
    NSArray<NSTextCheckingResult *> *matches = [detector matchesInString:text options:0 range:NSMakeRange(0, text.length)];
    NSMutableString *result = nil;
    for (NSTextCheckingResult *match in matches.reverseObjectEnumerator) {
        if (match.range.location == NSNotFound || !match.range.length || NSMaxRange(match.range) > text.length) continue;
        NSString *candidate = [text substringWithRange:match.range];
        NSUInteger prior = count;
        NSString *clean = CLDShareCleanOne(candidate, &count);
        if (prior == count) continue;
        if (!result) result = [text mutableCopy];
        [result replaceCharactersInRange:match.range withString:clean];
    }
    if (removed) *removed = count;
    return result ?: text;
}

id CLDShareCleanValue(id value, BOOL includeEmbedded) {
    if ([value isKindOfClass:NSString.class]) return CLDShareCleanText(value, includeEmbedded, NULL);
    if ([value isKindOfClass:NSURL.class] && ![value baseURL]) {
        NSString *original = [value absoluteString];
        NSUInteger removed = 0;
        NSString *cleaned = CLDShareCleanText(original, NO, &removed);
        if (!removed) return value;
        NSURL *url = [NSURL URLWithString:cleaned];
        return [url.absoluteString isEqualToString:cleaned] ? url : value;
    }
    return value;
}

NSArray *CLDShareCleanValues(NSArray *values, BOOL includeEmbedded) {
    if (![values isKindOfClass:NSArray.class]) return values;
    NSMutableArray *result = nil;
    for (NSUInteger i = 0; i < values.count; i++) {
        id original = values[i];
        id cleaned = CLDShareCleanValue(original, includeEmbedded);
        if (cleaned == original || [cleaned isEqual:original]) continue;
        if (!result) result = [values mutableCopy];
        result[i] = cleaned;
    }
    return result ?: values;
}

NSArray *CLDShareCleanPasteboardItems(NSArray *items, BOOL includeEmbedded) {
    if (![items isKindOfClass:NSArray.class]) return items;
    NSMutableArray *result = nil;
    NSArray<NSString *> *types = @[@"public.url", @"public.utf8-plain-text", @"public.utf16-plain-text", @"public.plain-text", @"public.text"];
    for (NSUInteger i = 0; i < items.count; i++) {
        NSDictionary *item = items[i];
        if (![item isKindOfClass:NSDictionary.class]) continue;
        NSMutableDictionary *copy = nil;
        for (NSString *type in types) {
            id original = item[type];
            if (!original) continue;
            id cleaned = CLDShareCleanValue(original, includeEmbedded);
            if (cleaned == original || [cleaned isEqual:original]) continue;
            if (!copy) copy = [item mutableCopy];
            copy[type] = cleaned;
        }
        if (!copy) continue;
        if (!result) result = [items mutableCopy];
        result[i] = copy;
    }
    return result ?: items;
}

@interface CLDShareLinkPreview : UIViewController <UITextViewDelegate>
@end

@implementation CLDShareLinkPreview {
    UITextView *_original, *_result;
    UILabel *_status;
    UIControl *_copy;
}

- (UILabel *)label:(NSString *)text primary:(BOOL)primary {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = primary ? CLDTheme.shared.textPrimary : CLDTheme.shared.textMuted;
    label.font = [UIFont preferredFontForTextStyle:primary ? UIFontTextStyleHeadline : UIFontTextStyleFootnote];
    label.adjustsFontForContentSizeCategory = YES;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    label.numberOfLines = 0;
    return label;
}

- (UITextView *)textBoxEditable:(BOOL)editable label:(NSString *)name {
    UITextView *view = [UITextView new];
    view.accessibilityLabel = name;
    view.editable = editable;
    view.selectable = YES;
    view.autocorrectionType = UITextAutocorrectionTypeNo;
    view.autocapitalizationType = UITextAutocapitalizationTypeNone;
    view.spellCheckingType = UITextSpellCheckingTypeNo;
    view.smartQuotesType = UITextSmartQuotesTypeNo;
    view.smartDashesType = UITextSmartDashesTypeNo;
    view.smartInsertDeleteType = UITextSmartInsertDeleteTypeNo;
    view.textColor = CLDTheme.shared.textPrimary;
    view.backgroundColor = CLDTheme.shared.surface;
    view.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    view.adjustsFontForContentSizeCategory = YES;
    view.textContainerInset = UIEdgeInsetsMake(10, 10, 10, 10);
    view.layer.cornerRadius = 16;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    [view.heightAnchor constraintEqualToConstant:104].active = YES;
    if (editable) {
        view.delegate = self;
        UIToolbar *keyboard = [UIToolbar new];
        [keyboard sizeToFit];
        keyboard.items = @[
            [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil],
            [[UIBarButtonItem alloc] initWithTitle:CLDLocalized(@"Done", @"Готово", @"完了") style:UIBarButtonItemStyleDone
                                          target:self action:@selector(endEditing)],
        ];
        view.inputAccessoryView = keyboard;
    }
    return view;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = CLDLocalized(@"Preview link cleanup", @"Предпросмотр очистки ссылок", @"リンクのクリーニングを確認");
    NSArray<UIControl *> *controls;
    UILayoutGuide *area = CLDEditorChrome(self, self.title,
        @[CLDLocalized(@"Close", @"Закрыть", @"閉じる"), CLDLocalized(@"Copy result", @"Копировать результат", @"結果をコピー")],
        @[@"close", @"copyResult"], &controls);
    _copy = controls.lastObject;
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:scroll];
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    NSLayoutConstraint *bottom = [scroll.bottomAnchor constraintEqualToAnchor:area.bottomAnchor];
    bottom.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:area.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:area.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:area.topAnchor],
        [scroll.bottomAnchor constraintLessThanOrEqualToAnchor:area.bottomAnchor],
        [scroll.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        bottom,
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-12],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
    ]];

    [stack addArrangedSubview:[self label:CLDLocalized(@"Paste a TikTok link or text containing one. Short and signed links are kept intact.",
        @"Вставь ссылку TikTok или текст с ней. Короткие и подписанные ссылки сохраняются целиком.",
        @"TikTokのリンク、またはリンクを含むテキストを貼り付けてください。短縮・署名付きリンクはそのまま残ります。") primary:NO]];
    NSString *original = CLDLocalized(@"Original", @"Исходный текст", @"元のテキスト");
    [stack addArrangedSubview:[self label:original primary:YES]];
    _original = [self textBoxEditable:YES label:original];
    [stack addArrangedSubview:_original];
    NSString *result = CLDLocalized(@"Result", @"Результат", @"結果");
    [stack addArrangedSubview:[self label:result primary:YES]];
    _result = [self textBoxEditable:NO label:result];
    [stack addArrangedSubview:_result];
    _status = [self label:nil primary:NO];
    [stack addArrangedSubview:_status];
    [self updateResult];
}

- (void)textViewDidChange:(__unused UITextView *)textView { [self updateResult]; }

- (void)updateResult {
    NSUInteger removed = 0;
    _result.text = CLDShareCleanText(_original.text, YES, &removed);
    if (_original.text.length > 16384) _status.text = CLDLocalized(@"Use up to 16,384 characters.",
        @"Можно проверить до 16 384 символов.", @"16,384文字以内で入力してください。");
    else if (removed) _status.text = [NSString stringWithFormat:CLDLocalized(@"Tracking parameters removed · %lu",
        @"Удалено параметров отслеживания · %lu", @"取り除いた追跡パラメーター · %lu"), (unsigned long)removed];
    else if (_original.text.length) _status.text = CLDLocalized(@"No known tracking parameters removed.",
        @"Известные параметры отслеживания не удалялись.", @"削除対象の追跡パラメーターはありません。");
    else _status.text = nil;
    _copy.enabled = _result.text.length && _original.text.length <= 16384;
    _copy.alpha = _copy.enabled ? 1 : 0.45;
}

- (void)endEditing { [_original resignFirstResponder]; }

- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)copyResult {
    if (!_copy.enabled) return;
    UIPasteboard.generalPasteboard.string = _result.text;
    _status.text = CLDLocalized(@"Result copied", @"Результат скопирован", @"結果をコピーしました");
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, _status.text);
}

@end

void CLDPresentShareLinkCleaner(UIViewController *presenter) {
    if (presenter) CLDPresentEditor([CLDShareLinkPreview new], presenter);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
