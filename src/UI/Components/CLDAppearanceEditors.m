// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAppearanceEditors.h"
#import "CLDAccentBackdrop.h"
#import "CLDFontHook.h"
#import "CLDLoc.h"
#import "CLDPickerHost.h"
#import "CLDSettings.h"
#import "CLDTheme.h"
#import <CoreText/CoreText.h>
#import <QuartzCore/QuartzCore.h>

NSString *const CLDTabBarLayoutKey = @"tabbar.layout";

NSArray<NSString *> *CLDTabBarRoleIdentifiers(void) {
    return @[@"home", @"friends", @"inbox", @"profile", @"shop", @"explore", @"create"];
}

static NSArray<NSString *> *gAvailableTabRoles;

void CLDRememberTabBarRoles(NSArray<NSString *> *roles) {
    if (roles.count >= 3 && ![gAvailableTabRoles isEqualToArray:roles]) gAvailableTabRoles = [roles copy];
}

NSArray<NSNumber *> *CLDTabBarOrderedIndexes(NSArray<NSString *> *roles, NSArray<NSString *> *order) {
    if (order.count < 2) return nil;
    NSMutableDictionary<NSString *, NSNumber *> *slots = [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *duplicates = [NSMutableSet set];
    [roles enumerateObjectsUsingBlock:^(NSString *role, NSUInteger index, __unused BOOL *stop) {
        if (![order containsObject:role]) return;
        if (slots[role]) [duplicates addObject:role];
        else slots[role] = @(index);
    }];
    [slots removeObjectsForKeys:duplicates.allObjects];
    if (slots.count < 2) return nil;
    NSArray<NSNumber *> *positions = [slots.allValues sortedArrayUsingSelector:@selector(compare:)];
    NSMutableArray<NSNumber *> *indexes = [NSMutableArray arrayWithCapacity:roles.count];
    for (NSUInteger i = 0; i < roles.count; i++) [indexes addObject:@(i)];
    NSUInteger cursor = 0;
    for (NSString *role in order) {
        NSNumber *slot = slots[role];
        if (!slot) continue;
        indexes[positions[cursor++].unsignedIntegerValue] = slot;
        [slots removeObjectForKey:role];
    }
    return indexes;
}

static NSArray<NSString *> *CLDTabIconChoices(void) {
    return @[@"house", @"sparkles.tv", @"person.2", @"heart", @"envelope", @"bubble.left", @"person.crop.circle",
             @"star", @"bag", @"cart", @"magnifyingglass", @"safari", @"plus", @"camera", @"bolt", @"moon.stars"];
}

static NSString *CLDTabLabel(id input) {
    if (![input isKindOfClass:NSString.class] || [input length] > 160) return nil;
    NSString *trimmed = [input stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!trimmed.length || [trimmed rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
    __block NSUInteger count = 0;
    [trimmed enumerateSubstringsInRange:NSMakeRange(0, trimmed.length) options:NSStringEnumerationByComposedCharacterSequences
                            usingBlock:^(__unused NSString *part, __unused NSRange partRange, __unused NSRange enclosingRange, BOOL *stop) {
        if (++count > 20) *stop = YES;
    }];
    return count <= 20 ? trimmed : nil;
}

NSDictionary *CLDValidatedTabBarLayout(id stored) {
    if (![stored isKindOfClass:NSDictionary.class]) return @{};
    NSArray *known = CLDTabBarRoleIdentifiers();
    NSMutableOrderedSet *order = [NSMutableOrderedSet orderedSet];
    NSMutableDictionary *titles = [NSMutableDictionary dictionary], *icons = [NSMutableDictionary dictionary];
    id rawOrder = stored[@"order"];
    if ([rawOrder isKindOfClass:NSArray.class] && [rawOrder count] <= known.count) {
        for (id role in rawOrder) if ([known containsObject:role]) [order addObject:role];
    }
    id rawTitles = stored[@"labels"], rawIcons = stored[@"icons"];
    NSArray *symbols = CLDTabIconChoices();
    for (NSString *role in known) {
        NSString *title = [rawTitles isKindOfClass:NSDictionary.class] ? CLDTabLabel(rawTitles[role]) : nil;
        id icon = [rawIcons isKindOfClass:NSDictionary.class] ? rawIcons[role] : nil;
        if (title) titles[role] = title;
        if (icon && [symbols containsObject:icon]) icons[role] = icon;
    }
    NSMutableDictionary *layout = [NSMutableDictionary dictionary];
    if (order.count > 1) layout[@"order"] = order.array;
    if (titles.count) layout[@"labels"] = [titles copy];
    if (icons.count) layout[@"icons"] = [icons copy];
    return [layout copy];
}

static UILabel *CLDPreviewLabel(NSString *title, UIColor *color, CGFloat size, UIFontWeight weight) {
    UILabel *label = [UILabel new];
    label.text = title;
    label.textColor = color;
    CLDSetPreviewFont(label, 0, NULL, size, weight);
    label.numberOfLines = 0;
    return label;
}

@interface CLDAppearanceButton : UIControl
@end

@implementation CLDAppearanceButton
- (BOOL)accessibilityActivate {
    if (!self.enabled) return NO;
    [self sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}
@end

static UIControl *CLDEditorControl(NSString *title, UIImage *image, BOOL showsTitle, UIColor *ink, UIColor *fill, CGFloat size) {
    UIControl *control = [CLDAppearanceButton new];
    control.backgroundColor = fill;
    control.layer.cornerRadius = CLDTheme.shared.hub ? 10 : 14;
    control.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    control.layer.borderColor = [fill isEqual:UIColor.clearColor] ? UIColor.clearColor.CGColor : CLDTheme.shared.hairline.CGColor;
    control.layer.cornerCurve = kCACornerCurveContinuous;
    control.isAccessibilityElement = YES;
    control.accessibilityTraits = UIAccessibilityTraitButton;
    control.accessibilityLabel = title;
    UIStackView *stack = [UIStackView new];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 2;
    stack.userInteractionEnabled = NO;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    if (image) {
        UIImageView *glyph = [[UIImageView alloc] initWithImage:image];
        glyph.tintColor = ink;
        glyph.contentMode = UIViewContentModeScaleAspectFit;
        [stack addArrangedSubview:glyph];
        [glyph.widthAnchor constraintEqualToConstant:17].active = YES;
        [glyph.heightAnchor constraintEqualToConstant:17].active = YES;
    }
    if (showsTitle) {
        UILabel *label = CLDPreviewLabel(title, ink, size, UIFontWeightSemibold);
        label.numberOfLines = image ? 1 : 2;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.textAlignment = NSTextAlignmentCenter;
        [stack addArrangedSubview:label];
        [label.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    }
    [control addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:control.leadingAnchor constant:image ? 2 : 6],
        [stack.trailingAnchor constraintEqualToAnchor:control.trailingAnchor constant:image ? -2 : -6],
        [stack.centerYAnchor constraintEqualToAnchor:control.centerYAnchor],
        [stack.topAnchor constraintGreaterThanOrEqualToAnchor:control.topAnchor constant:3],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:control.bottomAnchor constant:-3],
    ]];
    return control;
}

UILayoutGuide *CLDEditorChrome(UIViewController *editor, NSString *title, NSArray<NSString *> *titles,
                              NSArray<NSString *> *actions, NSArray<UIControl *> **controls) {
    CLDTheme *theme = CLDTheme.shared;
    UIView *view = editor.view;
    view.backgroundColor = theme.bg;
    // The accent editor has its own interactive preview. Avoid running two
    // renderers and two touch trackers while it is visible.
    if (theme.hub && ![editor isKindOfClass:NSClassFromString(@"CLDAccentEditor")])
        CLDInstallAccentBackdrop(view);
    view.accessibilityViewIsModal = YES;
    UILabel *heading = CLDPreviewLabel(title, theme.textPrimary, 22, UIFontWeightBold);
    heading.font = [theme displayFontOfSize:22 weight:UIFontWeightBold];
    heading.accessibilityTraits = UIAccessibilityTraitHeader;
    heading.numberOfLines = 2;
    heading.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *accent = [UIView new];
    accent.backgroundColor = theme.accentBright;
    accent.layer.cornerRadius = 1.5;
    accent.translatesAutoresizingMaskIntoConstraints = NO;
    accent.isAccessibilityElement = NO;
    UIStackView *footer = [UIStackView new];
    footer.distribution = UIStackViewDistributionFillEqually;
    footer.spacing = 8;
    footer.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSUInteger i = 0; i < titles.count; i++) {
        BOOL primary = i == titles.count - 1;
        UIControl *button = CLDEditorControl(titles[i], nil, YES, primary ? theme.accentPillFg : theme.textPrimary,
                                             primary ? theme.accentPillBg : theme.surface, 15);
        [button addTarget:editor action:NSSelectorFromString(actions[i]) forControlEvents:UIControlEventTouchUpInside];
        [footer addArrangedSubview:button];
    }
    if (controls) *controls = (NSArray<UIControl *> *)footer.arrangedSubviews;
    [view addSubview:accent];
    [view addSubview:heading];
    [view addSubview:footer];
    UILayoutGuide *safe = view.safeAreaLayoutGuide;
    UILayoutGuide *content = [UILayoutGuide new];
    [view addLayoutGuide:content];
    // Keep the action row visible above a docked keyboard, including while it is dragged.
    NSLayoutConstraint *resting = [footer.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12];
    resting.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *keyboard = [footer.bottomAnchor constraintLessThanOrEqualToAnchor:view.keyboardLayoutGuide.topAnchor constant:-8];
    keyboard.priority = UILayoutPriorityRequired - 1;
    [NSLayoutConstraint activateConstraints:@[
        [heading.topAnchor constraintEqualToAnchor:safe.topAnchor constant:14],
        [accent.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [accent.centerYAnchor constraintEqualToAnchor:heading.centerYAnchor],
        [accent.widthAnchor constraintEqualToConstant:3],
        [accent.heightAnchor constraintEqualToConstant:18],
        [heading.leadingAnchor constraintEqualToAnchor:accent.trailingAnchor constant:9],
        [heading.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [footer.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [footer.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        resting, keyboard,
        [footer.bottomAnchor constraintLessThanOrEqualToAnchor:safe.bottomAnchor constant:-12],
        [footer.topAnchor constraintGreaterThanOrEqualToAnchor:heading.bottomAnchor constant:24],
        [footer.heightAnchor constraintEqualToConstant:48],
        [content.topAnchor constraintEqualToAnchor:heading.bottomAnchor constant:12],
        [content.bottomAnchor constraintEqualToAnchor:footer.topAnchor constant:-12],
        [content.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
    ]];
    return content;
}

void CLDPresentEditor(UIViewController *editor, UIViewController *from) {
    editor.overrideUserInterfaceStyle = CLDTheme.shared.nothingLight ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark;
    editor.modalPresentationStyle = UIModalPresentationFullScreen;
    [CLDPickerHost present:editor from:from];
}

@interface CLDFontPreviewController : UIViewController
- (instancetype)initWithName:(NSString *)name family:(NSInteger)family font:(CGFontRef)font bold:(CGFontRef)bold percent:(NSInteger)percent
                        apply:(BOOL (^)(NSInteger))apply applied:(dispatch_block_t)applied;
@end

@implementation CLDFontPreviewController {
    NSInteger _family;
    CGFontRef _graphicsFont;
    CGFontRef _boldFont;
    NSInteger _percent;
    NSUInteger _sampleLanguage;
    UILabel *_scaleLabel, *_errorLabel, *_coverageLabel;
    BOOL _compareSystem;
    NSArray<UILabel *> *_styledLabels;
    NSArray<NSNumber *> *_sizes, *_weights;
    BOOL (^_apply)(NSInteger);
    dispatch_block_t _applied;
}

- (instancetype)initWithName:(NSString *)name family:(NSInteger)family font:(CGFontRef)font bold:(CGFontRef)bold percent:(NSInteger)percent
                        apply:(BOOL (^)(NSInteger))apply applied:(dispatch_block_t)applied {
    if ((self = [super init])) {
        self.title = name;
        _family = family;
        _graphicsFont = font ? CGFontRetain(font) : NULL;
        _boldFont = bold ? CGFontRetain(bold) : NULL;
        _percent = MIN(200, MAX(50, percent));
        _apply = [apply copy];
        _applied = [applied copy];
    }
    return self;
}

- (void)dealloc {
    if (_graphicsFont) CGFontRelease(_graphicsFont);
    if (_boldFont) CGFontRelease(_boldFont);
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *theme = CLDTheme.shared;
    UILayoutGuide *viewport = CLDEditorChrome(self, self.title, @[CLDLocalized(@"Cancel", @"Отмена", @"キャンセル"), CLDLocalized(@"Apply", @"Применить", @"適用")], @[@"cancel", @"save"], NULL);
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    UIStackView *body = [[UIStackView alloc] init];
    body.axis = UILayoutConstraintAxisVertical;
    body.spacing = 16;
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:body];
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    UILayoutGuide *content = scroll.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:viewport.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:viewport.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:viewport.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:viewport.trailingAnchor],
        [body.topAnchor constraintEqualToAnchor:content.topAnchor constant:2],
        [body.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-12],
        [body.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [body.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
    ]];
    _scaleLabel = CLDPreviewLabel(@"", theme.textPrimary, 14, UIFontWeightSemibold);
    _scaleLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    [body addArrangedSubview:_scaleLabel];
    UISlider *scale = [UISlider new];
    scale.minimumValue = 50;
    scale.maximumValue = 200;
    scale.value = _percent;
    scale.minimumTrackTintColor = theme.accentBright;
    scale.accessibilityLabel = CLDLocalized(@"Font size", @"Размер шрифта", @"文字サイズ");
    [scale addTarget:self action:@selector(changeScale:) forControlEvents:UIControlEventValueChanged];
    [body addArrangedSubview:scale];

    UISegmentedControl *comparison = [[UISegmentedControl alloc] initWithItems:@[
        CLDLocalized(@"Selected font", @"Выбранный", @"選択中"),
        CLDLocalized(@"System font", @"Системный", @"システム")]];
    comparison.selectedSegmentIndex = 0;
    comparison.selectedSegmentTintColor = theme.accentPillBg;
    [comparison setTitleTextAttributes:@{NSForegroundColorAttributeName:theme.accentPillFg} forState:UIControlStateSelected];
    comparison.accessibilityLabel = CLDLocalized(@"Compare typefaces", @"Сравнение шрифтов", @"フォントを比較");
    [comparison addTarget:self action:@selector(changeComparison:) forControlEvents:UIControlEventValueChanged];
    [body addArrangedSubview:comparison];

    UISegmentedControl *sample = [[UISegmentedControl alloc] initWithItems:@[@"English", @"Русский", @"日本語"]];
    NSUInteger selected = [@[@"en", @"ru", @"ja"] indexOfObject:CLDLang()];
    _sampleLanguage = selected == NSNotFound ? 0 : selected;
    sample.selectedSegmentIndex = (NSInteger)_sampleLanguage;
    sample.selectedSegmentTintColor = theme.accentPillBg;
    [sample setTitleTextAttributes:@{NSForegroundColorAttributeName:theme.accentPillFg} forState:UIControlStateSelected];
    sample.accessibilityLabel = CLDLocalized(@"Sample language", @"Язык примера", @"見本の言語");
    [sample addTarget:self action:@selector(changeSample:) forControlEvents:UIControlEventValueChanged];
    [body addArrangedSubview:sample];

    UILabel *heading = CLDPreviewLabel(nil, theme.textPrimary, 20, UIFontWeightBold);
    UILabel *description = CLDPreviewLabel(nil, theme.textPrimary, 15, UIFontWeightRegular);
    UILabel *alphabet = CLDPreviewLabel(nil, theme.textMuted, 13, UIFontWeightRegular);
    UILabel *row = CLDPreviewLabel(nil, theme.textPrimary, 15, UIFontWeightSemibold);
    UILabel *tab = CLDPreviewLabel(nil, theme.accentPillFg, 11, UIFontWeightSemibold);
    UILabel *secondary = CLDPreviewLabel(nil, theme.textPrimary, 11, UIFontWeightMedium);
    UIStackView *card = [[UIStackView alloc] initWithArrangedSubviews:@[heading, description, alphabet, row]];
    card.axis = UILayoutConstraintAxisVertical;
    card.spacing = 12;
    card.layoutMargins = UIEdgeInsetsMake(15, 15, 15, 15);
    card.layoutMarginsRelativeArrangement = YES;
    card.backgroundColor = theme.surface;
    card.layer.cornerRadius = theme.cardRadius;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = theme.hairline.CGColor;
    card.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    [body addArrangedSubview:card];
    UIStackView *bar = [[UIStackView alloc] initWithArrangedSubviews:@[tab, secondary]];
    bar.distribution = UIStackViewDistributionFillEqually;
    bar.spacing = 8;
    bar.layoutMarginsRelativeArrangement = YES;
    bar.layoutMargins = UIEdgeInsetsMake(5, 6, 5, 6);
    bar.backgroundColor = theme.surface;
    bar.layer.cornerRadius = 20;
    tab.backgroundColor = theme.accentPillBg;
    tab.layer.cornerRadius = 14;
    tab.clipsToBounds = YES;
    [tab.heightAnchor constraintGreaterThanOrEqualToConstant:38].active = YES;
    tab.textAlignment = secondary.textAlignment = NSTextAlignmentCenter;
    [body addArrangedSubview:bar];
    _styledLabels = @[heading, description, alphabet, row, tab, secondary];
    _sizes = @[@20, @15, @13, @15, @11, @11];
    _weights = @[@(UIFontWeightBold), @(UIFontWeightRegular), @(UIFontWeightRegular),
                 @(UIFontWeightSemibold), @(UIFontWeightSemibold), @(UIFontWeightMedium)];
    if (_graphicsFont) {
        CTFontRef face = CTFontCreateWithGraphicsFont(_graphicsFont, 15, NULL, NULL);
        const UniChar samples[][4] = {{'A', 'a', 'Z', 'z'}, {0x0416, 0x044F, 0x0449, 0x044E}, {0x3042, 0x30A2, 0x6F22, 0x5B57}};
        NSArray<NSString *> *scripts = @[CLDLocalized(@"Latin", @"латиница", @"ラテン文字"),
            CLDLocalized(@"Cyrillic", @"кириллица", @"キリル文字"),
            CLDLocalized(@"Japanese", @"японская письменность", @"日本語")];
        NSMutableArray<NSString *> *missing = [NSMutableArray array];
        for (NSUInteger index = 0; index < scripts.count; index++) {
            CGGlyph glyphs[4] = {0};
            if (!face || !CTFontGetGlyphsForCharacters(face, samples[index], glyphs, 4)) [missing addObject:scripts[index]];
        }
        if (face) CFRelease(face);
        if (missing.count) {
            NSString *format = CLDLocalized(@"System fallback in the preview: %@", @"Системная подстановка в примере: %@", @"プレビューでシステムフォントを使用：%@");
            _coverageLabel = CLDPreviewLabel([NSString stringWithFormat:format, [missing componentsJoinedByString:@", "]], theme.textMuted, 13, UIFontWeightMedium);
            [body addArrangedSubview:_coverageLabel];
        }
    }
    _errorLabel = CLDPreviewLabel(CLDLocalized(@"Could not load the font", @"Шрифт не загрузился", @"フォントを読み込めませんでした"), UIColor.systemRedColor, 14, UIFontWeightMedium);
    _errorLabel.hidden = YES;
    [body addArrangedSubview:_errorLabel];
    [self updateSamples];
    [self changeScale:scale];
}

- (void)updateSamples {
    NSArray<NSArray<NSString *> *> *strings = @[
        @[@"For You", @"The lanterns lit up just before the rain. · 12.4K", @"Aa Bb Cc · 0123456789", @"I saved this for later.",
          @"Profile", @"Inbox"],
        @[@"Для вас", @"Фонари зажглись перед дождём. · 12,4 тыс.", @"Аа Бб Вв · Ёё Щщ · 0123456789", @"Сохранил это на потом.",
          @"Профиль", @"Входящие"],
        @[@"おすすめ", @"雨が降る前に、提灯に明かりがともった。 · 1.2万", @"あいうえお・カキクケコ・東京の夜 · 0123456789", @"あとで見るために保存したよ。",
          @"プロフィール", @"受信トレイ"]];
    NSArray<NSString *> *selected = strings[_sampleLanguage];
    [_styledLabels enumerateObjectsUsingBlock:^(UILabel *label, NSUInteger index, __unused BOOL *stop) {
        label.text = selected[index];
    }];
}

- (void)changeSample:(UISegmentedControl *)sender {
    if (sender.selectedSegmentIndex < 0 || sender.selectedSegmentIndex >= 3) return;
    _sampleLanguage = (NSUInteger)sender.selectedSegmentIndex;
    [self updateSamples];
    [self applyPreviewFonts];
}

- (void)changeScale:(UISlider *)sender {
    _percent = lroundf(sender.value);
    sender.accessibilityValue = [NSString stringWithFormat:@"%ld%%", (long)_percent];
    _scaleLabel.text = [NSString stringWithFormat:@"%@ · %@", CLDLocalized(@"Font size", @"Размер шрифта", @"文字サイズ"), sender.accessibilityValue];
    [self applyPreviewFonts];
}

- (void)changeComparison:(UISegmentedControl *)sender {
    _compareSystem = sender.selectedSegmentIndex == 1;
    _coverageLabel.hidden = _compareSystem;
    [self applyPreviewFonts];
}

- (void)applyPreviewFonts {
    NSString *language = @[@"en", @"ru", @"ja"][_sampleLanguage];
    for (NSUInteger index = 0; index < _styledLabels.count; index++) {
        CLDSetTypefacePreview(_styledLabels[index], _compareSystem ? 0 : _family, _compareSystem ? NULL : _graphicsFont,
            _compareSystem ? NULL : _boldFont, [_sizes[index] doubleValue] * _percent / 100, [_weights[index] doubleValue], language);
    }
}

- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)accessibilityPerformEscape { [self cancel]; return YES; }
- (void)save {
    if (_apply && !_apply(_percent)) {
        _errorLabel.hidden = NO;
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, _errorLabel.text);
        return;
    }
    [self dismissViewControllerAnimated:YES completion:_applied];
}
@end

static CGFontRef CLDPreviewGraphicsFont(NSURL *file) CF_RETURNS_RETAINED;
static CGFontRef CLDPreviewGraphicsFont(NSURL *file) {
    CGDataProviderRef provider = file ? CGDataProviderCreateWithURL((__bridge CFURLRef)file) : NULL;
    if (!provider) return NULL;
    CGFontRef font = CGFontCreateWithDataProvider(provider);
    CGDataProviderRelease(provider);
    return font;
}

BOOL CLDPresentFontPreview(UIViewController *from, NSString *name, NSInteger family, NSURL *file, NSURL *boldFile,
                           NSInteger percent, BOOL (^apply)(NSInteger), dispatch_block_t applied) {
    CGFontRef font = family == 4 ? CLDPreviewGraphicsFont(file) : NULL;
    if (family == 4 && !font) return NO;
    CGFontRef bold = font ? CLDPreviewGraphicsFont(boldFile) : NULL;
    CLDFontPreviewController *controller = [[CLDFontPreviewController alloc] initWithName:name family:family
        font:font bold:bold percent:percent apply:apply applied:applied];
    if (font) CGFontRelease(font);
    if (bold) CGFontRelease(bold);
    CLDPresentEditor(controller, from);
    return YES;
}

static NSArray<NSString *> *CLDTabDefaultOrder(void) {
    NSArray *fallback = @[@"home", @"friends", @"create", @"inbox", @"profile", @"shop", @"explore"];
    if (!gAvailableTabRoles) return fallback;
    NSMutableOrderedSet *known = [NSMutableOrderedSet orderedSetWithArray:gAvailableTabRoles];
    [known addObjectsFromArray:fallback];
    return known.array;
}

static NSString *CLDTabDefaultLabel(NSString *role) {
    NSDictionary *labels = @{@"home":CLDLocalized(@"Home", @"Главная", @"ホーム"), @"friends":CLDLocalized(@"Friends", @"Друзья", @"友達"), @"create":CLDLocalized(@"Create", @"Создать", @"作成"),
                             @"inbox":CLDLocalized(@"Inbox", @"Входящие", @"受信トレイ"), @"profile":CLDLocalized(@"Profile", @"Профиль", @"プロフィール"),
                             @"shop":CLDLocalized(@"Shop", @"Магазин", @"ショップ"), @"explore":CLDLocalized(@"Explore", @"Интересное", @"検索")};
    return labels[role];
}

static NSString *CLDTabDefaultIcon(NSString *role) {
    NSDictionary *icons = @{@"home":@"house", @"friends":@"person.2", @"create":@"plus", @"inbox":@"envelope",
                            @"profile":@"person.crop.circle", @"shop":@"bag", @"explore":@"magnifyingglass"};
    return icons[role];
}

static NSArray<NSString *> *CLDEditorOrder(NSDictionary *layout) {
    NSArray<NSString *> *defaults = CLDTabDefaultOrder();
    NSArray<NSString *> *available = gAvailableTabRoles ?: [defaults subarrayWithRange:NSMakeRange(0, 5)];
    NSArray<NSString *> *saved = layout[@"order"];
    NSArray<NSNumber *> *indexes = CLDTabBarOrderedIndexes(available, saved);
    NSMutableOrderedSet *order = [NSMutableOrderedSet orderedSet];
    if (indexes) for (NSNumber *index in indexes) [order addObject:available[index.unsignedIntegerValue]];
    else [order addObjectsFromArray:available];
    if (saved) [order addObjectsFromArray:saved];
    [order addObjectsFromArray:defaults];
    return order.array;
}
static NSArray<NSString *> *CLDVisibleRoles(NSArray<NSString *> *order, NSInteger plusMode) {
    NSMutableArray<NSString *> *visibleRoles = [NSMutableArray array];
    for (NSString *role in order) {
        if ([role isEqualToString:@"create"] && plusMode >= 1 && plusMode <= 3) continue;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        if (gAvailableTabRoles && ![gAvailableTabRoles containsObject:role]) continue;
        if (!gAvailableTabRoles && ([role isEqualToString:@"shop"] || [role isEqualToString:@"explore"])) continue;
        [visibleRoles addObject:role];
    }
    return visibleRoles;
}
NSArray<NSString *> *CLDVisibleTabSymbols(void) {
    NSDictionary *layout = CLDValidatedTabBarLayout([CLDSettings.shared objectForKey:CLDTabBarLayoutKey]);
    NSMutableArray *icons = [NSMutableArray array];
    for (NSString *role in CLDVisibleRoles(CLDEditorOrder(layout), [CLDSettings.shared integerForKey:@"tabbar.plus"]))
        [icons addObject:layout[@"icons"][role] ?: CLDTabDefaultIcon(role) ?: @"circle"];
    return icons;
}

@interface CLDTabBarEditorController : UIViewController <UIGestureRecognizerDelegate>
@property (nonatomic, copy) void (^applied)(BOOL restart);
- (BOOL)moveAccessibleRole:(NSString *)role by:(NSInteger)distance;
- (void)editTab:(NSString *)role;
@end

@implementation CLDTabBarEditorController {
    NSMutableArray<NSString *> *_order;
    NSMutableDictionary<NSString *, NSString *> *_labels, *_icons;
    UIScrollView *_list;
    UIStackView *_preview, *_rows;
    BOOL _customOrder;
    NSString *_selectedPreview;
    UILongPressGestureRecognizer *_reorder;
    UIControl *_draggedRow;
    CADisplayLink *_edgeScroll;
    NSUInteger _dragStartIndex;
    CGFloat _dragOffset;
    BOOL _hadCustomOrder;
    UIControl *_undoAction;
    NSMutableArray<NSDictionary *> *_history;
    NSDictionary *_dragOriginal;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = CLDLocalized(@"Tab bar editor", @"Редактор нижней панели", @"タブバー編集");
    CLDTheme *theme = CLDTheme.shared;
    UILayoutGuide *content = CLDEditorChrome(self, self.title, @[CLDLocalized(@"Cancel", @"Отмена", @"キャンセル"), CLDLocalized(@"Reset", @"Сбросить", @"リセット"), CLDLocalized(@"Save", @"Сохранить", @"保存")],
                                             @[@"cancel", @"reset", @"save"], NULL);
    NSDictionary *layout = CLDValidatedTabBarLayout([CLDSettings.shared objectForKey:CLDTabBarLayoutKey]);
    _order = [CLDEditorOrder(layout) mutableCopy];
    _customOrder = layout[@"order"] != nil;
    _labels = [layout[@"labels"] mutableCopy] ?: [NSMutableDictionary dictionary];
    _icons = [layout[@"icons"] mutableCopy] ?: [NSMutableDictionary dictionary];
    _selectedPreview = @"home";
    _history = [NSMutableArray array];

    UILabel *hint = CLDPreviewLabel(CLDLocalized(@"Drag to reorder. Tap a row or the selected preview tab to edit.", @"Перетащи вкладку для сортировки. Для правок нажми на строку или выбранную вкладку в превью.", @"ドラッグで並べ替え、行やプレビューで選択中のタブをタップして編集できます。"), theme.textMuted, 13, UIFontWeightMedium);
    _undoAction = CLDEditorControl(CLDLocalized(@"Undo", @"Отменить", @"取り消す"), nil, YES, theme.textPrimary, theme.surface2, 13);
    [_undoAction addTarget:self action:@selector(undoEdit) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *toolbar = [[UIStackView alloc] initWithArrangedSubviews:@[hint, _undoAction]];
    toolbar.alignment = UIStackViewAlignmentCenter;
    toolbar.spacing = 12;
    toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    [hint setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    _preview = [UIStackView new];
    _preview.distribution = UIStackViewDistributionFillEqually;
    _preview.spacing = 2;
    _preview.layoutMarginsRelativeArrangement = YES;
    _preview.layoutMargins = UIEdgeInsetsMake(6, 4, 6, 4);
    _preview.backgroundColor = theme.surface;
    _preview.layer.cornerRadius = theme.hub ? theme.cardRadius : 26;
    _preview.layer.cornerCurve = kCACornerCurveContinuous;
    _preview.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    _preview.layer.borderColor = theme.hairline.CGColor;
    _preview.translatesAutoresizingMaskIntoConstraints = NO;
    _list = [UIScrollView new];
    _list.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _list.translatesAutoresizingMaskIntoConstraints = NO;
    _rows = [UIStackView new];
    _rows.axis = UILayoutConstraintAxisVertical;
    _rows.spacing = 1;
    _rows.backgroundColor = theme.hairline;
    _rows.layer.cornerRadius = theme.hub ? theme.groupRadius : 20;
    _rows.layer.cornerCurve = kCACornerCurveContinuous;
    _rows.clipsToBounds = YES;
    _rows.translatesAutoresizingMaskIntoConstraints = NO;
    [_list addSubview:_rows];
    _reorder = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(trackReorder:)];
    _reorder.minimumPressDuration = 0.25;
    _reorder.delegate = self;
    [_rows addGestureRecognizer:_reorder];
    [self.view addSubview:toolbar];
    [self.view addSubview:_preview];
    [self.view addSubview:_list];
    UILayoutGuide *listContent = _list.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [toolbar.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [toolbar.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [toolbar.topAnchor constraintEqualToAnchor:content.topAnchor],
        [_undoAction.heightAnchor constraintEqualToConstant:44],
        [_undoAction.widthAnchor constraintEqualToConstant:90],
        [_preview.topAnchor constraintEqualToAnchor:toolbar.bottomAnchor constant:8],
        [_preview.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:14],
        [_preview.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-14],
        [_preview.heightAnchor constraintEqualToConstant:52],
        [_list.topAnchor constraintEqualToAnchor:_preview.bottomAnchor constant:10],
        [_list.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:14],
        [_list.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-14],
        [_list.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [_rows.topAnchor constraintEqualToAnchor:listContent.topAnchor],
        [_rows.leadingAnchor constraintEqualToAnchor:listContent.leadingAnchor],
        [_rows.trailingAnchor constraintEqualToAnchor:listContent.trailingAnchor],
        [_rows.bottomAnchor constraintEqualToAnchor:listContent.bottomAnchor],
        [_rows.widthAnchor constraintEqualToAnchor:_list.frameLayoutGuide.widthAnchor],
    ]];
    [self updateRole];
}

- (NSDictionary *)editorState {
    return @{@"order":[_order copy], @"customOrder":@(_customOrder), @"labels":[_labels copy], @"icons":[_icons copy]};
}

- (void)updateUndoButton {
    _undoAction.enabled = _history.count > 0;
    _undoAction.alpha = _undoAction.enabled ? 1 : 0.5;
    _undoAction.accessibilityTraits = UIAccessibilityTraitButton | (_undoAction.enabled ? 0 : UIAccessibilityTraitNotEnabled);
}

- (void)recordState:(NSDictionary *)previous {
    if (!previous || [previous isEqualToDictionary:[self editorState]]) return;
    if (_history.count == 20) [_history removeObjectAtIndex:0];
    [_history addObject:previous];
    [self updateUndoButton];
}

- (void)undoEdit {
    NSDictionary *previous = _history.lastObject;
    if (!previous || _draggedRow) return;
    [_history removeLastObject];
    _order = [previous[@"order"] mutableCopy];
    _customOrder = [previous[@"customOrder"] boolValue];
    _labels = [previous[@"labels"] mutableCopy];
    _icons = [previous[@"icons"] mutableCopy];
    [self updateRole];
    if (UIAccessibilityIsVoiceOverRunning())
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,
            CLDLocalized(@"Tab change undone", @"Изменение отменено", @"タブの変更を取り消しました"));
}

- (void)renderPreview {
    for (UIView *view in _preview.arrangedSubviews) [view removeFromSuperview];
    CLDTheme *theme = CLDTheme.shared;
    NSInteger plusMode = [CLDSettings.shared integerForKey:@"tabbar.plus"];
    __weak typeof(self) weakSelf = self;
    NSArray<NSString *> *visibleRoles = CLDVisibleRoles(_order, plusMode);
    if (!_selectedPreview || ![visibleRoles containsObject:_selectedPreview]) _selectedPreview = visibleRoles.firstObject;
    for (NSString *role in visibleRoles) {
        BOOL selected = [role isEqualToString:_selectedPreview];
        UIImage *icon = [UIImage systemImageNamed:_icons[role] ?: CLDTabDefaultIcon(role)
                               withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold]];
        NSString *label = _labels[role] ?: CLDTabDefaultLabel(role);
        UIControl *button = CLDEditorControl(label, icon, ![role isEqualToString:@"create"] || _labels[role] != nil,
                                             selected ? theme.accentPillFg : theme.textPrimary,
                                             selected ? theme.accentPillBg : UIColor.clearColor, 10);
        button.accessibilityIdentifier = [@"preview." stringByAppendingString:role];
        [button addAction:[UIAction actionWithHandler:^(__unused UIAction *action) {
            typeof(self) editor = weakSelf;
            if (!editor) return;
            if ([editor->_selectedPreview isEqualToString:role]) { [editor editTab:role]; return; }
            editor->_selectedPreview = role;
            [editor renderPreview];
            if (!UIAccessibilityIsVoiceOverRunning()) return;
            for (UIControl *option in editor->_preview.arrangedSubviews) {
                if (option.accessibilityTraits & UIAccessibilityTraitSelected) {
                    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, option);
                    break;
                }
            }
        }] forControlEvents:UIControlEventTouchUpInside];
        if (selected) button.accessibilityTraits |= UIAccessibilityTraitSelected;
        [_preview addArrangedSubview:button];
    }
}

- (void)refreshAccessibilityActions {
    __weak typeof(self) weakSelf = self;
    for (NSUInteger index = 0; index < _order.count; index++) {
        UIControl *row = (UIControl *)_rows.arrangedSubviews[index];
        NSString *role = _order[index];
        NSMutableArray<UIAccessibilityCustomAction *> *actions = [NSMutableArray arrayWithCapacity:2];
        if (index > 0) {
            [actions addObject:[[UIAccessibilityCustomAction alloc] initWithName:CLDLocalized(@"Move up", @"Переместить выше", @"上に移動")
                actionHandler:^BOOL(__unused UIAccessibilityCustomAction *action) {
                    return [weakSelf moveAccessibleRole:role by:-1];
                }]];
        }
        if (index + 1 < _order.count) {
            [actions addObject:[[UIAccessibilityCustomAction alloc] initWithName:CLDLocalized(@"Move down", @"Переместить ниже", @"下に移動")
                actionHandler:^BOOL(__unused UIAccessibilityCustomAction *action) {
                    return [weakSelf moveAccessibleRole:role by:1];
                }]];
        }
        row.accessibilityCustomActions = actions;
    }
}

- (void)renderRows {
    for (UIView *view in _rows.arrangedSubviews) [view removeFromSuperview];
    CLDTheme *theme = CLDTheme.shared;
    for (NSString *role in _order) {
        NSString *name = _labels[role] ?: CLDTabDefaultLabel(role);
        UIControl *row = [CLDAppearanceButton new];
        row.backgroundColor = theme.surface;
        row.isAccessibilityElement = YES;
        row.accessibilityLabel = name;
        row.accessibilityValue = _labels[role] ? CLDTabDefaultLabel(role) : nil;
        row.accessibilityTraits = UIAccessibilityTraitButton;
        row.accessibilityIdentifier = role;
        [row addTarget:self action:@selector(editRole:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:_icons[role] ?: CLDTabDefaultIcon(role)]];
        glyph.tintColor = theme.accentBright;
        glyph.contentMode = UIViewContentModeScaleAspectFit;
        UILabel *title = CLDPreviewLabel(name, theme.textPrimary, 15, UIFontWeightSemibold);
        title.numberOfLines = 1;
        UIStackView *titles = [[UIStackView alloc] initWithArrangedSubviews:@[title]];
        titles.axis = UILayoutConstraintAxisVertical;
        if (_labels[role]) {
            UILabel *original = CLDPreviewLabel(CLDTabDefaultLabel(role), theme.textMuted, 11, UIFontWeightRegular);
            original.numberOfLines = 1;
            [titles addArrangedSubview:original];
        }
        UIImageView *grip = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"line.3.horizontal"]];
        grip.tintColor = theme.textMuted;
        grip.contentMode = UIViewContentModeCenter;
        UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[glyph, titles, grip]];
        content.alignment = UIStackViewAlignmentCenter;
        content.spacing = 12;
        content.userInteractionEnabled = NO;
        content.translatesAutoresizingMaskIntoConstraints = NO;
        [row addSubview:content];
        [_rows addArrangedSubview:row];
        [NSLayoutConstraint activateConstraints:@[
            [row.heightAnchor constraintEqualToConstant:52],
            [content.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14],
            [content.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-4],
            [content.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
            [glyph.widthAnchor constraintEqualToConstant:21],
            [glyph.heightAnchor constraintEqualToConstant:21],
            [grip.widthAnchor constraintEqualToConstant:44],
            [grip.heightAnchor constraintEqualToConstant:44],
        ]];
    }
    [self refreshAccessibilityActions];
}

