// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDLoc.h"
#import "CLDSafeKV.h"
#import "CLDTheme.h"

typedef NS_ENUM(NSInteger, CLDDescriptionMode) {
    CLDDescriptionReveal,
    CLDDescriptionReader,
    CLDDescriptionReaderShortcut,
};

static const void *kDescriptionState = &kDescriptionState;
static NSHashTable<UIView *> *gDescriptionLabels;

@class CLDDescriptionChip;

@interface CLDDescriptionState : NSObject
@property (nonatomic, strong) CLDDescriptionChip *chip;
@property (nonatomic, copy) NSString *postKey;
@property (nonatomic) CLDDescriptionMode mode;
@property (nonatomic) CGFloat nativeAlpha;
@property (nonatomic) BOOL suppress;
@property (nonatomic) BOOL restoring;
@property (nonatomic) BOOL revealed;
@end

@implementation CLDDescriptionState
@end

@interface CLDDescriptionChip : UIButton
@property (nonatomic, weak) UIView *caption;
@end

@interface CLDDescriptionReaderViewController : UIViewController
@property (nonatomic, copy) NSString *captionText;
@end

@implementation CLDDescriptionReaderViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = CLDLocalized(@"Video description", @"Описание видео", @"動画の説明");
    CLDTheme *theme = CLDTheme.shared;
    self.view.backgroundColor = theme.bg;
    self.navigationController.navigationBar.tintColor = theme.accentBright;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:CLDLocalized(@"Close", @"Закрыть", @"閉じる") style:UIBarButtonItemStylePlain
        target:self action:@selector(closeReader)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:CLDLocalized(@"Copy", @"Копировать", @"コピー") style:UIBarButtonItemStylePlain
        target:self action:@selector(copyDescription)];

    UITextView *reader = [UITextView new];
    reader.translatesAutoresizingMaskIntoConstraints = NO;
    reader.backgroundColor = theme.bg;
    reader.textColor = theme.textPrimary;
    reader.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    reader.adjustsFontForContentSizeCategory = YES;
    reader.editable = NO;
    reader.selectable = YES;
    reader.textContainerInset = UIEdgeInsetsMake(12, 14, 24, 14);
    reader.text = self.captionText;
    [self.view addSubview:reader];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [reader.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [reader.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [reader.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [reader.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
    ]];
}

- (void)closeReader {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)copyDescription {
    UIPasteboard.generalPasteboard.string = self.captionText;
    NSString *status = CLDLocalized(@"Copied", @"Скопировано", @"コピー済み");
    self.navigationItem.rightBarButtonItem.title = status;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    if (UIAccessibilityIsVoiceOverRunning()) {
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, status);
    }
}
@end

static CLDDescriptionMode CLDDescriptionCurrentMode(void) {
    NSInteger mode = [CLDSettings.shared integerForKey:@"video.descriptionMode"];
    return mode >= CLDDescriptionReveal && mode <= CLDDescriptionReaderShortcut ? (CLDDescriptionMode)mode : CLDDescriptionReveal;
}

static NSString *CLDDescriptionString(id value) {
    if ([value isKindOfClass:NSAttributedString.class]) value = [(NSAttributedString *)value string];
    return [value isKindOfClass:NSString.class] ? value : nil;
}

static id CLDDescriptionAweme(UIView *view) {
    Class aweme = objc_getClass("AWEAwemeModel");
    if (!aweme) return nil;
    for (UIView *owner = view; owner && owner != view.window; owner = owner.superview) {
        id model = CLDSafeKV(owner, @"model") ?: CLDSafeKV(CLDSafeKV(owner, @"viewModel"), @"model");
        if ([model isKindOfClass:aweme]) return model;
        id nested = CLDSafeKV(model, @"aweme") ?: CLDSafeKV(owner, @"aweme");
        if ([nested isKindOfClass:aweme]) return nested;
    }
    return nil;
}

static NSString *CLDDescriptionCapture(UIView *caption, NSString **identity) {
    id model = CLDDescriptionAweme(caption);
    NSString *native = CLDDescriptionString(CLDSafeKV(caption, @"text")) ?: CLDDescriptionString(CLDSafeKV(caption, @"attributedText"));
    NSString *full = CLDDescriptionString(CLDSafeKV(model, @"desc"));
    NSString *text = full.length ? full : native;
    id rawID = CLDSafeKV(model, @"awemeId") ?: CLDSafeKV(model, @"awemeID");
    NSString *post = [rawID isKindOfClass:NSString.class] || [rawID isKindOfClass:NSNumber.class] ? [rawID description] : nil;
    *identity = post.length ? [@"post/" stringByAppendingString:post] : text ? [@"caption/" stringByAppendingString:text] : nil;
    return text.length ? text : nil;
}

