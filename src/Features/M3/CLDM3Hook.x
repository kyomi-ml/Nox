// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <AVFoundation/AVFoundation.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDGlassTabLens.h"
#import "CLDShapes.h"
#import "CLDProfileCorner.h"
#import "CLDRegistry.h"
#import "CLDLogger.h"
#import "CLDAppearanceEditors.h"
#import "CLDLoc.h"
#import "CLDVisualActivity.h"

static BOOL gTabBar = NO, gProfile = NO;
static NSDictionary *gTabLayout;
static BOOL gM3Suspended;
static CLDVisualWork gM3ResumeWork;
UIColor *CLDAdaptiveColor(void);
void CLDAdaptiveTrackPoster(UIImageView *view);
extern NSString * const CLDAdaptiveDidChangeNotification;
extern const NSTimeInterval CLDAdaptiveFlowDuration;
static UIColor *CLDAdaptiveTone(CGFloat bright, CGFloat alpha) {
    UIColor *c = CLDAdaptiveColor();
    if (!c) return nil;
    CGFloat h = 0, s = 0, b = 0, a = 1;
    [c getHue:&h saturation:&s brightness:&b alpha:&a];
    return [UIColor colorWithHue:h saturation:MIN(1, s * 0.85) brightness:bright alpha:alpha];
}


static id CLDKV(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

#pragma mark - tab bar: colours

static CGFloat CLDAccentHue(void) {
    CGFloat h = 0, s = 0, b = 0, a = 1;
    [CLDTheme.shared.accentBright getHue:&h saturation:&s brightness:&b alpha:&a];
    return h;
}
static UIColor *CLDTone(CGFloat s, CGFloat b) {
    CGFloat h = 0, sat = 0, br = 0, a = 1;
    [CLDTheme.shared.accentBright getHue:&h saturation:&sat brightness:&br alpha:&a];
    return [UIColor colorWithHue:h saturation:sat < 0.08 ? 0 : s brightness:b alpha:1];
}

#pragma mark - tab bar: TikTok's side

static const void *kUnreadKey = &kUnreadKey;

static NSInteger CLDInboxUnreadCount(void) {
    static NSInteger cached; static CFTimeInterval at;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - at < 1.0) return cached;
    at = now;
    NSInteger sum = 0;
    @try {
        Class m = NSClassFromString(@"AWEIMInboxDataManager");
        SEL shared = NSSelectorFromString(@"sharedInstance");
        id inbox = [m respondsToSelector:shared] ? ((id (*)(id, SEL))objc_msgSend)(m, shared) : nil;
        SEL all = NSSelectorFromString(@"getAllChatModels");
        NSArray *chats = [inbox respondsToSelector:all] ? ((id (*)(id, SEL))objc_msgSend)(inbox, all) : nil;
        if ([chats isKindOfClass:NSArray.class]) for (id c in chats) {
            NSInteger n = 0;
            for (NSString *k in @[@"unreadCount", @"unreadMessageCount", @"badgeCount"]) {
                if (![c respondsToSelector:NSSelectorFromString(k)]) continue;
                id v = [c valueForKey:k];
                if ([v respondsToSelector:@selector(integerValue)]) { n = [v integerValue]; break; }
            }
            if (n <= 0) {
                id conv = [c respondsToSelector:NSSelectorFromString(@"conversation")] ? [c valueForKey:@"conversation"] : nil;
                id v = [conv respondsToSelector:NSSelectorFromString(@"unreadCount")] ? [conv valueForKey:@"unreadCount"] : nil;
                if ([v respondsToSelector:@selector(integerValue)]) n = [v integerValue];
            }
            BOOL muted = [c respondsToSelector:NSSelectorFromString(@"mute")] && [[c valueForKey:@"mute"] boolValue];
            if (n > 0 && n < 100000 && !muted) sum += n;
        }
    } @catch (__unused NSException *e) {}
    cached = sum;
    return sum;
}
static const void *kBarKey = &kBarKey;
static const void *kGhostKey = &kGhostKey;
static const void *kGhostXKey = &kGhostXKey;
static const void *kGhostSetKey = &kGhostSetKey;

static void CLDMoveGhost(UIView *b, CGRect r) {
    NSValue *set = objc_getAssociatedObject(b, kGhostSetKey);
    if (!set || !CGRectEqualToRect(set.CGRectValue, b.frame))
        objc_setAssociatedObject(b, kGhostXKey, @(b.frame.origin.x), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!CGRectEqualToRect(b.frame, r)) b.frame = r;
    objc_setAssociatedObject(b, kGhostSetKey, [NSValue valueWithCGRect:r], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static CGFloat CLDTikTokX(UIView *v) {
    NSNumber *x = objc_getAssociatedObject(v, kGhostXKey);
    return x ? x.doubleValue : v.frame.origin.x;
}

static NSArray<UIView *> *CLDTabButtons(UIView *bar) {
    NSArray *b = CLDKV(bar, @"buttons");
    NSMutableArray<UIView *> *out = [NSMutableArray array];
    if ([b isKindOfClass:NSArray.class]) for (id v in b) if ([v isKindOfClass:UIView.class]) [out addObject:v];
    if (out.count >= 3) {
        BOOL ordered = YES;
        CGFloat lastX = -CGFLOAT_MAX;
        for (UIView *v in out) {
            if (objc_getAssociatedObject(v, kGhostKey) || [NSStringFromClass(v.class) containsString:@"Plus"]) continue;
            if (v.frame.origin.x < lastX - 0.5) { ordered = NO; break; }
            lastX = v.frame.origin.x;
        }
        if (ordered) return out;
    }
    if (!out.count) {
        for (UIView *v in bar.subviews) {
            NSString *n = NSStringFromClass(v.class);
            if ([n containsString:@"TabBarButton"] || [n containsString:@"TabBarPlusButton"]) [out addObject:v];
        }
    }
    [out sortUsingComparator:^NSComparisonResult(UIView *a, UIView *c) {
        CGFloat ax = CLDTikTokX(a), cx = CLDTikTokX(c);
        return ax < cx ? NSOrderedAscending : ax > cx ? NSOrderedDescending : NSOrderedSame;
    }];
    return out;
}

static NSString *CLDTabTitle(UIView *btn) {
    id l = CLDKV(CLDKV(btn, @"contentView"), @"textLabel");
    NSString *t = [l isKindOfClass:UILabel.class] ? ((UILabel *)l).text : nil;
    if (!t.length && [btn isKindOfClass:UIButton.class]) t = ((UIButton *)btn).titleLabel.text;
    return [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

static BOOL CLDIsPlus(UIView *btn, NSString *title) {
    return [NSStringFromClass(btn.class) containsString:@"Plus"] || (!title.length && CLDKV(btn, @"type") && [CLDKV(btn, @"type") integerValue] == 2);
}

static UITabBarController *CLDTabController(UIView *bar) {
    id d = [bar isKindOfClass:UITabBar.class] ? ((UITabBar *)bar).delegate : nil;
    if ([d isKindOfClass:UITabBarController.class]) return d;
    for (UIResponder *r = bar.nextResponder; r; r = r.nextResponder)
        if ([r isKindOfClass:UITabBarController.class]) return (UITabBarController *)r;
    UIViewController *root = bar.window.rootViewController;
    return [root isKindOfClass:UITabBarController.class] ? (UITabBarController *)root : nil;
}

#import "CLDTabGlyphs.h"
static UIImage *CLDSVGImage(const char *d, CGFloat size) {
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; });
    NSString *key = [NSString stringWithFormat:@"%p|%.1f", d, size];
    UIImage *hit = [cache objectForKey:key];
    if (hit) return hit;
    UIBezierPath *p = [UIBezierPath bezierPath];
    p.usesEvenOddFillRule = NO;
    __block const char *c = d;
    char cmd = 0, last = 0;
    CGFloat x = 0, y = 0, sx = 0, sy = 0, qx = 0, qy = 0, cx2 = 0, cy2 = 0, k = size / 960.0;
    CGPoint (^pt)(CGFloat, CGFloat) = ^CGPoint(CGFloat px, CGFloat py) { return CGPointMake(px * k, (py + 960) * k); };
    BOOL (^num)(CGFloat *) = ^BOOL(CGFloat *out) {
        while (*c == ' ' || *c == ',') c++;
        if (!(*c == '-' || *c == '+' || *c == '.' || (*c >= '0' && *c <= '9'))) return NO;
        char *end = NULL;
        double v = strtod(c, &end);
        if (end == c) return NO;
        c = end; *out = (CGFloat)v;
        return YES;
    };
    while (*c) {
        while (*c == ' ' || *c == ',') c++;
        if (!*c) break;
        if ((*c >= 'A' && *c <= 'Z') || (*c >= 'a' && *c <= 'z')) { cmd = *c++; }
        else if (!cmd) break;
        BOOL rel = cmd >= 'a';
        char C = rel ? cmd - 32 : cmd;
        CGFloat a1, a2, a3, a4, a5, a6;
        if (C == 'Z') { [p closePath]; x = sx; y = sy; last = 'Z'; continue; }
        if (C == 'M' || C == 'L' || C == 'T') {
            if (!num(&a1) || !num(&a2)) break;
            if (rel) { a1 += x; a2 += y; }
            if (C == 'M') { [p moveToPoint:pt(a1, a2)]; sx = a1; sy = a2; cmd = rel ? 'l' : 'L'; }
            else if (C == 'L') [p addLineToPoint:pt(a1, a2)];
            else {
                if (last == 'Q' || last == 'T') { qx = 2 * x - qx; qy = 2 * y - qy; } else { qx = x; qy = y; }
                [p addQuadCurveToPoint:pt(a1, a2) controlPoint:pt(qx, qy)];
            }
            x = a1; y = a2; last = C == 'M' ? 'L' : C;
        } else if (C == 'H' || C == 'V') {
            if (!num(&a1)) break;
            if (C == 'H') x = rel ? x + a1 : a1; else y = rel ? y + a1 : a1;
            [p addLineToPoint:pt(x, y)];
            last = C;
        } else if (C == 'Q') {
            if (!num(&a1) || !num(&a2) || !num(&a3) || !num(&a4)) break;
            if (rel) { a1 += x; a2 += y; a3 += x; a4 += y; }
            [p addQuadCurveToPoint:pt(a3, a4) controlPoint:pt(a1, a2)];
            qx = a1; qy = a2; x = a3; y = a4; last = 'Q';
        } else if (C == 'C' || C == 'S') {
            if (C == 'C') { if (!num(&a1) || !num(&a2)) break; }
            if (!num(&a3) || !num(&a4) || !num(&a5) || !num(&a6)) break;
            if (C == 'S') {
                if (last == 'C' || last == 'S') { a1 = 2 * x - cx2; a2 = 2 * y - cy2; } else { a1 = x; a2 = y; }
                if (rel) { a3 += x; a4 += y; a5 += x; a6 += y; }
            } else if (rel) { a1 += x; a2 += y; a3 += x; a4 += y; a5 += x; a6 += y; }
            [p addCurveToPoint:pt(a5, a6) controlPoint1:pt(a1, a2) controlPoint2:pt(a3, a4)];
            cx2 = a3; cy2 = a4; x = a5; y = a6; last = C;
        } else { c++; }
    }
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
    fmt.opaque = NO;
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(size, size) format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *rc) {
        [UIColor.blackColor setFill];
        [p fill];
    }];
    img = [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    if (img) [cache setObject:img forKey:key];
    return img;
}
static UIImage *CLDTabGlyph(NSInteger role, BOOL on, CGFloat size) {
    const char *on4[4] = { kTabHomeOn, kTabFriendsOn, kTabInboxOn, kTabProfileOn };
    const char *off4[4] = { kTabHomeOff, kTabFriendsOff, kTabInboxOff, kTabProfileOff };
    if (role < 0 || role > 3) return nil;
    return CLDSVGImage(on ? on4[role] : off4[role], size);
}

static NSInteger CLDTabRole(NSString *t) {
    NSString *s = t.lowercaseString;
    NSArray *keys = @[@[@"глав", @"home", @"голов", @"галоў"], @[@"друз", @"друзі", @"сябр", @"friend", @"подпис", @"follow"], @[@"вход", @"вхід", @"уваход", @"inbox"],
                      @[@"проф", @"profile", @"я"], @[@"магаз", @"крам", @"shop"], @[@"интерес", @"explore", @"обзор", @"цікав", @"огляд", @"discover"]];
    for (NSUInteger i = 0; i < keys.count; i++)
        for (NSString *k in keys[i])
            if ([s isEqualToString:k] || ([k length] > 1 && [s hasPrefix:k])) return (NSInteger)i;
    NSUInteger japanese = [@[@"ホーム", @"友達", @"受信トレイ", @"プロフィール", @"ショップ", @"検索"] indexOfObject:s ?: @""];
    return japanese == NSNotFound ? -1 : (NSInteger)japanese;
}

static NSInteger CLDRoleOfScreen(UIViewController *vc);

static NSInteger CLDTabRoleOfView(UIView *view) {
    static const void *kRoleKey = &kRoleKey;
    NSString *title = CLDTabTitle(view);
    NSInteger role = CLDIsPlus(view, title) ? 6 : CLDTabRole(title);
    if (role < 0) {
        id vc = CLDKV(view, @"viewController");
        if ([vc isKindOfClass:UIViewController.class]) role = CLDRoleOfScreen(vc);
    }
    NSNumber *cached = objc_getAssociatedObject(view, kRoleKey);
    if (role < 0) return cached ? cached.integerValue : -1;
    if (!cached || cached.integerValue != role)
        objc_setAssociatedObject(view, kRoleKey, @(role), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return role;
}

static NSArray<UIView *> *CLDDisplayTabButtons(UIView *bar) {
    NSArray<UIView *> *buttons = CLDTabButtons(bar);
    NSArray<NSString *> *order = gTabLayout[@"order"];
    NSArray<NSString *> *roles = CLDTabBarRoleIdentifiers();
    NSMutableArray<NSString *> *buttonRoles = [NSMutableArray arrayWithCapacity:buttons.count];
    NSMutableOrderedSet<NSString *> *seen = [NSMutableOrderedSet orderedSet];
    for (UIView *button in buttons) {
        NSInteger role = CLDTabRoleOfView(button);
        NSString *identifier = role >= 0 && role < (NSInteger)roles.count ? roles[role] : @"";
        [buttonRoles addObject:identifier];
        if (identifier.length) [seen addObject:identifier];
    }
    CLDRememberTabBarRoles(seen.array);
    NSArray<NSNumber *> *indexes = CLDTabBarOrderedIndexes(buttonRoles, order);
    if (!indexes) return buttons;
    NSMutableArray<UIView *> *arranged = [NSMutableArray arrayWithCapacity:buttons.count];
    for (NSNumber *index in indexes) [arranged addObject:buttons[index.unsignedIntegerValue]];
    return arranged;
}

static void CLDPlusTap(UIView *btn) {
    UIControl *c = [btn isKindOfClass:UIControl.class] ? (UIControl *)btn : nil;
    static int logged = 0;
    if (logged++ < 3) {
        NSMutableArray *acts = [NSMutableArray array];
        for (id t in c.allTargets)
            [acts addObject:[NSString stringWithFormat:@"%@:%@", NSStringFromClass([t class]),
                             [[c actionsForTarget:t forControlEvent:UIControlEventTouchUpInside] componentsJoinedByString:@","]]];
        CLDLog(@"m3 tabbar: plus tap %@ actions=%@ gestures=%lu", NSStringFromClass(btn.class), acts, (unsigned long)btn.gestureRecognizers.count);
    }
    if (c.allTargets.count) { [c sendActionsForControlEvents:UIControlEventTouchUpInside]; return; }
    SEL special = NSSelectorFromString(@"specialPlusButtonClicked"), isSpecial = NSSelectorFromString(@"isSpecialPlusBtn");
    if ([btn respondsToSelector:isSpecial] && ((BOOL (*)(id, SEL))objc_msgSend)(btn, isSpecial) && [btn respondsToSelector:special]) {
        ((void (*)(id, SEL))objc_msgSend)(btn, special);
        return;
    }
    SEL s = NSSelectorFromString(@"onTouchUpInside:");
    if ([btn respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(btn, s, btn);
}

static void CLDTabTap(UIView *btn) {
    SEL s = NSSelectorFromString(@"onTouchUpInside:");
    if ([btn respondsToSelector:s]) ((void (*)(id, SEL, id))objc_msgSend)(btn, s, btn);
    else if ([btn isKindOfClass:UIControl.class]) [(UIControl *)btn sendActionsForControlEvents:UIControlEventTouchUpInside];
}

#pragma mark - tab bar: avatar

static UIImage *gAvatar;
static void CLDLoadAvatar(void (^done)(void)) {
    static BOOL loading;
    if (gAvatar || loading) return;
    id user = [CLDRegistry.shared currentUserModel];
    NSArray *urls = CLDKV(CLDKV(user, @"avatarThumb"), @"originURLList");
    NSString *u = [urls isKindOfClass:NSArray.class] ? urls.firstObject : nil;
    if (![u isKindOfClass:NSString.class]) return;
    loading = YES;
    [[NSURLSession.sharedSession dataTaskWithURL:[NSURL URLWithString:u] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        UIImage *img = d ? [UIImage imageWithData:d] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            loading = NO;
            if (img) { gAvatar = img; if (done) done(); }
        });
    }] resume];
}

static BOOL CLDNeedsAvatar(NSArray<UIView *> *btns) {
    if (gAvatar || gTabLayout[@"icons"][@"profile"]) return NO;
    for (UIView *b in btns) if (CLDTabRoleOfView(b) == 3) return YES;
    return NO;
}

#pragma mark - tab bar: our capsule

@interface CLDM3Item : UIControl
@property (nonatomic, strong) UIView *pill;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UILabel *badge;
@property (nonatomic, strong) CAShapeLayer *avatarMask;
@property (nonatomic) NSInteger maskShape;
@property (nonatomic) BOOL maskSpins;
@property (nonatomic, weak) UIView *source;
@property (nonatomic, copy) NSString *nativeTitle;
@property (nonatomic) BOOL plus, avatar;
@property (nonatomic) NSInteger role;
@end
@implementation CLDM3Item
@end

@interface CLDM3TabBar : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *tabBar;
@property (nonatomic, strong) UIControl *topPlus;
- (void)sync:(BOOL)animated;
- (void)suspendVisualUpdates;
- (void)resumeVisualUpdates;
- (CLDM3Item *)plusItem;
- (CGRect)plusTargetInBar;
@end

static NSInteger CLDPlusMode(void) {
    NSInteger m = [CLDSettings.shared integerForKey:@"tabbar.plus"];
    return m >= 0 && m <= 3 ? m : 0;
}
static CGRect gPlusTopRect;
static __weak UIView *gPlusButton;

static NSInteger CLDBarDesign(void) { return CLDTheme.shared.design; }

#pragma mark - Liquid Glass: the drop

@interface CLDLiveBlur : UIView
@property (nonatomic, readonly) BOOL live;
@end
@implementation CLDLiveBlur
+ (Class)layerClass {
    Class c = NSClassFromString(@"CABackdropLayer");
    return c ?: CALayer.class;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        Class bd = NSClassFromString(@"CABackdropLayer"), F = NSClassFromString(@"CAFilter");
        SEL make = NSSelectorFromString(@"filterWithType:");
        if (bd && F && [self.layer isKindOfClass:bd] && [F respondsToSelector:make]) {
            @try {
                id blur = ((id (*)(id, SEL, id))objc_msgSend)(F, make, @"gaussianBlur");

                [blur setValue:@2.3 forKey:@"inputRadius"];
                [blur setValue:@YES forKey:@"inputNormalizeEdges"];
                if (blur) {
                    self.layer.filters = @[blur];
                    @try { [self.layer setValue:@0.25 forKey:@"scale"]; } @catch (__unused NSException *e) {}
                    _live = YES;
                }
            } @catch (__unused NSException *e) { _live = NO; }
        }
    }
    return self;
}
@end