- (BOOL)moveRole:(NSString *)role toRow:(NSUInteger)destination {
    NSUInteger source = [_order indexOfObject:role];
    if (source == NSNotFound || source == destination || destination >= _order.count) return NO;
    UIView *row = _rows.arrangedSubviews[source];
    [_order removeObjectAtIndex:source];
    [_order insertObject:role atIndex:destination];
    [_rows removeArrangedSubview:row];
    [_rows insertArrangedSubview:row atIndex:destination];
    [_rows layoutIfNeeded];
    [self renderPreview];
    return YES;
}

- (BOOL)moveAccessibleRole:(NSString *)role by:(NSInteger)distance {
    NSUInteger source = [_order indexOfObject:role];
    if (source == NSNotFound) return NO;
    NSInteger destination = (NSInteger)source + distance;
    NSDictionary *previous = [self editorState];
    if (destination < 0 || destination >= (NSInteger)_order.count || ![self moveRole:role toRow:(NSUInteger)destination])
        return NO;
    _customOrder = YES;
    [self recordState:previous];
    [self refreshAccessibilityActions];
    UIView *row = _rows.arrangedSubviews[(NSUInteger)destination];
    [_list scrollRectToVisible:[_list convertRect:row.bounds fromView:row] animated:NO];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, row);
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    CGPoint point = [gesture locationInView:_rows];
    CGFloat gripDistance = _rows.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft ?
        point.x : CGRectGetWidth(_rows.bounds) - point.x;
    return gripDistance <= 52 && CGRectContainsPoint(_rows.bounds, point);
}