static void CLDDescriptionApplySuppression(UIView *caption, CLDDescriptionState *state, BOOL suppress) {
    if (state.suppress == suppress) return;
    if (suppress) state.nativeAlpha = caption.alpha;
    state.suppress = suppress;
    state.restoring = YES;
    caption.alpha = suppress ? 0 : state.nativeAlpha;
    state.restoring = NO;
}

static void CLDDescriptionClear(UIView *caption) {
    CLDDescriptionState *state = objc_getAssociatedObject(caption, kDescriptionState);
    if (!state) return;
    CLDDescriptionApplySuppression(caption, state, NO);
    [state.chip removeFromSuperview];
    objc_setAssociatedObject(caption, kDescriptionState, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static CGRect CLDDescriptionButtonFrame(UIView *caption, BOOL shortcut) {
    CGRect space = caption.superview.bounds;
    CGRect box = caption.frame;
    CGFloat size = 38;
    CGFloat left = CGRectGetMinX(box);
    CGFloat top = CGRectGetMidY(box) - size / 2;
    if (shortcut) {
        BOOL rtl = caption.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        CGFloat trailing = rtl ? CGRectGetMinX(box) - size - 5 : CGRectGetMaxX(box) + 5;
        if (trailing >= CGRectGetMinX(space) && trailing + size <= CGRectGetMaxX(space)) {
            left = trailing;
        } else {
            top = CGRectGetMinY(box) - size - 4;
            if (top < CGRectGetMinY(space)) return CGRectNull;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            left = rtl ? CGRectGetMaxX(box) - size : CGRectGetMinX(box);
        }
    }
    if (CGRectGetWidth(space) < size || CGRectGetHeight(space) < size) return CGRectNull;
    left = MAX(CGRectGetMinX(space), MIN(left, CGRectGetMaxX(space) - size));
    top = MAX(CGRectGetMinY(space), MIN(top, CGRectGetMaxY(space) - size));
    return CGRectMake(left, top, size, size);
}

static void CLDDescriptionSync(UIView *caption);

@implementation CLDDescriptionChip
- (BOOL)pointInside:(CGPoint)point withEvent:(__unused UIEvent *)event {
    return CGRectContainsPoint(CGRectInset(self.bounds, -3, -3), point);
}

- (void)openDescription {
    UIView *caption = self.caption;
    if (!caption) return;
    CLDDescriptionState *state = objc_getAssociatedObject(caption, kDescriptionState);
    if (!state || state.chip != self || !caption.window.isKeyWindow || caption.hidden ||
        ![CLDSettings.shared boolForKey:@"feature.descInfo"]) return;
    NSString *identity = nil;
    NSString *text = CLDDescriptionCapture(caption, &identity);
    if (!text.length || ![identity isEqualToString:state.postKey]) {
        CLDDescriptionSync(caption);
        return;
    }
    if (state.mode == CLDDescriptionReveal) {
        state.revealed = YES;
        CLDDescriptionSync(caption);
        return;
    }

    UIViewController *presenter = caption.window.rootViewController;
    while (presenter.presentedViewController && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    if (!presenter.viewIfLoaded || ![caption isDescendantOfView:presenter.viewIfLoaded] ||
        presenter.isBeingDismissed || presenter.presentedViewController) return;
    CLDDescriptionReaderViewController *reader = [CLDDescriptionReaderViewController new];
    reader.captionText = text;
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:reader];
    navigation.modalPresentationStyle = UIModalPresentationPageSheet;
    navigation.sheetPresentationController.detents = @[[UISheetPresentationControllerDetent mediumDetent],
                                                       [UISheetPresentationControllerDetent largeDetent]];
    navigation.sheetPresentationController.prefersGrabberVisible = YES;
    BOOL animated = !UIAccessibilityIsReduceMotionEnabled() && ![CLDSettings.shared boolForKey:@"cld.reduceMotion"];
    [presenter presentViewController:navigation animated:animated completion:nil];
}
@end

static CLDDescriptionChip *CLDDescriptionMakeChip(UIView *caption) {
    CLDDescriptionChip *button = [CLDDescriptionChip buttonWithType:UIButtonTypeSystem];
    button.caption = caption;
    button.layer.cornerRadius = 19;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    button.layer.borderWidth = 0.6;
    [button addTarget:button action:@selector(openDescription) forControlEvents:UIControlEventTouchUpInside];
    return button;
}

static void CLDDescriptionSync(UIView *caption) {
    if (!caption || !NSThread.isMainThread) return;
    if (![CLDSettings.shared boolForKey:@"feature.descInfo"] || !caption.window || !caption.superview) {
        CLDDescriptionClear(caption);
        return;
    }
    NSString *identity = nil;
    NSString *text = CLDDescriptionCapture(caption, &identity);
    if (!text.length) { CLDDescriptionClear(caption); return; }

    CLDDescriptionMode mode = CLDDescriptionCurrentMode();
    CLDDescriptionState *state = objc_getAssociatedObject(caption, kDescriptionState);
    if (state && (state.mode != mode || ![state.postKey isEqualToString:identity])) {
        CLDDescriptionClear(caption);
        state = nil;
    }
    if (!state) {
        state = [CLDDescriptionState new];
        state.mode = mode;
        state.postKey = identity;
        state.nativeAlpha = caption.alpha;
        objc_setAssociatedObject(caption, kDescriptionState, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    BOOL shortcut = mode == CLDDescriptionReaderShortcut;
    CGRect frame = CLDDescriptionButtonFrame(caption, shortcut);
    if (CGRectIsNull(frame) || (mode == CLDDescriptionReveal && state.revealed)) {
        CLDDescriptionApplySuppression(caption, state, NO);
        [state.chip removeFromSuperview];
        state.chip = nil;
        return;
    }

    if (!state.chip) state.chip = CLDDescriptionMakeChip(caption);
    CLDDescriptionChip *chip = state.chip;
    if (chip.superview != caption.superview) [caption.superview addSubview:chip];
    [caption.superview bringSubviewToFront:chip];
    chip.frame = frame;
    chip.hidden = caption.hidden;
    chip.alpha = state.nativeAlpha;
    CLDTheme *theme = CLDTheme.shared;
    chip.backgroundColor = [theme.bg colorWithAlphaComponent:0.87];
    chip.tintColor = theme.accentBright;
    chip.layer.borderColor = [theme.accentBright colorWithAlphaComponent:0.4].CGColor;
    [chip setImage:[UIImage systemImageNamed:mode == CLDDescriptionReveal ? @"info" : @"text.alignleft"] forState:UIControlStateNormal];
    chip.accessibilityLabel = mode == CLDDescriptionReveal ?
        CLDLocalized(@"Reveal video description", @"Показать описание видео", @"動画の説明を表示") :
        CLDLocalized(@"Read video description", @"Читать описание видео", @"動画の説明を読む");
    CLDDescriptionApplySuppression(caption, state, !shortcut);
}

%hook AWEPlayInteractionDescriptionLabel
- (void)layoutSubviews { %orig; CLDDescriptionSync((UIView *)self); }
- (void)didMoveToWindow {
    %orig;
    if (NSThread.isMainThread) [gDescriptionLabels addObject:(UIView *)self];
    CLDDescriptionSync((UIView *)self);
}
- (void)didMoveToSuperview { %orig; CLDDescriptionSync((UIView *)self); }
- (void)setHidden:(BOOL)hidden {
    %orig;
    if (NSThread.isMainThread) {
        CLDDescriptionState *state = objc_getAssociatedObject(self, kDescriptionState);
        state.chip.hidden = ((UIView *)self).hidden;
    }
}
- (void)setAlpha:(CGFloat)alpha {
    CGFloat applied = alpha;
    if (NSThread.isMainThread) {
        CLDDescriptionState *state = objc_getAssociatedObject(self, kDescriptionState);
        if (state && !state.restoring) {
            state.nativeAlpha = alpha;
            state.chip.alpha = alpha;
            if (state.suppress && [CLDSettings.shared boolForKey:@"feature.descInfo"]) applied = 0;
        }
    }
    %orig(applied);
}
%end

BOOL CLDModDisabled(void);
%ctor {
    Class caption = objc_getClass("AWEPlayInteractionDescriptionLabel");
    if (CLDModDisabled() || !caption || ![caption isSubclassOfClass:UIView.class]) return;
    gDescriptionLabels = [NSHashTable weakObjectsHashTable];
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                               usingBlock:^(__unused NSNotification *note) {
        for (UIView *label in gDescriptionLabels.allObjects) CLDDescriptionSync(label);
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