static id CLDBarMesh(CGSize s);
@interface CLDBarEdge : UIView
- (void)updateForBar:(UIView *)bar page:(UIView *)page;
@end
@implementation CLDBarEdge {
    UIView *_band, *_warp, *_portal;
    __weak UIView *_src;
    CAShapeLayer *_bandMask;
    BOOL _meshTried, _mesh;
    CGSize _meshSize, _pathSize;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        _band = [UIView new];
        _band.userInteractionEnabled = NO;
        _band.clipsToBounds = YES;
        _bandMask = [CAShapeLayer layer];
        _bandMask.fillRule = kCAFillRuleEvenOdd;
        _band.layer.mask = _bandMask;
        [self addSubview:_band];
        _warp = [UIView new];
        _warp.userInteractionEnabled = NO;
        _warp.clipsToBounds = YES;
        [_band addSubview:_warp];
    }
    return self;
}
- (void)updateForBar:(UIView *)bar page:(UIView *)page {
    CGRect b = self.bounds;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!CGSizeEqualToSize(_pathSize, b.size)) {
        _pathSize = b.size;
        CGFloat rad = b.size.height / 2, t = MIN(11, MIN(b.size.width, b.size.height) / 5);
        _band.frame = b; _bandMask.frame = b;
        _warp.frame = b;
        UIBezierPath *ring = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:rad];
        [ring appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectInset(b, t, t) cornerRadius:MAX(0, rad - t)]];
        _bandMask.path = ring.CGPath;
    }
    if (!_meshTried || (_mesh && (fabs(_meshSize.width - b.size.width) > 0.5 || fabs(_meshSize.height - b.size.height) > 0.5))) {
        id mesh = b.size.width > 20 && b.size.height > 20 ? CLDBarMesh(b.size) : nil;
        if (mesh || b.size.width > 20) _meshTried = YES;
        _mesh = mesh != nil;
        if (mesh) @try { [_warp.layer setValue:mesh forKey:@"meshTransform"]; } @catch (__unused NSException *e) { _mesh = NO; }
        _meshSize = b.size;
    }
    _band.hidden = CLDPerfMode();
    if (_band.hidden) { [_portal removeFromSuperview]; _portal = nil; _src = nil; [CATransaction commit]; return; }
    if (page && page.window && ![self isDescendantOfView:page]) {
        if (_src != page) {
            [_portal removeFromSuperview];
            _portal = nil;
            Class pc = NSClassFromString(@"_UIPortalView");
            SEL init = NSSelectorFromString(@"initWithSourceView:");
            if (pc && [pc instancesRespondToSelector:init]) {
                @try {
                    _portal = ((id (*)(id, SEL, id))objc_msgSend)([pc alloc], init, page);
                    for (NSString *k in @[@"hidesSourceView", @"matchesPosition", @"matchesTransform", @"matchesAlpha"])
                        @try { [_portal setValue:@NO forKey:k]; } @catch (__unused NSException *e) {}
                    @try { [_portal setValue:@NO forKey:@"allowsHitTesting"]; } @catch (__unused NSException *e) {}
                } @catch (__unused NSException *e) { _portal = nil; }
                _portal.userInteractionEnabled = NO;
                if (_portal) [_warp addSubview:_portal];
            }
            _src = page;
        }
        if (_portal) {
            const CGFloat m = _mesh ? 1 : 1.08;
            CGRect pr = [page convertRect:page.bounds toView:self];
            CGPoint c = CGPointMake(CGRectGetMidX(b), CGRectGetMidY(b));
            CGRect pb = CGRectMake(0, 0, page.bounds.size.width, page.bounds.size.height);
            CGPoint pc = CGPointMake(c.x + (CGRectGetMidX(pr) - c.x) * m, c.y + (CGRectGetMidY(pr) - c.y) * m);
            if (!CGRectEqualToRect(_portal.bounds, pb)) _portal.bounds = pb;
            if (!CGAffineTransformEqualToTransform(_portal.transform, CGAffineTransformMakeScale(m, m))) _portal.transform = CGAffineTransformMakeScale(m, m);
            if (!CGPointEqualToPoint(_portal.center, pc)) _portal.center = pc;
            _portal.hidden = NO;
        }
    } else _portal.hidden = YES;
    [CATransaction commit];
}
@end

@interface CLDBarRim : UIView
@property (nonatomic) BOOL plain;
@end
@implementation CLDBarRim {
    CAGradientLayer *_rim;
    CAShapeLayer *_mask;
    CGSize _size;
}
- (void)setPlain:(BOOL)plain {
    if (_plain == plain && _rim.colors) return;
    _plain = plain;
    CGFloat a[3] = { plain ? 0x90 : 0x8C, plain ? 0x08 : 0x14, plain ? 0x65 : 0x50 };
    _rim.colors = @[(id)[UIColor colorWithWhite:1 alpha:a[0] / 255.0].CGColor, (id)[UIColor colorWithWhite:1 alpha:a[1] / 255.0].CGColor,
                    (id)[UIColor colorWithWhite:1 alpha:a[2] / 255.0].CGColor];
    _mask.lineWidth = plain ? 0.65 : 0.8;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO;
        _rim = [CAGradientLayer layer];
        _rim.startPoint = CGPointMake(0, 0);
        _rim.endPoint = CGPointMake(1, 1);
        _rim.colors = @[(id)[UIColor colorWithWhite:1 alpha:0x8C / 255.0].CGColor, (id)[UIColor colorWithWhite:1 alpha:0x14 / 255.0].CGColor,
                        (id)[UIColor colorWithWhite:1 alpha:0x50 / 255.0].CGColor];
        _mask = [CAShapeLayer layer];
        _mask.fillColor = UIColor.clearColor.CGColor;
        _mask.strokeColor = UIColor.blackColor.CGColor;
        _mask.lineWidth = 0.8;
        _rim.mask = _mask;
        [self.layer addSublayer:_rim];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    if (CGSizeEqualToSize(b.size, _size)) return;
    _size = b.size;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _rim.frame = b; _mask.frame = b;
    CGFloat rad = b.size.height / 2;
    _mask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(b, 0.4, 0.4) cornerRadius:MAX(0, rad - 0.4)].CGPath;
    [CATransaction commit];
}
@end

__attribute__((unused)) static Class gBarPortalCls;
typedef struct { CGFloat x, y, z; } CLDMeshPoint3D;
typedef struct { CGPoint from; CLDMeshPoint3D to; } CLDMeshVertex;
typedef struct { unsigned int indices[4]; float w[4]; } CLDMeshFace;
static CGFloat CLDSdfRound(CGFloat px, CGFloat py, CGFloat hw, CGFloat hh, CGFloat r) {
    CGFloat qx = fabs(px) - hw + r, qy = fabs(py) - hh + r;
    CGFloat ox = MAX(qx, 0), oy = MAX(qy, 0);
    return sqrt(ox * ox + oy * oy) + MIN(MAX(qx, qy), 0) - r;
}
static CGPoint CLDBubbleBend(CGFloat x, CGFloat y, CGFloat w, CGFloat h, CGFloat t, CGFloat intensity) {
    CGFloat hw = w / 2, hh = h / 2, rad = MIN(hw, hh);
    CGFloat px = x - hw, py = y - hh;
    CGFloat sd = CLDSdfRound(px, py, hw, hh, rad);
    if (sd >= 0) return CGPointZero;
    CGFloat sdX = CLDSdfRound(px + 1, py, hw, hh, rad), sdY = CLDSdfRound(px, py + 1, hw, hh, rad);
    CGFloat nc = MAX(t + sd, 0) / t, ns = sqrt(MAX(0, 1 - nc * nc));
    CGFloat nx = (sdX - sd) * nc, ny = (sdY - sd) * nc, nz = ns;
    CGFloat nl = sqrt(nx * nx + ny * ny + nz * nz);
    if (nl < 1e-6) return CGPointZero;
    nx /= nl; ny /= nl; nz /= nl;
    const CGFloat eta = 1 / 1.5;
    CGFloat k = 1 - eta * eta * (1 - nz * nz);
    if (k < 0) return CGPointZero;
    CGFloat coef = -eta * nz + sqrt(k);
    CGFloat rx = -coef * nx, ry = -coef * ny, rz = -eta - coef * nz;
    CGFloat depth = sd < -t ? t : sqrt(MAX(0, sd * (-2 * t - sd)));
    CGFloat len = (depth + 8 * t) / MAX(1e-4, -rz);
    return CGPointMake(rx * len * intensity, ry * len * intensity);
}
static CGFloat CLDMeshStep(int i, int n) { return 0.5 - 0.5 * cos(M_PI * i / n); }
static id CLDBarMesh(CGSize s) {
    Class mt = NSClassFromString(@"CAMeshTransform");
    SEL make = NSSelectorFromString(@"meshTransformWithVertexCount:vertices:faceCount:faces:depthNormalization:");
    if (!mt || ![mt respondsToSelector:make] || s.width < 20 || s.height < 20) return nil;
    const int N = 44, M = 18;
    CGFloat t = MAX(1, MIN(11, MIN(s.width, s.height) / 5));
    CLDMeshVertex *v = calloc((N + 1) * (M + 1), sizeof *v);
    CLDMeshFace *f = calloc(N * M, sizeof *f);
    if (!v || !f) { free(v); free(f); return nil; }
    for (int r = 0; r <= M; r++)
        for (int c = 0; c <= N; c++) {
            CGFloat u = CLDMeshStep(c, N), w = CLDMeshStep(r, M);
            CGPoint d = CLDBubbleBend(u * s.width, w * s.height, s.width, s.height, t, 0.75);
            CLDMeshVertex *x = &v[r * (N + 1) + c];
            x->to = (CLDMeshPoint3D){ u, w, 0 };
            x->from = CGPointMake(MIN(1, MAX(0, u + d.x / s.width)), MIN(1, MAX(0, w + d.y / s.height)));
        }
    for (int r = 0; r < M; r++)
        for (int c = 0; c < N; c++) {
            unsigned a = (unsigned)(r * (N + 1) + c);
            f[r * N + c] = (CLDMeshFace){ { a, a + 1, a + (unsigned)N + 2, a + (unsigned)N + 1 }, { 0, 0, 0, 0 } };
        }
    id mesh = nil;
    @try {
        mesh = ((id (*)(id, SEL, NSUInteger, const void *, NSUInteger, const void *, NSString *))objc_msgSend)(
            mt, make, (NSUInteger)((N + 1) * (M + 1)), v, (NSUInteger)(N * M), f, @"none");
    } @catch (__unused NSException *e) { mesh = nil; }
    free(v); free(f);
    if (mesh) CLDLog(@"lg bar: edge on a mesh (lens glass)");
    return mesh;
}

@interface CLDBarLens : UIView
- (void)placeInRect:(CGRect)rect light:(BOOL)light strength:(CGFloat)strength;
@end
@implementation CLDBarLens {
    CAGradientLayer *_shine, *_line;
    CAShapeLayer *_shineMask, *_lineMask;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        _shine = [CAGradientLayer layer];
        _shine.type = kCAGradientLayerRadial;
        _shine.startPoint = CGPointMake(0.45, 0.35);
        _shine.endPoint = CGPointMake(1, 1);
        _shine.colors = @[(__bridge id)UIColor.clearColor.CGColor, (__bridge id)UIColor.clearColor.CGColor,
                          (__bridge id)[UIColor colorWithWhite:1 alpha:0.15].CGColor];
        _shine.locations = @[@0, @0.72, @1];
        _shineMask = [CAShapeLayer layer];
        _shine.mask = _shineMask;
        [self.layer addSublayer:_shine];

        _line = [CAGradientLayer layer];
        _line.endPoint = CGPointMake(1, 1);
        _line.colors = @[(__bridge id)[UIColor colorWithWhite:1 alpha:0.55].CGColor, (__bridge id)[UIColor colorWithWhite:1 alpha:0.07].CGColor,
                         (__bridge id)[UIColor colorWithWhite:1 alpha:0.28].CGColor];
        _lineMask = [CAShapeLayer layer];
        _lineMask.fillColor = UIColor.clearColor.CGColor;
        _lineMask.strokeColor = UIColor.blackColor.CGColor;
        _lineMask.lineWidth = 0.75;
        _line.mask = _lineMask;
        [self.layer addSublayer:_line];
    }
    return self;
}
- (void)placeInRect:(CGRect)rect light:(BOOL)light strength:(CGFloat)strength {
    self.frame = rect;
    CGRect bounds = self.bounds;
    CGFloat radius = bounds.size.height / 2;
    self.layer.cornerRadius = radius;
    self.backgroundColor = [UIColor colorWithWhite:light ? 0 : 1 alpha:(light ? 0.12 : 0.19) * strength];
    _shine.frame = bounds;
    _shineMask.frame = bounds;
    _shineMask.path = [UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:radius].CGPath;
    _shine.opacity = strength;
    _line.frame = bounds;
    _lineMask.frame = bounds;
    _lineMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(bounds, 0.375, 0.375) cornerRadius:MAX(0, radius - 0.375)].CGPath;
    _line.opacity = strength;
    self.hidden = NO;
}
@end

static BOOL CLDBarTravelEnabled(void) {
    return !CLDTheme.shared.reduceMotion && [CLDSettings.shared integerForKey:@"tabbar.glassMotion"] == 0;
}

@implementation CLDM3TabBar {
    NSMutableArray<CLDM3Item *> *_items;
    NSInteger _selected;
    UIVisualEffectView *_glassBG;
    CLDLiveBlur *_liveBG;
    UIView *_liveTint;
    CLDBarEdge *_edge;
    CLDBarRim *_rim;
    CLDBarLens *_barLens;
    UILongPressGestureRecognizer *_press;
    CGFloat _mx;
    CGFloat _mHold;
    BOOL _mHeld, _mMoved;
    CGFloat _mDragX, _mDownX;
    __weak CLDM3Item *_mFrom;
    CFTimeInterval _mTickAt, _mTouchedAt;
    UIColor *_quietC, *_litC;
    UIView *_selPill;
    CLDGlassTabLens *_nativeLens;
    __weak CLDM3Item *_nativeLensSelected;
    BOOL _wasDraggingNativeLens;
    CADisplayLink *_dropLink;
    BOOL _fromDrop;
    BOOL _glassLight;
    NSInteger _styleBuilt;
    NSString *_sig, *_lastSig;
    CGRect _lastBounds;
    BOOL _animating;
    CGRect _lastShadowBounds;
    CGFloat _lastShadowRadius;
    BOOL _worth, _worthKnown;
    NSInteger _worthMisses;
    NSTimer *_worthTimer;
    UIView *_content;
    BOOL _tActive;
    __weak UIView *_pendingTabSource;
    CFTimeInterval _pendingTabDeadline;
    CFTimeInterval _tStart;
    CGFloat _tFrom, _tHold0;
}

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        _items = [NSMutableArray array];
        _selected = -1;
        _styleBuilt = -1;
        _mx = NAN;
        _content = [[UIView alloc] initWithFrame:self.bounds];
        _content.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _content.layer.zPosition = 2;
        [self addSubview:_content];
        _press = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(pressed:)];
        _press.minimumPressDuration = .10;
        _press.allowableMovement = CGFLOAT_MAX;
        _press.cancelsTouchesInView = YES;
        _press.delaysTouchesBegan = NO;
        _press.delaysTouchesEnded = NO;
        _press.delegate = self;
        [self addGestureRecognizer:_press];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.borderWidth = 1;
        self.layer.shadowColor = UIColor.blackColor.CGColor;
        self.layer.shadowOpacity = 0.25;
        self.layer.shadowRadius = 12;
        self.layer.shadowOffset = CGSizeMake(0, 4);
    }
    return self;
}

