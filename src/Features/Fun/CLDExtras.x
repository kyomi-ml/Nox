// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <AVKit/AVKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDLoc.h"
#import "CLDSheet.h"
#import "CLDDownloadHUD.h"
#import "CLDDownloader.h"
#import "CLDTheme.h"

static id CLDKV(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

#pragma mark - offline count

static long long CLDOfflineCount(void) {
    long long n = [[CLDSettings.shared objectForKey:@"offline.count"] longLongValue];
    return n >= 1000 ? n : 0;
}

%hook AWEOfflineVideoConfigUtils
+ (long long)shouldDownloadCount {
    long long n = CLDOfflineCount();
    return n ?: %orig;
}
+ (int)getFinalCountWithCount:(int)count {
    long long n = CLDOfflineCount();
    return n ? (int)MIN(n, (long long)INT_MAX) : %orig;
}
%end

void CLDOfflineApply(long long n) {
    [CLDSettings.shared setObject:@(n) forKey:@"offline.count"];
    Class c = NSClassFromString(@"AWEOfflineVideoConfigUtils");
    SEL s = NSSelectorFromString(@"setShouldDownloadCount:");
    if (n && [c respondsToSelector:s]) ((void (*)(id, SEL, long long))objc_msgSend)(c, s, n);
    CLDLog(@"offline: target %lld videos", n);
}

@interface CLDPipSession : NSObject
@property (nonatomic, weak) UIWindow *window;
@property (nonatomic, weak) id aweme;
@property (nonatomic, copy) NSString *awemeID;
@property (nonatomic, strong) id from;
@property (nonatomic, strong) id method;
@property (nonatomic, strong) id source;
@property (nonatomic, strong) AVPictureInPictureController *controller;
@property (nonatomic, weak) id nextElement;
@property (nonatomic, weak) id nextAweme;
@property (nonatomic, weak) UIButton *button;
@property (nonatomic) CFTimeInterval requestedAt;
@property (nonatomic) CFTimeInterval stoppedAt;
@property (nonatomic) BOOL observedActive;
- (void)bind:(AVPictureInPictureController *)controller;
- (void)unbind;
@end

static CLDPipSession *gPipSession;
static void CLDPipShowHandoff(CLDPipSession *session);
static char kCLDPipActiveContext;
static const CFTimeInterval kCLDPipHandoffSeconds = 8.0;

static void CLDPipClear(void) {
    CLDPipSession *session = gPipSession;
    gPipSession = nil;
    [session.button removeFromSuperview];
    [session unbind];
}

static NSString *CLDPipAwemeID(id aweme) {
    id raw = CLDKV(aweme, @"awemeId") ?: CLDKV(aweme, @"awemeID");
    return [raw isKindOfClass:NSString.class] || [raw isKindOfClass:NSNumber.class] ? [raw description] : nil;
}

static BOOL CLDPipCanOffer(UIWindow *window) {
    UIApplication *app = UIApplication.sharedApplication;
    if (![CLDSettings.shared boolForKey:@"pip.keep"] ||
        ![AVPictureInPictureController isPictureInPictureSupported] ||
        app.applicationState != UIApplicationStateActive || !app.isProtectedDataAvailable ||
        !window.isKeyWindow || window.windowScene.activationState != UISceneActivationStateForegroundActive) return NO;
    Class lock = objc_getClass("CLDLockWindow");
    for (UIWindow *candidate in window.windowScene.windows) {
        if (lock && [candidate isKindOfClass:lock] && !candidate.hidden) return NO;
    }
    return YES;
}

static UIWindow *CLDPipKeyWindow(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in [(UIWindowScene *)scene windows]) if (window.isKeyWindow) return window;
    }
    return nil;
}

static UIView *CLDPipVisibleElement(id element, UIWindow *window) {
    UIView *view = [element isKindOfClass:UIView.class] ? element : CLDKV(element, @"view");
    if (![view isKindOfClass:UIView.class]) view = CLDKV(element, @"containerView");
    if (![view isKindOfClass:UIView.class] || view.window != window) return nil;
    for (UIView *ancestor = view; ancestor && ancestor != window; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.1) return nil;
    }
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    if (!top.viewIfLoaded || ![view isDescendantOfView:top.viewIfLoaded]) return nil;
    CGRect rect = [view convertRect:view.bounds toView:window];
    CGRect visible = CGRectIntersection(rect, window.bounds);
    if (CGRectIsEmpty(rect) || CGRectIsEmpty(visible) ||
        CGRectGetWidth(visible) < CGRectGetWidth(rect) * 0.7 ||
        CGRectGetHeight(visible) < CGRectGetHeight(rect) * 0.7) return nil;
    return top.viewIfLoaded;
}

static void CLDPipExpire(CLDPipSession *session, CFTimeInterval delay, BOOL opening) {
    __weak CLDPipSession *weakSession = session;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CLDPipSession *current = weakSession;
        if (!current || current != gPipSession) return;
        if (opening ? !current.observedActive : current.stoppedAt > 0) CLDPipClear();
    });
}

