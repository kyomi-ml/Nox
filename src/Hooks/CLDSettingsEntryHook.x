// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <objc/runtime.h>
#import "CLDLoc.h"
#import "Claudetok.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDTheme.h"
#import "CLDSurfaceView.h"
#import "CLDSettingsViewController.h"
#import "CLDDownloader.h"

BOOL CLDModDisabled(void);
void CLDVersionGateShow(void);

static void CLDPresentModSettings(void) {
    if (CLDModDisabled()) { CLDVersionGateShow(); return; }
    UIWindow *key = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) { if (w.isKeyWindow) { key = w; break; } }
        if (key) break;
    }
    UIViewController *top = key.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!top) return;
    if ([top isKindOfClass:UINavigationController.class] &&
        [((UINavigationController *)top).viewControllers.firstObject isKindOfClass:CLDSettingsViewController.class]) return;
    CLDSettingsViewController *vc = [CLDSettingsViewController new];
    if ([CLDSettings.shared boolForKey:@"feature.downloads"]) {
        UIView *hit = [key hitTest:CGPointMake(CGRectGetMidX(key.bounds), CGRectGetMidY(key.bounds)) withEvent:nil];
        @try { vc.contextAweme = [CLDDownloader findAwemeFromView:hit]; } @catch (__unused NSException *e) {}
    }
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationOverFullScreen;
    BOOL glass = CLDTheme.shared.design == CLDDesignGlass;
    nav.modalTransitionStyle = UIModalTransitionStyleCoverVertical;
    [top presentViewController:nav animated:glass && !CLDTheme.shared.reduceMotion completion:nil];
}


static AWESettingSectionModel *CLDEntrySection(void) {
    AWESettingItemModel *item = [[%c(AWESettingItemModel) alloc] init];
    item.identifier  = @"claudetok.mod";
    item.title       = CLDL(@"Настройки мода");
    item.detail      = @"Nox";
    item.type        = 0;
    item.cellType    = 26;
    item.isEnable    = YES;
    item.cellTappedBlock = ^{ CLDPresentModSettings(); };

    AWESettingSectionModel *section = [[%c(AWESettingSectionModel) alloc] init];
    section.type = 0;
    section.sectionHeaderTitle  = @"Nox";
    section.sectionHeaderHeight = 40;
    section.itemArray = @[ item ];
    return section;
}

%hook AWESettingBaseViewController

- (void)viewDidLoad {
    %orig;
    @try {
        AWESettingBaseViewModel *vm = self.viewModel;
        if (!vm) return;

        NSArray *current = vm.sectionDataArray;
        for (AWESettingSectionModel *s in current) {
            if ([s respondsToSelector:@selector(sectionHeaderTitle)] &&
                [[s sectionHeaderTitle] isEqualToString:@"Nox"]) {
                return;
            }
        }

        NSMutableArray *sections = current ? [current mutableCopy] : [NSMutableArray array];
        [sections insertObject:CLDEntrySection() atIndex:0];
        vm.sectionDataArray = sections;
        [self.tableView reloadData];
        CLDLog(@"mod entry injected into %@", NSStringFromClass(self.class));
    } @catch (NSException *e) {
        CLDLog(@"entry injection failed: %@", e.reason);
    }
}

%end


static const NSInteger kCLDBannerTag = 0xC1D7;
__attribute__((unused)) static const CGFloat kCLDBannerH = 84;
static char kCLDInsetKey;
static char kCLDBaseInsetKey;

@interface CLDEntryBanner : UIControl
@end