#pragma mark design systems (0.85)

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return YES; }
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (g != _press) return YES;
    CLDM3Item *sel = [self selectedItem];
    CGPoint point = [g locationInView:self];
    CLDM3Item *hit = [self itemAtX:point.x];
    return !gM3Suspended && CLDVisualWindowReady(self.window) && CLDBarDesign() == 1 && CLDBarTravelEnabled() && sel &&
           (CLDTheme.shared.hub ? (hit && !hit.plus && CGRectContainsPoint(hit.frame, point)) :
            CGRectContainsPoint(CGRectInset(sel.frame, -2, -8), point));
}

- (void)buildStyle {
    NSInteger d = CLDBarDesign();
    if (d == _styleBuilt) return;
    _styleBuilt = d;
    if (d == 1) {
        if (!_selPill) {
            _liveBG = [[CLDLiveBlur alloc] initWithFrame:CGRectZero];
            _liveBG.clipsToBounds = YES;
            _liveBG.layer.cornerCurve = kCACornerCurveContinuous;
            _liveTint = [UIView new];
            _liveTint.userInteractionEnabled = NO;
            _liveTint.layer.cornerCurve = kCACornerCurveContinuous;
            if (CLDTheme.hasNativeGlass || !_liveBG.live) {
                _liveBG = nil;
                _glassBG = [[UIVisualEffectView alloc] initWithEffect:[CLDTheme glassEffectTint:nil clear:YES interactive:NO]];
                _glassBG.userInteractionEnabled = NO;
                CLDGlassCorners(_glassBG, -1);
                _glassBG.layer.cornerCurve = kCACornerCurveContinuous;
            }
            _selPill = [UIView new];
            _selPill.userInteractionEnabled = NO;
            _selPill.layer.zPosition = 1;
            _selPill.layer.cornerCurve = kCACornerCurveContinuous;
            _rim = [[CLDBarRim alloc] initWithFrame:CGRectZero];
        }
        UIView *bg = _liveBG ?: _glassBG;
        NSMutableArray<UIView *> *stack = [NSMutableArray array];
        UIView *order[] = { _edge, bg, _liveTint, _rim, _selPill, _barLens, _content };
        for (size_t i = 0; i < sizeof order / sizeof order[0]; i++) if (order[i]) [stack addObject:order[i]];
        for (NSUInteger i = 0; i < stack.count; i++)
            if (i >= self.subviews.count || self.subviews[i] != stack[i]) [self insertSubview:stack[i] atIndex:(NSInteger)i];
        [self didMoveToWindowForWorth];
    } else {
        [self stopDrop];
        [_nativeLens reset];
        [_nativeLens removeFromSuperview];
        _mx = NAN;
        for (UIView *v in @[_liveBG ?: NSNull.null, _liveTint ?: NSNull.null, _edge ?: NSNull.null, _rim ?: NSNull.null,
                            _glassBG ?: NSNull.null, _selPill ?: NSNull.null, _barLens ?: NSNull.null])
            if ([v isKindOfClass:UIView.class]) [v removeFromSuperview];
    }
    self.layer.shadowOpacity = d == 1 ? 0 : d == 2 ? 0.10 : 0.25;
    self.layer.shadowRadius = d == 1 ? 0 : d == 2 ? 6 : 12;
}

- (CLDM3Item *)selectedItem {
    return _selected >= 0 && _selected < (NSInteger)_items.count && !_items[_selected].plus ? _items[_selected] : nil;
}

static BOOL CLDHasPictureUnder(UIView *root, CGRect area, NSInteger budget) {
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    Class avl = AVPlayerLayer.class;
    for (NSUInteger i = 0; i < q.count && (NSInteger)i < budget; i++) {
        UIView *v = q[i];
        if (v.hidden || v.alpha < 0.01) continue;
        CGRect f = [v convertRect:v.bounds toView:nil];
        BOOL meets = CGRectIntersectsRect(f, area);
        if (!meets && i > 0) continue;
        if (meets && f.size.width >= 40 && f.size.height >= 40) {
            if ([v.layer isKindOfClass:avl]) return YES;
            for (CALayer *l in v.layer.sublayers) if ([l isKindOfClass:avl]) return YES;
            if ([v isKindOfClass:UIImageView.class] && ((UIImageView *)v).image) return YES;
            NSString *n = NSStringFromClass(v.class);
            if ([n containsString:@"Player"] || [n containsString:@"VideoView"] || [n containsString:@"RenderView"]) return YES;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return NO;
}
- (void)checkWorth {
    if (CLDBarDesign() != 1 || !self.window || self.hidden || self.alpha < 0.01) return;
    if (gM3Suspended || !CLDVisualWindowReady(self.window)) return;
    UIView *page = CLDTabController(self.tabBar).selectedViewController.view;
    CGRect area = CGRectInset([self convertRect:self.bounds toView:nil], -8, -8);
    BOOL worth = YES;
    if (page.window) {
        NSInteger role = _selected >= 0 && _selected < (NSInteger)_items.count ? _items[_selected].role : -1;
        worth = role == 0 || role == 1 || CLDHasPictureUnder(page, area, 700);
    }
    if (worth) _worthMisses = 0;
    else if (++_worthMisses < 3 && _worthKnown) return;
    if (worth == _worth && _worthKnown) return;
    _worth = worth; _worthKnown = YES;
    [self applyMaterial];
}
- (void)applyMaterial {
    BOOL live = !_worthKnown || _worth;
    _liveBG.hidden = !live;
    _edge.hidden = !live;
    _rim.plain = !live;
    _liveTint.backgroundColor = [(_glassLight ? [UIColor colorWithWhite:0.93 alpha:1] : [UIColor colorWithWhite:0.07 alpha:1])
                                 colorWithAlphaComponent:(live ? 0x2E : 0x18) / 255.0];
}
- (void)worthTick:(NSTimer *)t {
    if (!self.window) { [t invalidate]; _worthTimer = nil; return; }
    @try { [self checkWorth]; } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindowForWorth {
    if (gM3Suspended || !CLDVisualWindowReady(self.window) || CLDBarDesign() != 1) {
        [_worthTimer invalidate];
        _worthTimer = nil;
        return;
    }
    if (_glassBG && CLDTheme.hasNativeGlass) {
        [_worthTimer invalidate];
        _worthTimer = nil;
        _liveTint.hidden = YES;
        _rim.hidden = YES;
        return;
    }
    if (_worthTimer) return;
    __weak typeof(self) ws = self;
    _worthTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t) { [ws worthTick:t]; }];
    _worthTimer.tolerance = 0.3;
}

- (void)styleLayout {
    if (gM3Suspended || (self.window && !CLDVisualWindowReady(self.window))) return;
    NSInteger d = CLDBarDesign();
    CGRect b = self.bounds;
    if (d == 2) self.layer.cornerRadius = MIN(b.size.height / 2.0, 20);
    if (d != 1) return;
    UIView *layers[] = { _liveBG ?: (UIView *)_glassBG, _liveTint, _edge, _rim };
    for (size_t i = 0; i < sizeof layers / sizeof layers[0]; i++) {
        UIView *v = layers[i];
        if (!v) continue;
        if (!CGRectEqualToRect(v.frame, b)) v.frame = b;
        if (v != _glassBG && v.layer.cornerRadius != self.layer.cornerRadius && v != _edge && v != _rim) v.layer.cornerRadius = self.layer.cornerRadius;
    }
    [_edge updateForBar:self page:CLDTabController(self.tabBar).selectedViewController.view];
    CLDM3Item *sel = [self selectedItem];
    if (CLDTheme.shared.hub) {
        _selPill.hidden = YES;
        if (!sel) { [_nativeLens reset]; return; }
        if (!_nativeLens) _nativeLens = [[CLDGlassTabLens alloc] initWithFrame:CGRectZero];
        if (_nativeLens.superview != self) [self insertSubview:_nativeLens belowSubview:_content];
        if (_mHeld && CLDBarTravelEnabled()) {
            _wasDraggingNativeLens = YES;
            [_nativeLens dragToRect:[self restRectAt:[self clampToTabs:_mDragX]]];
        } else {
            BOOL switched = sel != _nativeLensSelected || _wasDraggingNativeLens;
            [_nativeLens selectRect:[self restRectAt:CGRectGetMidX(sel.frame)] animated:switched && CLDBarTravelEnabled()];
            _nativeLensSelected = sel;
            _wasDraggingNativeLens = NO;
        }
        return;
    }
    _selPill.hidden = sel == nil;
    if (!sel) { [self stopDrop]; _mx = NAN; return; }
    if (!CLDBarTravelEnabled() || !self.window || self.hidden || self.alpha < 0.01 ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) {
        [self stopDrop];
        _mx = CGRectGetMidX(sel.frame);
        [self placeRestDrop];
        [self paintGlyphs];
        return;
    }
    if (_dropLink) return;
    if (!isnan(_mx) && fabs(_mx - CGRectGetMidX(sel.frame)) > 0.5 && self.window && !self.hidden) {
        if (!_mHeld && !_tActive && !_fromDrop && fabs(_mx - CGRectGetMidX(sel.frame)) > [self slotWidth] * 0.5) [self startTrip];
        else [self kickDrop];
        return;
    }
    _mx = CGRectGetMidX(sel.frame);
    [self placeRestDrop];
    [self paintGlyphs];
}

- (CLDM3Item *)itemAtX:(CGFloat)x {
    for (CLDM3Item *it in _items) if (!it.hidden && x >= CGRectGetMinX(it.frame) && x <= CGRectGetMaxX(it.frame)) return it;
    return nil;
}
- (CLDM3Item *)tabNearX:(CGFloat)x {
    CLDM3Item *best = nil;
    CGFloat bd = CGFLOAT_MAX;
    for (CLDM3Item *it in _items) {
        if (it.hidden || it.plus) continue;
        CGFloat d = fabs(CGRectGetMidX(it.frame) - x);
        if (d < bd) { bd = d; best = it; }
    }
    return best;
}
- (CGFloat)clampToTabs:(CGFloat)x {
    CGFloat lo = CGFLOAT_MAX, hi = -CGFLOAT_MAX;
    for (CLDM3Item *it in _items) {
        if (it.hidden || it.plus) continue;
        lo = MIN(lo, CGRectGetMidX(it.frame)); hi = MAX(hi, CGRectGetMidX(it.frame));
    }
    return lo > hi ? x : MIN(MAX(x, lo), hi);
}

static const double kDropFollow = 0.040, kDropSlide = 0.090, kDropGrow = 0.070;
static const CGFloat kLensWider = 12, kLensTaller = 16;

- (CGFloat)slotWidth {
    NSUInteger n = 0;
    for (CLDM3Item *it in _items) if (!it.hidden) n++;
    return n ? (self.bounds.size.width - 8) / n : self.bounds.size.width;
}
- (CGRect)restRectAt:(CGFloat)x {
    CGFloat w = MAX(20, [self slotWidth] - 4), h = MAX(20, self.bounds.size.height - 8);
    return CGRectMake(x - w / 2, CGRectGetMidY(self.bounds) - h / 2, w, h);
}
- (void)placeRestDrop {
    if (isnan(_mx)) return;
    CGRect r = [self restRectAt:_mx];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _selPill.frame = r;
    _selPill.layer.cornerRadius = r.size.height / 2;
    _selPill.alpha = 1 - _mHold;
    _selPill.hidden = NO;
    [CATransaction commit];
    [self placeLens];
}
- (void)placeLens {
    if (CLDBarDesign() != 1 || isnan(_mx) || !self.window || self.hidden || ![self selectedItem] || _mHold < 0.01) {
        _barLens.hidden = YES;
        return;
    }
    if (!_barLens) {
        _barLens = [[CLDBarLens alloc] initWithFrame:CGRectZero];
        _barLens.layer.zPosition = 1;
    }
    if (_barLens.superview != self) [self insertSubview:_barLens belowSubview:_content];
    CGRect rect = CGRectInset([self restRectAt:_mx], -kLensWider * _mHold, -kLensTaller * _mHold);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [_barLens placeInRect:rect light:_glassLight strength:_mHold];
    [CATransaction commit];
}
- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden) {
        [self stopDrop];
        _mx = NAN;
    } else [self styleLayout];
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) {
        [self stopDrop];
        _mx = NAN;
        _pendingTabSource = nil;
    } else [self styleLayout];
    [self didMoveToWindowForWorth];
}
- (void)paintGlyphs {
    if (!_quietC || !_litC) return;
    CGFloat slot = MAX(1, [self slotWidth]);
    for (CLDM3Item *it in _items) {
        if (it.hidden || it.plus) continue;
        CGFloat lift = CLDTheme.shared.hub ? (it == [self selectedItem] && CLDAdaptiveColor() ? 1 : 0) :
                       isnan(_mx) ? 0 : MAX(0, 1 - fabs(CGRectGetMidX(it.frame) - _mx) / slot);
        lift = round(lift * 20) / 20;
        UIColor *c = CLDBlendColor(_quietC, _litC, lift);
        if (!it.avatar && ![it.icon.tintColor isEqual:c]) it.icon.tintColor = c;
        if (![it.label.textColor isEqual:c]) it.label.textColor = c;
    }
}

static UIColor *CLDBlendColor(UIColor *a, UIColor *b, CGFloat t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    CGFloat r1 = 0, g1 = 0, b1 = 0, a1 = 1, r2 = 0, g2 = 0, b2 = 0, a2 = 1;
    if (![a getRed:&r1 green:&g1 blue:&b1 alpha:&a1] || ![b getRed:&r2 green:&g2 blue:&b2 alpha:&a2]) return t < 0.5 ? a : b;
    return [UIColor colorWithRed:r1 + (r2 - r1) * t green:g1 + (g2 - g1) * t blue:b1 + (b2 - b1) * t alpha:a1 + (a2 - a1) * t];
}