@implementation CLDPipSession
- (void)bind:(AVPictureInPictureController *)controller {
    if (self.controller || !controller) return;
    self.controller = controller;
    [controller addObserver:self forKeyPath:@"pictureInPictureActive"
                    options:NSKeyValueObservingOptionInitial | NSKeyValueObservingOptionNew
                    context:&kCLDPipActiveContext];
}

- (void)unbind {
    AVPictureInPictureController *controller = self.controller;
    if (!controller) return;
    self.controller = nil;
    [controller removeObserver:self forKeyPath:@"pictureInPictureActive" context:&kCLDPipActiveContext];
}

- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey, id> *)change context:(void *)context {
    if (context != &kCLDPipActiveContext) {
        [super observeValueForKeyPath:path ofObject:object change:change context:context];
        return;
    }
    BOOL active = [change[NSKeyValueChangeNewKey] boolValue];
    __weak CLDPipSession *weakSession = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        CLDPipSession *session = weakSession;
        if (!session || session != gPipSession || session.controller != object) return;
        if (active) { session.observedActive = YES; return; }
        if (!session.observedActive) return;
        [session unbind];
        if (!CLDPipCanOffer(session.window)) { CLDPipClear(); return; }
        session.stoppedAt = CACurrentMediaTime();
        CLDPipShowHandoff(session);
        CLDPipExpire(session, kCLDPipHandoffSeconds, NO);
    });
}
@end

@interface CLDPipAction : NSObject
+ (void)continueOnNext;
@end

@implementation CLDPipAction
+ (void)continueOnNext {
    CLDPipSession *session = gPipSession;
    id element = session.nextElement;
    id aweme = CLDKV(CLDKV(element, @"viewModel"), @"model");
    if (!session || !session.stoppedAt || CACurrentMediaTime() - session.stoppedAt > kCLDPipHandoffSeconds ||
        !aweme || aweme != session.nextAweme || !CLDPipCanOffer(session.window) || !CLDPipVisibleElement(element, session.window)) {
        CLDPipClear();
        return;
    }
    Class manager = objc_getClass("AWEAwemeInteractionManager");
    SEL method = NSSelectorFromString(@"pictureInPicture:enterFrom:enterMethod:panelSource:completion:");
    if (![manager respondsToSelector:method]) { CLDPipClear(); return; }
    CLDPipClear();
    @try {
        ((void (*)(id, SEL, id, id, id, id, id))objc_msgSend)(manager, method, aweme,
                                                            session.from, session.method, session.source, nil);
    } @catch (NSException *exception) {
        CLDLog(@"pip handoff: %@", exception.name);
    }
}
@end

static void CLDPipShowHandoff(CLDPipSession *session) {
    if (gPipSession != session || !session.stoppedAt || !session.nextAweme ||
        CACurrentMediaTime() - session.stoppedAt > kCLDPipHandoffSeconds || !CLDPipCanOffer(session.window)) return;
    UIView *host = CLDPipVisibleElement(session.nextElement, session.window);
    if (!host) return;
    if (session.button.superview == host) return;
    [session.button removeFromSuperview];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *style = UIButtonConfiguration.filledButtonConfiguration;
    style.title = CLDLocalized(@"Continue in PiP", @"Продолжить в мини-плеере", @"小窓で続きを見る");
    style.image = [UIImage systemImageNamed:@"pip.enter"];
    style.imagePadding = 7;
    style.buttonSize = UIButtonConfigurationSizeSmall;
    style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    style.baseForegroundColor = CLDTheme.shared.textPrimary;
    style.baseBackgroundColor = [CLDTheme.shared.surface colorWithAlphaComponent:0.96];
    button.configuration = style;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button addTarget:CLDPipAction.class action:@selector(continueOnNext) forControlEvents:UIControlEventTouchUpInside];
    [host addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.centerXAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.centerXAnchor],
        [button.topAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.topAnchor constant:55],
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:44],
    ]];
    session.button = button;
}

static void CLDPipDidDisplay(id element, CLDPipSession *session) {
    if (gPipSession != session || !CLDPipCanOffer(session.window) ||
        !CLDPipVisibleElement(element, session.window)) return;
    id aweme = CLDKV(CLDKV(element, @"viewModel"), @"model");
    Class model = objc_getClass("AWEAwemeModel");
    if (!model || ![aweme isKindOfClass:model]) return;
    NSString *identifier = CLDPipAwemeID(aweme);
    if (aweme == session.aweme || (identifier.length && [identifier isEqualToString:session.awemeID])) {
        if (session.stoppedAt > 0) {
            session.nextAweme = nil;
            session.nextElement = nil;
            [session.button removeFromSuperview];
        }
        return;
    }
    session.nextAweme = aweme;
    session.nextElement = element;
    CLDPipShowHandoff(session);
}

static id CLDPipContextValue(id value) {
    if ([value isKindOfClass:NSString.class] || [value isKindOfClass:NSNumber.class]) return [value copy];
    return nil;
}