- (void)updateDragPosition {
    CGFloat draggedCenter = [_reorder locationInView:_rows].y - _dragOffset;
    NSUInteger destination = 0;
    for (UIView *row in _rows.arrangedSubviews) {
        if (row != _draggedRow && row.center.y < draggedCenter) destination++;
    }
    [self moveRole:_draggedRow.accessibilityIdentifier toRow:destination];
    _draggedRow.transform = CGAffineTransformMakeTranslation(0, draggedCenter - _draggedRow.center.y);
}

- (void)scrollDragEdge:(CADisplayLink *)tick {
    CGRect viewport = _list.bounds;
    CGFloat y = [_reorder locationInView:_list].y;
    CGFloat edge = MIN(36, CGRectGetHeight(viewport) / 4);
    CGFloat top = CGRectGetMinY(viewport);
    CGFloat bottom = CGRectGetMaxY(viewport);
    CGFloat speed = y < top + edge ? -MIN(edge, top + edge - y) : MAX(0, MIN(edge, y - (bottom - edge)));
    CGFloat limit = MAX(0, _list.contentSize.height - CGRectGetHeight(viewport));
    CGFloat offset = MIN(limit, MAX(0, _list.contentOffset.y + speed * 8 * (tick.targetTimestamp - tick.timestamp)));
    if (fabs(offset - _list.contentOffset.y) < 0.1) return;
    _list.contentOffset = CGPointMake(0, offset);
    [self updateDragPosition];
}