- (void)startTrip {
    CLDM3Item *target = [self selectedItem];
    if (CLDBarDesign() != 1 || !CLDBarTravelEnabled() || !target || isnan(_mx) || _mHeld || !self.window ||
        self.hidden || self.alpha < 0.01 || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        fabs(_mx - CGRectGetMidX(target.frame)) <= 0.5) return;
    _tActive = YES;
    _tStart = CACurrentMediaTime();
    _tFrom = _mx;
    _tHold0 = _mHold;
    [self kickDrop];
}
- (void)kickDrop {
    if (gM3Suspended || !CLDVisualWindowReady(self.window) || self.hidden || self.alpha < 0.01 ||
        CLDBarDesign() != 1 || !CLDBarTravelEnabled()) return;
    if (CLDTheme.shared.hub) { [self styleLayout]; return; }
    if (!_dropLink) {
        _mTickAt = 0;
        _dropLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(dropTick:)];
        if (@available(iOS 15.0, *)) _dropLink.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
        [_dropLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
}

- (void)stopDrop {
    [_dropLink invalidate];
    _dropLink = nil;
    _mHeld = NO;
    _mHold = 0;
    _tActive = NO;
    _barLens.hidden = YES;
}

- (void)suspendVisualUpdates {
    [self stopDrop];
    [_nativeLens reset];
    _nativeLensSelected = nil;
    [_worthTimer invalidate];
    _worthTimer = nil;
    _pendingTabSource = nil;
    _mMoved = NO;
    _mFrom = nil;
    _mx = NAN;
    _lastBounds = CGRectNull;
}

- (void)resumeVisualUpdates {
    [self didMoveToWindowForWorth];
}

- (void)endDrop {
    [self stopDrop];
    _mx = NAN;
    if (!self.hidden && self.window) [self styleLayout];
}

- (void)dropTick:(CADisplayLink *)l {
    if (gM3Suspended || !CLDVisualWindowReady(self.window) || self.hidden || self.alpha < 0.01 ||
        CLDBarDesign() != 1 || !CLDBarTravelEnabled()) {
        [self endDrop];
        return;
    }
    CFTimeInterval now = CACurrentMediaTime();
    double dt = _mTickAt > 0 ? MIN(0.064, MAX(0.001, now - _mTickAt)) : 1.0 / 60;
    _mTickAt = now;
    if (_mHeld && now - _mTouchedAt > 4.0) _mHeld = NO;
    CLDM3Item *sel = [self selectedItem];
    CGFloat goal = _mHeld ? _mDragX : sel ? CGRectGetMidX(sel.frame) : _mx;
    if (isnan(_mx)) _mx = goal;
    if (isnan(goal)) { [self endDrop]; return; }
    _mx += (goal - _mx) * (1 - exp(-dt / (_mHeld ? kDropFollow : kDropSlide)));
    if (_tActive && !_mHeld) {
        double e = now - _tStart;
        const double lead = 0.06, grow = 0.14, fall = 0.18;
        CGFloat slots = MAX(1, fabs(goal - _tFrom) / MAX(1, [self slotWidth]));
        double T = 0.26 + 0.06 * MIN(4, slots);
        double pr = MIN(1, MAX(0, (e - lead) / T));
        double ease = pr < 0.5 ? 4 * pr * pr * pr : 1 - pow(-2 * pr + 2, 3) / 2;
        _mx = _tFrom + (goal - _tFrom) * ease;
        if (e < lead + T) _mHold = _tHold0 + (1 - _tHold0) * (1 - pow(1 - MIN(1, e / grow), 3));
        else { double q = MIN(1, (e - lead - T) / fall); _mHold = 1 - (q < 0.5 ? 2 * q * q : 1 - pow(-2 * q + 2, 2) / 2); }
        BOOL done = e >= lead + T + fall;
        if (done) { _tActive = NO; _mx = goal; _mHold = 0; }
        [self placeRestDrop];
        [self paintGlyphs];
        if (done) { [_dropLink invalidate]; _dropLink = nil; }
        return;
    }
    CGFloat want = _mHeld ? 1 : 0;
    _mHold += (want - _mHold) * (1 - exp(-dt / kDropGrow));
    BOOL moving = fabs(goal - _mx) > 0.5 || fabs(want - _mHold) > 0.01;
    if (!moving) { _mx = goal; _mHold = want; }
    [self placeRestDrop];
    [self paintGlyphs];
    if (!moving && !_mHeld) { [_dropLink invalidate]; _dropLink = nil; }
}

- (void)pressed:(UILongPressGestureRecognizer *)g {
    if (gM3Suspended || !CLDVisualWindowReady(self.window) || CLDBarDesign() != 1) return;
    CGPoint p = [g locationInView:self];
    CGRect b = self.bounds;
    _mTouchedAt = CACurrentMediaTime();
    switch (g.state) {
        case UIGestureRecognizerStateBegan:
            _mFrom = [self selectedItem];
            if (!_mFrom) return;
            _tActive = NO;
            _mHeld = YES; _mMoved = NO;
            _mDragX = _mDownX = p.x;
            [self kickDrop];
            {
                static CFTimeInterval said;
                if (_mTouchedAt - said > 60) { said = _mTouchedAt; CLDLog(@"lg drop: held on tab %ld", (long)_selected); }
            }
            break;
        case UIGestureRecognizerStateChanged:
            if (!_mHeld) return;
            if (fabs(p.x - _mDownX) > 8) _mMoved = YES;
            _mDragX = MAX(CGRectGetMinX(b), MIN(CGRectGetMaxX(b), p.x));
            [self kickDrop];
            break;
        case UIGestureRecognizerStateEnded: {
            if (!_mHeld) return;
            _mHeld = NO;
            CLDM3Item *over = [self itemAtX:_mDragX], *from = _mFrom;
            if (CLDTheme.shared.hub) {
                if (over && !over.plus && CGRectContainsPoint(CGRectInset(b, -8, -20), p)) [self tapped:over];
                [self kickDrop];
                break;
            }
            [self kickDrop];
            if (!_mMoved || !over || over == from) { if (from) [self tapped:from]; }
            else if (!over.plus) { _fromDrop = YES; [self tapped:over]; _fromDrop = NO; }
            break;
        }
        default:
            _mHeld = NO;
            [self kickDrop];
            break;
    }
}

- (CLDM3Item *)makeItem {
    CLDM3Item *it = [CLDM3Item new];
    it.pill = [UIView new];
    it.pill.userInteractionEnabled = NO;
    it.pill.layer.cornerCurve = kCACornerCurveContinuous;
    it.icon = [UIImageView new];
    it.icon.contentMode = UIViewContentModeScaleAspectFit;
    it.label = [UILabel new];
    it.label.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    it.label.adjustsFontSizeToFitWidth = YES;
    it.label.minimumScaleFactor = 0.75;
    it.badge = [UILabel new];
    it.badge.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    it.badge.textColor = UIColor.whiteColor;
    it.badge.textAlignment = NSTextAlignmentCenter;
    it.badge.clipsToBounds = YES;
    it.clipsToBounds = YES;
    for (UIView *v in @[it.pill, it.icon, it.label, it.badge]) [it addSubview:v];
    [it addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
    return it;
}

- (CLDM3Item *)plusItem {
    for (CLDM3Item *it in _items) if (it.plus) return it;
    return nil;
}

- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *v = [super hitTest:p withEvent:e];
    return v == self || v == _content ? nil : v;
}

- (void)tapped:(CLDM3Item *)it {
    UIView *src = it.source;
    if (!src) return;
    NSInteger idx = (NSInteger)[_items indexOfObject:it];
    if (!it.plus && idx != NSNotFound && idx == _selected) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        [it.layer removeAllAnimations];
        [UIView animateWithDuration:0.11 delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ it.transform = CGAffineTransformMakeScale(1.07, 1.07); }
                         completion:^(__unused BOOL f) {
            [UIView animateWithDuration:0.32 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0
                                options:UIViewAnimationOptionAllowUserInteraction animations:^{ it.transform = CGAffineTransformIdentity; } completion:nil];
        }];
        CLDTabTap(src);
        return;
    }
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (!it.plus && idx != NSNotFound && idx != _selected) {
        const NSTimeInterval wait = 0.8;
        CFTimeInterval deadline = CACurrentMediaTime() + wait;
        _pendingTabSource = src;
        _pendingTabDeadline = deadline;
        [self sync:YES];
        __weak CLDM3TabBar *weakBar = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            CLDM3TabBar *bar = weakBar;
            if (bar && bar->_pendingTabSource && bar->_pendingTabDeadline == deadline) [bar sync:YES];
        });
        if (_nativeLens.window && !_nativeLens.hidden && CLDBarTravelEnabled() && !CLDTheme.shared.reduceMotion) {
            // Commit the lens before asking TikTok to build the next tab.
            [self layoutIfNeeded];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 12 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                CLDM3TabBar *bar = weakBar;
                if (!bar.window || bar->_pendingTabDeadline != deadline || bar->_pendingTabSource != src || !src.window) return;
                CLDTabTap(src);
                [bar sync:YES];
            });
            return;
        }
    }
    NSInteger dsn = CLDBarDesign();
    if (dsn == 1) { if (it.plus) CLDPlusTap(src); else CLDTabTap(src);
        __weak typeof(self) wd = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [wd sync:YES]; });
        return; }
    CGFloat squeeze = dsn == 2 ? 0.95 : dsn == 1 ? 0.9 : 0.92;
    [UIView animateWithDuration:dsn == 2 ? 0.08 : 0.12 animations:^{ it.transform = CGAffineTransformMakeScale(squeeze, squeeze); }
                     completion:^(__unused BOOL f) {
        if (dsn == 2) {
            [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ it.transform = CGAffineTransformIdentity; } completion:nil];
            return;
        }
        [UIView animateWithDuration:dsn == 1 ? 0.45 : 0.3 delay:0 usingSpringWithDamping:dsn == 1 ? 0.5 : 0.55 initialSpringVelocity:0.6 options:0
                         animations:^{ it.transform = CGAffineTransformIdentity; } completion:nil];
    }];
    if (it.plus) CLDPlusTap(src); else CLDTabTap(src);
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [ws sync:YES]; });
}

- (void)matchItemsToButtons:(NSArray<UIView *> *)buttons {
    NSMutableArray<CLDM3Item *> *unused = [_items mutableCopy];
    NSMutableArray<CLDM3Item *> *ordered = [NSMutableArray arrayWithCapacity:buttons.count];
    for (UIView *button in buttons) {
        NSUInteger index = [unused indexOfObjectPassingTest:^BOOL(CLDM3Item *item, __unused NSUInteger i, __unused BOOL *stop) {
            return item.source == button;
        }];
        CLDM3Item *item;
        if (index == NSNotFound) {
            item = [self makeItem];
            [_content addSubview:item];
        } else {
            item = unused[index];
            [unused removeObjectAtIndex:index];
        }
        [ordered addObject:item];
    }
    for (CLDM3Item *item in unused) [item removeFromSuperview];
    _items = ordered;
}

- (void)sync:(BOOL)animated {
    UIView *bar = self.tabBar;
    if (gM3Suspended || !CLDVisualWindowReady(bar.window) || self.window != bar.window || self.superview != bar) return;
    NSArray<UIView *> *btns = CLDDisplayTabButtons(bar);
    if (!btns.count) return;
    UIView *previouslySelected = [self selectedItem].source;
    BOOL remapped = _items.count != btns.count;
    for (NSUInteger i = 0; i < btns.count && !remapped; i++) remapped = _items[i].source != btns[i];
    if (remapped) [self matchItemsToButtons:btns];

    NSInteger sel = [self selectionIn:btns];
    if (sel >= 0 && CLDTabRoleOfView(btns[(NSUInteger)sel]) == 6) sel = -1;
    if (_pendingTabSource) {
        NSUInteger pending = [btns indexOfObjectIdenticalTo:_pendingTabSource];
        if (pending == NSNotFound || sel == (NSInteger)pending || CACurrentMediaTime() >= _pendingTabDeadline)
            _pendingTabSource = nil;
        else sel = (NSInteger)pending;
    }
    if (sel < 0 && previouslySelected) {
        NSUInteger previous = [btns indexOfObjectIdenticalTo:previouslySelected];
        if (previous != NSNotFound) sel = (NSInteger)previous;
    }
    if (sel < 0) {
        for (NSUInteger i = 0; i < btns.count; i++) if (CLDTabRoleOfView(btns[i]) == 0) { sel = (NSInteger)i; break; }
        if (sel < 0) for (NSUInteger i = 0; i < btns.count; i++) if (CLDTabRoleOfView(btns[i]) != 6) { sel = (NSInteger)i; break; }
        if (sel < 0) return;
    }

    NSInteger old = _selected;
    _selected = sel;
    [self fill:btns];
    BOOL resized = !CGRectEqualToRect(_lastBounds, self.bounds);
    if (old < 0 || resized || remapped || (!animated && old != sel)) {
        _lastBounds = self.bounds;
        _lastSig = _sig;
        [self stopDrop];
        _mx = NAN;
        [UIView performWithoutAnimation:^{
            [self layoutItems];
            [self showSelection];
        }];
        return;
    }
    if (old != sel) {
        _lastSig = _sig;
        [self switchFrom:old];
    } else if (!_animating && ![_lastSig isEqualToString:_sig]) {
        _lastSig = _sig;
        [self layoutItems];
        [self showSelection];
    }
}

- (void)showSelection {
    for (NSUInteger i = 0; i < _items.count; i++) {
        CLDM3Item *it = _items[i];
        if (it.plus) continue;
        BOOL on = (NSInteger)i == _selected;
        BOOL glass = CLDBarDesign() == 1;
        it.pill.alpha = on && !glass ? 1 : 0;
        it.label.alpha = on || glass || CLDTheme.shared.hub ? 1 : 0;
    }
}

static NSInteger CLDRoleOfScreen(UIViewController *vc) {
    for (int d = 0; vc && d < 3; d++) {
        NSString *n = NSStringFromClass(vc.class);
        if ([n containsString:@"Profile"]) return 3;
        if ([n containsString:@"Inbox"] || [n containsString:@"Notification"] || [n containsString:@"Message"]) return 2;
        if ([n containsString:@"Friend"] || [n containsString:@"Following"]) return 1;
        if ([n containsString:@"Shop"] || [n containsString:@"Mall"] || [n containsString:@"ECM"]) return 4;
        if ([n containsString:@"Discover"] || [n containsString:@"Explore"]) return 5;
        if ([n containsString:@"Feed"] || [n containsString:@"Home"]) return 0;
        vc = [vc isKindOfClass:UINavigationController.class] ? ((UINavigationController *)vc).viewControllers.firstObject
                                                              : vc.childViewControllers.firstObject;
    }
    return -1;
}
static NSInteger CLDShownTab(UITabBarController *tbc, NSArray<UIView *> *btns) {
    if (!tbc) return -1;
    for (NSUInteger i = 0; i < btns.count; i++) {
        id vc = CLDKV(btns[i], @"viewController");
        if (vc && vc == tbc.selectedViewController) return (NSInteger)i;
    }
    NSInteger role = CLDRoleOfScreen(tbc.selectedViewController);
    if (role < 0) return -1;
    for (NSUInteger i = 0; i < btns.count; i++) if (CLDTabRoleOfView(btns[i]) == role) return (NSInteger)i;
    return -1;
}
- (NSInteger)selectionIn:(NSArray<UIView *> *)btns {
    NSInteger shown = CLDShownTab(CLDTabController(self.tabBar), btns);
    if (shown >= 0) return shown;
    for (NSUInteger i = 0; i < btns.count; i++)
        if ([btns[i] isKindOfClass:UIControl.class] && ((UIControl *)btns[i]).isSelected) return (NSInteger)i;
    return -1;
}

static UIImage *CLDSymbol(NSString *name, CGFloat size, UIImageSymbolWeight w) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    if (!cache) cache = [NSMutableDictionary dictionary];
    NSString *k = [NSString stringWithFormat:@"%@|%.0f|%ld", name, size, (long)w];
    UIImage *img = cache[k];
    if (!img) {
        img = [UIImage systemImageNamed:name withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:size weight:w]];
        if (img) cache[k] = img;
    }
    return img;
}