%group PiPHooks
%hook AWEAwemeInteractionManager
+ (void)pictureInPicture:(id)aweme enterFrom:(id)from enterMethod:(id)method panelSource:(id)source completion:(id)completion {
    if (NSThread.isMainThread) {
        CLDPipClear();
        UIWindow *window = CLDPipKeyWindow();
        id contextFrom = CLDPipContextValue(from);
        id contextMethod = CLDPipContextValue(method);
        id contextSource = CLDPipContextValue(source);
        if (aweme && CLDPipCanOffer(window) && (!from || contextFrom) &&
            (!method || contextMethod) && (!source || contextSource)) {
            CLDPipSession *session = [CLDPipSession new];
            session.window = window;
            session.aweme = aweme;
            session.awemeID = CLDPipAwemeID(aweme);
            session.from = contextFrom;
            session.method = contextMethod;
            session.source = contextSource;
            session.requestedAt = CACurrentMediaTime();
            gPipSession = session;
            CLDPipExpire(session, 3.0, YES);
        }
    }
    %orig;
}
%end

%hook AVPictureInPictureController
- (void)startPictureInPicture {
    if (NSThread.isMainThread) {
        CLDPipSession *session = gPipSession;
        if (session && !session.stoppedAt && CACurrentMediaTime() - session.requestedAt < 3.0 &&
            CLDPipCanOffer(session.window) && ((AVPictureInPictureController *)self).isPictureInPicturePossible) {
            [session bind:(AVPictureInPictureController *)self];
        }
    }
    %orig;
}
%end

%hook AWEPlayInteractionAuthorElement
- (void)containerWillDisplay {
    %orig;
    if (!NSThread.isMainThread || !gPipSession) return;
    __weak id weakElement = self;
    __weak CLDPipSession *weakSession = gPipSession;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.16 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (weakElement && weakSession) CLDPipDidDisplay(weakElement, weakSession);
    });
}
%end
%end

static void CLDPipWatchLifecycle(void) {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                      UIApplicationProtectedDataWillBecomeUnavailable]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { CLDPipClear(); }];
    }
    [center addObserverForName:UISceneWillDeactivateNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        if (gPipSession.window.windowScene == note.object) CLDPipClear();
    }];
    [center addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
        if (gPipSession && !CLDPipCanOffer(gPipSession.window)) CLDPipClear();
    }];
}

#pragma mark - delete all reposts

static BOOL gDeleting = NO, gCancel = NO;

static UICollectionView *CLDFindRepostList(UIView *root, int depth) {
    if ([root isKindOfClass:UICollectionView.class] && root.window) {
        for (UIView *c in ((UICollectionView *)root).visibleCells) {
            NSString *n = NSStringFromClass(c.class);
            if ([n containsString:@"Repost"] || [n containsString:@"UserWork"]) return (UICollectionView *)root;
        }
    }
    if (depth <= 0) return nil;
    for (UIView *s in root.subviews) { UICollectionView *cv = CLDFindRepostList(s, depth - 1); if (cv) return cv; }
    return nil;
}

static id CLDAwemeOfCell(UIView *cell) {
    for (NSString *k in @[@"aweme", @"awemeModel", @"model", @"viewModel"]) {
        id v = CLDKV(cell, k);
        if ([v isKindOfClass:NSClassFromString(@"AWEAwemeModel")]) return v;
        id inner = CLDKV(v, @"aweme") ?: CLDKV(v, @"model");
        if ([inner isKindOfClass:NSClassFromString(@"AWEAwemeModel")]) return inner;
    }
    return nil;
}

@interface CLDRepostWindow : UIWindow
@property (nonatomic, strong) UILabel *count, *status;
@property (nonatomic, strong) UIButton *stop;
@end
@implementation CLDRepostWindow
@end

static CLDRepostWindow *gRepostWin;
static NSUInteger gRepostOK = 0, gRepostFail = 0, gInFlight = 0;
static BOOL gPaused = NO;

static void CLDRepostUI(NSString *status) {
    gRepostWin.count.text = [NSString stringWithFormat:@"%lu", (unsigned long)gRepostOK];
    if (status) gRepostWin.status.text = status;
}

static void CLDRepostFinish(NSString *title) {
    gDeleting = NO;
    CLDRepostUI(title);
    [gRepostWin.stop setTitle:CLDL(@"Закрыть") forState:UIControlStateNormal];
    CLDLog(@"reposts: %@ — deleted %lu, failed %lu", title, (unsigned long)gRepostOK, (unsigned long)gRepostFail);
}

static id CLDRepostDeleter(void) {
    Class svc = NSClassFromString(@"TTKUpvoteService");
    id service = [svc respondsToSelector:@selector(sharedService)] ? ((id (*)(id, SEL))objc_msgSend)(svc, @selector(sharedService)) : nil;
    id d = [service respondsToSelector:@selector(repostDeleter)] ? ((id (*)(id, SEL))objc_msgSend)(service, @selector(repostDeleter)) : nil;
    if (!d) {
        Class dc = NSClassFromString(@"TTKRepostDeleter");
        if ([dc respondsToSelector:@selector(shared)]) d = ((id (*)(id, SEL))objc_msgSend)(dc, @selector(shared));
    }
    return [d respondsToSelector:NSSelectorFromString(@"deleteWithModel:")] ? d : nil;
}