- (void)finishDrag:(BOOL)commit {
    [_edgeScroll invalidate];
    _edgeScroll = nil;
    if (!_draggedRow) return;
    NSString *role = _draggedRow.accessibilityIdentifier;
    if (!commit) [self moveRole:role toRow:_dragStartIndex];
    _customOrder = _hadCustomOrder || (commit && [_order indexOfObject:role] != _dragStartIndex);
    _draggedRow.transform = CGAffineTransformIdentity;
    _draggedRow.layer.zPosition = 0;
    _draggedRow.backgroundColor = CLDTheme.shared.surface;
    _draggedRow = nil;
    if (commit) [self recordState:_dragOriginal];
    _dragOriginal = nil;
    [self refreshAccessibilityActions];
}

- (void)trackReorder:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        CGPoint point = [gesture locationInView:_rows];
        NSUInteger index = [_rows.arrangedSubviews indexOfObjectPassingTest:^BOOL(UIView *row, __unused NSUInteger i, __unused BOOL *stop) {
            return CGRectContainsPoint(row.frame, point);
        }];
        if (index == NSNotFound) return;
        _draggedRow = (UIControl *)_rows.arrangedSubviews[index];
        _dragStartIndex = index;
        _dragOriginal = [self editorState];
        _hadCustomOrder = _customOrder;
        _dragOffset = point.y - _draggedRow.center.y;
        _draggedRow.layer.zPosition = 1;
        _draggedRow.backgroundColor = CLDTheme.shared.surface2;
        _edgeScroll = [CADisplayLink displayLinkWithTarget:self selector:@selector(scrollDragEdge:)];
        [_edgeScroll addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    } else if (gesture.state == UIGestureRecognizerStateChanged && _draggedRow) {
        [self updateDragPosition];
    } else if (gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled ||
               gesture.state == UIGestureRecognizerStateFailed) {
        [self finishDrag:gesture.state == UIGestureRecognizerStateEnded];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self finishDrag:NO];
}

