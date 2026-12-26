// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDInfoCard.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDRegistry.h"
#import "CLDLogger.h"
#import "CLDTheme.h"
#import "CLDProfileCorner.h"
#import "CLDLoc.h"
#import "CLDSheet.h"
#import "CLDProfileExtras.h"
#import "CLDProfileWardrobe.h"
#import <QuartzCore/QuartzCore.h>
#import "CLDAvatarHook.h"
NSString *CLDTelegramFor(NSString *uid);
void CLDTelegramOpen(NSString *username);

NSDictionary *CLDSocialRec(NSString *uid);
BOOL CLDSocialRecIsBad(NSDictionary *rec);

static id CLDKV(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

static NSString *CLDAttachedProfileUID(UIView *header) {
    for (UIResponder *r = header; r; r = r.nextResponder) {
        for (NSString *k in @[@"user", @"userModel", @"profileUser"]) {
            id u = [r respondsToSelector:NSSelectorFromString(k)] ? CLDKV(r, k) : nil;
            NSString *uid = u ? [CLDRegistry.shared uidFromUser:u] : nil;
            if (uid.length) return uid;
        }
    }
    for (UIResponder *r = header; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        NSString *n = NSStringFromClass(r.class);
        if ([n containsString:@"ProfileHome"]) return [CLDRegistry.shared currentUID];
        if ([n containsString:@"Profile"]) break;
    }
    return nil;
}

static NSString *CLDRecReason(NSDictionary *rec) {
    NSString *r = [rec[@"reason"] isKindOfClass:NSString.class] ? rec[@"reason"] : @"";
    return [r stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

@interface CLDTapFirst : NSObject <UIGestureRecognizerDelegate>
+ (void)arm:(UIControl *)c;
@end
@implementation CLDTapFirst
+ (instancetype)shared { static CLDTapFirst *s; static dispatch_once_t o; dispatch_once(&o, ^{ s = [CLDTapFirst new]; }); return s; }
+ (void)arm:(UIControl *)c {
    UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:[self shared] action:@selector(tap:)];
    t.delegate = [self shared];
    [c addGestureRecognizer:t];
}
- (void)tap:(UITapGestureRecognizer *)g {
    UIControl *c = [g.view isKindOfClass:UIControl.class] ? (UIControl *)g.view : nil;
    if (!c.enabled || g.state != UIGestureRecognizerStateRecognized) return;
    [UIView animateWithDuration:0.08 animations:^{ c.transform = CGAffineTransformMakeScale(0.96, 0.96); }
                     completion:^(__unused BOOL f) { [UIView animateWithDuration:0.18 animations:^{ c.transform = CGAffineTransformIdentity; }]; }];
    [c sendActionsForControlEvents:UIControlEventTouchUpInside];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other { return YES; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRequireFailureOfGestureRecognizer:(UIGestureRecognizer *)other { return NO; }
@end

static BOOL CLDProfileUsesHub(UIView *view) {
    return CLDTheme.shared.hub && view.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight &&
        [CLDSettings.shared boolForKey:@"feature.m3Profile"];
}

@interface CLDProfileCapsule : UIControl
@property (nonatomic, strong) CALayer *plate;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, copy) NSString *kind;
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSDictionary *link;
- (void)tapped;
@end
@implementation CLDProfileCapsule
- (instancetype)init {
    if ((self = [super initWithFrame:CGRectZero])) {
        _label = [UILabel new];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.font = [CLDTheme.shared bodyFontOfSize:14 weight:UIFontWeightSemibold];
        _label.adjustsFontSizeToFitWidth = YES;
        _label.minimumScaleFactor = 0.8;
        _label.lineBreakMode = NSLineBreakByTruncatingTail;
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        [self addSubview:_label];
        _icon = [UIImageView new];
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        _icon.hidden = YES;
        [self addSubview:_icon];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        [self addTarget:self action:@selector(tapped) forControlEvents:UIControlEventTouchUpInside];
    }
    return self;
}
static CGFloat CLDChipIcon(CGFloat h) { return MAX(12, MIN(16, h - 10)); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = self.bounds.size.height;
    self.layer.cornerRadius = CLDProfileRadius(self.bounds.size.width, h);
    if (_plate && !_plate.hidden) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _plate.frame = CGRectInset(self.bounds, 0, 6);
        [CATransaction commit];
    }
    BOOL pic = _icon.image && !_icon.hidden;
    CGFloat s = CLDChipIcon(h);
    _icon.frame = CGRectMake(8, (h - s) / 2, s, s);
    _label.hidden = !_label.text.length;
    _label.frame = pic ? CGRectMake(8 + s + 6, 0, MAX(0, self.bounds.size.width - (8 + s + 6) - 12), h) : CGRectInset(self.bounds, 12, 0);
}
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    [UIView animateWithDuration:0.15 animations:^{ self.transform = h ? CGAffineTransformMakeScale(0.95, 0.95) : CGAffineTransformIdentity; }];
}
- (CGFloat)fitWidth {
    BOOL pic = _icon.image && !_icon.hidden;
    CGFloat s = CLDChipIcon(self.bounds.size.height > 0 ? self.bounds.size.height : 28);
    CGFloat tw = _label.text.length ? ceil([_label sizeThatFits:CGSizeMake(400, 40)].width) : 0;
    if (!tw) return pic ? 8 + s + 8 : 24;
    return (pic ? 8 + s + 6 : 12) + tw + 12;
}
- (void)tapped {
    if (!self.window || !self.uid.length) return;
    if ([self.kind isEqualToString:@"tg"]) { [[UISelectionFeedbackGenerator new] selectionChanged]; CLDTelegramOpen(CLDTelegramFor(self.uid)); return; }
    if ([self.kind hasPrefix:@"link_"]) {
        if (self.link && [CLDProfileLinksForUID(self.uid) containsObject:self.link]) {
            [[UISelectionFeedbackGenerator new] selectionChanged];
            CLDProfileExtrasOpenLink(self.link);
        }
        return;
    }
    if ([self.kind isEqualToString:@"tggifts"]) {
        NSArray<NSDictionary *> *gifts = CLDProfileGiftsForUID(self.uid);
        UIViewController *top = self.window.rootViewController;
        while (top.presentedViewController) top = top.presentedViewController;
        if (gifts.count && top) {
            [[UISelectionFeedbackGenerator new] selectionChanged];
            CLDProfileExtrasShowGifts(gifts, top);
        }
        return;
    }
    UIViewController *top = self.window.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!top) return;
    NSDateFormatter *f = [NSDateFormatter new];
    f.locale = [NSLocale localeWithLocaleIdentifier:CLDLang()];
    [f setLocalizedDateFormatFromTemplate:@"yMMMMd"];
    NSMutableArray *lines = [NSMutableArray array];
    NSString *title;
    if ([self.kind isEqualToString:@"rec"] || [self.kind isEqualToString:@"bad"]) {
        NSDictionary *rec = CLDSocialRec(self.uid);
        BOOL isBad = [self.kind isEqualToString:@"bad"];
        if (!rec || CLDSocialRecIsBad(rec) != isBad) return;
        title = isBad ? CLDL(@"Не рекомендуемый") : CLDL(@"Рекомендовано ✅");
        [lines addObject:isBad ? CLDL(@"Администрация KyoTok отметила этот аккаунт как плохой.") : CLDL(@"Администрация KyoTok отметила этот аккаунт как хороший.")];
        double at = [rec[@"at"] respondsToSelector:@selector(doubleValue)] ? [rec[@"at"] doubleValue] : 0;
        if (at > 1e9) [lines addObject:[CLDL(@"Когда: ") stringByAppendingString:[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:at]]]];
        NSString *reason = CLDRecReason(rec);
        if (reason.length) [lines addObject:[NSString stringWithFormat:CLDL(@"За что: %@"), reason]];
        NSString *by = [rec[@"byName"] isKindOfClass:NSString.class] ? rec[@"byName"] : nil;
        if (by.length) [lines addObject:[CLDL(@"Кто выдал: @") stringByAppendingString:by]];
    } else {
        NSString *frameID = [CLDRegistry.shared frameIDForUID:self.uid];
        if (!frameID.length) return;
        NSDictionary *fi = [CLDRegistry.shared frameInfoForUID:self.uid];
        title = CLDAvatarFrameName(frameID);
        [lines addObject:CLDLocalized(@"This frame follows the avatar shape and rotates with it.", @"Рамка повторяет форму аватарки и вращается вместе с ней.", @"フレームはアバターの形に沿い、一緒に回転します。")];
        double at = [fi[@"at"] respondsToSelector:@selector(doubleValue)] ? [fi[@"at"] doubleValue] : 0;
        if (at > 1e9) [lines addObject:[CLDL(@"Выдана: ") stringByAppendingString:[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:at]]]];
    }
    [[UISelectionFeedbackGenerator new] selectionChanged];
    BOOL bad = [self.kind isEqualToString:@"bad"], rec = [self.kind isEqualToString:@"rec"];
    UIColor *tone = bad ? UIColor.systemRedColor : rec ? CLDTheme.shared.accentBright : [UIColor colorWithRed:1 green:0.78 blue:0.3 alpha:1];
    UIImage *icon = rec || bad ? [UIImage systemImageNamed:bad ? @"minus.circle.fill" : @"checkmark.seal.fill"] : (self.icon.image ?: [UIImage systemImageNamed:@"sparkles"]);
    NSString *body = lines.firstObject;
    NSArray *rest = lines.count > 1 ? [lines subarrayWithRange:NSMakeRange(1, lines.count - 1)] : @[];
    [CLDInfoCard showWithIcon:icon tint:tone title:[title stringByReplacingOccurrencesOfString:@" ✅" withString:@""] body:body details:rest];
    (void)top;
}
@end