static id CLDUpvoteFromManager(NSString *aid);
static id CLDMyUpvoteFor(id aweme, NSString *aid) {
    id fromList = CLDUpvoteFromManager(aid);
    if (fromList) return fromList;
    Class svc = NSClassFromString(@"TTKUpvoteService");
    id service = [svc respondsToSelector:@selector(sharedService)] ? ((id (*)(id, SEL))objc_msgSend)(svc, @selector(sharedService)) : nil;
    SEL get = NSSelectorFromString(@"getUpvoteDataControllerWithAwemeId:");
    id dc = [service respondsToSelector:get] ? ((id (*)(id, SEL, id))objc_msgSend)(service, get, aid) : nil;
    id mine = CLDKV(dc, @"myUpvote");
    if (mine) return mine;
    return nil;
}
static BOOL CLDHasRepostID(id upvote) {
    id u = CLDKV(upvote, @"upvoteID");
    return [u isKindOfClass:NSString.class] && [(NSString *)u length] > 0;
}

static NSUInteger gRefusedInRow = 0;
static NSUInteger gSkipped = 0;
static BOOL CLDDeleteWith(id deleter, id aweme, NSString *aid, id up);
static BOOL CLDDeleteOne(id deleter, id aweme, NSString *aid) {
    id up = CLDMyUpvoteFor(aweme, aid);
    if (!up || !CLDHasRepostID(up)) { gSkipped++; return NO; }
    return CLDDeleteWith(deleter, aweme, aid, up);
}
static void CLDFetchMyUpvote(NSString *aid, void (^done)(id up)) {
    id up = CLDUpvoteFromManager(aid);
    if (up && CLDHasRepostID(up)) { done(up); return; }
    Class dcc = NSClassFromString(@"TTKUpvoteDataController");
    SEL mk = NSSelectorFromString(@"dataControllerWithAwemeId:");
    id dc = nil;
    @try { dc = [dcc respondsToSelector:mk] ? ((id (*)(id, SEL, id))objc_msgSend)(dcc, mk, aid) : nil; } @catch (__unused NSException *e) {}
    id mine = CLDKV(dc, @"myUpvote");
    if (mine && CLDHasRepostID(mine)) { done(mine); return; }
    SEL rf = NSSelectorFromString(@"refreshWithInsertId:completion:");
    if (![dc respondsToSelector:rf]) { done(nil); return; }
    __block BOOL answered = NO;
    void (^fin)(void) = ^{
        if (answered) return;
        answered = YES;
        id m = CLDKV(dc, @"myUpvote");
        done(CLDHasRepostID(m) ? m : nil);
    };
    void (^cb)(void) = ^{ dispatch_async(dispatch_get_main_queue(), fin); };
    @try { ((void (*)(id, SEL, id, id))objc_msgSend)(dc, rf, nil, cb); } @catch (__unused NSException *e) { fin(); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), fin);
}
static BOOL CLDDeleteWith(id deleter, id aweme, NSString *aid, id up) {
    Class mc = NSClassFromString(@"TTKUpvoteDataControllerDeleteModel");
    if (!mc || !up) return NO;
    id m = [mc new];
    @try {
        [m setValue:up forKey:@"upvote"];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        [m setValue:aweme forKey:@"awemeModel"];
        [m setValue:@YES forKey:@"notShowToast"];
        id carrier = CLDKV(up, @"carrierType");
        if ([carrier respondsToSelector:@selector(integerValue)]) @try { [m setValue:@([carrier integerValue]) forKey:@"upvoteType"]; } @catch (__unused NSException *e) {}
        Class tc = NSClassFromString(@"TTKUpvoteTrackContext");
        if (tc) @try { [m setValue:[tc new] forKey:@"trackerContext"]; } @catch (__unused NSException *e) {}
        __block BOOL finished = NO;
        void (^settle)(BOOL) = ^(BOOL answered) {
            if (finished) return;
            finished = YES;
            if (gInFlight) gInFlight--;
            if (answered) { gRepostOK++; gRefusedInRow = 0; }
            else { gRepostFail++; gRefusedInRow++; }
            CLDRepostUI(nil);
        };
        void (^done)(void) = ^{ dispatch_async(dispatch_get_main_queue(), ^{ settle(YES); }); };
        [m setValue:done forKey:@"completion"];
        gInFlight++;
        ((void (*)(id, SEL, id))objc_msgSend)(deleter, NSSelectorFromString(@"deleteWithModel:"), m);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ settle(NO); });
        return YES;
    } @catch (NSException *e) {
        CLDLog(@"reposts: delete failed %@", e.reason);
        if (gInFlight) gInFlight--;
        gRepostFail++;
        return NO;
    }
}