- (void)editRole:(UIControl *)row {
    [self editTab:row.accessibilityIdentifier];
}

- (void)editTab:(NSString *)role {
    UIAlertController *actions = [UIAlertController alertControllerWithTitle:CLDTabDefaultLabel(role) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Tab label", @"Подпись вкладки", @"タブの名前") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [weakSelf editLabel:role];
    }]];
    [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Icon", @"Иконка", @"アイコン") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        [weakSelf editIcon:role];
    }]];
    if (_labels[role] || _icons[role]) {
        [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Reset this tab", @"Сбросить эту вкладку", @"このタブを初期状態に戻す") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            typeof(self) editor = weakSelf;
            if (!editor) return;
            NSDictionary *previous = [editor editorState];
            [editor->_labels removeObjectForKey:role];
            [editor->_icons removeObjectForKey:role];
            [editor recordState:previous];
            [editor updateRole];
        }]];
    }
    [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [CLDPickerHost present:actions from:self];
}
- (void)updateRole {
    [self updateUndoButton];
    [self renderPreview];
    [self renderRows];
}
- (void)editLabel:(NSString *)role {
    UIAlertController *dialog = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Tab label", @"Подпись вкладки", @"タブの名前")
                                                                    message:CLDLocalized(@"Up to 20 characters. Leave blank to use the original label.", @"До 20 символов. Пустое поле вернёт исходную подпись.", @"20文字まで。空欄にすると元の名前に戻ります。")
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [dialog addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = self->_labels[role];
        field.placeholder = CLDTabDefaultLabel(role);
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakDialog = dialog;
    [dialog addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [dialog addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Save", @"Сохранить", @"保存") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        typeof(self) editor = weakSelf;
        if (!editor) return;
        NSString *value = [weakDialog.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSString *label = CLDTabLabel(value);
        if (value.length && !label) {
            UIAlertController *warning = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Check the label", @"Проверь подпись", @"名前を確認")
                                                                             message:CLDLocalized(@"Up to 20 characters. Leave blank to use the original label.", @"До 20 символов. Пустое поле вернёт исходную подпись.", @"20文字まで。空欄にすると元の名前に戻ります。")
                                                                      preferredStyle:UIAlertControllerStyleAlert];
            [warning addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"OK", @"Понятно", @"了解") style:UIAlertActionStyleDefault handler:nil]];
            [CLDPickerHost present:warning from:editor];
            return;
        }
        NSDictionary *previous = [editor editorState];
        editor->_labels[role] = label;
        [editor recordState:previous];
        [editor updateRole];
    }]];
    [CLDPickerHost present:dialog from:self];
}
- (void)editIcon:(NSString *)role {
    UIAlertController *dialog = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Icon", @"Иконка", @"アイコン") message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *labels = @[CLDLocalized(@"Home", @"Дом", @"家"), CLDLocalized(@"Video", @"Видео", @"動画"), CLDLocalized(@"People", @"Люди", @"人物"), CLDLocalized(@"Heart", @"Сердце", @"ハート"), CLDLocalized(@"Envelope", @"Письмо", @"封筒"), CLDLocalized(@"Chat", @"Чат", @"チャット"),
                        CLDLocalized(@"Profile", @"Профиль", @"プロフィール"), CLDLocalized(@"Star", @"Звезда", @"星"), CLDLocalized(@"Bag", @"Сумка", @"バッグ"), CLDLocalized(@"Cart", @"Корзина", @"カート"), CLDLocalized(@"Search", @"Поиск", @"検索"), CLDLocalized(@"Compass", @"Компас", @"コンパス"),
                        CLDLocalized(@"Plus", @"Плюс", @"プラス"), CLDLocalized(@"Camera", @"Камера", @"カメラ"), CLDLocalized(@"Lightning", @"Молния", @"稲妻"), CLDLocalized(@"Moon", @"Луна", @"月")];
    __weak typeof(self) weakSelf = self;
    NSArray *symbols = CLDTabIconChoices();
    for (NSUInteger index = 0; index < symbols.count; index++) {
        NSString *symbol = symbols[index];
        if (![UIImage systemImageNamed:symbol]) continue;
        NSString *name = [symbol isEqualToString:_icons[role]] ? [@"✓ " stringByAppendingString:labels[index]] : labels[index];
        [dialog addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            typeof(self) editor = weakSelf;
            if (!editor) return;
            NSDictionary *previous = [editor editorState];
            editor->_icons[role] = symbol;
            [editor recordState:previous];
            [editor updateRole];
        }]];
    }
    [dialog addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Original icon", @"Исходная иконка", @"元のアイコン") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        typeof(self) editor = weakSelf;
        if (!editor) return;
        if (!editor) return;
        NSDictionary *previous = [editor editorState];
        [editor->_icons removeObjectForKey:role];
        [editor recordState:previous];
        [editor updateRole];
    }]];
    [dialog addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル") style:UIAlertActionStyleCancel handler:nil]];
    [CLDPickerHost present:dialog from:self];
}
- (void)reset {
    NSDictionary *previous = [self editorState];
    _order = [CLDTabDefaultOrder() mutableCopy];
    _customOrder = NO;
    [_labels removeAllObjects];
    [_icons removeAllObjects];
    [self recordState:previous];
    [self updateRole];
}
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)accessibilityPerformEscape { [self cancel]; return YES; }
- (void)save {
    CLDSettings *settings = CLDSettings.shared;
    NSDictionary *layout = CLDValidatedTabBarLayout(@{@"order":_customOrder ? _order : @[],
                                                       @"labels":_labels, @"icons":_icons});
    BOOL restart = layout.count && ![settings boolForKey:@"feature.m3TabBar"];
    [settings setObject:layout.count ? layout : nil forKey:CLDTabBarLayoutKey];
    if (restart) [settings setBool:YES forKey:@"feature.m3TabBar"];
    [settings flush];
    void (^callback)(BOOL) = self.applied;
    [self dismissViewControllerAnimated:YES completion:^{ if (callback) callback(restart); }];
}
@end

void CLDPresentTabBarEditor(UIViewController *from, void (^applied)(BOOL restart)) {
    CLDTabBarEditorController *editor = [CLDTabBarEditorController new];
    editor.applied = applied;
    CLDPresentEditor(editor, from);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