#import "CLDShapes.h"
#import "CLDVersion.h"
@implementation CLDEntryBanner {
    UIView *_card, *_chevBG;
    UIImageView *_logo, *_chev;
    UILabel *_title, *_sub;
    CAShapeLayer *_logoMask;
}
- (instancetype)init {
    if ((self = [super initWithFrame:CGRectZero])) {
        CLDTheme *t = CLDTheme.shared;
        _card = [UIView new];
        _card.userInteractionEnabled = NO;
        _card.translatesAutoresizingMaskIntoConstraints = NO;
        _card.layer.cornerRadius = 24;
        _card.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_card];

        _logo = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"cld_logo"]];
        _logo.contentMode = UIViewContentModeScaleAspectFill;
        _logo.translatesAutoresizingMaskIntoConstraints = NO;
        _logoMask = [CAShapeLayer layer];
        _logo.layer.mask = _logoMask;

        _title = [UILabel new];
        _title.text = CLDL(@"Настройки мода");
        _title.font = [t displayFontOfSize:17 weight:UIFontWeightSemibold];
        _sub = [UILabel new];
        _sub.text = [NSString stringWithFormat:@"Nox %@", CLDVersionString()];
        _sub.font = [t bodyFontOfSize:13 weight:UIFontWeightRegular];
        UIStackView *texts = [[UIStackView alloc] initWithArrangedSubviews:@[_title, _sub]];
        texts.axis = UILayoutConstraintAxisVertical;
        texts.spacing = 2;
        texts.translatesAutoresizingMaskIntoConstraints = NO;

        _chevBG = [UIView new];
        _chevBG.translatesAutoresizingMaskIntoConstraints = NO;
        _chevBG.layer.cornerRadius = 18;
        _chev = [[UIImageView alloc] initWithImage:
            [UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightBold]]];
        _chev.contentMode = UIViewContentModeCenter;
        _chev.translatesAutoresizingMaskIntoConstraints = NO;
        [_chevBG addSubview:_chev];
        for (UIView *v in @[_logo, texts, _chevBG]) [_card addSubview:v];

        [NSLayoutConstraint activateConstraints:@[
            [_card.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
            [_card.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
            [_card.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],
            [_card.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-8],
            [_logo.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:12],
            [_logo.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
            [_logo.widthAnchor constraintEqualToConstant:44],
            [_logo.heightAnchor constraintEqualToConstant:44],
            [texts.leadingAnchor constraintEqualToAnchor:_logo.trailingAnchor constant:14],
            [texts.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
            [texts.trailingAnchor constraintLessThanOrEqualToAnchor:_chevBG.leadingAnchor constant:-10],
            [_chevBG.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-14],
            [_chevBG.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
            [_chevBG.widthAnchor constraintEqualToConstant:36],
            [_chevBG.heightAnchor constraintEqualToConstant:36],
            [_chev.centerXAnchor constraintEqualToAnchor:_chevBG.centerXAnchor constant:1],
            [_chev.centerYAnchor constraintEqualToAnchor:_chevBG.centerYAnchor],
        ]];
        [self addTarget:self action:@selector(cldTap) forControlEvents:UIControlEventTouchUpInside];
        self.accessibilityLabel = CLDL(@"Настройки мода");
        self.accessibilityTraits = UIAccessibilityTraitButton;
        self.isAccessibilityElement = YES;
        [self applyColors];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = CGRectMake(0, 0, 44, 44);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _logoMask.frame = b;
    _logoMask.path = [CLDShapes avatarPathForShape:2 inRect:b].CGPath;
    [CATransaction commit];
}
- (void)traitCollectionDidChange:(UITraitCollection *)prev {
    [super traitCollectionDidChange:prev];
    [self applyColors];
}
- (void)applyColors {
    BOOL light = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight;
    CGFloat h = 0, s = 0, b = 0, a = 1;
    [CLDTheme.shared.accentBright getHue:&h saturation:&s brightness:&b alpha:&a];
    if (s < 0.08) s = 0;
    _card.backgroundColor = light ? [UIColor colorWithHue:h saturation:s * 0.22 brightness:0.95 alpha:1]
                                  : [UIColor colorWithHue:h saturation:s * 0.35 brightness:0.19 alpha:1];
    _title.textColor = light ? [UIColor colorWithWhite:0.08 alpha:1] : [UIColor colorWithWhite:0.97 alpha:1];
    _sub.textColor = light ? [UIColor colorWithWhite:0 alpha:0.55] : [UIColor colorWithWhite:1 alpha:0.6];
    _chevBG.backgroundColor = light ? [UIColor colorWithHue:h saturation:s * 0.45 brightness:0.86 alpha:1]
                                    : [UIColor colorWithHue:h saturation:s * 0.55 brightness:0.32 alpha:1];
    _chev.tintColor = light ? [UIColor colorWithHue:h saturation:MIN(1, s * 1.1) brightness:0.38 alpha:1]
                            : [UIColor colorWithHue:h saturation:s * 0.6 brightness:0.95 alpha:1];
    _logo.backgroundColor = _chevBG.backgroundColor;
}
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    [UIView animateWithDuration:h ? 0.12 : 0.35 delay:0 usingSpringWithDamping:h ? 1 : 0.6 initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{
        self->_card.transform = h ? CGAffineTransformMakeScale(0.97, 0.97) : CGAffineTransformIdentity;
        self->_card.alpha = h ? 0.9 : 1;
    } completion:nil];
}
- (void)cldTap { CLDPresentModSettings(); }
@end

static const NSInteger kCLDRowTag = 0xC1D8;
static const CGFloat kCLDRowH = 52, kCLDRowGap = 10;
static char kCLDSectionKey;
static char kCLDFallbackKey;

@interface CLDEntryRow : UIControl
@property (nonatomic, strong) UIView *card;
@property (nonatomic, strong) UIImageView *icon, *chev;
@property (nonatomic, strong) UILabel *title;
@end
@implementation CLDEntryRow
- (instancetype)init {
    if ((self = [super initWithFrame:CGRectZero])) {
        _card = [UIView new];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        _card.userInteractionEnabled = NO;
        _card.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_card];
        _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"sparkles" withConfiguration:
                 [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightMedium]]];
        _icon.contentMode = UIViewContentModeCenter;
        _title = [UILabel new];
        _title.text = CLDL(@"Настройки мода");
        _chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:
                 [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold]]];
        _chev.contentMode = UIViewContentModeCenter;
        for (UIView *v in @[_icon, _title, _chev]) [_card addSubview:v];
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = _title.text;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        [self addTarget:self action:@selector(cldTap) forControlEvents:UIControlEventTouchUpInside];
    }
    return self;
}
- (void)copyLookFrom:(UIView *)cell {
    UIView *content = nil;
    UILabel *label = nil;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:cell];
    for (int n = 0; q.count && n < 80; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        NSString *cn = NSStringFromClass(v.class);
        if (!content && [cn containsString:@"CellContentView"]) content = v;
        if (!label && [v isKindOfClass:UILabel.class] && ((UILabel *)v).text.length) label = (UILabel *)v;
        [q addObjectsFromArray:v.subviews];
    }
    _card.backgroundColor = content.backgroundColor ?: UIColor.secondarySystemBackgroundColor;
    CGFloat r = content.layer.cornerRadius;
    _card.layer.cornerRadius = r > 1 ? r : 12;
    if (label) { _title.font = label.font; _title.textColor = label.textColor; }
    else { _title.font = [UIFont systemFontOfSize:16]; _title.textColor = UIColor.labelColor; }
    UIColor *accent = CLDTheme.shared.accentBright;
    _icon.tintColor = accent;
    _chev.tintColor = accent;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    _card.frame = CGRectMake(8, 0, W - 16, H);
    _icon.frame = CGRectMake(16, (H - 18) / 2, 18, 18);
    _chev.frame = CGRectMake(_card.bounds.size.width - 32, (H - 16) / 2, 16, 16);
    _title.frame = CGRectMake(42, 0, _card.bounds.size.width - 42 - 40, H);
}
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    [UIView animateWithDuration:0.15 animations:^{ self.card.alpha = h ? 0.6 : 1; }];
}
- (void)cldTap { CLDPresentModSettings(); }
@end