static void CLDDeleteStep(UICollectionView *cv, NSMutableSet *done, int idle) {
    if (gCancel) { CLDRepostFinish(CLDL(@"Остановлено")); return; }
    if (gPaused || gInFlight >= 4) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDDeleteStep(cv, done, idle); });
        return;
    }
    if (!cv.window) { CLDRepostFinish(CLDL(@"Список репостов закрыт — остановлено")); return; }
    id deleter = CLDRepostDeleter();
    if (!deleter) { CLDRepostFinish(CLDL(@"В этой версии TikTok удаление недоступно")); return; }
    NSUInteger started = 0;
    for (UIView *c in cv.visibleCells) {
        if (gInFlight >= 4) break;
        id a = CLDAwemeOfCell(c);
        NSString *aid = [CLDKV(a, @"awemeId") description] ?: [CLDKV(a, @"awemeID") description];
        if (!a || !aid.length || [done containsObject:aid]) continue;
        [done addObject:aid];
        if (CLDDeleteOne(deleter, a, aid)) started++;
    }
    if (!started) {
        if (idle >= 4) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                CLDRepostFinish([NSString stringWithFormat:CLDL(@"Готово · не удалось: %lu"), (unsigned long)gRepostFail]);
            });
            return;
        }
        CGFloat maxY = MAX(0, cv.contentSize.height - cv.bounds.size.height);
        [cv setContentOffset:CGPointMake(0, MIN(maxY, cv.contentOffset.y + cv.bounds.size.height)) animated:NO];
        CLDRepostUI(CLDL(@"Загружаю следующие…"));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDDeleteStep(cv, done, idle + 1); });
        return;
    }
    CLDRepostUI(CLDL(@"Удаляю…"));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDDeleteStep(cv, done, 0); });
}

static id CLDRepostManager(void) {
    static id mgr;
    if (mgr) return mgr;
    Class c = NSClassFromString(@"TTKUserProfileUpvoteItemListDataManager");
    Class au = NSClassFromString(@"AWEUserModel");
    id me = [au respondsToSelector:NSSelectorFromString(@"currentUser")] ? ((id (*)(id, SEL))objc_msgSend)(au, NSSelectorFromString(@"currentUser")) : nil;
    NSString *uid = [CLDKV(me, @"userID") description];
    SEL init = NSSelectorFromString(@"initWithUserID:");
    if (!c || !uid.length || ![c instancesRespondToSelector:init]) return nil;
    mgr = ((id (*)(id, SEL, id))objc_msgSend)([c alloc], init, uid);
    @try {
        [mgr setValue:@YES forKey:@"isCurrentUser"];
        [mgr setValue:@YES forKey:@"isProfile"];
        [mgr setValue:@30 forKey:@"pageSize"];
    } @catch (__unused NSException *e) {}
    return mgr;
}

static id CLDAwemeOfItem(id item) {
    Class am = NSClassFromString(@"AWEAwemeModel");
    if ([item isKindOfClass:am]) return item;
    for (NSString *k in @[@"aweme", @"awemeModel", @"item", @"model"]) {
        id v = CLDKV(item, k);
        if ([v isKindOfClass:am]) return v;
    }
    return nil;
}

static void CLDRepostLoad(BOOL more, void (^done)(NSArray *awemes)) {
    id mgr = CLDRepostManager();
    SEL sel = NSSelectorFromString(more ? @"loadMoreWithCompletion:" : @"refreshWithCompletion:");
    if (![mgr respondsToSelector:sel]) { done(nil); return; }
    __block BOOL answered = NO;
    void (^finish)(void) = ^{
        if (answered) return;
        answered = YES;
        NSMutableArray *out = [NSMutableArray array];
        id src = CLDKV(mgr, @"dataSource");
        if ([src isKindOfClass:NSArray.class]) for (id it in (NSArray *)src) { id a = CLDAwemeOfItem(it); if (a) [out addObject:a]; }
        done(out);
    };
    void (^cb)(void) = ^{ dispatch_async(dispatch_get_main_queue(), finish); };
    @try { ((void (*)(id, SEL, id))objc_msgSend)(mgr, sel, cb); } @catch (NSException *e) { CLDLog(@"reposts: load failed %@", e.reason); }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (answered) return;
        answered = YES;
        done(nil);
    });
}

static id CLDUpvoteFromManager(NSString *aid) {
    id mgr = CLDRepostManager();
    SEL s = NSSelectorFromString(@"dataControllerWithAwemeID:");
    id dc = [mgr respondsToSelector:s] ? ((id (*)(id, SEL, id))objc_msgSend)(mgr, s, aid) : nil;
    return CLDKV(dc, @"myUpvote");
}