- (void)fill:(NSArray<UIView *> *)btns {
    NSInteger sel = _selected;
    NSInteger design = CLDBarDesign();
    [self buildStyle];
    CLDTheme *th = CLDTheme.shared;
    UIColor *iconC = CLDTone(0.06, 0.82), *labelC = CLDTone(0.05, 0.95), *selIconC = labelC, *pillC = CLDTone(0.22, 0.32);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (design == 1) {
        NSInteger selRole = sel >= 0 && sel < (NSInteger)btns.count ? CLDTabRoleOfView(btns[sel]) : 0;
        BOOL light = selRole != 0 && selRole != 1 && self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight;
        if (light != _glassLight || !_selPill.backgroundColor) {
            _glassLight = light;
            _glassBG.overrideUserInterfaceStyle = light ? UIUserInterfaceStyleLight : UIUserInterfaceStyleDark;
            if (_glassBG && !CLDTheme.hasNativeGlass)
                _glassBG.effect = [UIBlurEffect effectWithStyle:light ? UIBlurEffectStyleSystemUltraThinMaterialLight : UIBlurEffectStyleSystemUltraThinMaterialDark];
            [self applyMaterial];
            _selPill.backgroundColor = light ? [UIColor colorWithWhite:0 alpha:20.0 / 255] : [UIColor colorWithWhite:1 alpha:34.0 / 255];
        }
        self.backgroundColor = UIColor.clearColor;
        self.layer.borderWidth = 0;
        UIColor *ink = light ? [UIColor colorWithWhite:0.06 alpha:1] : UIColor.whiteColor;
        iconC = [ink colorWithAlphaComponent:0.86];
        labelC = iconC;
        {
            CGFloat ah = 0, as = 0, ab = 0, aa = 1;
            [CLDTheme.shared.accentBright getHue:&ah saturation:&as brightness:&ab alpha:&aa];
            selIconC = as < 0.08 ? ink : [UIColor colorWithHue:ah saturation:MIN(1, MAX(0.45, as)) brightness:light ? MIN(0.75, MAX(0.45, ab)) : MAX(0.78, ab) alpha:1];
        }
        {
            CGFloat ar = 0, ag = 0, ab2 = 0, aa2 = 1, ir = 0, ig = 0, ib = 0, ia = 1;
            [CLDTheme.shared.accentBright getRed:&ar green:&ag blue:&ab2 alpha:&aa2];
            [ink getRed:&ir green:&ig blue:&ib alpha:&ia];
            selIconC = [UIColor colorWithRed:ar + (ir - ar) * 0.4 green:ag + (ig - ag) * 0.4 blue:ab2 + (ib - ab2) * 0.4 alpha:1];
        }
        _quietC = iconC;
        _litC = selIconC;
        pillC = UIColor.clearColor;
    } else if (th.hub) {
        self.layer.borderWidth = 0.75;
        self.backgroundColor = [CLDTheme colorFromHex:0x191923 alpha:0.97];
        self.layer.borderColor = th.hairline.CGColor;
        iconC = labelC = [CLDTheme colorFromHex:0xACAABA];
        selIconC = th.accentBright;
        pillC = [th.accentBright colorWithAlphaComponent:.115];
    } else if (design == 2) {
        BOOL light = th.nothingLight;
        self.backgroundColor = light ? [UIColor colorWithWhite:0.98 alpha:0.97] : [UIColor colorWithWhite:0.02 alpha:0.94];
        self.layer.borderWidth = 1;
        self.layer.borderColor = th.hairline.CGColor;
        UIColor *ink = th.textPrimary;
        iconC = [ink colorWithAlphaComponent:0.55]; labelC = th.bg; selIconC = th.bg; pillC = ink;
    } else {
        self.layer.borderWidth = 1;
        self.backgroundColor = CLDAdaptiveTone(0.2, 0.92) ?: CLDTone(0.20, 0.17);
        self.layer.borderColor = (CLDAdaptiveTone(0.38, 1) ?: CLDTone(0.16, 0.30)).CGColor;
    }
    NSArray *outline = @[@"house", @"person.2", @"envelope", @"person", @"bag", @"magnifyingglass"];
    NSArray *filled = @[@"house.fill", @"person.2.fill", @"envelope.fill", @"person.fill", @"bag.fill", @"magnifyingglass"];
    NSArray<NSString *> *roles = CLDTabBarRoleIdentifiers();
    NSDictionary *labels = gTabLayout[@"labels"], *icons = gTabLayout[@"icons"];
    NSMutableString *sig = [NSMutableString stringWithFormat:@"%ld|%d|%.3f|%@|d%ld%d%d", (long)sel, gAvatar != nil, CLDAccentHue(), CLDAdaptiveColor(), (long)design, th.nothingLight, _glassLight];
    NSMutableArray<CLDM3Item *> *accessibleItems = [NSMutableArray arrayWithCapacity:_items.count];
    BOOL hub = th.hub;
    [sig appendFormat:@"|hub:%d", hub];
    for (NSUInteger i = 0; i < btns.count && i < _items.count; i++) {
        CLDM3Item *it = _items[i];
        UIView *b = btns[i];
        BOOL sameSource = it.source == b;
        it.source = b;
        NSString *title = CLDTabTitle(b);
        if (title.length || !sameSource) it.nativeTitle = title;
        else title = it.nativeTitle;
        NSInteger role = CLDTabRoleOfView(b);
        NSString *identifier = role >= 0 && role < (NSInteger)roles.count ? roles[role] : nil;
        NSString *label = identifier ? labels[identifier] : nil, *symbol = identifier ? icons[identifier] : nil;
        it.role = role;
        it.plus = role == 6;
        it.userInteractionEnabled = !it.plus;
        if (!it.plus) [accessibleItems addObject:it];
        it.avatar = !symbol && role == 3 && gAvatar;
        BOOL on = (NSInteger)i == sel && !it.plus;
        BOOL glyphSelected = on && design != 1;
        if (hub && !title.length && !it.plus) {
            switch (role) {
                case 0: title = CLDLocalized(@"Home", @"Главная", @"ホーム"); break;
                case 1: title = CLDLocalized(@"Friends", @"Друзья", @"友達"); break;
                case 2: title = CLDLocalized(@"Inbox", @"Входящие", @"受信トレイ"); break;
                case 3: title = CLDLocalized(@"Profile", @"Профиль", @"プロフィール"); break;
            }
        }
        it.label.text = label ?: (it.plus ? nil : title);
        if (!it.plus) it.pill.backgroundColor = pillC;
        if (design != 1) it.label.textColor = hub && on ? selIconC : labelC;
        UIFont *tf = hub ? [th bodyFontOfSize:11.5 weight:on ? UIFontWeightSemibold : UIFontWeightMedium] :
            design == 1 || it.plus ? [UIFont systemFontOfSize:10.5 weight:UIFontWeightMedium] : [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        if (![it.label.font isEqual:tf]) it.label.font = tf;
        it.label.textAlignment = hub || design == 1 || it.plus ? NSTextAlignmentCenter : NSTextAlignmentNatural;
        BOOL glyphShadow = NO;
        it.label.layer.shadowOpacity = glyphShadow ? 0.35 : 0;
        it.label.layer.shadowRadius = 3;
        it.label.layer.shadowOffset = CGSizeZero;
        it.icon.layer.shadowOpacity = glyphShadow ? 0.3 : 0;
        it.icon.layer.shadowRadius = 3;
        it.icon.layer.shadowOffset = CGSizeZero;
        CGFloat scr = UIScreen.mainScreen.scale;
        it.label.layer.rasterizationScale = scr; it.label.layer.shouldRasterize = glyphShadow;
        it.icon.layer.rasterizationScale = scr; it.icon.layer.shouldRasterize = glyphShadow && !it.avatar;
        it.accessibilityLabel = label ?: (title.length ? title : (it.plus ? CLDL(@"Создать") : nil));
        it.accessibilityTraits = UIAccessibilityTraitButton | (on ? UIAccessibilityTraitSelected : 0);
        UIImage *image = nil;
        if (it.plus) {
            image = (symbol ? CLDSymbol(symbol, 22, UIImageSymbolWeightSemibold) : nil) ?: CLDSymbol(@"plus", 22, UIImageSymbolWeightSemibold);
            it.icon.tintColor = design == 1 ? (_glassLight ? UIColor.whiteColor : UIColor.blackColor) : design == 2 ? th.bg : CLDTone(0.60, 0.16);
            it.pill.backgroundColor = design == 1 ? (_glassLight ? [UIColor colorWithWhite:0.08 alpha:0.92] : [UIColor colorWithWhite:1 alpha:0.94])
                                    : design == 2 ? th.textPrimary : CLDTone(0.12, 0.94);
            CALayer *edge = nil;
            for (CALayer *l in it.pill.layer.sublayers) if ([l.name isEqualToString:@"cld.plusEdge"]) edge = l;
            if (design == 1) {
                if (!edge) { edge = [CALayer layer]; edge.name = @"cld.plusEdge"; [it.pill.layer insertSublayer:edge atIndex:0]; }
                CGFloat r = 0, g = 0, bl = 0, a = 1, ik = _glassLight ? 0 : 1;
                [th.accentBright getRed:&r green:&g blue:&bl alpha:&a];
                edge.backgroundColor = [UIColor colorWithRed:r + (ik - r) * 0.4 green:g + (ik - g) * 0.4 blue:bl + (ik - bl) * 0.4 alpha:1].CGColor;
            } else [edge removeFromSuperlayer];
        } else if (it.avatar) {
            image = gAvatar;
        } else {
            UIImage *g = symbol ? CLDSymbol(symbol, 22, glyphSelected ? UIImageSymbolWeightSemibold : UIImageSymbolWeightRegular) : nil;
            if (!g && design != 2 && !hub) g = CLDTabGlyph(role, glyphSelected, 24);
            NSArray *symbols = glyphSelected && !hub ? filled : outline;
            NSString *fallback = role >= 0 && role < (NSInteger)symbols.count ? symbols[role] : @"circle";
            image = g ?: CLDSymbol(fallback, 22, UIImageSymbolWeightRegular);
            if (design != 1) it.icon.tintColor = on ? selIconC : iconC;
        }
        if (it.icon.image != image) it.icon.image = image;
        NSArray *ur = objc_getAssociatedObject(b, kUnreadKey);
        BOOL show = [ur.firstObject boolValue];
        NSInteger count = [ur.lastObject integerValue];
        if (count < 0 || count > 100000) count = 0;
        if (role == 2 && show && count == 0) count = CLDInboxUnreadCount();
        it.badge.hidden = !show;
        it.badge.text = count > 0 ? (count > 99 ? @"99+" : [NSString stringWithFormat:@"%ld", (long)count]) : nil;
        it.badge.backgroundColor = design == 2 ? th.nothingRed : design == 1 ? UIColor.systemRedColor : CLDTheme.shared.accentBright;
        it.badge.textColor = hub ? th.accentPillFg : UIColor.whiteColor;
        UIView *dot = [it.pill viewWithTag:4242];
        if (design == 2 && !it.plus) {
            if (!dot) { dot = [UIView new]; dot.tag = 4242; dot.userInteractionEnabled = NO; [it.pill addSubview:dot]; }
            dot.backgroundColor = th.nothingRed;
            dot.hidden = NO;
        } else dot.hidden = YES;
        [sig appendFormat:@"|%ld:%@:%@:%d:%ld", (long)role, it.label.text, symbol, show, (long)count];
    }
    if (![_content.accessibilityElements isEqualToArray:accessibleItems]) _content.accessibilityElements = accessibleItems;
    if (design == 1) [self paintGlyphs];
    _sig = sig;
    if (CLDNeedsAvatar(btns)) CLDLoadAvatar(^{ [self sync:NO]; });
}

- (void)switchFrom:(NSInteger)old {
    NSInteger sel = _selected;
    CLDM3Item *from = old >= 0 && old < (NSInteger)_items.count && !_items[old].plus ? _items[old] : nil;
    CLDM3Item *to = sel >= 0 && sel < (NSInteger)_items.count && !_items[sel].plus ? _items[sel] : nil;
    if (from == to) from = nil;
    if (CLDTheme.shared.hub) {
        [self layoutItems];
        [UIView animateWithDuration:CLDTheme.shared.reduceMotion ? 0 : .18 delay:0
                            options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ [self showSelection]; } completion:nil];
        return;
    }
    if (CLDBarDesign() == 1) {
        [self layoutItems];
        [self showSelection];
        if (!_mHeld && !_fromDrop) [self startTrip]; else [self kickDrop];
        [self checkWorth];
        return;
    }
    to.pill.alpha = 1;
    to.label.alpha = 0;
    _animating = YES;
    BOOL was = UIView.areAnimationsEnabled;
    CLDLog(@"m3 tabbar: switch %ld -> %ld (animations were %d)", (long)old, (long)sel, was);
    [UIView setAnimationsEnabled:YES];
    [CATransaction begin];
    [CATransaction setDisableActions:NO];
    [UIView animateWithDuration:0.42 delay:0 usingSpringWithDamping:0.82 initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ [self layoutItems]; }
                     completion:^(__unused BOOL f) { self->_animating = NO; [self setNeedsLayout]; }];
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ from.pill.alpha = 0; from.label.alpha = 0; } completion:nil];
    [UIView animateWithDuration:0.2 delay:0.06 options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ to.label.alpha = 1; } completion:nil];
    [CATransaction commit];
    [UIView setAnimationsEnabled:was];
}

- (void)finishItem:(CLDM3Item *)it {
    if (it.avatar) {
        CAShapeLayer *mask = it.avatarMask;
        if (!mask) { mask = [CAShapeLayer layer]; it.avatarMask = mask; }
        NSInteger shape = [CLDSettings.shared boolForKey:@"feature.avatarShape"] ? [CLDSettings.shared integerForKey:@"avatar.shape"] : 0;
        BOOL spin = shape != 0 && [CLDSettings.shared boolForKey:@"avatar.spin"] &&
                    !UIAccessibilityIsReduceMotionEnabled() && ![CLDSettings.shared boolForKey:@"cld.reduceMotion"];
        if (!mask.path || !CGRectEqualToRect(mask.frame, it.icon.bounds) || it.maskShape != shape || it.maskSpins != spin) {
            [CATransaction begin];
            [CATransaction setDisableActions:YES];
            mask.frame = it.icon.bounds;
            mask.path = (spin ? [CLDShapes spinPathForShape:shape inRect:mask.bounds] : [CLDShapes avatarPathForShape:shape inRect:mask.bounds]).CGPath;
            [CATransaction commit];
            it.maskShape = shape;
            it.maskSpins = spin;
        }
        double secs = [[CLDSettings.shared objectForKey:@"avatar.spinSpeed"] doubleValue];
        if (it.icon.layer.mask != mask) it.icon.layer.mask = mask;
        [CLDShapes spinLayer:mask seconds:secs >= 1 && secs <= 30 ? secs : 8 on:spin base:it.icon.layer];
        it.icon.contentMode = UIViewContentModeScaleAspectFill;
    } else {
        if (it.avatarMask && it.icon.layer.mask == it.avatarMask) it.icon.layer.mask = nil;
        it.avatarMask = nil;
        it.icon.contentMode = UIViewContentModeScaleAspectFit;
    }
    CGFloat bw = MAX(16, [it.badge sizeThatFits:CGSizeMake(60, 16)].width + 8);
    if (!it.badge.text) bw = 9;
    it.badge.frame = CGRectMake(CGRectGetMaxX(it.icon.frame) - bw / 2.0 - 2, CGRectGetMinY(it.icon.frame) - 4, bw, it.badge.text ? 16 : 9);
    it.badge.layer.cornerRadius = it.badge.bounds.size.height / 2.0;
}

- (void)layoutGlassItems {
    [UIView performWithoutAnimation:^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        [self layoutGlassItemsNow];
        [CATransaction commit];
    }];
}
- (void)layoutGlassItemsNow {
    CGRect b = self.bounds;
    BOOL hub = CLDTheme.shared.hub;
    self.layer.cornerRadius = hub ? MIN(25, b.size.height/2) : b.size.height / 2.0;
    NSInteger plusMode = CLDPlusMode();
    NSUInteger n = 0;
    for (CLDM3Item *it in _items) if (!it.plus || plusMode == 0) n++;
    if (!n) return;
    CGFloat pad = 4, h = b.size.height, slot = (b.size.width - pad * 2) / n;
    CGFloat iconS = 24, gap = 2, labelH = 13, top = floor((h - (iconS + gap + labelH)) / 2.0);
    if (hub) {
        iconS = MIN(22, MAX(15, h-26));
        labelH = 15;
        gap = h >= 53 ? 4 : 1;
        top = floor((h - (iconS + gap + labelH)) / 2);
    }
    CGFloat x = pad;
    for (CLDM3Item *it in _items) {
        it.icon.transform = CGAffineTransformIdentity;
        it.label.transform = CGAffineTransformIdentity;
        BOOL gone = it.plus && plusMode != 0;
        it.hidden = gone;
        if (gone) { it.bounds = CGRectMake(0, 0, 0, h); it.center = CGPointMake(x, h / 2); continue; }
        it.bounds = CGRectMake(0, 0, slot, h);
        it.center = CGPointMake(x + slot / 2, h / 2);
        if (it.plus) {
            CGFloat pw = MIN(slot - 12, 40), ph = MIN(30, h - 18);
            BOOL caption = it.label.text.length != 0;
            CGFloat cy = caption ? top + iconS / 2 : h / 2;
            if (caption) ph = MIN(ph, iconS + 2);
            it.pill.frame = CGRectMake((slot - pw) / 2.0, cy - ph / 2.0, pw, ph);
            it.pill.layer.cornerRadius = 11;
            it.pill.clipsToBounds = NO;
            for (CALayer *l in it.pill.layer.sublayers) if ([l.name isEqualToString:@"cld.plusEdge"]) {
                l.frame = CGRectInset(it.pill.bounds, -4, 0);
                l.cornerRadius = 11;
                l.zPosition = -1;
            }
            it.pill.alpha = 1;
            it.icon.frame = CGRectMake((slot - 20) / 2.0, cy - 10, 20, 20);
            it.label.frame = caption ? CGRectMake(2, top + iconS + gap, slot - 4, labelH) : CGRectZero;
            it.label.alpha = caption ? 1 : 0;
        } else {
            if (hub) {
                it.pill.frame = CGRectInset(it.bounds, 1, 5);
                it.pill.layer.cornerRadius = MIN(19, it.pill.bounds.size.height/2);
                it.label.alpha = 1;
            } else it.pill.alpha = 0;
            CGFloat s = it.avatar && !hub ? 26 : iconS;
            it.icon.frame = CGRectMake((slot - s) / 2.0, top - (s - iconS) / 2.0, s, s);
            it.label.frame = CGRectMake(2, top + iconS + gap, slot - 4, labelH);
        }
        [self finishItem:it];
        x += slot;
    }
    [self styleLayout];
    CLDM3Item *plus = [self plusItem];
    UIView *src = plus.source;
    if (src && self.tabBar && objc_getAssociatedObject(src, kGhostKey)) CLDMoveGhost(src, [self plusTargetInBar]);
}

- (void)layoutItems {
    if (CLDTheme.shared.hub || CLDBarDesign() == 1) { [self layoutGlassItems]; return; }
    CGRect b = self.bounds;
    self.layer.cornerRadius = b.size.height / 2.0;
    NSUInteger n = _items.count;
    if (!n) return;
    CGFloat pad = b.size.height >= 56 ? 7 : 4, h = b.size.height - pad * 2, plusW = 54, iconS = 26;
    CGFloat selW = 0;
    NSUInteger plain = 0;
    for (NSUInteger i = 0; i < n; i++) {
        CLDM3Item *it = _items[i];
        if (it.plus) continue;
        if ((NSInteger)i == _selected) {
            CGFloat lw = it.label.text.length ? ceil([it.label sizeThatFits:CGSizeMake(200, 30)].width) : 0;
            selW = 18 + iconS + (lw ? 10 + lw : 0) + 22;
        } else plain++;
    }
    BOOL hasPlus = NO;
    NSInteger plusMode = CLDPlusMode();
    for (CLDM3Item *it in _items) hasPlus |= it.plus;
    if (plusMode != 0) hasPlus = NO;
    CGFloat avail = b.size.width - pad * 2 - (hasPlus ? plusW : 0);
    CGFloat restW = plain ? (avail - selW) / plain : 0;
    CGFloat minRestW = plain ? MIN(40, MAX(26, (avail - iconS - 30) / plain)) : 0;
    if (restW < minRestW) {
        restW = minRestW;
        selW = MAX(iconS + 30, avail - restW * plain);
    }
    CGFloat x = pad;
    for (NSUInteger i = 0; i < n; i++) {
        CLDM3Item *it = _items[i];
        BOOL on = (NSInteger)i == _selected && !it.plus;
        CGFloat w = it.plus ? (plusMode == 0 ? plusW : 0) : on ? selW : restW;
        it.hidden = it.plus && plusMode != 0;
        it.frame = CGRectMake(x, pad, w, h);
        CGRect ib = it.bounds;
        if (it.plus) {
            CGFloat ph = MIN(h - 2, 46);
            BOOL caption = it.label.text.length != 0;
            CGFloat glyph = caption ? MIN(20, MAX(12, ib.size.height - 18)) : iconS;
            CGFloat cy = caption ? MAX(glyph / 2, (ib.size.height - 12) / 2) : ib.size.height / 2.0;
            if (caption) ph = MIN(ph, cy * 2);
            it.pill.frame = CGRectMake(2, cy - ph / 2.0, ib.size.width - 4, ph);
            it.pill.layer.cornerRadius = 14;
            it.pill.alpha = 1;
            it.icon.frame = CGRectMake((ib.size.width - glyph) / 2.0, cy - glyph / 2.0, glyph, glyph);
            it.label.frame = caption ? CGRectMake(1, ib.size.height - 12, MAX(0, ib.size.width - 2), 12) : CGRectZero;
            it.label.alpha = caption ? 1 : 0;
        } else {
            it.pill.frame = ib;
            NSInteger dsn = CLDBarDesign();
            it.pill.layer.cornerRadius = dsn == 2 ? MIN(14, ib.size.height / 2.0) : ib.size.height / 2.0;
            UIView *dot = [it.pill viewWithTag:4242];
            if (dot) dot.frame = CGRectMake(ib.size.width - 12, 6, 5, 5), dot.layer.cornerRadius = 2.5;
            CGFloat s = it.avatar ? 30 : iconS;
            CGFloat ix = on ? 18 : (ib.size.width - s) / 2.0;
            it.icon.frame = CGRectMake(ix, (ib.size.height - s) / 2.0, s, s);
            CGFloat lw = ceil([it.label sizeThatFits:CGSizeMake(200, 30)].width);
            if (on) lw = MIN(lw, MAX(0, ib.size.width - (ix + s + 10) - 18));
            it.label.frame = CGRectMake(ix + s + 10, 0, lw, ib.size.height);
        }
        [self finishItem:it];
        x += w;
    }
    [self styleLayout];
    CLDM3Item *plus = [self plusItem];
    UIView *src = plus.source;
    if (src && self.tabBar && objc_getAssociatedObject(src, kGhostKey))
        CLDMoveGhost(src, [self plusTargetInBar]);
}