static const void *kCapsulesKey = &kCapsulesKey;
static const void *kBioRowKey = &kBioRowKey;
static const void *kBioCardsHeightKey = &kBioCardsHeightKey;
static const void *kSocialStripKey = &kSocialStripKey;
static const void *kBioBtnKey = &kBioBtnKey;
static const void *kBioUIDKey = &kBioUIDKey;
static const CGFloat kCapRowH = 48, kBtnRowH = 56;
static const CGFloat kBioGapH = 4;
static const void *kBioGapKey = &kBioGapKey;
static const void *kBioOwnerKey = &kBioOwnerKey;
static NSHashTable<UIView *> *gProfileHeaders;

@interface CLDBioOwner : NSObject
@property (nonatomic, weak) id component;
@end
@implementation CLDBioOwner
@end

@interface CLDProfileCardsRow : UIView
@property (nonatomic, strong) UIScrollView *track;
@property (nonatomic, strong) UIButton *overflow;
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy) NSArray<CLDProfileCapsule *> *cards;
@end

@implementation CLDProfileCardsRow
- (instancetype)init {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.clipsToBounds = YES;
    _track = [UIScrollView new];
    _track.clipsToBounds = YES;
    _track.showsVerticalScrollIndicator = NO;
    _track.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _track.directionalLockEnabled = YES;
    [self addSubview:_track];
    _overflow = [UIButton buttonWithType:UIButtonTypeSystem];
    _overflow.layer.cornerCurve = kCACornerCurveContinuous;
    [_overflow setImage:[UIImage systemImageNamed:@"ellipsis"] forState:UIControlStateNormal];
    [_overflow addTarget:self action:@selector(showAll) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_overflow];
    return self;
}

- (void)showAll {
    UIViewController *host = self.window.rootViewController;
    while (host.presentedViewController) host = host.presentedViewController;
    if (!host || !self.cards.count || !self.uid.length) return;
    NSArray<CLDProfileCapsule *> *cards = self.cards;
    NSMutableArray<NSString *> *names = [NSMutableArray arrayWithCapacity:cards.count];
    NSMutableArray<UIImage *> *images = [NSMutableArray arrayWithCapacity:cards.count];
    NSMutableArray<NSArray *> *bindings = [NSMutableArray arrayWithCapacity:cards.count];
    for (CLDProfileCapsule *card in cards) {
        [names addObject:card.accessibilityLabel ?: card.label.text ?: @""];
        [images addObject:card.icon.image ?: [UIImage systemImageNamed:@"link"]];
        [bindings addObject:@[card.kind, card.link ?: NSNull.null, card.accessibilityLabel ?: @""]];
    }
    NSString *uid = self.uid;
    __weak CLDProfileCardsRow *weakRow = self;
    [CLDSheet showOptionsFrom:host title:CLDLocalized(@"Profile cards", @"Карточки профиля", @"プロフィールカード")
                      options:names images:images selected:-1 onPick:^(NSInteger index) {
        CLDProfileCardsRow *row = weakRow;
        if (!row.window || ![row.uid isEqualToString:uid] || index < 0 || (NSUInteger)index >= cards.count) return;
        CLDProfileCapsule *card = cards[(NSUInteger)index];
        NSArray *binding = bindings[(NSUInteger)index];
        if (![row.cards containsObject:card] || ![card.uid isEqualToString:uid] || ![card.kind isEqual:binding[0]] ||
            ![(card.link ?: NSNull.null) isEqual:binding[1]] || ![card.accessibilityLabel isEqual:binding[2]]) return;
        [card tapped];
    }];
}
@end
static UIView *CLDFindBioRow(UIView *header) {
    UIView *best = nil;
    int bestScore = -1;
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:header];
    for (int d = 0; d < 6 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) {
            BOOL rows = objc_getAssociatedObject(v, kBioRowKey) || objc_getAssociatedObject(v, kBioBtnKey);
            if (rows || objc_getAssociatedObject(v, kBioUIDKey)) {
                int score = (v.window && !v.hidden && v.alpha > 0.01 && v.bounds.size.height > 0 ? 2 : 0) + (rows ? 1 : 0);
                if (score > bestScore) { best = v; bestScore = score; }
                continue;
            }
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
    return best;
}
@interface CLDOwnButton : UIControl
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic) BOOL primary;
@property (nonatomic) BOOL hub;
@property (nonatomic, strong) CAGradientLayer *fill;
@end
@implementation CLDOwnButton
- (instancetype)init {
    if ((self = [super initWithFrame:CGRectZero])) {
        _label = [UILabel new];
        _label.font = [CLDTheme.shared bodyFontOfSize:15 weight:UIFontWeightSemibold];
        _label.adjustsFontSizeToFitWidth = YES;
        _label.minimumScaleFactor = 0.8;
        _icon = [UIImageView new];
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:_icon];
        [self addSubview:_label];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        [CLDTapFirst arm:self];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize b = self.bounds.size;
    self.layer.cornerRadius = _hub ? 13 : CLDProfileRadius(b.width, b.height);
    _fill.hidden = !_hub;
    if (_hub && _primary) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        if (!_fill) {
            _fill = [CAGradientLayer layer];
            _fill.name = @"cld.profile.edit";
            _fill.startPoint = CGPointMake(0, 0);
            _fill.endPoint = CGPointMake(1, 1);
            _fill.colors = @[(id)[CLDTheme colorFromHex:0xffb294].CGColor, (id)[CLDTheme colorFromHex:0xff897b].CGColor];
            _fill.cornerCurve = kCACornerCurveContinuous;
            [self.layer insertSublayer:_fill atIndex:0];
        }
        _fill.frame = self.bounds;
        _fill.cornerRadius = 13;
        [CATransaction commit];
    }
    if (!_label.text.length) {
        _icon.frame = CGRectMake((b.width - 21) / 2, (b.height - 21) / 2, 21, 21);
        return;
    }
    CGFloat lw = MIN(MAX(0, b.width - (_hub ? 40 : 56)), ceil([_label sizeThatFits:CGSizeMake(400, b.height)].width)), total = 18 + 8 + lw;
    CGFloat x = (b.width - total) / 2;
    _icon.frame = CGRectMake(x, (b.height - 18) / 2, 18, 18);
    _label.frame = CGRectMake(x + 26, 0, lw, b.height);
}
- (void)setHighlighted:(BOOL)h {
    [super setHighlighted:h];
    [UIView animateWithDuration:0.15 animations:^{ self.transform = h ? CGAffineTransformMakeScale(0.96, 0.96) : CGAffineTransformIdentity; }];
}
@end