static void CLDRepostRun(NSMutableSet *done, int emptyRounds, BOOL more);
static void CLDRepostDeleteBatch(NSArray *awemes, NSUInteger i, NSMutableSet *done, BOOL hasMore) {
    if (gCancel) { CLDRepostFinish(CLDL(@"Остановлено")); return; }
    if (gRefusedInRow >= 3) {
        CLDRepostFinish([NSString stringWithFormat:CLDL(@"TikTok перестал отвечать. Удалено: %lu. Подожди немного и запусти ещё раз."), (unsigned long)gRepostOK]);
        return;
    }
    if (gPaused || gInFlight >= 1) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDRepostDeleteBatch(awemes, i, done, hasMore); });
        return;
    }
    id deleter = CLDRepostDeleter();
    if (!deleter) { CLDRepostFinish(CLDL(@"В этой версии TikTok удаление репостов недоступно.")); return; }
    while (i < awemes.count) {
        id a = awemes[i];
        NSString *aid = [CLDKV(a, @"awemeId") description] ?: [CLDKV(a, @"awemeID") description];
        if (aid.length && ![done containsObject:aid]) break;
        i++;
    }
    if (i < awemes.count) {
        id a = awemes[i];
        NSString *aid = [CLDKV(a, @"awemeId") description] ?: [CLDKV(a, @"awemeID") description];
        [done addObject:aid];
        gInFlight++;
        CLDFetchMyUpvote(aid, ^(id up) {
            if (gInFlight) gInFlight--;
            BOOL sent = up ? CLDDeleteWith(deleter, a, aid, up) : NO;
            if (!up) gSkipped++;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((sent ? 1.5 : 0.05) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDRepostDeleteBatch(awemes, i + 1, done, hasMore); });
        });
        return;
    }
    CLDRepostUI(CLDL(@"Удаляю…"));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDRepostRun(done, 0, hasMore); });
}

static void CLDRepostRun(NSMutableSet *done, int emptyRounds, BOOL more) {
    if (gCancel) { CLDRepostFinish(CLDL(@"Остановлено")); return; }
    if (gPaused || gInFlight > 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDRepostRun(done, emptyRounds, more); });
        return;
    }
    CLDRepostUI(CLDL(@"Загружаю список репостов…"));
    CLDRepostLoad(more, ^(NSArray *awemes) {
        if (!awemes) {
            if (gRepostOK) { CLDRepostFinish([NSString stringWithFormat:CLDL(@"Готово · не удалось: %lu"), (unsigned long)gRepostFail]); return; }
            CLDRepostFinish(CLDL(@"TikTok не отдал список репостов. Проверь интернет и запусти ещё раз."));
            return;
        }
        NSMutableArray *fresh = [NSMutableArray array];
        for (id a in awemes) {
            NSString *aid = [CLDKV(a, @"awemeId") description] ?: [CLDKV(a, @"awemeID") description];
            if (aid.length && ![done containsObject:aid]) [fresh addObject:a];
        }
        BOOL hasMore = [CLDKV(CLDRepostManager(), @"loadmoreHasMore") boolValue] || [CLDKV(CLDRepostManager(), @"refreshHasMore") boolValue];
        if (!fresh.count) {
            if (hasMore && emptyRounds < 3) { CLDRepostRun(done, emptyRounds + 1, YES); return; }
            if (!more && emptyRounds < 1) { CLDRepostRun(done, emptyRounds + 1, NO); return; }
            CLDRepostFinish(gRepostOK ? [NSString stringWithFormat:CLDL(@"Готово · удалено: %lu"), (unsigned long)gRepostOK] : CLDL(@"Репостов нет"));
            return;
        }
        CLDRepostDeleteBatch(fresh, 0, done, hasMore);
    });
}

@interface CLDRepostTarget : NSObject
@end
@implementation CLDRepostTarget
+ (void)stopTapped {
    if (gDeleting) { gCancel = YES; return; }
    UIWindow *w = gRepostWin;
    [UIView animateWithDuration:0.25 animations:^{ w.alpha = 0; } completion:^(__unused BOOL f) { w.hidden = YES; if (gRepostWin == w) gRepostWin = nil; }];
}
@end