- (CGRect)plusTargetInBar {
    CLDM3Item *plus = [self plusItem];
    UIView *bar = self.tabBar;
    NSInteger mode = CLDPlusMode();
    gPlusTopRect = CGRectZero;
    if (!plus || !bar) { self.topPlus.hidden = YES; return CGRectZero; }
    if (mode == 0) { self.topPlus.hidden = YES; return [self convertRect:plus.frame toView:bar]; }
    CLDM3Item *sel = _selected >= 0 && _selected < (NSInteger)_items.count ? _items[_selected] : nil;
    BOOL home = sel && sel.role == 0;
    if (mode == 1 || !home || !bar.window) { self.topPlus.hidden = YES; return CGRectZero; }
    UIWindow *w = bar.window;
    CGFloat side = 40, top = w.safeAreaInsets.top + 52;
    CGRect wr = CGRectMake(mode == 2 ? 14 : w.bounds.size.width - 14 - side, top, side, side);
    CGRect r = [bar convertRect:wr fromView:nil];
    gPlusTopRect = r;
    if (!self.topPlus) {
        UIControl *c = [UIControl new];
        c.userInteractionEnabled = NO;
        c.layer.cornerRadius = side / 2;
        c.layer.borderWidth = 1;
        UIImageView *iv = [[UIImageView alloc] initWithImage:CLDSymbol(@"plus", 20, UIImageSymbolWeightBold)];
        iv.tag = 7;
        [c addSubview:iv];
        c.layer.shadowColor = UIColor.blackColor.CGColor;
        c.layer.shadowOpacity = 0.3;
        c.layer.shadowRadius = 6;
        c.layer.shadowOffset = CGSizeMake(0, 2);
        self.topPlus = c;
    }
    UIControl *c = self.topPlus;
    if (c.superview != bar) [bar addSubview:c];
    c.hidden = NO;
    c.frame = r;
    c.backgroundColor = CLDTone(0.30, 0.30);
    c.layer.borderColor = CLDTone(0.20, 0.45).CGColor;
    UIImageView *iv = (UIImageView *)[c viewWithTag:7];
    iv.image = plus.icon.image;
    iv.tintColor = CLDTone(0.06, 0.95);
    iv.frame = CGRectMake((side - 22) / 2, (side - 22) / 2, 22, 22);
    return r;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!CGRectEqualToRect(_content.frame, self.bounds)) _content.frame = self.bounds;
    if (_animating) return;
    [self layoutItems];
    CGRect b = self.bounds;
    if (!CGRectEqualToRect(b, _lastShadowBounds) || fabs(self.layer.cornerRadius - _lastShadowRadius) > 0.01) {
        _lastShadowBounds = b;
        _lastShadowRadius = self.layer.cornerRadius;
        self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:b cornerRadius:self.layer.cornerRadius].CGPath;
    }
}
@end

#pragma mark - tab bar: TikTok's "💬1 ❤3" bubble over Inbox

static __weak CLDM3TabBar *gCapsule;
static __weak UIView *gPendingTabBar;
static BOOL gBarSeeThrough = NO;
static void CLDRelayoutLifted(void);
static BOOL gBubbleMoving;

static UIView *CLDCapsuleInbox(void) {
    CLDM3TabBar *cap = gCapsule;
    if (!cap.window || cap.hidden || cap.alpha < 0.01) return nil;
    for (UIView *it in cap.subviews)
        if ([it isKindOfClass:CLDM3Item.class] && ((CLDM3Item *)it).role == 2) return it;
    return nil;
}

static void CLDBubbleFollowInbox(UIView *bubble) {
    UIView *sup = bubble.superview, *inbox = CLDCapsuleInbox();
    UIView *tri = CLDKV(bubble, @"bubbleSmallTriangleView");
    if (gBubbleMoving || !sup || !inbox || ![tri isKindOfClass:UIView.class] || ![tri isDescendantOfView:bubble]) return;
    CGFloat w = bubble.bounds.size.width;
    if (w < 8) return;
    CGPoint t = [tri.superview convertPoint:tri.center toView:bubble];
    CGPoint pos = bubble.layer.position, anc = bubble.layer.anchorPoint;
    CGFloat left = pos.x - anc.x * w;
    CGFloat haveX = left + t.x;
    CGFloat wantX = [inbox convertPoint:CGPointMake(CGRectGetMidX(inbox.bounds), 0) toView:sup].x;
    CGFloat dx = wantX - haveX;
    if (fabs(dx) < 0.5) return;
    CGFloat newLeft = MIN(MAX(left + dx, 8), MAX(8, sup.bounds.size.width - 8 - w));
    CGFloat rest = left + dx - newLeft;
    gBubbleMoving = YES;
    bubble.center = CGPointMake(bubble.center.x + (newLeft - left), bubble.center.y);
    if (fabs(rest) >= 0.5) {
        CGFloat r = MIN(18, w / 2);
        CGPoint c = tri.center;
        c.x = MIN(MAX(c.x + rest, r), tri.superview.bounds.size.width - r);
        tri.center = c;
    }
    gBubbleMoving = NO;
}

static void CLDBubbleFollowSoon(UIView *bubble) {
    @try { CLDBubbleFollowInbox(bubble); } @catch (__unused NSException *e) {}
    __weak UIView *wb = bubble;
    dispatch_async(dispatch_get_main_queue(), ^{ @try { if (wb) CLDBubbleFollowInbox(wb); } @catch (__unused NSException *e) {} });
}