static UIControl *CLDFindControl(UIView *root, NSArray<NSString *> *words, UIView *notIn) {
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    for (int n = 0; q.count && n < 1500; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || [v isKindOfClass:CLDOwnButton.class] || (notIn && [v isDescendantOfView:notIn])) continue;
        if ([v isKindOfClass:UIControl.class] || v.gestureRecognizers.count) {
            NSString *t = [[v.accessibilityLabel ?: @"" stringByAppendingFormat:@" %@", [v isKindOfClass:UIButton.class] ? ([(UIButton *)v currentTitle] ?: @"") : @""] lowercaseString];
            for (NSString *w in words) if (t.length && [t containsString:w]) return (UIControl *)v;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return nil;
}

static void CLDTapView(UIView *v) {
    if ([v isKindOfClass:UIControl.class]) { [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside]; return; }
    for (UIGestureRecognizer *g in v.gestureRecognizers)
        if ([g isKindOfClass:UITapGestureRecognizer.class] && g.enabled)
            @try { [g setValue:@(UIGestureRecognizerStateRecognized) forKey:@"state"]; } @catch (__unused NSException *e) {}
}

@interface CLDOwnButtonTarget : NSObject
@end
@implementation CLDOwnButtonTarget
+ (void)wardrobe:(CLDOwnButton *)b {
    if (!b.window || ![CLDAttachedProfileUID(b) isEqualToString:CLDRegistry.shared.currentUID]) return;
    UIViewController *vc = b.window.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if (vc.view.window == b.window && !vc.isBeingDismissed) CLDPresentProfileWardrobe(vc, nil, nil, nil, nil);
}
+ (void)edit:(CLDOwnButton *)b {
    UIViewController *vc = nil;
    for (UIResponder *r = b; r; r = r.nextResponder) if ([r isKindOfClass:UIViewController.class]) vc = (UIViewController *)r;
    Class page = NSClassFromString(@"TIKTOKProfileEditMainViewController");
    UINavigationController *nav = nil;
    for (UIResponder *r = b; r && !nav; r = r.nextResponder)
        if ([r isKindOfClass:UIViewController.class]) nav = ((UIViewController *)r).navigationController;
    if (page && nav) {
        @try {
            UIViewController *edit = [page new];
            if (edit) { [nav pushViewController:edit animated:YES]; return; }
        } @catch (__unused NSException *e) {}
    }
    UIView *root = vc.view ?: b.window;
    UIControl *c = CLDFindControl(root, @[@"изменить", @"редакт", @"edit", @"編集"], nil);
    if (c) CLDTapView(c); else CLDLog(@"profile buttons: TikTok's edit page and control not found");
}
+ (void)share:(CLDOwnButton *)b {
    UIViewController *vc = nil;
    for (UIResponder *r = b; r; r = r.nextResponder) if ([r isKindOfClass:UIViewController.class]) { vc = (UIViewController *)r; break; }
    UIView *root = vc.view ?: b.window;
    UIControl *c = CLDFindControl(root, @[@"поделиться профилем", @"share profile", @"поделиться", @"share", @"プロフィールをシェア", @"共有", @"シェア"], b.superview);
    if (c) { CLDTapView(c); return; }
    NSString *handle = nil;
    for (UIResponder *r = b; r && !handle; r = r.nextResponder)
        for (NSString *k in @[@"user", @"userModel", @"profileUser"]) {
            id u = [r respondsToSelector:NSSelectorFromString(k)] ? CLDKV(r, k) : nil;
            id h = u ? CLDKV(u, @"uniqueID") ?: CLDKV(u, @"uniqueId") : nil;
            if ([h isKindOfClass:NSString.class] && [h length]) { handle = h; break; }
        }
    if (!handle.length) handle = [CLDRegistry.shared currentUsername];
    if (!handle.length || !vc) { CLDLog(@"profile buttons: nothing to share (no share control, no handle)"); return; }
    NSURL *url = [NSURL URLWithString:[@"https://www.tiktok.com/@" stringByAppendingString:handle]];
    UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    a.popoverPresentationController.sourceView = b;
    [vc presentViewController:a animated:YES completion:nil];
}
@end

static const void *kFitKey = &kFitKey;
static const void *kBioExtraKey = &kBioExtraKey;
static const void *kBioAskKey = &kBioAskKey;
static const void *kBioUsedKey = &kBioUsedKey;
static const void *kBioMeasuredKey = &kBioMeasuredKey;
static const void *kBioMeasuredAtKey = &kBioMeasuredAtKey;
static const void *kBioAsksKey = &kBioAsksKey;
static void CLDFitPart(UIView *v, CGFloat dy, CGFloat limit, CGFloat exact) {
    if (!CGAffineTransformIsIdentity(v.transform)) v.transform = CGAffineTransformIdentity;
    NSArray<NSValue *> *s = objc_getAssociatedObject(v, kFitKey);
    CGRect cur = v.frame, base = cur;
    if (s.count == 2 && CGRectEqualToRect(cur, s[1].CGRectValue)) base = s[0].CGRectValue;
    CGRect f = CGRectOffset(base, 0, dy);
    if (exact > 0) f.size.height = exact;
    else if (limit > 0 && CGRectGetMaxY(f) > limit + 0.5 && f.origin.y < limit) f.size.height = limit - f.origin.y;
    if (CGRectEqualToRect(f, base)) {
        if (s) {
            if (!CGRectEqualToRect(cur, base)) v.frame = base;
            objc_setAssociatedObject(v, kFitKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    if (!CGRectEqualToRect(f, cur)) v.frame = f;
    objc_setAssociatedObject(v, kFitKey, @[[NSValue valueWithCGRect:base], [NSValue valueWithCGRect:f]], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static CGRect CLDPartBase(UIView *v) {
    NSArray<NSValue *> *saved = objc_getAssociatedObject(v, kFitKey);
    CGRect cur = v.frame;
    if (saved.count == 2 && CGRectEqualToRect(cur, saved[1].CGRectValue)) return saved[0].CGRectValue;
    return cur;
}
static UILabel *CLDBioText(UIView *root) {
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithArray:root.subviews];
    for (int n = 0; q.count && n < 200; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05 || [v isKindOfClass:CLDOwnButton.class] || [v isKindOfClass:CLDProfileCapsule.class]) continue;
        if ([v isKindOfClass:UILabel.class]) {
            UILabel *l = (UILabel *)v;
            if (l.numberOfLines != 1 && (l.attributedText.length || l.text.length) && l.bounds.size.width > 40) return l;
            continue;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return nil;
}
id CLDProfileHeaderComponent(UIView *header);
static UIView *CLDHeaderForBio(UIView *bio) {
    Class headerClass = objc_getClass("TTKProfileHeaderView");
    for (UIView *view = bio.superview; view; view = view.superview)
        if ([view isKindOfClass:headerClass]) return view;
    return nil;
}

static void CLDAskRemeasure(UIView *bio) {
    UIView *header = CLDHeaderForBio(bio);
    id headerComponent = CLDProfileHeaderComponent(header);
    CLDBioOwner *owner = objc_getAssociatedObject(bio, kBioOwnerKey);
    id bioComponent = owner.component;
    if (!headerComponent && !bioComponent) return;
    CFTimeInterval now = CACurrentMediaTime(), last = [objc_getAssociatedObject(bio, kBioAskKey) doubleValue];
    if (now - last < 1.0) return;
    NSInteger asks = [objc_getAssociatedObject(bio, kBioAsksKey) integerValue];
    if (asks >= 6) return;
    objc_setAssociatedObject(bio, kBioAsksKey, @(asks + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(bio, kBioAskKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak id weakHeaderComponent = headerComponent;
    __weak id weakBioComponent = bioComponent;
    __weak UIView *weakHeader = header;
    __weak UIView *wb = bio;
    NSString *uid = objc_getAssociatedObject(bio, kBioUIDKey);
    dispatch_async(dispatch_get_main_queue(), ^{
        id currentHeader = weakHeaderComponent;
        id currentBio = weakBioComponent;
        UIView *b = wb;
        if (!b.window || (!currentHeader && !currentBio)) return;
        NSString *current = objc_getAssociatedObject(b, kBioUIDKey);
        if (uid != current && ![uid isEqualToString:current]) return;
        @try {
            SEL need = NSSelectorFromString(@"setNeedUpdateHeight:"), upd = NSSelectorFromString(@"setUpdateHeightIfNeed");
            for (id component in @[currentBio ?: NSNull.null, currentHeader ?: NSNull.null])
                if ([component respondsToSelector:need]) ((void (*)(id, SEL, BOOL))objc_msgSend)(component, need, YES);
            if ([currentBio respondsToSelector:upd]) ((void (*)(id, SEL))objc_msgSend)(currentBio, upd);
            if ([currentHeader respondsToSelector:upd]) ((void (*)(id, SEL))objc_msgSend)(currentHeader, upd);
            [b setNeedsLayout];
            [weakHeader setNeedsLayout];
        } @catch (__unused NSException *e) {}
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id c = weakHeaderComponent ?: weakBioComponent;
        UIView *b = wb;
        if (!c || !b.window) return;
        NSString *current = objc_getAssociatedObject(b, kBioUIDKey);
        if ((uid != current && ![uid isEqualToString:current]) ||
            [objc_getAssociatedObject(b, kBioMeasuredAtKey) doubleValue] >= now) return;
        SEL ui = NSSelectorFromString(@"updateUI");
        @try { if ([c respondsToSelector:ui]) ((void (*)(id, SEL))objc_msgSend)(c, ui); } @catch (__unused NSException *e) {}
    });
}
static const void *kConsKey = &kConsKey;
static BOOL CLDShiftByConstraint(UIView *bio, UIView *part, CGFloat top, CGFloat foot) {
    BOOL found = NO;
    for (NSLayoutConstraint *c in bio.constraints) {
        if (!c.active) continue;
        id a = c.firstItem, b = c.secondItem;
        NSLayoutAttribute fa = c.firstAttribute, sa = c.secondAttribute;
        NSNumber *orig = objc_getAssociatedObject(c, kConsKey);
        CGFloat base = orig ? orig.doubleValue : c.constant, want;
        if (a == part && b == bio && fa == NSLayoutAttributeTop && sa == NSLayoutAttributeTop) want = base + top;
        else if (a == bio && b == part && fa == NSLayoutAttributeTop && sa == NSLayoutAttributeTop) want = base - top;
        else if (a == part && b == bio && fa == NSLayoutAttributeBottom && sa == NSLayoutAttributeBottom) want = base - foot;
        else if (a == bio && b == part && fa == NSLayoutAttributeBottom && sa == NSLayoutAttributeBottom) want = base + foot;
        else continue;
        if (fa == NSLayoutAttributeTop) found = YES;
        if (!orig) objc_setAssociatedObject(c, kConsKey, @(c.constant), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (fabs(c.constant - want) > 0.25) c.constant = want;
    }
    return found;
}
static void CLDFitBio(UIView *bio) {
    if (!bio) return;
    CGFloat top = [objc_getAssociatedObject(bio, kBioBtnKey) doubleValue];
    CGFloat foot = [objc_getAssociatedObject(bio, kBioRowKey) doubleValue];
    BOOL on = top > 0 || foot > 0;
    CGFloat limit = on ? bio.bounds.size.height - foot : 0;
    UILabel *text = on ? CLDBioText(bio) : nil;
    CGFloat need = 0;
    if (text) {
        static const void *kNeedKey = &kNeedKey;
        NSUInteger sig = (text.attributedText.hash ?: text.text.hash) ^ (NSUInteger)(text.font.pointSize * 1000);
        CGFloat w = text.bounds.size.width;
        NSArray *c = objc_getAssociatedObject(text, kNeedKey);
        if (c.count == 3 && [c[0] unsignedIntegerValue] == sig && fabs([c[1] doubleValue] - w) < 0.5) need = [c[2] doubleValue];
        else {
            need = ceil([text sizeThatFits:CGSizeMake(w, CGFLOAT_MAX)].height);
            objc_setAssociatedObject(text, kNeedKey, @[@(sig), @(w), @(need)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    NSArray<UIView *> *parts = [bio.subviews sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat ya = CGRectGetMinY(CLDPartBase(a)), yb = CGRectGetMinY(CLDPartBase(b));
        return ya < yb ? NSOrderedAscending : ya > yb ? NSOrderedDescending : NSOrderedSame;
    }];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    CGFloat prevMax = -1;
    for (UIView *v in parts) {
        if (v == objc_getAssociatedObject(bio, kSocialStripKey) || [v isKindOfClass:CLDOwnButton.class] || [v isKindOfClass:CLDProfileCapsule.class] || [v isKindOfClass:NSClassFromString(@"CLDProfilePlate")]) continue;
        if (CLDShiftByConstraint(bio, v, on ? top : 0, on ? foot : 0)) {
            CLDFitPart(v, 0, 0, 0);
            if (!v.hidden) prevMax = MAX(prevMax, CGRectGetMaxY(v.frame));
            continue;
        }
        CGFloat dy = on ? top : 0;
        CGRect base = CLDPartBase(v);
        if (dy > 0 && prevMax > 0 && base.size.height > 0 && CGRectGetMinY(base) >= prevMax - 1) dy = 0;
        CLDFitPart(v, dy, limit, 0);
        if (!v.hidden && v.frame.size.height > 0) prevMax = MAX(prevMax, CGRectGetMaxY(v.frame));
        NSMutableArray<UIView *> *level = [NSMutableArray arrayWithArray:v.subviews];
        for (int d = 0; d < 3 && level.count; d++) {
            NSMutableArray<UIView *> *next = [NSMutableArray array];
            for (UIView *c in level) {
                CLDFitPart(c, 0, on ? c.superview.bounds.size.height : 0, on && c == text ? need : 0);
                [next addObjectsFromArray:c.subviews];
            }
            level = next;
        }
    }
    if (!on || !text || need < 8) return;
    NSNumber *measured = objc_getAssociatedObject(bio, kBioMeasuredKey);
    if (!measured) return;
    static const void *kSeenKey = &kSeenKey;
    CGFloat H = bio.bounds.size.height, seen = [objc_getAssociatedObject(bio, kSeenKey) doubleValue];
    objc_setAssociatedObject(bio, kSeenKey, @(H), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    BOOL settled = fabs(H - measured.doubleValue) < 1.5
                || (CACurrentMediaTime() - [objc_getAssociatedObject(bio, kBioMeasuredAtKey) doubleValue] > 0.5 && fabs(seen - H) < 0.5);
    if (!settled) return;
    CGFloat room = limit - CGRectGetMinY([text convertRect:text.bounds toView:bio]);
    CGFloat used = [objc_getAssociatedObject(bio, kBioUsedKey) doubleValue], extra = [objc_getAssociatedObject(bio, kBioExtraKey) doubleValue];
    CGFloat want = MAX(0, MIN(120, ceil(need - (room - used))));
    if (fabs(want - extra) <= 3) return;
    objc_setAssociatedObject(bio, kBioExtraKey, @(want), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDLog(@"profile bio: text needs %.0f pt, room %.0f (extra in it %.0f): extra %.0f", need, room, used, want);
    CLDAskRemeasure(bio);
}

static const void *kOwnBtnsKey = &kOwnBtnsKey;
static void CLDLayoutOwnButtons(UIView *header, UIView *bio) {
    NSArray<CLDOwnButton *> *btns = objc_getAssociatedObject(header, kOwnBtnsKey);
    CGFloat rowH = bio ? [objc_getAssociatedObject(bio, kBioBtnKey) doubleValue] : 0;
    if (rowH <= 0) {
        for (UIView *b in btns) [b removeFromSuperview];
        CLDFitBio(bio);
        return;
    }
    if (!btns) {
        CLDOwnButton *e = [CLDOwnButton new], *sh = [CLDOwnButton new];
        e.primary = YES;
        e.label.text = CLDL(@"Изменить");
        sh.label.text = CLDL(@"Поделиться");
        e.icon.image = [UIImage systemImageNamed:@"pencil"];
        sh.icon.image = [UIImage systemImageNamed:@"square.and.arrow.up"];
        [e addTarget:CLDOwnButtonTarget.class action:@selector(edit:) forControlEvents:UIControlEventTouchUpInside];
        [sh addTarget:CLDOwnButtonTarget.class action:@selector(share:) forControlEvents:UIControlEventTouchUpInside];
        CLDOwnButton *wardrobe = [CLDOwnButton new];
        wardrobe.icon.image = [UIImage systemImageNamed:@"tshirt"];
        wardrobe.accessibilityLabel = CLDLocalized(@"Profile wardrobe", @"Гардероб профиля", @"プロフィール装飾");
        [wardrobe addTarget:CLDOwnButtonTarget.class action:@selector(wardrobe:) forControlEvents:UIControlEventTouchUpInside];
        btns = @[e, sh, wardrobe];
        for (CLDOwnButton *button in btns) {
            button.isAccessibilityElement = YES;
            button.accessibilityTraits = UIAccessibilityTraitButton;
            if (button.label.text.length) button.accessibilityLabel = button.label.text;
        }
        objc_setAssociatedObject(header, kOwnBtnsKey, btns, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CLDFitBio(bio);
    UIColor *acc = CLDTheme.shared.accentBright;
    CGFloat ab = 0; [acc getHue:NULL saturation:NULL brightness:&ab alpha:NULL];
    UIView *host = [bio isDescendantOfView:header] ? header : bio;
    CGRect bf = [bio convertRect:bio.bounds toView:host];
    BOOL hub = CLDProfileUsesHub(header);
    CGFloat W = bf.size.width, gap = 8, x0 = hub && W >= 360 ? 19 : 12;
    CGFloat y = CGRectGetMinY(bf) + 4, h = rowH - (hub ? 12 : 16);
    BOOL showWardrobe = hub && W >= 310;
    CGFloat w = MAX(0, (W - x0 * 2 - gap - (showWardrobe ? h + gap : 0)) / 2);
    for (NSUInteger i = 0; i < btns.count; i++) {
        CLDOwnButton *b = btns[i];
        if (i == 2 && !showWardrobe) { [b removeFromSuperview]; continue; }
        if (b.hub != hub) { b.hub = hub; [b setNeedsLayout]; }
        if (b.superview != host) [host addSubview:b];
        b.hidden = bio.hidden || bio.alpha < 0.01;
        b.frame = CGRectMake(CGRectGetMinX(bf) + x0 + i * (w + gap), y, i == 2 ? h : w, h);
        b.backgroundColor = b.primary ? acc : [acc colorWithAlphaComponent:0.22];
        UIColor *ink = b.primary ? (ab > 0.7 ? [UIColor colorWithWhite:0.08 alpha:1] : UIColor.whiteColor) : UIColor.labelColor;
        if (hub) {
            b.backgroundColor = b.primary ? UIColor.clearColor : [CLDTheme colorFromHex:0x24242e];
            ink = b.primary ? [CLDTheme colorFromHex:0x180f16] : CLDTheme.shared.textPrimary;
        }
        b.label.textColor = ink;
        b.icon.tintColor = ink;
        [host bringSubviewToFront:b];
    }
}

static NSArray<NSString *> *CLDCapsuleKinds(NSString *uid, BOOL includesCosmetics, NSArray<NSDictionary *> *links, NSUInteger giftCount) {
    if (!uid.length) return @[];
    NSMutableArray<NSString *> *kinds = [NSMutableArray array];
    if (includesCosmetics) {
        NSDictionary *recommendation = CLDSocialRec(uid);
        if (recommendation) [kinds addObject:CLDSocialRecIsBad(recommendation) ? @"bad" : @"rec"];
        if ([CLDRegistry.shared frameIDForUID:uid].length) [kinds addObject:@"frame"];
    }
    BOOL hasTelegram = NO;
    for (NSUInteger index = 0; index < links.count; index++) {
        hasTelegram |= [links[index][@"type"] isEqualToString:@"tg"];
        [kinds addObject:[NSString stringWithFormat:@"link_%lu", (unsigned long)index]];
    }
    if (!hasTelegram && CLDTelegramFor(uid)) [kinds insertObject:@"tg" atIndex:0];
    if (giftCount) [kinds addObject:@"tggifts"];
    return kinds;
}
static const void *kBioPlatesKey = &kBioPlatesKey;
NSMutableSet<NSString *> *CLDPlatedUIDs(void) {
    static NSMutableSet<NSString *> *set;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ set = [NSMutableSet set]; });
    return set;
}
static UIFont *CLDPlateTitleFont(void) { return [CLDTheme.shared bodyFontOfSize:15 weight:UIFontWeightMedium]; }
static UIFont *CLDPlateBodyFont(void) { return [CLDTheme.shared bodyFontOfSize:13 weight:UIFontWeightRegular]; }
static const CGFloat kPlatePadX = 14, kPlatePadY = 11, kPlatePic = 40, kPlateGap = 8, kPlateTop = 10, kPlateBottom = 6;
static NSArray<NSString *> *CLDPlateKinds(NSString *uid) {
    if (!uid.length) return @[];
    NSMutableArray *k = [NSMutableArray array];
    NSDictionary *rec = CLDSocialRec(uid);
    if (rec) [k addObject:CLDSocialRecIsBad(rec) ? @"bad" : @"rec"];
    if ([CLDRegistry.shared frameIDForUID:uid].length) [k addObject:@"frame"];
    return k;
}
static NSString *CLDPlateTitle(NSString *kind, NSString *uid) {
    if ([kind isEqualToString:@"frame"]) return CLDAvatarFrameName([CLDRegistry.shared frameIDForUID:uid]);
    return [kind isEqualToString:@"bad"] ? CLDL(@"Не рекомендуемый") : CLDL(@"Рекомендуемый");
}
static NSString *CLDPlateBody(NSString *kind, NSString *uid) {
    if ([kind isEqualToString:@"frame"]) return CLDL(@"Рамка аватара KyoTok. Её видят все, у кого стоит мод.");
    NSString *reason = CLDRecReason(CLDSocialRec(uid));
    BOOL bad = [kind isEqualToString:@"bad"];
    if (reason.length)
        return [NSString stringWithFormat:bad ? CLDL(@"Администрация KyoTok отметила этот аккаунт как плохой. Причина: «%@».")
                                              : CLDL(@"Администрация KyoTok отметила этот аккаунт как хороший. Причина: «%@»."), reason];
    return bad ? CLDL(@"Администрация KyoTok отметила этот аккаунт как плохой.") : CLDL(@"Администрация KyoTok отметила этот аккаунт как хороший.");
}
static uint32_t CLDPlateTone(NSString *kind) {
    if ([kind isEqualToString:@"bad"]) return 0xE5484D;
    if ([kind isEqualToString:@"frame"]) return 0xD9A441;
    return 0x2EAD5B;
}
static CGFloat CLDPlateTextX(NSString *kind) { return [kind isEqualToString:@"frame"] ? kPlatePadX + kPlatePic + 12 : kPlatePadX; }
static CGFloat CLDPlateBodyH(NSString *body, CGFloat w) {
    UIFont *f = CLDPlateBodyFont();
    CGFloat h = ceil([body boundingRectWithSize:CGSizeMake(MAX(20, w), CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin
                                     attributes:@{NSFontAttributeName: f} context:nil].size.height);
    return MIN(h, ceil(f.lineHeight * 4));
}
static CGFloat CLDPlateHeight(NSString *kind, NSString *uid, CGFloat W) {
    CGFloat tw = W - CLDPlateTextX(kind) - kPlatePadX;
    CGFloat h = kPlatePadY + ceil(CLDPlateTitleFont().lineHeight) + 3 + CLDPlateBodyH(CLDPlateBody(kind, uid), tw) + kPlatePadY;
    if ([kind isEqualToString:@"frame"]) h = MAX(h, kPlatePadY * 2 + kPlatePic);
    return h;
}
static CGFloat CLDPlatesHeight(NSArray<NSString *> *kinds, NSString *uid, CGFloat W) {
    if (!kinds.count || W < 120) return 0;
    CGFloat h = kPlateTop + kPlateBottom + kPlateGap * (kinds.count - 1);
    for (NSString *k in kinds) h += CLDPlateHeight(k, uid, W);
    return h;
}
static UIColor *CLDHexColor(uint32_t c, CGFloat a) {
    return [UIColor colorWithRed:((c >> 16) & 0xFF) / 255.0 green:((c >> 8) & 0xFF) / 255.0 blue:(c & 0xFF) / 255.0 alpha:a];
}

@interface CLDProfilePlate : UIView
@property (nonatomic, copy) NSString *kind, *uid;
@property (nonatomic, strong) UIImageView *pic;
@property (nonatomic, strong) UILabel *title, *body;
@end
@implementation CLDProfilePlate
- (instancetype)init {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.borderWidth = 1;
        _pic = [UIImageView new];
        _pic.contentMode = UIViewContentModeScaleAspectFit;
        _title = [UILabel new];
        _title.font = CLDPlateTitleFont();
        _title.textColor = UIColor.labelColor;
        _body = [UILabel new];
        _body.font = CLDPlateBodyFont();
        _body.numberOfLines = 4;
        _body.lineBreakMode = NSLineBreakByTruncatingTail;
        for (UIView *v in @[_pic, _title, _body]) [self addSubview:v];
    }
    return self;
}
- (void)fillKind:(NSString *)kind uid:(NSString *)uid {
    self.kind = kind; self.uid = uid;
    uint32_t tone = CLDPlateTone(kind);
    self.backgroundColor = CLDHexColor(tone, 0.16);
    self.layer.borderColor = CLDHexColor(tone, 0.38).CGColor;
    BOOL frame = [kind isEqualToString:@"frame"];
    _pic.image = frame ? CLDAvatarFramePreview(CLDAvatarFrameKind([CLDRegistry.shared frameIDForUID:uid])) : nil;
    _pic.hidden = !frame || !_pic.image;
    NSString *t = CLDPlateTitle(kind, uid);
    _title.text = frame ? t : [([kind isEqualToString:@"bad"] ? @"⛔ " : @"✅ ") stringByAppendingString:t];
    _body.text = CLDPlateBody(kind, uid);
    _body.textColor = [UIColor.labelColor colorWithAlphaComponent:0.8];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.layer.cornerRadius = CLDProfileRadius(self.bounds.size.width, self.bounds.size.height);
    CGFloat W = self.bounds.size.width, x = _pic.hidden && ![_kind isEqualToString:@"frame"] ? kPlatePadX : CLDPlateTextX(_kind), tw = W - x - kPlatePadX;
    CGFloat th = ceil(_title.font.lineHeight), bh = CLDPlateBodyH(_body.text ?: @"", tw);
    CGFloat block = th + 3 + bh, y = MAX(kPlatePadY, (self.bounds.size.height - block) / 2);
    _pic.frame = CGRectMake(kPlatePadX, (self.bounds.size.height - kPlatePic) / 2, kPlatePic, kPlatePic);
    _title.frame = CGRectMake(x, y, tw, th);
    _body.frame = CGRectMake(x, y + th + 3, tw, bh);
}
@end

static const void *kPlatesViewsKey = &kPlatesViewsKey;
static BOOL CLDLayoutPlates(UIView *bioRow, NSString *uid) {
    if (!bioRow) return NO;
    CGFloat room = [objc_getAssociatedObject(bioRow, kBioPlatesKey) doubleValue];
    NSMutableArray<CLDProfilePlate *> *views = objc_getAssociatedObject(bioRow, kPlatesViewsKey);
    NSArray<NSString *> *kinds = room > 1 ? CLDPlateKinds(uid) : @[];
    if (!views && kinds.count) { views = [NSMutableArray array]; objc_setAssociatedObject(bioRow, kPlatesViewsKey, views, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    while (views.count > kinds.count) { [views.lastObject removeFromSuperview]; [views removeLastObject]; }
    if (!kinds.count) return NO;
    while (views.count < kinds.count) [views addObject:[CLDProfilePlate new]];
    CGFloat cards = [objc_getAssociatedObject(bioRow, kBioCardsHeightKey) doubleValue];
    CGFloat footerGap = [objc_getAssociatedObject(bioRow, kBioGapKey) doubleValue];
    CGFloat W = bioRow.bounds.size.width - 32, y = CGRectGetMaxY(bioRow.bounds) - cards - footerGap - room + kPlateTop;
    for (NSUInteger i = 0; i < kinds.count; i++) {
        CLDProfilePlate *p = views[i];
        if (![p.kind isEqualToString:kinds[i]] || ![p.uid isEqualToString:uid] || !p.title.text.length) [p fillKind:kinds[i] uid:uid];
        CGFloat h = CLDPlateHeight(kinds[i], uid, W);
        if (p.superview != bioRow) [bioRow addSubview:p];
        p.frame = CGRectMake(16, y, W, h);
        [bioRow bringSubviewToFront:p];
        y += h + kPlateGap;
    }
    return YES;
}

static CGFloat CLDProfileTrackWidth(CGFloat available, CGFloat content) {
    return content > available ? MAX(0, available - 52) : available;
}

static void CLDLayoutProfileTrack(CLDProfileCardsRow *row, NSArray<CLDProfileCapsule *> *caps, CGRect frame) {
    if (!CGRectEqualToRect(row.frame, frame)) row.frame = frame;
    row.cards = caps;
    CGFloat width = CGRectGetWidth(frame);
    CGFloat total = 0;
    for (CLDProfileCapsule *card in caps) {
        card.label.font = [CLDTheme.shared bodyFontOfSize:13 weight:UIFontWeightMedium];
        card.accessibilityLabel = card.label.text;
        total += MAX(44, MIN(220, [card fitWidth])) + 8;
    }
    CGFloat trackWidth = CLDProfileTrackWidth(width, MAX(0, total - 8));
    CGFloat x = 0;
    for (CLDProfileCapsule *card in caps) {
        if (card.superview != row.track) [row.track addSubview:card];
        CGFloat w = MIN(MAX(44, trackWidth), MAX(44, MIN(220, [card fitWidth])));
        CGRect chipFrame = CGRectMake(x, 2, w, 44);
        if (!CGRectEqualToRect(card.frame, chipFrame)) card.frame = chipFrame;
        x += w + 8;
    }
    CGFloat content = MAX(0, x - 8);
    BOOL overflow = trackWidth < width;
    CGRect trackFrame = CGRectMake(0, 0, trackWidth, kCapRowH);
    if (!CGRectEqualToRect(row.track.frame, trackFrame)) row.track.frame = trackFrame;
    row.track.hidden = trackWidth < 44;
    row.track.showsHorizontalScrollIndicator = overflow;
    row.track.scrollEnabled = overflow;
    CGSize size = CGSizeMake(content, kCapRowH);
    if (!CGSizeEqualToSize(row.track.contentSize, size)) row.track.contentSize = size;
    if (row.track.contentOffset.x > MAX(0, content - trackWidth))
        row.track.contentOffset = CGPointMake(MAX(0, content - trackWidth), 0);
    row.overflow.hidden = !overflow;
    row.overflow.frame = CGRectMake(width - 44, 2, 44, 44);
    row.overflow.layer.cornerRadius = CLDProfileRadius(row.overflow.bounds.size.width, row.overflow.bounds.size.height);
    UIColor *accent = CLDTheme.shared.accentBright;
    row.overflow.tintColor = accent;
    row.overflow.backgroundColor = [accent colorWithAlphaComponent:0.16];
    row.overflow.accessibilityLabel = CLDLocalized(@"All profile cards", @"Все карточки профиля", @"すべてのプロフィールカード");
}

static void CLDLayoutCapsules(UIView *header, UIView *bioRow) {
    CLDProfileCardsRow *row = bioRow ? objc_getAssociatedObject(bioRow, kSocialStripKey) : nil;
    CLDProfileCardsRow *previousRow = objc_getAssociatedObject(header, kSocialStripKey);
    if (previousRow && previousRow != row) [previousRow removeFromSuperview];
    NSString *uid = bioRow ? objc_getAssociatedObject(bioRow, kBioUIDKey) : nil;
    NSString *attachedUID = CLDAttachedProfileUID(header);
    if (!bioRow.window || bioRow.hidden || !uid.length || (attachedUID.length && ![uid isEqualToString:attachedUID])) {
        [row removeFromSuperview];
        CLDLayoutPlates(bioRow, nil);
        CLDLayoutOwnButtons(header, nil);
        if (bioRow.window && !bioRow.hidden) CLDAskRemeasure(bioRow);
        return;
    }
    @try { CLDLayoutOwnButtons(header, bioRow); } @catch (__unused NSException *e) {}
    BOOL plated = CLDLayoutPlates(bioRow, uid);
    NSArray<NSDictionary *> *extraLinks = CLDProfileLinksForUID(uid);
    NSUInteger giftCount = CLDProfileGiftsForUID(uid).count;
    NSArray<NSString *> *kinds = CLDCapsuleKinds(uid, !plated, extraLinks, giftCount);
    CGFloat reserved = [objc_getAssociatedObject(bioRow, kBioCardsHeightKey) doubleValue];
    if (!kinds.count) {
        [row removeFromSuperview];
        if (reserved > 0) CLDAskRemeasure(bioRow);
        return;
    }

    CGFloat gap = [objc_getAssociatedObject(bioRow, kBioGapKey) doubleValue];
    CGRect available = CGRectIntersection(bioRow.bounds, [header convertRect:header.bounds toView:bioRow]);
    CGFloat width = CGRectGetWidth(available) - 32;
    CGFloat y = CGRectGetMaxY(bioRow.bounds) - gap - kCapRowH;
    CGFloat ownedTop = [objc_getAssociatedObject(bioRow, kBioBtnKey) doubleValue];
    CGFloat otherRows = [objc_getAssociatedObject(bioRow, kBioPlatesKey) doubleValue];
    if (CGRectIsEmpty(available) || width < 44 || reserved != kCapRowH ||
        y < CGRectGetMinY(bioRow.bounds) + ownedTop + otherRows || y + kCapRowH > CGRectGetMaxY(available) + 1.5) {
        [row removeFromSuperview];
        CLDAskRemeasure(bioRow);
        return;
    }
    if (!row) {
        row = [CLDProfileCardsRow new];
        objc_setAssociatedObject(bioRow, kSocialStripKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (![row.uid isEqualToString:uid]) {
        row.track.contentOffset = CGPointZero;
        row.uid = uid;
    }
    if (row.superview != bioRow) [bioRow addSubview:row];
    else if (bioRow.subviews.lastObject != row) [bioRow bringSubviewToFront:row];
    objc_setAssociatedObject(header, kSocialStripKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    NSMutableArray<CLDProfileCapsule *> *caps = objc_getAssociatedObject(header, kCapsulesKey);
    if (!caps) {
        caps = [NSMutableArray array];
        objc_setAssociatedObject(header, kCapsulesKey, caps, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    while (caps.count > kinds.count) { [caps.lastObject removeFromSuperview]; [caps removeLastObject]; }
    while (caps.count < kinds.count) [caps addObject:[CLDProfileCapsule new]];
    UIColor *acc = CLDTheme.shared.accentBright;
    for (NSUInteger i = 0; i < kinds.count; i++) {
        CLDProfileCapsule *c = caps[i];
        c.kind = kinds[i]; c.uid = uid; c.link = nil;
        NSString *fid = [CLDRegistry.shared frameIDForUID:uid];
        BOOL frame = [kinds[i] isEqualToString:@"frame"];
        BOOL bad = [kinds[i] isEqualToString:@"bad"];
        if ([kinds[i] isEqualToString:@"tg"]) {
            UIColor *tgBlue = [UIColor colorWithRed:0x2A / 255.0 green:0xAB / 255.0 blue:0xEE / 255.0 alpha:1];
            c.icon.image = [UIImage systemImageNamed:@"paperplane.fill"];
            c.icon.hidden = NO;
            c.icon.tintColor = tgBlue;
            c.label.text = @"Telegram";
            c.label.textColor = UIColor.labelColor;
            c.backgroundColor = [tgBlue colorWithAlphaComponent:0.16];
            continue;
        }
        if ([kinds[i] hasPrefix:@"link_"]) {
            NSInteger idx = [[kinds[i] substringFromIndex:5] integerValue];
            NSDictionary *lnk = (idx >= 0 && idx < (NSInteger)extraLinks.count) ? extraLinks[(NSUInteger)idx] : @{};
            c.link = lnk;
            NSString *ltype = [lnk[@"type"] isKindOfClass:NSString.class] ? lnk[@"type"] : @"custom";
            NSString *ltitle = [lnk[@"title"] isKindOfClass:NSString.class] && [lnk[@"title"] length] ? lnk[@"title"] : CLDLocalized(@"Link", @"Ссылка", @"リンク");
            BOOL isTG = [ltype isEqualToString:@"tg"];
            BOOL isDC = [ltype isEqualToString:@"dc"];
            UIColor *tint = isTG ? [UIColor colorWithRed:0x2A/255.0 green:0xAB/255.0 blue:0xEE/255.0 alpha:1]
                          : isDC ? [UIColor colorWithRed:0x58/255.0 green:0x65/255.0 blue:0xF2/255.0 alpha:1]
                                 : acc;
            NSString *sym = isTG ? @"paperplane.fill" : isDC ? @"bubble.left.and.bubble.right.fill" : @"link";
            c.icon.image = [UIImage systemImageNamed:sym];
            c.icon.hidden = NO;
            c.icon.tintColor = tint;
            c.label.text = ltitle;
            c.label.textColor = UIColor.labelColor;
            c.backgroundColor = [tint colorWithAlphaComponent:0.16];
            continue;
        }
        if ([kinds[i] isEqualToString:@"tggifts"]) {
            UIColor *gold = [UIColor colorWithRed:1.0 green:0.78 blue:0.30 alpha:1.0];
            c.icon.image = [UIImage systemImageNamed:@"gift.fill"];
            c.icon.hidden = NO;
            c.icon.tintColor = gold;
            c.label.text = [NSString stringWithFormat:CLDLocalized(@"Gifts (%lu)", @"Подарки (%lu)", @"ギフト（%lu）"), (unsigned long)giftCount];
            c.label.textColor = UIColor.labelColor;
            c.backgroundColor = [gold colorWithAlphaComponent:0.16];
            continue;
        }
        UIImage *pic = frame ? CLDAvatarFramePreview(CLDAvatarFrameKind(fid)) : [UIImage systemImageNamed:bad ? @"minus.circle.fill" : @"checkmark.seal.fill"];
        c.icon.image = pic;
        c.icon.hidden = pic == nil;
        c.icon.tintColor = bad ? UIColor.systemRedColor : acc;
        NSString *frameName = CLDAvatarFrameName(fid);
        c.label.text = frame ? (pic ? frameName : [@"🖼 " stringByAppendingString:frameName])
                     : bad ? CLDL(@"Не рекомендовано") : (pic ? CLDL(@"Рекомендовано") : CLDL(@"✅ Рекомендовано"));
        c.label.textColor = UIColor.labelColor;
        c.backgroundColor = bad ? [UIColor.systemRedColor colorWithAlphaComponent:0.16] : [acc colorWithAlphaComponent:0.16];
    }
    BOOL hub = CLDProfileUsesHub(header);
    for (CLDProfileCapsule *card in caps) {
        BOOL compact = hub && ![card.kind isEqualToString:@"bad"];
        card.plate.hidden = !compact;
        if (!compact) continue;
        if (!card.plate) {
            CALayer *plate = card.plate = [CALayer layer];
            plate.name = @"cld.profile.chip";
            plate.cornerCurve = kCACornerCurveContinuous;
            plate.cornerRadius = 12;
            plate.backgroundColor = [CLDTheme colorFromHex:0x1a1a23].CGColor;
            plate.borderWidth = 0.5;
            plate.borderColor = [UIColor colorWithWhite:1 alpha:0.11].CGColor;
            [card.layer insertSublayer:plate atIndex:0];
            [card setNeedsLayout];
        }
        card.backgroundColor = UIColor.clearColor;
        card.label.textColor = CLDTheme.shared.textPrimary;
    }
    CGFloat inset = hub && width >= 328 ? 3 : 0;
    CLDLayoutProfileTrack(row, caps, CGRectMake(CGRectGetMinX(available) + 16 + inset, y, width - inset * 2, kCapRowH));
}

static BOOL gInBioMeasure;
static double CLDMeasureBio(id me, double h) {
    if (h < 0 || !isfinite(h)) return h;
    @try {
        SEL g = NSSelectorFromString(@"getView");
        UIView *v = [me respondsToSelector:g] ? ((id (*)(id, SEL))objc_msgSend)(me, g) : nil;
        if (![v isKindOfClass:UIView.class]) return h;
        CLDBioOwner *owner = objc_getAssociatedObject(v, kBioOwnerKey);
        if (!owner) {
            owner = [CLDBioOwner new];
            objc_setAssociatedObject(v, kBioOwnerKey, owner, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        owner.component = me;
        BOOL look = [CLDSettings.shared boolForKey:@"feature.m3Profile"];
        id ctx = CLDKV(me, @"profileContext");
        id pageUser = CLDKV(ctx, @"currentPageUser");
        NSString *uid = pageUser ? [CLDRegistry.shared uidFromUser:pageUser] : nil;
        if (!uid.length) uid = CLDAttachedProfileUID(v);
        NSString *oldUID = objc_getAssociatedObject(v, kBioUIDKey);
        BOOL changed = (uid.length || oldUID.length) && ![uid isEqualToString:oldUID];
        if (changed) {
            objc_setAssociatedObject(v, kBioExtraKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(v, kBioAskKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(v, kBioAsksKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        BOOL mine = look && uid.length && [uid isEqualToString:[CLDRegistry.shared currentUID]];
        objc_setAssociatedObject(v, kBioUIDKey, uid, OBJC_ASSOCIATION_COPY_NONATOMIC);
        CGFloat plateW = (v.bounds.size.width > 100 ? v.bounds.size.width : UIScreen.mainScreen.bounds.size.width) - 32;
        CGFloat plates = look ? 0 : CLDPlatesHeight(CLDPlateKinds(uid), uid, plateW);
        objc_setAssociatedObject(v, kBioPlatesKey, plates > 0 ? @(plates) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (plates > 0 && CLDSocialRec(uid) && ![CLDPlatedUIDs() containsObject:uid]) {
            [CLDPlatedUIDs() addObject:uid];
            dispatch_async(dispatch_get_main_queue(), ^{ [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil]; });
        }
        NSArray<NSDictionary *> *links = uid.length ? CLDProfileLinksForUID(uid) : @[];
        NSUInteger giftCount = uid.length ? CLDProfileGiftsForUID(uid).count : 0;
        CGFloat cards = CLDCapsuleKinds(uid, plates <= 0, links, giftCount).count ? kCapRowH : 0;
        CGFloat gap = cards > 0 || mine ? kBioGapH : 0;
        CGFloat foot = cards + gap + plates;
        if (fabs(foot - [objc_getAssociatedObject(v, kBioRowKey) doubleValue]) > 0.5)
            objc_setAssociatedObject(v, kBioAsksKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBioRowKey, foot > 0 ? @(foot) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBioCardsHeightKey, cards > 0 ? @(cards) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBioGapKey, gap > 0 ? @(gap) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBioBtnKey, mine ? @(kBtnRowH) : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        h += foot;
        if (mine) h += kBtnRowH;
        CGFloat extra = foot > 0 || mine ? [objc_getAssociatedObject(v, kBioExtraKey) doubleValue] : 0;
        if (!(foot > 0 || mine)) objc_setAssociatedObject(v, kBioExtraKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        h += extra;
        objc_setAssociatedObject(v, kBioUsedKey, @(extra), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBioMeasuredKey, @(h), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kBioMeasuredAtKey, @(CACurrentMediaTime()), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } @catch (__unused NSException *e) {}
    return h;
}
%group BioRow
%hook TTKProfileBIOComponent
- (double)height {
    if (!NSThread.isMainThread || gInBioMeasure) return %orig;
    gInBioMeasure = YES;
    @try { return CLDMeasureBio(self, %orig); } @finally { gInBioMeasure = NO; }
}
- (double)viewHeight {
    if (!NSThread.isMainThread || gInBioMeasure) return %orig;
    gInBioMeasure = YES;
    @try { return CLDMeasureBio(self, %orig); } @finally { gInBioMeasure = NO; }
}
%end
%hook TTKProfileBIOSectionView
- (void)layoutSubviews {
    %orig;
    UIView *bio = (UIView *)self;
    if (!NSThread.isMainThread || !bio.window) return;
    UIView *header = CLDHeaderForBio(bio);
    @try {
        if (header && objc_getAssociatedObject(bio, kBioOwnerKey) && CLDFindBioRow(header) == bio) CLDLayoutCapsules(header, bio);
        else CLDFitBio(bio);
    } @catch (__unused NSException *e) {}
}
%end
%end

%hook TTKProfileHeaderView
- (void)layoutSubviews {
    %orig;
    UIView *header = (UIView *)self;
    if (!NSThread.isMainThread || !header.window) return;
    if (!gProfileHeaders) gProfileHeaders = [NSHashTable weakObjectsHashTable];
    [gProfileHeaders addObject:header];
    @try { CLDLayoutCapsules(header, CLDFindBioRow(header)); } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    Class bio = objc_getClass("TTKProfileBIOComponent");
    Method vh = bio ? class_getInstanceMethod(bio, @selector(viewHeight)) : NULL;
    char rt[4] = {0};
    if (vh) method_getReturnType(vh, rt, sizeof rt);
    if (vh && rt[0] == 'd') %init(BioRow);
    for (NSNotificationName name in @[@"CLDSocialChanged", CLDTelegramDirectoryDidChangeNotification,
                                      CLDRegistryNamesChangedNotification, CLDSettingsDidChangeNotification,
                                      CLDLanguageDidChangeNotification]) {
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(NSNotification *note) {
            for (UIView *header in gProfileHeaders.allObjects) {
                if (!header.window) continue;
                UIView *bioRow = CLDFindBioRow(header);
                if (bioRow.window) {
                    if ([note.name isEqualToString:CLDTelegramDirectoryDidChangeNotification]) {
                        objc_setAssociatedObject(bioRow, kBioAskKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                        objc_setAssociatedObject(bioRow, kBioAsksKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    }
                    CLDAskRemeasure(bioRow);
                }
                [header setNeedsLayout];
            }
        }];
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