static void CLDShowRepostWindow(void) {
    UIWindowScene *scene = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
        if ([sc isKindOfClass:UIWindowScene.class]) { scene = (UIWindowScene *)sc; if (sc.activationState == UISceneActivationStateForegroundActive) break; }
    if (!scene) return;
    CLDRepostWindow *w = [[CLDRepostWindow alloc] initWithWindowScene:scene];
    w.windowLevel = UIWindowLevelAlert + 20;
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = [UIColor colorWithWhite:0.04 alpha:0.96];
    w.rootViewController = vc;
    UILabel *(^label)(CGFloat, UIFontWeight, UIColor *) = ^UILabel *(CGFloat size, UIFontWeight wt, UIColor *c) {
        UILabel *l = [UILabel new];
        l.translatesAutoresizingMaskIntoConstraints = NO;
        l.font = [UIFont systemFontOfSize:size weight:wt];
        l.textColor = c;
        l.textAlignment = NSTextAlignmentCenter;
        l.numberOfLines = 0;
        [vc.view addSubview:l];
        return l;
    };
    UILabel *title = label(20, UIFontWeightBold, UIColor.whiteColor);
    title.text = CLDL(@"Удаление репостов");
    w.count = label(64, UIFontWeightHeavy, CLDTheme.shared.accentBright);
    w.count.text = @"0";
    UILabel *sub = label(15, UIFontWeightMedium, [UIColor colorWithWhite:0.75 alpha:1]);
    sub.text = CLDL(@"удалено");
    w.status = label(15, UIFontWeightRegular, [UIColor colorWithWhite:0.75 alpha:1]);
    w.status.text = CLDL(@"Начинаю…");
    UILabel *warn = label(14, UIFontWeightSemibold, UIColor.systemOrangeColor);
    warn.text = CLDL(@"Не выходите из этого окна, иначе всё приостановится");
    w.stop = [UIButton buttonWithType:UIButtonTypeSystem];
    w.stop.translatesAutoresizingMaskIntoConstraints = NO;
    [w.stop setTitle:CLDL(@"Остановить") forState:UIControlStateNormal];
    w.stop.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    [w.stop setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    w.stop.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    w.stop.layer.cornerRadius = 26;
    [w.stop addTarget:CLDRepostTarget.class action:@selector(stopTapped) forControlEvents:UIControlEventTouchUpInside];
    [vc.view addSubview:w.stop];
    UILayoutGuide *g = vc.view.safeAreaLayoutGuide;
    NSMutableArray *cs = [NSMutableArray array];
    for (UIView *v in @[title, w.count, sub, w.status, warn]) {
        [cs addObject:[v.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:28]];
        [cs addObject:[v.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-28]];
    }
    [cs addObjectsFromArray:@[
        [w.count.centerYAnchor constraintEqualToAnchor:vc.view.centerYAnchor constant:-40],
        [title.bottomAnchor constraintEqualToAnchor:w.count.topAnchor constant:-18],
        [sub.topAnchor constraintEqualToAnchor:w.count.bottomAnchor constant:2],
        [w.status.topAnchor constraintEqualToAnchor:sub.bottomAnchor constant:18],
        [warn.bottomAnchor constraintEqualToAnchor:w.stop.topAnchor constant:-18],
        [w.stop.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-20],
        [w.stop.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:24],
        [w.stop.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-24],
        [w.stop.heightAnchor constraintEqualToConstant:52],
    ]];
    [NSLayoutConstraint activateConstraints:cs];
    w.hidden = NO;
    gRepostWin = w;
    static BOOL observing;
    if (!observing) {
        observing = YES;
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) { if (gDeleting) { gPaused = YES; CLDRepostUI(CLDL(@"Пауза — вернись в TikTok")); } }];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) { if (gPaused) { gPaused = NO; CLDRepostUI(CLDL(@"Продолжаю…")); } }];
    }
}

void CLDDeleteAllReposts(UIViewController *host) {
    if (gDeleting) { gCancel = YES; return; }
    [CLDSheet showConfirmFrom:host title:CLDL(@"Удалить все репосты?")
                      message:CLDL(@"Мод удалит все твои репосты на сервере TikTok, пачками. Вернуть их нельзя.")
                 confirmTitle:CLDL(@"Удалить") cancelTitle:CLDL(@"Отмена") onConfirm:^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            gDeleting = YES;
            gCancel = NO;
            gPaused = NO;
            gRepostOK = gRepostFail = gInFlight = 0;
            gRefusedInRow = gSkipped = 0;
            CLDShowRepostWindow();
            if (CLDRepostManager()) { CLDRepostRun([NSMutableSet set], 0, NO); return; }
            UIViewController *top = [CLDDownloader topViewController];
            UICollectionView *cv = CLDFindRepostList(top.view.window ?: top.view, 30);
            if (!cv) { CLDRepostFinish(CLDL(@"Не нашёл список репостов. Открой свой профиль, вкладку «Репосты», и запусти удаление оттуда.")); return; }
            CLDDeleteStep(cv, [NSMutableSet set], 0);
        });
    }];
}

#import "CLDTheme.h"

static NSString *CLDOfflineRowText(long long c) {
    if (!c) return CLDL(@"Как в TikTok");
    double mb = c * 10.0 / 3.0;
    NSString *size = mb >= 1000 ? [NSString stringWithFormat:CLDL(@"%.1f ГБ"), mb / 1000.0]
                                : [NSString stringWithFormat:CLDL(@"%.0f МБ"), mb];
    return [NSString stringWithFormat:CLDL(@"%lld видео · ~%@"), c, size];
}