%hook IGListAdapter
- (UIEdgeInsets)collectionView:(UICollectionView *)cv layout:(UICollectionViewLayout *)layout insetForSectionAtIndex:(NSInteger)section {
    UIEdgeInsets in = %orig;
    NSNumber *s = objc_getAssociatedObject(cv, &kCLDSectionKey);
    if (s && s.integerValue == section && !objc_getAssociatedObject(cv, &kCLDFallbackKey)) in.top += kCLDRowH + kCLDRowGap;
    return in;
}
%end

%hook TTKSettingsViewController

- (void)viewDidLayoutSubviews {
    %orig;
    @try {
        UICollectionView *cv = [self collectionView];
        if (![cv isKindOfClass:UICollectionView.class]) return;
        [[cv viewWithTag:kCLDBannerTag] removeFromSuperview];
        CLDEntryRow *row = (CLDEntryRow *)[cv viewWithTag:kCLDRowTag];
        BOOL fresh = row == nil;
        if (fresh) { row = [CLDEntryRow new]; row.tag = kCLDRowTag; [cv addSubview:row]; }
        Class rowCls = NSClassFromString(@"TTKSettingsCollectionViewCell");
        UICollectionViewCell *first = nil;
        for (UICollectionViewCell *c in cv.visibleCells)
            if ((!rowCls || [c isKindOfClass:rowCls]) && !c.hidden && (!first || CGRectGetMinY(c.frame) < CGRectGetMinY(first.frame))) first = c;
        BOOL fallback = objc_getAssociatedObject(cv, &kCLDFallbackKey) != nil;
        if (first && !fallback) {
            NSIndexPath *ip = [cv indexPathForCell:first];
            NSNumber *had = objc_getAssociatedObject(cv, &kCLDSectionKey);
            if (ip && ip.item == 0 && (!had || had.integerValue != ip.section)) {
                objc_setAssociatedObject(cv, &kCLDSectionKey, @(ip.section), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                [cv.collectionViewLayout invalidateLayout];
                CLDLog(@"settings row: room above section %ld", (long)ip.section);
                __weak UIView *wv = self.view;
                dispatch_async(dispatch_get_main_queue(), ^{ [wv setNeedsLayout]; [wv layoutIfNeeded]; });
                return;
            }
            CGFloat top = CGRectGetMinY(first.frame) - kCLDRowGap - kCLDRowH;
            BOOL clear = YES;
            for (UIView *v in cv.subviews) {
                if (v == row || v == first || v.hidden || v.alpha < 0.01 || [v isKindOfClass:UIImageView.class]) continue;
                if (![v isKindOfClass:UICollectionViewCell.class]) continue;
                CGRect f = v.frame;
                if (CGRectGetMaxY(f) > top + 2 && CGRectGetMinY(f) < CGRectGetMinY(first.frame) - 2) { clear = NO; break; }
            }
            if (had && !clear) {
                objc_setAssociatedObject(cv, &kCLDFallbackKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                [cv.collectionViewLayout invalidateLayout];
                CLDLog(@"settings row: the list keeps no room, the row goes on top");
                __weak UIView *wv = self.view;
                dispatch_async(dispatch_get_main_queue(), ^{ [wv setNeedsLayout]; });
            } else {
                [row copyLookFrom:first];
                row.frame = CGRectMake(0, top, cv.bounds.size.width, kCLDRowH);
                [cv bringSubviewToFront:row];
                return;
            }
        }
        UIEdgeInsets inset = cv.contentInset;
        NSNumber *applied = objc_getAssociatedObject(cv, &kCLDInsetKey);
        NSNumber *baseN = objc_getAssociatedObject(cv, &kCLDBaseInsetKey);
        CGFloat base = (applied && baseN && fabs(applied.doubleValue - inset.top) < 0.5) ? baseN.doubleValue : inset.top;
        CGFloat top = 0;
        for (UIView *v in cv.subviews) {
            if (v == row || v.hidden || v.alpha < 0.01 || v.bounds.size.height < 2) continue;
            if ([v isKindOfClass:UIImageView.class] || [NSStringFromClass(v.class) containsString:@"ScrollIndicator"]) continue;
            top = MIN(top, CGRectGetMinY(v.frame));
        }
        CGFloat need = base + kCLDRowH + kCLDRowGap * 2 - top;
        if (!applied || fabs(applied.doubleValue - need) > 0.5) {
            inset.top = need;
            cv.contentInset = inset;
            objc_setAssociatedObject(cv, &kCLDInsetKey, @(need), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(cv, &kCLDBaseInsetKey, @(base), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (fresh) cv.contentOffset = CGPointMake(0, -cv.adjustedContentInset.top);
        }
        if (first) [row copyLookFrom:first];
        row.frame = CGRectMake(0, top - kCLDRowH - kCLDRowGap, cv.bounds.size.width, kCLDRowH);
        [cv bringSubviewToFront:row];
    } @catch (NSException *e) {
        CLDLog(@"settings row failed: %@", e.reason);
    }
}

%end

static NSTimeInterval gTapDownAt, gLastTapAt;
static NSMapTable<UITouch *, NSValue *> *gTapStarts;
static NSInteger gTapFingers;
static BOOL gTapActive, gTapValid;

static BOOL gKeyboardUp;
static void CLDWatchKeyboard(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        [nc addObserverForName:UIKeyboardWillShowNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) { gKeyboardUp = YES; }];
        [nc addObserverForName:UIKeyboardDidHideNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) { gKeyboardUp = NO; }];
    });
}