static void CLDScheduleSync(UIView *bar) {
    CLDM3TabBar *cap = objc_getAssociatedObject(bar, kBarKey);
    if (!cap || gM3Suspended || !CLDVisualWindowReady(bar.window)) return;
    static const void *kPending = &kPending;
    NSNumber *generation = @(gM3ResumeWork.generation);
    if ([objc_getAssociatedObject(cap, kPending) isEqual:generation]) return;
    objc_setAssociatedObject(cap, kPending, generation, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak CLDM3TabBar *w = cap;
    dispatch_async(dispatch_get_main_queue(), ^{
        CLDM3TabBar *c = w;
        if (!c || ![objc_getAssociatedObject(c, kPending) isEqual:generation]) return;
        objc_setAssociatedObject(c, kPending, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (generation.unsignedLongLongValue != gM3ResumeWork.generation) return;
        [c sync:YES];
    });
}

static UIView *CLDBarOf(UIView *v) {
    static Class barCls;
    if (!barCls) barCls = NSClassFromString(@"TTKTabBar");
    for (int i = 0; v && i < 6; i++, v = v.superview) if (barCls && [v isKindOfClass:barCls]) return v;
    return nil;
}

static BOOL CLDHoldsTabButton(UIView *v) {
    for (UIView *s in v.subviews) {
        NSString *n = NSStringFromClass(s.class);
        if ([n containsString:@"TabBarButton"] || [n containsString:@"PlusButton"] || CLDHoldsTabButton(s)) return YES;
    }
    return NO;
}

static void CLDQuietStockCapsule(UIView *bar, UIView *cap) {
    NSMutableArray<UIView *> *level = [bar.subviews mutableCopy];
    for (int d = 0; d < 7 && level.count; d++) {
        NSMutableArray<UIView *> *next = [NSMutableArray array];
        for (UIView *v in level) {
            if (v == cap) continue;
            NSString *n = NSStringFromClass(v.class);
            if ([n containsString:@"TabBarButton"] || [n containsString:@"PlusButton"]) continue;
            if ([n containsString:@"TabBarBackgroundView"] || [n containsString:@"TabBarBlurView"]) continue;
            if ([v isKindOfClass:UIVisualEffectView.class]) {
                UIVisualEffectView *fx = (UIVisualEffectView *)v;
                if (fx.effect) fx.effect = nil;
                fx.backgroundColor = UIColor.clearColor;
                fx.layer.borderWidth = 0;
                fx.layer.shadowOpacity = 0;
                [next addObject:fx.contentView];
                continue;
            }
            if (CLDHoldsTabButton(v)) {
                v.backgroundColor = UIColor.clearColor;
                v.layer.borderWidth = 0;
                v.layer.shadowOpacity = 0;
                [next addObjectsFromArray:v.subviews];
            } else if (!v.hidden && CGRectGetHeight(v.bounds) > 20) {
                v.hidden = YES;
            }
        }
        level = next;
    }
}

static const void *kBareKey = &kBareKey;
static void CLDBareBar(UIView *bar, BOOL bare) {
    NSMutableArray<UIView *> *views = [NSMutableArray array];
    for (NSString *k in @[@"backgroundView", @"blurView"]) {
        id v = CLDKV(bar, k);
        if ([v isKindOfClass:UIView.class] && ![views containsObject:v]) [views addObject:v];
    }
    for (UIView *v in bar.subviews) {
        NSString *n = NSStringFromClass(v.class);
        if (([n containsString:@"BackgroundView"] || [n containsString:@"BlurView"] || [n isEqualToString:@"_UIBarBackground"]) && ![views containsObject:v])
            [views addObject:v];
    }
    for (UIView *v in views) {
        CALayer *mine = objc_getAssociatedObject(v, kBareKey);
        if (bare && (!mine || v.layer.mask != mine)) {
            mine = [CALayer layer];
            v.layer.mask = mine;
            objc_setAssociatedObject(v, kBareKey, mine, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (!bare && mine) {
            if (v.layer.mask == mine) v.layer.mask = nil;
            objc_setAssociatedObject(v, kBareKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    CALayer *own = objc_getAssociatedObject(bar, kBareKey);
    if (bare) {
        if (!own) objc_setAssociatedObject(bar, kBareKey, bar.backgroundColor ?: (id)NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (bar.backgroundColor && ![bar.backgroundColor isEqual:UIColor.clearColor]) bar.backgroundColor = UIColor.clearColor;
    } else if (own) {
        id saved = (id)own;
        bar.backgroundColor = saved == NSNull.null ? nil : saved;
        objc_setAssociatedObject(bar, kBareKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

%group M3TabBar
%hook TTKTabBar
- (void)setBackgroundColor:(UIColor *)c {
    UIView *bar = (UIView *)self;
    if ((CLDBarDesign() == 1 || CLDTheme.shared.hub) && objc_getAssociatedObject(bar, kBarKey) && objc_getAssociatedObject(bar, kBareKey)) {
        if (c && ![c isEqual:UIColor.clearColor]) objc_setAssociatedObject(bar, kBareKey, c, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        %orig(UIColor.clearColor);
        return;
    }
    %orig;
}
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {
    BOOL inside = %orig;
    if (inside) return YES;
    return !CGRectIsEmpty(gPlusTopRect) && CGRectContainsPoint(gPlusTopRect, p);
}
- (void)layoutSubviews {
    %orig;
    @try {
        UIView *bar = (UIView *)self;
        if (gM3Suspended || !CLDVisualWindowReady(bar.window)) {
            if (bar.window && !bar.hidden) gPendingTabBar = bar;
            return;
        }
        if (gPendingTabBar == bar) gPendingTabBar = nil;
        CLDM3TabBar *cap = objc_getAssociatedObject(bar, kBarKey);
        if (!cap) {
            cap = [[CLDM3TabBar alloc] initWithFrame:CGRectZero];
            cap.tabBar = bar;
            objc_setAssociatedObject(bar, kBarKey, cap, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            CLDLog(@"m3 tabbar: capsule added (%lu tabs)", (unsigned long)CLDTabButtons(bar).count);
        }
        if (bar.window) gCapsule = cap;
        if (cap.superview != bar) [bar addSubview:cap];
        [bar bringSubviewToFront:cap];
        UIView *sep = CLDKV(bar, @"separatorLine");
        if ([sep isKindOfClass:UIView.class]) sep.hidden = YES;
        CGRect bb = bar.bounds;
        BOOL indicator = bar.safeAreaInsets.bottom > 0;
        CGFloat capH = indicator ? 54 : MIN(54, bb.size.height - 6);
        BOOL glassBar = CLDBarDesign() == 1;
        if (glassBar) capH = indicator ? 58 : MIN(58, bb.size.height - 6);
        BOOL hub = CLDTheme.shared.hub;
        if (hub) capH = MAX(0, MIN(65, bb.size.height - (indicator ? 18 : 4)));
        BOOL seeThrough = NO;
        for (UIView *v in bar.subviews) {
            if (![NSStringFromClass(v.class) containsString:@"BackgroundView"]) continue;
            seeThrough = v.hidden || v.alpha < 0.1;
            break;
        }
        if (gBarSeeThrough != seeThrough) { gBarSeeThrough = seeThrough; CLDRelayoutLifted(); }
        CGFloat capSide = hub ? 15 : glassBar ? 18 : 12;
        CGRect capF = CGRectMake(capSide, indicator ? (hub ? 0 : glassBar ? 3 : 5) : (bb.size.height - capH) / 2.0, bb.size.width - capSide * 2, capH);
        if (!CGRectEqualToRect(cap.frame, capF)) [UIView performWithoutAnimation:^{ cap.frame = capF; }];
        CLDQuietStockCapsule(bar, cap);
        CLDBareBar(bar, hub || glassBar);
        [cap sync:NO];
        CLDM3Item *plus = [cap plusItem];
        for (UIView *b in CLDTabButtons(bar)) {
            if (plus && b == plus.source) {
                objc_setAssociatedObject(b, kGhostKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                b.alpha = 1;
                b.backgroundColor = UIColor.clearColor;
                for (UIView *sv in b.subviews) sv.alpha = 0;
                b.transform = CGAffineTransformIdentity;
                CLDMoveGhost(b, [cap plusTargetInBar]);
                gPlusButton = CGRectIsEmpty(gPlusTopRect) ? nil : b;
                if (cap.topPlus.superview == bar && !cap.topPlus.hidden) [bar bringSubviewToFront:cap.topPlus];
                [bar bringSubviewToFront:b];
            } else {
                b.alpha = 0;
            }
        }
    } @catch (__unused NSException *e) {}
}
%end

static BOOL CLDViewOnScreen(UIView *v, UIWindow *w) {
    for (UIView *x = v; x; x = x.superview) {
        if (x.hidden || x.alpha < 0.01) return NO;
        if (x == (UIView *)w) return CGRectIntersectsRect([v convertRect:v.bounds toView:nil], w.bounds);
    }
    return NO;
}
static BOOL CLDHitIsControl(UIView *v, UIView *plus) {
    int n = 0;
    for (UIView *x = v; x && n < 5; x = x.superview, n++) {
        if (x == plus) return NO;
        if ([x isKindOfClass:UIControl.class] && x.userInteractionEnabled) return YES;
        if ([x isKindOfClass:UIScrollView.class] || [x isKindOfClass:UIWindow.class]) return NO;
    }
    return NO;
}
%hook UIWindow
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *b = gPlusButton;
    if (b && b.window == (UIWindow *)self && !CGRectIsEmpty(gPlusTopRect) && b.superview) {
        CGRect r = [b.superview convertRect:gPlusTopRect toView:nil];
        UIViewController *root = ((UIWindow *)self).rootViewController;
        if (CGRectContainsPoint(r, p) && !root.presentedViewController && CLDViewOnScreen(b.superview, (UIWindow *)self)) {
            UIView *o = %orig;
            return CLDHitIsControl(o, b) ? o : b;
        }
    }
    return %orig;
}
%end

static void CLDResyncSoon(id tbc) {
    UIView *bar = [tbc respondsToSelector:@selector(tabBar)] ? [tbc tabBar] : nil;
    if (gM3Suspended || !CLDVisualWindowReady(bar.window)) return;
    CLDM3TabBar *cap = objc_getAssociatedObject(bar, kBarKey);
    if (!cap) return;
    CLDScheduleSync(bar);
    uint64_t generation = gM3ResumeWork.generation;
    __weak CLDM3TabBar *original = cap;
    __weak UIWindow *originalWindow = bar.window;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CLDM3TabBar *target = original;
        if (!target || target.window != originalWindow || generation != gM3ResumeWork.generation) return;
        @try { [target sync:YES]; } @catch (__unused NSException *e) {}
    });
}
%hook TTKTabBarController
- (void)setSelectedIndex:(NSUInteger)index { %orig; CLDResyncSoon(self); }
- (void)setSelectedButtonType:(NSInteger)type { %orig; CLDResyncSoon(self); }
- (void)updateSelectedButtonType:(NSInteger)type { %orig; CLDResyncSoon(self); }
- (void)updateTabStatusWithSelectedTab:(void *)tab allowsRepeatSelect:(BOOL)repeat { %orig; CLDResyncSoon(self); }
%end

%hook AWETabBarPlusButton
- (void)layoutSubviews {
    %orig;
    if (objc_getAssociatedObject(self, kGhostKey)) for (UIView *sv in ((UIView *)self).subviews) sv.alpha = 0;
}
%end

%hook TTKTabBarButton
- (void)layoutSubviews {
    %orig;
    if (objc_getAssociatedObject(self, kGhostKey)) for (UIView *sv in ((UIView *)self).subviews) sv.alpha = 0;
}
- (void)setShowsUnreadDot:(BOOL)show withCount:(NSInteger)count {
    %orig;
    objc_setAssociatedObject(self, kUnreadKey, @[@(show), @(count)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDScheduleSync(CLDBarOf((UIView *)self));
}
- (void)setShowsUnreadDot:(BOOL)show withCount:(NSInteger)count maxShowCount:(NSInteger)max {
    %orig;
    objc_setAssociatedObject(self, kUnreadKey, @[@(show), @(count)], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDScheduleSync(CLDBarOf((UIView *)self));
}
- (void)setStatus:(NSInteger)status {
    %orig;
    CLDScheduleSync(CLDBarOf((UIView *)self));
}
%end

%hook AWETabbarMessageBubbleView
- (void)didMoveToSuperview {
    %orig;
    CLDBubbleFollowSoon((UIView *)self);
}
- (void)setFrame:(CGRect)f {
    %orig;
    if (!gBubbleMoving) CLDBubbleFollowSoon((UIView *)self);
}
- (void)setCenter:(CGPoint)c {
    %orig;
    if (!gBubbleMoving) CLDBubbleFollowSoon((UIView *)self);
}
- (void)layoutSubviews {
    %orig;
    CLDBubbleFollowSoon((UIView *)self);
}
%end

%hook UITabBarController
- (void)setSelectedViewController:(UIViewController *)vc {
    %orig;
    @try { CLDScheduleSync(self.tabBar); } @catch (__unused NSException *e) {}
}
- (void)setSelectedIndex:(NSUInteger)i {
    %orig;
    @try { CLDScheduleSync(self.tabBar); } @catch (__unused NSException *e) {}
}
%end
%end

#pragma mark - profile counters plate

static const void *kPlateKey = &kPlateKey;

static NSSet<NSString *> *CLDCounterWords(void) {
    static NSSet *set;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        set = [NSSet setWithArray:@[@"подписки", @"подписчиков", @"подписчика", @"подписчик", @"лайки", @"лайк", @"лайков", @"лайка",
                                   @"following", @"followers", @"follower", @"likes", @"like"]];
    });
    return set;
}

static void CLDFindCounters(UIView *v, CGFloat maxY, int depth, NSMutableArray<UIView *> *out) {
    if (depth < 0 || v.hidden || v.alpha < 0.01) return;
    if ([v isKindOfClass:UILabel.class]) {
        NSString *t = [((UILabel *)v).text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString;
        if (t && [CLDCounterWords() containsObject:t] && CGRectGetMinY([v convertRect:v.bounds toView:nil]) < maxY) [out addObject:v];
        return;
    }
    for (UIView *s in v.subviews) CLDFindCounters(s, maxY, depth - 1, out);
}

static UIView *CLDCommonAncestor(NSArray<UIView *> *views) {
    for (UIView *a = views.firstObject.superview; a; a = a.superview) {
        BOOL all = YES;
        for (UIView *v in views) if (![v isDescendantOfView:a]) { all = NO; break; }
        if (all) return a;
    }
    return nil;
}

static const void *kPlateShrunkKey = &kPlateShrunkKey;
static void CLDProfilePlate(UIViewController *vc) {
    if (!vc.isViewLoaded || !vc.view.window) return;
    UIView *plate = objc_getAssociatedObject(vc, kPlateKey);
    NSHashTable *shrunk = objc_getAssociatedObject(vc, kPlateShrunkKey);
    for (UIView *b in shrunk.allObjects) b.transform = CGAffineTransformIdentity;
    [shrunk removeAllObjects];
    if (!gProfile || YES) { plate.hidden = YES; return; }
    NSMutableArray<UIView *> *labels = [NSMutableArray array];
    CLDFindCounters(vc.view, UIScreen.mainScreen.bounds.size.height * 0.6, 30, labels);
    [labels filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(UIView *l, __unused id b) {
        for (UIView *v = l.superview; v && v != vc.view; v = v.superview) if ([v isKindOfClass:UIControl.class]) return NO;
        return YES;
    }]];
    if (labels.count > 3) {
        UIView *top = nil;
        for (UIView *l in labels)
            if (!top || CGRectGetMinY([l convertRect:l.bounds toView:nil]) < CGRectGetMinY([top convertRect:top.bounds toView:nil])) top = l;
        CGFloat y = CGRectGetMidY([top convertRect:top.bounds toView:nil]);
        [labels filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(UIView *l, __unused id b) {
            return fabs(CGRectGetMidY([l convertRect:l.bounds toView:nil]) - y) <= 6;
        }]];
    }
    if (labels.count < 3) { plate.hidden = YES; return; }
    UIView *host = CLDCommonAncestor(labels);
    if (!host) { plate.hidden = YES; return; }
    CGRect u = CGRectNull;
    for (UIView *l in labels) {
        CGRect f = [l convertRect:l.bounds toView:host];
        CGRect num = CGRectNull;
        for (UIView *scope = l.superview; scope && scope != host.superview && CGRectIsNull(num); scope = scope.superview) {
            for (UIView *v in scope.subviews) {
                if (v == l || v.hidden || ![v isKindOfClass:UILabel.class]) continue;
                NSString *t = ((UILabel *)v).text;
                if ([t rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet].location == NSNotFound) continue;
                CGRect g = [v convertRect:v.bounds toView:host];
                if (CGRectGetMaxY(g) <= CGRectGetMinY(f) + 2 && CGRectGetMinY(f) - CGRectGetMaxY(g) < f.size.height * 1.5
                    && CGRectGetMaxX(g) > CGRectGetMinX(f) && CGRectGetMinX(g) < CGRectGetMaxX(f)) num = CGRectUnion(num, g);
            }
            if (scope == host) break;
        }
        u = CGRectUnion(u, CGRectIsNull(num) ? CGRectMake(f.origin.x, f.origin.y - f.size.height * 1.2, f.size.width, f.size.height * 2.2)
                                             : CGRectUnion(f, num));
    }
    if (CGRectIsNull(u) || u.size.width < 60) { plate.hidden = YES; return; }
    BOOL fresh = !plate;
    if (!plate) {
        plate = [UIView new];
        plate.userInteractionEnabled = NO;
        plate.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(vc, kPlateKey, plate, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    NSUInteger below = host.subviews.count;
    for (UIView *l in labels) {
        UIView *branch = l;
        while (branch.superview && branch.superview != host) branch = branch.superview;
        NSUInteger i = [host.subviews indexOfObject:branch];
        if (i != NSNotFound) below = MIN(below, i);
    }
    if (plate.superview != host || [host.subviews indexOfObject:plate] > below) {
        [plate removeFromSuperview];
        [host insertSubview:plate atIndex:MIN(below, host.subviews.count)];
    }
    CGRect f = CGRectInset(u, -14, -8);
    CGRect room = CGRectInfinite;
    for (UIView *a = host; a && a != vc.view.superview; a = a.superview) {
        if (!(a.clipsToBounds || a.layer.masksToBounds)) continue;
        CGRect clip = CGRectInset([a convertRect:a.bounds toView:host], 2, 0);
        room = CGRectIntersection(room, clip);
    }
    BOOL besideAvatar = NO;
    {
        UIView *av = nil;
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:vc.view];
        for (int n = 0; q.count && n < 600 && !av; n++) {
            UIView *v = q.firstObject; [q removeObjectAtIndex:0];
            if (v.hidden || v.alpha < 0.05) continue;
            NSString *cn = NSStringFromClass(v.class);
            if ([cn containsString:@"ProfileAvatarContainerView"] || [cn containsString:@"ProfileAvatarSectionView"]) { av = v; break; }
            [q addObjectsFromArray:v.subviews];
        }
        if (av) {
            CGRect ar = [av convertRect:av.bounds toView:host];
            BOOL level = CGRectGetMinY(ar) < CGRectGetMaxY(f) && CGRectGetMaxY(ar) > CGRectGetMinY(f);
            if (level && CGRectGetMinX(ar) > CGRectGetMidX(f) && CGRectGetMinX(ar) - 8 < CGRectGetMaxX(f)) {
                CGFloat left = CGRectIsInfinite(room) ? CGRectGetMinX(f) : MAX(CGRectGetMinX(room), CGRectGetMinX(f));
                CGRect side = CGRectMake(left, -10000, CGRectGetMinX(ar) - 8 - left, 20000);
                room = CGRectIsInfinite(room) ? side : CGRectIntersection(room, side);
                besideAvatar = YES;
            }
        }
    }
    if (!CGRectIsNull(room) && !CGRectIsInfinite(room) && f.size.width > room.size.width && room.size.width > 60) {
        CGFloat k = MAX(0.7, room.size.width / f.size.width);
        CGFloat cx = besideAvatar ? CGRectGetMinX(f) : CGRectGetMidX(room);
        if (!shrunk) { shrunk = [NSHashTable weakObjectsHashTable]; objc_setAssociatedObject(vc, kPlateShrunkKey, shrunk, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        NSMutableSet *branches = [NSMutableSet set];
        for (UIView *l in labels) {
            UIView *br = l;
            while (br.superview && br.superview != host) br = br.superview;
            if (br.superview == host && br.frame.size.height <= u.size.height * 2.5) [branches addObject:br];
        }
        for (UIView *br in branches) {
            CGFloat bx = br.center.x;
            br.transform = CGAffineTransformScale(CGAffineTransformMakeTranslation((cx + (bx - cx) * k) - bx, 0), k, k);
            [shrunk addObject:br];
        }
        CGFloat w = f.size.width * k, h = f.size.height * (0.5 + k / 2);
        f = CGRectMake(besideAvatar ? cx : cx - w / 2, CGRectGetMidY(f) - h / 2, w, h);
        static int logged;
        if (logged++ < 2) CLDLog(@"m3 profile: counters too wide, row scaled to %.2f", k);
    }
    if (!CGRectIsNull(room) && !CGRectIsInfinite(room)) {
        CGRect cut = CGRectIntersection(f, room);
        if (!CGRectIsNull(cut) && cut.size.width > 60) f = CGRectMake(cut.origin.x, f.origin.y, cut.size.width, f.size.height);
    }
    for (UIView *s in host.subviews) {
        if (s == plate || s.hidden || s.alpha < 0.05) continue;
        NSString *n = NSStringFromClass(s.class);
        if (![n containsString:@"Avatar"]) continue;
        CGRect ar = [s convertRect:s.bounds toView:host];
        if (CGRectIntersectsRect(ar, f) && CGRectGetMinX(ar) > CGRectGetMidX(f)) f.size.width = MAX(60, CGRectGetMinX(ar) - 6 - f.origin.x);
    }
    plate.frame = f;
    plate.layer.cornerRadius = CLDProfileRadius(f.size.width, f.size.height);
    plate.backgroundColor = [CLDTheme.shared.accentBright colorWithAlphaComponent:0.12];
    plate.hidden = NO;
    if (fresh) CLDLog(@"m3 profile: plate in %@ %@", NSStringFromClass(host.class), NSStringFromCGRect(f));
}

%group M3Profile
%hook TTKProfileHomeViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try { CLDProfilePlate((UIViewController *)self); } @catch (__unused NSException *e) {}
}
%end
%hook TTKProfileOtherViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try { CLDProfilePlate((UIViewController *)self); } @catch (__unused NSException *e) {}
}
%end
%end

static const void *kBannerBlend = &kBannerBlend;
static Class gProfileBannerClass;

@interface CLDProfileBannerBlend : NSObject
@property(nonatomic, weak) id component;
@property(nonatomic, weak) UIView *banner;
@property(nonatomic, strong) CAGradientLayer *fade;
@property(nonatomic, weak) UIImageView *fittedPoster;
@property(nonatomic) UIViewContentMode originalPosterMode;
@property(nonatomic, weak) AVPlayerLayer *fittedPlayer;
@property(nonatomic, copy) AVLayerVideoGravity originalVideoGravity;
@end
static NSHashTable<CLDProfileBannerBlend *> *gProfileBannerBlends;
@implementation CLDProfileBannerBlend
- (void)dealloc {
    CAGradientLayer *layer = _fade;
    if (NSThread.isMainThread) [layer removeFromSuperlayer];
    else dispatch_async(dispatch_get_main_queue(), ^{ [layer removeFromSuperlayer]; });
}
@end

static BOOL CLDVisibleBannerPart(UIView *part, UIView *banner) {
    if (!part || part == banner || ![part isDescendantOfView:banner] || CGRectIsEmpty(part.bounds)) return NO;
    for (UIView *view = part; view != banner; view = view.superview)
        if (view.hidden || view.alpha < 0.05) return NO;
    return YES;
}

static UIImageView *CLDBannerPoster(UIView *banner) {
    id image = CLDSafeKV(banner, @"$__lazy_storage_$_imageView");
    if ([image isKindOfClass:UIImageView.class] && CLDVisibleBannerPart(image, banner)) return image;
    for (UIView *view in banner.subviews) {
        if ([view isKindOfClass:UIImageView.class] && ((UIImageView *)view).image &&
            CGRectGetWidth(view.bounds) >= CGRectGetWidth(banner.bounds) * 0.8 &&
            CGRectGetHeight(view.bounds) >= 20 && CLDVisibleBannerPart(view, banner)) return (UIImageView *)view;
    }
    return nil;
}

static UIView *CLDBannerArtwork(UIView *banner, UIImageView *poster) {
    id container = CLDSafeKV(banner, @"$__lazy_storage_$_videoContainerView");
    UIView *video = [container isKindOfClass:UIView.class] && CLDVisibleBannerPart(container, banner) ? container : nil;

    static Class nativePreview, inlinePlayer;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        nativePreview = objc_getClass("_TtC21TikTokUserProfileImpl43TTKProfileBackgroundVideoPreviewContentView") ?:
                        objc_getClass("TTKProfileBackgroundVideoPreviewContentView");
        inlinePlayer = objc_getClass("CLDBannerPlayerView");
    });
    for (UIView *parent in @[poster.superview ?: banner, video ?: banner, banner]) {
        for (UIView *view in parent.subviews) {
            if (!CLDVisibleBannerPart(view, banner)) continue;
            if (nativePreview && [view isKindOfClass:nativePreview]) return view;
            if (inlinePlayer && [view isKindOfClass:inlinePlayer] && [view.layer isKindOfClass:AVPlayerLayer.class] &&
                ((AVPlayerLayer *)view.layer).isReadyForDisplay) return view;
        }
    }
    return poster.image ? poster : nil;
}

static CGRect CLDBannerBlendFrame(CGRect media, CGRect band, CGRect bounds, NSInteger shade, CGFloat *stop) {
    CGRect image = CGRectIntersection(media, bounds);
    if (CGRectIsEmpty(image) || CGRectGetHeight(image) < 20 || CGRectGetWidth(image) < CGRectGetWidth(bounds) * 0.75) return CGRectNull;
    CGFloat windowBottom = CGRectGetMaxY(image);
    CGFloat extent = shade == 1 ? 0.32 : shade == 2 ? 0.54 : 0.42;
    CGFloat fadeHeight = MIN(shade == 2 ? 132 : 104, CGRectGetHeight(image) * extent);
    CGFloat join = windowBottom;
    CGFloat bottom = CGRectGetMaxY(bounds);
    CGRect strip = CGRectIntersection(band, bounds);
    if (!CGRectIsEmpty(strip) && CGRectGetWidth(strip) >= CGRectGetWidth(image) * 0.85 &&
        CGRectGetHeight(strip) <= MIN(80, CGRectGetHeight(image) * 0.45) + 8 &&
        CGRectGetMinY(strip) >= windowBottom - fadeHeight && CGRectGetMinY(strip) <= windowBottom + MIN(36, fadeHeight) &&
        CGRectGetMaxY(strip) > windowBottom - 1) {
        join = MIN(join, CGRectGetMinY(strip));
    }
    CGFloat start = MAX(CGRectGetMinY(image), join - fadeHeight);
    if (bottom <= start) return CGRectNull;
    *stop = (join - start) / (bottom - start);
    return CGRectMake(CGRectGetMinX(bounds), start, CGRectGetWidth(bounds), bottom - start);
}

static CALayer *CLDBannerLayerBranch(CALayer *layer, CALayer *host) {
    for (CALayer *part = layer; part && part != host; part = part.superlayer)
        if (part.superlayer == host) return part;
    return nil;
}

static UIColor *CLDBannerPageColor(UIView *banner, id component) {
    id top = CLDSafeKV(component, @"headerTopContainerView");
    UIView *header = [top isKindOfClass:UIView.class] && ((UIView *)top).window == banner.window ? top : nil;
    UIWindow *window = banner.window;
    CGRect region = [banner convertRect:banner.bounds toView:window];
    for (UIView *view = banner.superview; view; view = view.superview) {
        if (header && header != view && ![header isDescendantOfView:view]) continue;
        CGRect area = [view convertRect:view.bounds toView:window];
        if (CGRectGetWidth(area) < CGRectGetWidth(region) * 0.95 || CGRectGetMaxY(area) < CGRectGetMaxY(region) + 32) continue;
        CGColorRef rendered = view.layer.backgroundColor;
        if (rendered && CGColorGetAlpha(rendered) >= 0.99) return [UIColor colorWithCGColor:rendered];
        UIColor *background = [view.backgroundColor resolvedColorWithTraitCollection:view.traitCollection];
        if (background && CGColorGetAlpha(background.CGColor) >= 0.99) return background;
    }
    return banner.traitCollection.userInterfaceStyle == UIUserInterfaceStyleLight
        ? [UIColor.systemBackgroundColor resolvedColorWithTraitCollection:banner.traitCollection] : CLDTheme.shared.bg;
}

static AVPlayerLayer *CLDBannerVideoLayer(CALayer *layer, NSUInteger depth) {
    if ([layer isKindOfClass:AVPlayerLayer.class]) return (AVPlayerLayer *)layer;
    if (!depth) return nil;
    for (CALayer *part in layer.sublayers) {
        AVPlayerLayer *video = CLDBannerVideoLayer(part, depth - 1);
        if (video) return video;
    }
    return nil;
}

static void CLDBannerFit(CLDProfileBannerBlend *state, UIImageView *poster, AVPlayerLayer *video) {
    if (poster != state.fittedPoster) {
        if (state.fittedPoster.contentMode == UIViewContentModeScaleAspectFit) state.fittedPoster.contentMode = state.originalPosterMode;
        state.fittedPoster = poster;
        state.originalPosterMode = poster.contentMode;
    } else if (poster && poster.contentMode != UIViewContentModeScaleAspectFit) {
        state.originalPosterMode = poster.contentMode;
    }
    if (video != state.fittedPlayer) {
        if ([state.fittedPlayer.videoGravity isEqual:AVLayerVideoGravityResizeAspect])
            state.fittedPlayer.videoGravity = state.originalVideoGravity ?: AVLayerVideoGravityResizeAspectFill;
        state.fittedPlayer = video;
        state.originalVideoGravity = video.videoGravity;
    } else if (video && ![video.videoGravity isEqual:AVLayerVideoGravityResizeAspect]) {
        state.originalVideoGravity = video.videoGravity;
    }
    if (poster && poster.contentMode != UIViewContentModeScaleAspectFit) poster.contentMode = UIViewContentModeScaleAspectFit;
    if (video && ![video.videoGravity isEqual:AVLayerVideoGravityResizeAspect]) video.videoGravity = AVLayerVideoGravityResizeAspect;
}

static void CLDBannerDetach(CLDProfileBannerBlend *state) {
    if (!state) return;
    [state.fade removeFromSuperlayer];
    CLDBannerFit(state, nil, nil);
    id component = state.component;
    UIView *banner = state.banner;
    if (component && objc_getAssociatedObject(component, kBannerBlend) == state)
        objc_setAssociatedObject(component, kBannerBlend, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (banner && objc_getAssociatedObject(banner, kBannerBlend) == state)
        objc_setAssociatedObject(banner, kBannerBlend, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDBannerSync(CLDProfileBannerBlend *state) {
    if (!state) return;
    UIView *banner = state.banner;
    id component = state.component;
    if (!component || !banner || CLDSafeKV(component, @"backgroundView") != banner) {
        CLDBannerDetach(state);
        return;
    }
    id enabled = [CLDSettings.shared objectForKey:@"feature.profileBanner"];
    if (!banner.window || banner.hidden || banner.alpha < 0.05 ||
        (enabled && (![enabled respondsToSelector:@selector(boolValue)] || ![enabled boolValue]))) {
        [state.fade removeFromSuperlayer];
        CLDBannerFit(state, nil, nil);
        return;
    }
    if (gM3Suspended || !CLDVisualWindowReady(banner.window)) return;
    UIImageView *poster = CLDBannerPoster(banner);
    CLDAdaptiveTrackPoster(poster);
    UIView *media = CLDBannerArtwork(banner, poster);
    BOOL fit = [CLDSettings.shared integerForKey:@"profile.bannerFit"] == 1;
    CLDBannerFit(state, fit ? poster : nil, fit && media != poster ? CLDBannerVideoLayer(media.layer, 3) : nil);
    if (!media) { [state.fade removeFromSuperlayer]; return; }

    id bandValue = CLDSafeKV(banner, @"$__lazy_storage_$_darkBandLayerView");
    UIView *band = [bandValue isKindOfClass:UIView.class] && CLDVisibleBannerPart(bandValue, banner) ? bandValue : nil;
    CGRect image = [media convertRect:media.bounds toView:banner];
    CGRect strip = band ? [band convertRect:band.bounds toView:banner] : CGRectNull;
    NSInteger shade = [CLDSettings.shared integerForKey:@"profile.bannerShade"];
    CGFloat stop = 1;
    CGRect frame = CLDBannerBlendFrame(image, strip, banner.bounds, shade, &stop);
    if (CGRectIsNull(frame) || CGRectIsEmpty(frame)) { [state.fade removeFromSuperlayer]; return; }

    CALayer *host = banner.layer;
    CALayer *anchor = CLDBannerLayerBranch(media.layer, host);
    id dim = CLDSafeKV(banner, @"$__lazy_storage_$_dimGradientLayer");
    CALayer *dimBranch = [dim isKindOfClass:CAGradientLayer.class] ? CLDBannerLayerBranch(dim, host) : nil;
    CALayer *bandBranch = band && CGRectIntersectsRect(frame, strip) ? CLDBannerLayerBranch(band.layer, host) : nil;
    if (!anchor) { [state.fade removeFromSuperlayer]; return; }
    NSArray<CALayer *> *layers = host.sublayers;
    for (CALayer *candidate in @[bandBranch ?: anchor, dimBranch ?: anchor]) {
        if (candidate.zPosition > anchor.zPosition ||
            (candidate.zPosition == anchor.zPosition &&
             [layers indexOfObjectIdenticalTo:candidate] > [layers indexOfObjectIdenticalTo:anchor])) anchor = candidate;
    }

    UIColor *ground = CLDBannerPageColor(banner, component);
    if (!state.fade) {
        state.fade = [CAGradientLayer layer];
        state.fade.name = @"cld.profileBannerBlend";
    }
    CAGradientLayer *fade = state.fade;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (fade.superlayer != host || [layers indexOfObjectIdenticalTo:fade] != [layers indexOfObjectIdenticalTo:anchor] + 1) {
        [fade removeFromSuperlayer];
        [host insertSublayer:fade above:anchor];
    }
    if (!CGRectEqualToRect(fade.frame, frame)) fade.frame = frame;
    fade.zPosition = anchor.zPosition;
    NSArray *colors = @[(__bridge id)[ground colorWithAlphaComponent:0].CGColor,
                        (__bridge id)[ground colorWithAlphaComponent:shade == 1 ? 0.10 : shade == 2 ? 0.25 : 0.16].CGColor,
                        (__bridge id)[ground colorWithAlphaComponent:shade == 1 ? 0.76 : shade == 2 ? 0.90 : 0.84].CGColor,
                        (__bridge id)ground.CGColor];
    if (![fade.colors isEqual:colors]) fade.colors = colors;
    NSArray *locations = @[@0, @(stop * 0.24), @(stop * 0.76), @(stop)];
    if (![fade.locations isEqual:locations]) fade.locations = locations;
    [CATransaction commit];
}

static BOOL CLDProfileBannerCallback(Class component, SEL name) {
    Method method = class_getInstanceMethod(component, name);
    if (!method || method_getNumberOfArguments(method) != 2) return NO;
    char result[8] = {0};
    method_getReturnType(method, result, sizeof(result));
    return result[0] == 'v';
}

%group ProfileBanner
%hook TTKProfileBackGroundComponent
- (void)updateUI {
    %orig;
    if (!NSThread.isMainThread) return;
    UIView *banner = CLDSafeKV(self, @"backgroundView");
    CLDProfileBannerBlend *state = objc_getAssociatedObject(self, kBannerBlend);
    if (state && state.banner != banner) { CLDBannerDetach(state); state = nil; }
    if (![banner isKindOfClass:gProfileBannerClass]) { CLDBannerDetach(state); return; }
    if (!state) {
        CLDBannerDetach(objc_getAssociatedObject(banner, kBannerBlend));
        state = [CLDProfileBannerBlend new];
        state.component = self;
        state.banner = banner;
        objc_setAssociatedObject(self, kBannerBlend, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(banner, kBannerBlend, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [gProfileBannerBlends addObject:state];
        __weak CLDProfileBannerBlend *weakState = state;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            CLDBannerSync(weakState);
        });
    }
    CLDBannerSync(state);
}
- (void)componentUnmount {
    if (NSThread.isMainThread) CLDBannerDetach(objc_getAssociatedObject(self, kBannerBlend));
    %orig;
}
%end

%hook TTKProfileBackgroundView
- (void)didMoveToWindow {
    %orig;
    if (NSThread.isMainThread) CLDBannerSync(objc_getAssociatedObject(self, kBannerBlend));
}
- (void)layoutSubviews {
    %orig;
    if (NSThread.isMainThread) CLDBannerSync(objc_getAssociatedObject(self, kBannerBlend));
}
%end
%end

%group ProfileBannerPlayer
%hook CLDBannerPlayerView
- (void)setAlpha:(CGFloat)alpha {
    %orig;
    if (!NSThread.isMainThread) return;
    for (UIView *view = ((UIView *)self).superview; view; view = view.superview) {
        if (![view isKindOfClass:gProfileBannerClass]) continue;
        CLDBannerSync(objc_getAssociatedObject(view, kBannerBlend));
        break;
    }
}
%end
%end

static NSHashTable<UIView *> *gLifted;
static void CLDRelayoutLifted(void) {
    dispatch_async(dispatch_get_main_queue(), ^{ for (UIView *v in gLifted.allObjects) if (v.window) [v setNeedsLayout]; });
}

%group M3Lift
%hook TTKFeedInteractionMainView
- (void)layoutSubviews {
    %orig;
    @try {
        UIView *main = (UIView *)self;
        CLDM3TabBar *cap = gCapsule;
        CGFloat lift = 0;
        if (!gLifted) gLifted = [NSHashTable weakObjectsHashTable];
        [gLifted addObject:main];
        CGRect onScreen = [main convertRect:main.bounds toView:nil];
        BOOL settled = main.window && fabs(onScreen.origin.y - main.transform.ty) < 2 && onScreen.size.height > 300;
        static const void *kLiftRetryKey = &kLiftRetryKey;
        NSInteger tries = [objc_getAssociatedObject(main, kLiftRetryKey) integerValue];
        if (!settled && main.window && tries < 4) {
            objc_setAssociatedObject(main, kLiftRetryKey, @(tries + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UIView *wm = main;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [wm setNeedsLayout]; });
        } else if (settled) objc_setAssociatedObject(main, kLiftRetryKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (settled && gBarSeeThrough && cap.window == main.window && !cap.hidden && cap.superview && !cap.superview.hidden && cap.superview.alpha > 0.05) {
            CGFloat capTop = [cap convertPoint:CGPointZero toView:main].y + main.transform.ty;
            CGFloat bottom = 0;
            for (UIView *v in main.subviews) {
                if (v.hidden || v.alpha < 0.05 || v.frame.size.height >= main.bounds.size.height * 0.9) continue;
                bottom = MAX(bottom, CGRectGetMaxY(v.frame));
            }
            if (bottom > capTop - 6) lift = MIN(120, bottom - (capTop - 6));
        }
        CGAffineTransform t = lift > 0 ? CGAffineTransformMakeTranslation(0, -lift) : CGAffineTransformIdentity;
        if (!CGAffineTransformEqualToTransform(main.transform, t)) main.transform = t;
    } @catch (__unused NSException *e) {}
}
%end
%end

%group M3Edge
%hook UIScrollView
- (void)didMoveToWindow {
    %orig;
    @try {
        SEL bottom = NSSelectorFromString(@"bottomEdgeEffect");
        if (!((UIView *)self).window || ![self respondsToSelector:bottom]) return;
        id fx = ((id (*)(id, SEL))objc_msgSend)(self, bottom);
        if ([fx respondsToSelector:@selector(setHidden:)]) [fx setValue:@YES forKey:@"hidden"];
    } @catch (__unused NSException *e) {}
}
%end
%end


BOOL CLDModDisabled(void);

static void CLDScheduleM3Resume(void) {
    if (!CLDVisualAppReady()) return;
    gM3Suspended = NO;
    uint64_t generation = CLDVisualSchedule(&gM3ResumeWork);
    if (!generation) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!CLDVisualTake(&gM3ResumeWork, generation) || gM3Suspended || !CLDVisualAppReady()) return;
        UIView *bar = CLDVisualWindowReady(gPendingTabBar.window) ? gPendingTabBar : gCapsule.tabBar;
        if (CLDVisualWindowReady(bar.window) && !bar.hidden) {
            @try {
                [bar setNeedsLayout];
                [bar layoutIfNeeded];
                CLDM3TabBar *cap = objc_getAssociatedObject(bar, kBarKey);
                [cap resumeVisualUpdates];
            } @catch (__unused NSException *e) {}
        }
        for (CLDProfileBannerBlend *state in gProfileBannerBlends.allObjects) CLDBannerSync(state);
    });
}

%ctor {
    if (CLDModDisabled()) return;
    Class backgroundComponent = objc_getClass("TTKProfileBackGroundComponent") ?:
                                objc_getClass("_TtC25TikTokProfilePlatformImpl29TTKProfileBackGroundComponent");
    gProfileBannerClass = objc_getClass("_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView");
    if (backgroundComponent && [gProfileBannerClass isSubclassOfClass:UIView.class] &&
        CLDProfileBannerCallback(backgroundComponent, @selector(updateUI)) &&
        CLDProfileBannerCallback(backgroundComponent, @selector(componentUnmount))) {
        gProfileBannerBlends = [NSHashTable weakObjectsHashTable];
        %init(ProfileBanner, TTKProfileBackGroundComponent = backgroundComponent, TTKProfileBackgroundView = gProfileBannerClass);
        Class inlinePlayer = objc_getClass("CLDBannerPlayerView");
        if ([inlinePlayer isSubclassOfClass:UIView.class]) {
            %init(ProfileBannerPlayer, CLDBannerPlayerView = inlinePlayer);
        }
    }
    gTabBar = [CLDSettings.shared boolForKey:@"feature.m3TabBar"];
    gTabLayout = CLDValidatedTabBarLayout([CLDSettings.shared objectForKey:CLDTabBarLayoutKey]);
    gProfile = [CLDSettings.shared boolForKey:@"feature.m3Profile"];
    NSInteger fails = [CLDSettings.shared integerForKey:@"m3.tabbarFails"];
    if (gTabBar && [CLDSettings.shared boolForKey:@"m3.tabbarLaunching"]) fails++;
    else fails = 0;
    if (gTabBar && fails >= 2) {
        CLDLog(@"m3 tabbar: %ld launches did not get through — skipped this launch only", (long)fails);
        gTabBar = NO;
        fails = 0;
    }
    [CLDSettings.shared setInteger:fails forKey:@"m3.tabbarFails"];
    [CLDSettings.shared setBool:gTabBar forKey:@"m3.tabbarLaunching"];
    if (gTabBar) {
        __block BOOL cleared = NO;
        void (^gotThrough)(void) = ^{
            if (cleared) return;
            cleared = YES;
            [CLDSettings.shared setBool:NO forKey:@"m3.tabbarLaunching"];
            [CLDSettings.shared setInteger:0 forKey:@"m3.tabbarFails"];
        };
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), gotThrough);
        }];
        [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) {
            gotThrough();
        }];
        %init(M3TabBar);
        %init(M3Lift);
        %init(M3Edge);
        [NSNotificationCenter.defaultCenter addObserverForName:CLDAdaptiveDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) {
            CLDM3TabBar *cap = gCapsule;
            if (!cap) return;
            [UIView animateWithDuration:CLDTheme.shared.reduceMotion ? 0 : CLDAdaptiveFlowDuration delay:0
                                options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseOut
                             animations:^{ [cap sync:NO]; } completion:nil];
        }];
    }
    %init(M3Profile);
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                      UIApplicationProtectedDataWillBecomeUnavailable]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            gM3Suspended = YES;
            CLDVisualCancel(&gM3ResumeWork);
            [gCapsule suspendVisualUpdates];
        }];
    }
    [center addObserverForName:UISceneWillDeactivateNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        if (gCapsule.window.windowScene != note.object && gPendingTabBar.window.windowScene != note.object) return;
        CLDVisualCancel(&gM3ResumeWork);
        if (gCapsule.window.windowScene == note.object) [gCapsule suspendVisualUpdates];
    }];
    for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIApplicationProtectedDataDidBecomeAvailable,
                                      UISceneDidActivateNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            CLDScheduleM3Resume();
        }];
    }
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) {
        gProfile = [CLDSettings.shared boolForKey:@"feature.m3Profile"];
        for (CLDProfileBannerBlend *state in gProfileBannerBlends.allObjects) CLDBannerSync(state);
        gTabLayout = CLDValidatedTabBarLayout([CLDSettings.shared objectForKey:CLDTabBarLayoutKey]);
        CLDM3TabBar *cap = gCapsule;
        if (cap) [UIView animateWithDuration:0.35 animations:^{ [cap sync:NO]; [cap setNeedsLayout]; [cap layoutIfNeeded]; }];
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