@interface CLDOfflineFooter : UIView
@property (nonatomic) CGFloat w;
@end
@implementation CLDOfflineFooter {
    NSArray<NSNumber *> *_counts;
}
- (instancetype)initWithWidth:(CGFloat)w {
    if ((self = [super initWithFrame:CGRectMake(0, 0, w, 10)])) {
        _counts = @[@0, @1000, @2500, @5000, @100000];
        _w = w;
        [self build];
    }
    return self;
}
- (void)setWidth:(CGFloat)w { if (fabs(w - _w) < 0.5) return; _w = w; [self build]; }
- (void)build {
    for (UIView *v in self.subviews) [v removeFromSuperview];
    CGFloat w = _w, y = 22;
    UILabel *head = [UILabel new];
    head.text = CLDL(@"KYOTOK · БОЛЬШЕ ВИДЕО ОФЛАЙН");
    head.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    head.textColor = [UIColor.secondaryLabelColor colorWithAlphaComponent:0.9];
    head.frame = CGRectMake(20, y, w - 40, 16);
    [self addSubview:head];
    y += 24;
    UIView *card = [UIView new];
    card.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    card.layer.cornerRadius = 14;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    long long cur = CLDOfflineCount();
    CGFloat rh = 52, cw = w - 32;
    for (NSUInteger i = 0; i < _counts.count; i++) {
        long long c = _counts[i].longLongValue;
        UIButton *row = [UIButton buttonWithType:UIButtonTypeCustom];
        row.frame = CGRectMake(0, rh * i, cw, rh);
        row.tag = (NSInteger)i;
        [row addTarget:self action:@selector(tapRow:) forControlEvents:UIControlEventTouchUpInside];
        UILabel *t = [UILabel new];
        t.text = CLDOfflineRowText(c);
        t.font = [UIFont systemFontOfSize:16];
        t.textColor = UIColor.labelColor;
        t.frame = CGRectMake(16, 0, cw - 60, rh);
        [row addSubview:t];
        UIImageView *chk = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark"]];
        chk.tintColor = CLDTheme.shared.accentBright;
        chk.contentMode = UIViewContentModeScaleAspectFit;
        chk.frame = CGRectMake(cw - 42, rh / 2 - 11, 22, 22);
        chk.hidden = (c != cur);
        [row addSubview:chk];
        if (i) {
            UIView *sep = [UIView new];
            sep.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
            sep.frame = CGRectMake(16, rh * i, cw - 16, 0.5);
            [card addSubview:sep];
        }
        [card addSubview:row];
    }
    card.frame = CGRectMake(16, y, cw, rh * _counts.count);
    [self addSubview:card];
    y += rh * _counts.count + 10;
    UILabel *note = [UILabel new];
    note.text = CLDL(@"Сколько видео реально скачается — решает TikTok и сеть.");
    note.font = [UIFont systemFontOfSize:12];
    note.textColor = UIColor.tertiaryLabelColor;
    note.numberOfLines = 0;
    note.frame = CGRectMake(20, y, w - 40, [note sizeThatFits:CGSizeMake(w - 40, 80)].height);
    [self addSubview:note];
    y += note.frame.size.height + 22;
    CGRect fr = self.frame;
    BOOL grew = fabs(fr.size.height - y) > 0.5;
    fr.size = CGSizeMake(w, y);
    self.frame = fr;
    if (grew) {
        UIView *t = self.superview;
        while (t && ![t isKindOfClass:UITableView.class]) t = t.superview;
        if ([t isKindOfClass:UITableView.class] && ((UITableView *)t).tableFooterView == self) ((UITableView *)t).tableFooterView = self;
    }
}
- (void)tapRow:(UIButton *)b {
    CLDOfflineApply(_counts[(NSUInteger)b.tag].longLongValue);
    [[UISelectionFeedbackGenerator new] selectionChanged];
    [self build];
}
@end

static const void *kOfflineFooterKey = &kOfflineFooterKey;

%hook AWEOfflineVideoSettingViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try {
        UITableView *tv = CLDKV(self, @"tableView");
        if (![tv isKindOfClass:UITableView.class]) return;
        CGFloat w = tv.bounds.size.width;
        if (w < 1) return;
        CLDOfflineFooter *f = objc_getAssociatedObject(self, kOfflineFooterKey);
        if (!f) {
            f = [[CLDOfflineFooter alloc] initWithWidth:w];
            objc_setAssociatedObject(self, kOfflineFooterKey, f, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            tv.tableFooterView = f;
        } else if (fabs(f.w - w) > 0.5) {
            [f setWidth:w];
            tv.tableFooterView = f;
        } else if (tv.tableFooterView != f) {
            tv.tableFooterView = f;
        }
        UIView *root = ((UIViewController *)self).view;
        if (!tv.scrollEnabled) tv.scrollEnabled = YES;
        tv.alwaysBounceVertical = YES;
        CGFloat bottom = root.safeAreaInsets.bottom + 96;
        if (tv.contentInset.bottom < bottom) {
            UIEdgeInsets in = tv.contentInset;
            in.bottom = bottom;
            tv.contentInset = in;
        }
        for (UIView *up = tv.superview; up && up != root; up = up.superview)
            if ([up isKindOfClass:UIScrollView.class] && !((UIScrollView *)up).scrollEnabled) ((UIScrollView *)up).scrollEnabled = YES;
    } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    if (objc_getClass("AWEAwemeInteractionManager") && objc_getClass("AWEPlayInteractionAuthorElement")) {
        %init(PiPHooks);
        dispatch_async(dispatch_get_main_queue(), ^{ CLDPipWatchLifecycle(); });
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