static void CLDTrackTwoFinger(UIEvent *event, UIWindow *w) {
    if (event.type != UIEventTypeTouches) return;
    CLDWatchKeyboard();
    NSString *wc = NSStringFromClass(w.class);
    if (gKeyboardUp || [wc containsString:@"Keyboard"] || [wc containsString:@"TextEffects"]) { gTapActive = NO; gLastTapAt = 0; return; }
    NSSet<UITouch *> *all = [event touchesForWindow:w];
    if (!all.count) return;
    if (!gTapActive) {
        extern BOOL CLDSystemSheetUp(void);
        BOOL began = NO;
        for (UITouch *x in all) if (x.phase == UITouchPhaseBegan) { began = YES; break; }
        if (!began || CLDSystemSheetUp()) { gLastTapAt = 0; return; }
    }
    if (!gTapStarts) gTapStarts = [NSMapTable weakToStrongObjectsMapTable];
    NSTimeInterval now = event.timestamp;
    NSInteger down = 0;
    for (UITouch *x in all) {
        if (x.phase == UITouchPhaseBegan) {
            if (!gTapActive) {
                gTapActive = YES; gTapValid = YES; gTapDownAt = now; gTapFingers = 0;
                [gTapStarts removeAllObjects];
            } else if (now - gTapDownAt > 0.2) {
                gTapValid = NO;
            }
            if (![gTapStarts objectForKey:x]) {
                [gTapStarts setObject:[NSValue valueWithCGPoint:[x locationInView:w]] forKey:x];
                gTapFingers++;
            }
        }
        if (x.phase != UITouchPhaseEnded && x.phase != UITouchPhaseCancelled) down++;
        NSValue *start = [gTapStarts objectForKey:x];
        if (start) {
            CGPoint a = start.CGPointValue, p = [x locationInView:w];
            if (hypot(p.x - a.x, p.y - a.y) > 18) gTapValid = NO;
        }
    }
    if (!gTapActive) return;
    if (gTapFingers > 2) gTapValid = NO;
    if (down > 0) return;
    gTapActive = NO;
    [gTapStarts removeAllObjects];
    BOOL tap = gTapValid && gTapFingers == 2 && now - gTapDownAt < 0.5;
    if (!tap) { gLastTapAt = 0; return; }
    if (gLastTapAt > 0 && now - gLastTapAt < 0.6) {
        gLastTapAt = 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
            @try { CLDPresentModSettings(); } @catch (__unused NSException *e) {}
        });
    } else {
        gLastTapAt = now;
    }
}

%hook UIWindow
- (void)sendEvent:(UIEvent *)event {
    @try { CLDTrackTwoFinger(event, (UIWindow *)self); } @catch (__unused NSException *e) {}
    %orig;
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
