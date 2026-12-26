// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDLoc.h"
#import "CLDSafeKV.h"
#import "CLDTheme.h"
#import "CLDUISounds.h"

BOOL CLDModDisabled(void);

typedef NS_ENUM(NSInteger, CLDConfirmActionKind) {
    CLDConfirmLike,
    CLDConfirmFollow,
    CLDConfirmRepost,
};

@interface CLDActionConfirmation : NSObject
@property(nonatomic, weak) UIControl *control;
@property(nonatomic, weak) id target;
@property(nonatomic, weak) UIWindow *window;
@property(nonatomic, weak) UIView *container;
@property(nonatomic, weak) UIViewController *host;
@property(nonatomic, weak) UIAlertController *alert;
@property(nonatomic) SEL action;
@property(nonatomic) CLDConfirmActionKind kind;
@property(nonatomic) BOOL responderChain;
@property(nonatomic) BOOL registered;
@property(nonatomic) BOOL selected;
@property(nonatomic) NSInteger tag;
@property(nonatomic, copy) NSArray<NSString *> *appearance;
@property(nonatomic, copy) NSString *subject;
@property(nonatomic, copy) NSIndexPath *indexPath;
@end

@implementation CLDActionConfirmation
@end

static NSMapTable<UIWindow *, CLDActionConfirmation *> *gPending;
static CLDActionConfirmation *gReplaying;
static __weak UIControl *gAccessibleControl;

static NSString *CLDConfirmSetting(CLDConfirmActionKind kind) {
    switch (kind) {
        case CLDConfirmLike: return @"feature.confirmLike";
        case CLDConfirmFollow: return @"feature.confirmFollow";
        case CLDConfirmRepost: return @"feature.confirmRepost";
    }
    return nil;
}

static NSArray<NSString *> *CLDControlAppearance(UIControl *control) {
    NSString *title = [control isKindOfClass:UIButton.class] ? ((UIButton *)control).currentTitle : nil;
    id image = CLDSafeKV(control, @"imageNameString");
    return @[control.accessibilityIdentifier ?: @"", control.accessibilityLabel ?: @"",
        control.accessibilityValue ?: @"", title ?: @"", [image isKindOfClass:NSString.class] ? image : @""];
}

static BOOL CLDIsFeedLikeControl(UIControl *control) {
    id image = CLDSafeKV(control, @"imageNameString");
    NSString *name = [image isKindOfClass:NSString.class] ? [image lowercaseString] : @"";
    return [name containsString:@"like"] && ![name containsString:@"dislike"];
}

static BOOL CLDIsFollowControl(UIControl *control) {
    NSArray<NSString *> *appearance = CLDControlAppearance(control);
    NSString *identifier = appearance[0].lowercaseString;
    NSString *label = appearance[1].lowercaseString, *title = appearance[3].lowercaseString;
    NSArray *known = @[@"follow", @"подписаться", @"подписка", @"フォロー", @"フォローする"];
    NSArray *excluded = @[@"unfollow", @"following", @"follower", @"requested", @"отпис", @"フォロー中", @"フォロー解除", @"フォローを解除", @"フォローリクエスト"];
    for (NSString *part in excluded)
        if ([identifier containsString:part] || [label containsString:part] || [title containsString:part]) return NO;
    return [identifier containsString:@"follow"] || [known containsObject:title] || [known containsObject:label];
}

static BOOL CLDIsRepostControl(UIControl *control) {
    NSArray<NSString *> *appearance = CLDControlAppearance(control);
    NSString *identifier = appearance[0].lowercaseString;
    NSString *label = appearance[1].lowercaseString, *title = appearance[3].lowercaseString;
    NSArray *known = @[@"repost", @"репост", @"リポスト", @"再投稿"];
    NSArray *excluded = @[@"unrepost", @"reposted", @"remove", @"undo", @"отмен", @"удал", @"取り消", @"削除"];
    for (NSString *part in excluded)
        if ([identifier containsString:part] || [label containsString:part] || [title containsString:part]) return NO;
    return [identifier containsString:@"repost"] || [known containsObject:title] || [known containsObject:label];
}

static BOOL CLDMatchesConfirmation(UIControl *control, CLDConfirmActionKind kind) {
    switch (kind) {
        case CLDConfirmLike: return CLDIsFeedLikeControl(control);
        case CLDConfirmFollow: return CLDIsFollowControl(control);
        case CLDConfirmRepost: return CLDIsRepostControl(control);
    }
    return NO;
}

static NSString *CLDStableActionID(id object, NSArray<NSString *> *keys) {
    for (NSString *key in keys) {
        id value = CLDSafeKV(object, key);
        NSString *identifier = [value isKindOfClass:NSString.class] ? value :
            [value isKindOfClass:NSNumber.class] ? [value stringValue] : nil;
        if (identifier.length && identifier.length <= 160 && ![identifier isEqualToString:@"0"]) return identifier;
    }
    return nil;
}

static NSString *CLDActionSubjectFromObject(id object, CLDConfirmActionKind kind) {
    if (!object) return nil;
    NSArray *userIDs = @[@"userID", @"uid", @"userId"];
    NSArray *videoIDs = @[@"awemeID", @"awemeId", @"itemID"];
    NSString *identifier = kind == CLDConfirmFollow ? CLDStableActionID(object, userIDs) : CLDStableActionID(object, videoIDs);
    if (identifier) return identifier;
    if (kind == CLDConfirmFollow) {
        for (NSString *key in @[@"author", @"user", @"targetUser", @"profileUser", @"userModel"]) {
            identifier = CLDStableActionID(CLDSafeKV(object, key), userIDs);
            if (identifier) return identifier;
        }
    }
    for (NSString *key in @[@"aweme", @"awemeModel", @"currentAweme", @"viewModel", @"model", @"feedModel", @"cellModel", @"item"]) {
        id item = CLDSafeKV(object, key);
        id nested = CLDSafeKV(item, @"aweme") ?: CLDSafeKV(item, @"awemeModel");
        if (kind == CLDConfirmFollow) {
            identifier = CLDStableActionID(CLDSafeKV(item, @"author") ?: CLDSafeKV(item, @"user") ?:
                                           CLDSafeKV(nested, @"author") ?: item, userIDs);
        } else {
            identifier = CLDStableActionID(item, videoIDs) ?: CLDStableActionID(nested, videoIDs);
        }
        if (identifier) return identifier;
    }
    return nil;
}

static NSString *CLDActionSubject(UIControl *control, id target, CLDConfirmActionKind kind) {
    NSInteger depth = 0;
    for (UIResponder *node = control; node && depth < 12; node = node.nextResponder, depth++) {
        NSString *identifier = CLDActionSubjectFromObject(node, kind);
        if (identifier) return identifier;
        if ([node isKindOfClass:UIWindow.class]) break;
    }
    return CLDActionSubjectFromObject(target, kind);
}

static UIView *CLDActionContainer(UIControl *control, NSIndexPath **position) {
    UIView *cell = nil;
    for (UIView *view = control.superview; view; view = view.superview) {
        if ([view isKindOfClass:UITableViewCell.class] || [view isKindOfClass:UICollectionViewCell.class]) {
            if (!cell) cell = view;
        } else if (cell && [view isKindOfClass:UITableView.class] && [cell isKindOfClass:UITableViewCell.class]) {
            if (position) *position = [(UITableView *)view indexPathForCell:(UITableViewCell *)cell];
            break;
        } else if (cell && [view isKindOfClass:UICollectionView.class] && [cell isKindOfClass:UICollectionViewCell.class]) {
            if (position) *position = [(UICollectionView *)view indexPathForCell:(UICollectionViewCell *)cell];
            break;
        }
    }
    return cell ?: control.superview;
}

static UIViewController *CLDConfirmationHost(UIControl *control) {
    for (UIResponder *node = control; node; node = node.nextResponder) {
        if (![node isKindOfClass:UIViewController.class]) continue;
        UIViewController *controller = (UIViewController *)node;
        if (controller.viewIfLoaded.window == control.window) return controller;
    }
    return control.window.rootViewController;
}

static BOOL CLDControlIsVisible(UIControl *control, UIWindow *window) {
    if (!control || !window || control.window != window || !control.enabled || !window.isKeyWindow ||
        window.windowScene.activationState != UISceneActivationStateForegroundActive ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return NO;
    for (UIView *view = control; view && view != window; view = view.superview) {
        if (view.hidden || view.alpha < 0.02) return NO;
    }
    CGRect visible = [control convertRect:control.bounds toView:window];
    return !CGRectIsEmpty(visible) && CGRectIntersectsRect(window.bounds, visible);
}

static BOOL CLDActionIsRegistered(UIControl *control, id target, SEL action) {
    if (![control.allTargets containsObject:target]) return NO;
    NSString *name = NSStringFromSelector(action);
    UIControlEvents events = control.allControlEvents;
    for (NSUInteger bit = 0; events && bit < sizeof(UIControlEvents) * 8; bit++) {
        UIControlEvents event = (UIControlEvents)1 << bit;
        if ((events & event) == 0) continue;
        events &= ~event;
        if ([[control actionsForTarget:target forControlEvent:event] containsObject:name]) return YES;
    }
    return NO;
}

static BOOL CLDConfirmationStillValid(CLDActionConfirmation *request) {
    UIControl *control = request.control;
    id target = request.target;
    if (!CLDControlIsVisible(control, request.window) || request.host.viewIfLoaded.window != request.window ||
        !target || ![target respondsToSelector:request.action] ||
        ![CLDSettings.shared boolForKey:CLDConfirmSetting(request.kind)] ||
        !CLDMatchesConfirmation(control, request.kind) || request.selected != control.selected ||
        request.tag != control.tag || ![request.appearance isEqualToArray:CLDControlAppearance(control)]) return NO;
    if (request.responderChain && [control targetForAction:request.action withSender:control] != target) return NO;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (request.registered && !CLDActionIsRegistered(control, target, request.action)) return NO;
    NSIndexPath *position = nil;
    if (CLDActionContainer(control, &position) != request.container ||
        (request.indexPath != position && ![request.indexPath isEqual:position])) return NO;
    NSString *subject = CLDActionSubject(control, target, request.kind);
    return request.subject == subject || [request.subject isEqualToString:subject];
}

static BOOL CLDUserStartedAction(UIControl *control, UIEvent *event) {
    if (event) return event.type == UIEventTypeTouches || event.type == UIEventTypePresses;
    return gAccessibleControl == control || (control.tracking && control.touchInside);
}

static BOOL CLDIsReplaying(UIControl *control, SEL action, id target) {
    return gReplaying && gReplaying.control == control && gReplaying.action == action && gReplaying.target == target;
}

static void CLDAnnounceChangedAction(void) {
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,
        CLDLocalized(@"The item changed. Activate it again.", @"Элемент изменился. Нажмите ещё раз.", @"対象が変わりました。もう一度操作してください。"));
}

static void CLDSpawnSakuraBurst(UIView *anchor) {
    if (![CLDSettings.shared boolForKey:@"like.sakuraParticles"] || UIAccessibilityIsReduceMotionEnabled() ||
        NSProcessInfo.processInfo.lowPowerModeEnabled) return;
    UIWindow *window = anchor.window;
    if (!window) return;
    CGPoint center = [anchor convertPoint:CGPointMake(CGRectGetMidX(anchor.bounds), CGRectGetMidY(anchor.bounds)) toView:window];
    NSArray<UIColor *> *colors = @[[CLDTheme colorFromHex:0xFFB7D6], [CLDTheme colorFromHex:0xF185B0], [CLDTheme colorFromHex:0xE2BFD9]];
    for (NSInteger index = 0; index < 12; index++) {
        UIView *petal = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 9, 13)];
        petal.center = center;
        petal.backgroundColor = colors[(NSUInteger)index % colors.count];
        petal.layer.cornerRadius = 4.5;
        petal.userInteractionEnabled = NO;
        petal.accessibilityElementsHidden = YES;
        [window addSubview:petal];
        CGFloat direction = (CGFloat)index / 12 * 2 * M_PI + ((CGFloat)arc4random_uniform(40) - 20) * 0.01;
        CGFloat distance = 36 + arc4random_uniform(44);
        CGFloat rotation = ((CGFloat)arc4random_uniform(200) - 100) * 0.03;
        [UIView animateWithDuration:0.65 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            petal.center = CGPointMake(center.x + cos(direction) * distance, center.y + sin(direction) * distance - 18);
            petal.transform = CGAffineTransformRotate(CGAffineTransformMakeScale(0.6, 0.6), rotation);
            petal.alpha = 0;
        } completion:^(__unused BOOL finished) { [petal removeFromSuperview]; }];
    }
}

static void CLDConfirmText(CLDConfirmActionKind kind, NSString **title, NSString **body, NSString **action) {
    switch (kind) {
        case CLDConfirmLike:
            *title = CLDLocalized(@"Confirm like", @"Подтвердить лайк", @"「いいね」を確認");
            *body = CLDLocalized(@"Change your like on this video?", @"Изменить отметку «Нравится» у этого видео?", @"この動画の「いいね」を変更しますか？");
            *action = CLDLocalized(@"Confirm", @"Подтвердить", @"確認");
            break;
        case CLDConfirmFollow:
            *title = CLDLocalized(@"Confirm follow", @"Подтвердить подписку", @"フォローを確認");
            *body = CLDLocalized(@"Follow this creator?", @"Подписаться на этого автора?", @"このクリエイターをフォローしますか？");
            *action = CLDLocalized(@"Follow", @"Подписаться", @"フォロー");
            break;
        case CLDConfirmRepost:
            *title = CLDLocalized(@"Confirm repost", @"Подтвердить репост", @"リポストを確認");
            *body = CLDLocalized(@"Repost this video?", @"Сделать репост этого видео?", @"この動画をリポストしますか？");
            *action = CLDLocalized(@"Repost", @"Сделать репост", @"リポスト");
            break;
    }
}

static void CLDConfirmNativeAction(UIControl *control, SEL action, id originalTarget, CLDConfirmActionKind kind) {
    UIWindow *window = control.window;
    UIViewController *host = CLDConfirmationHost(control);
    if (!CLDControlIsVisible(control, window) || host.viewIfLoaded.window != window) return;
    if (!gPending) gPending = [NSMapTable weakToStrongObjectsMapTable];
    CLDActionConfirmation *pending = [gPending objectForKey:window];
    if (pending.alert && (pending.alert.presentingViewController || pending.host.presentedViewController == pending.alert)) return;
    if (pending) [gPending removeObjectForKey:window];
    if (host.presentedViewController || [host isKindOfClass:UIAlertController.class] || host.isBeingDismissed) return;
    id target = originalTarget ?: [control targetForAction:action withSender:control];
    if (!target || ![target respondsToSelector:action]) { CLDAnnounceChangedAction(); return; }

    CLDActionConfirmation *request = [CLDActionConfirmation new];
    request.control = control;
    request.target = target;
    request.window = window;
    request.host = host;
    request.kind = kind;
    request.action = action;
    request.responderChain = originalTarget == nil;
    request.registered = CLDActionIsRegistered(control, target, action);
    request.selected = control.selected;
    request.tag = control.tag;
    request.appearance = CLDControlAppearance(control);
    request.subject = CLDActionSubject(control, target, kind);
    NSIndexPath *position = nil;
    request.container = CLDActionContainer(control, &position);
    request.indexPath = position;
    if (position && !request.subject.length) { CLDAnnounceChangedAction(); return; }

    NSString *title = nil, *body = nil, *label = nil;
    CLDConfirmText(kind, &title, &body, &label);
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:body preferredStyle:UIAlertControllerStyleAlert];
    request.alert = alert;
    [gPending setObject:request forKey:window];
    UIAlertAction *cancel = [UIAlertAction actionWithTitle:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル")
        style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action) {
            UIWindow *scope = request.window;
            if (scope && [gPending objectForKey:scope] == request) [gPending removeObjectForKey:scope];
        }];
    [alert addAction:cancel];
    [alert addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        UIWindow *scope = request.window;
        if (!scope || [gPending objectForKey:scope] != request) return;
        [gPending removeObjectForKey:scope];
        if (!CLDConfirmationStillValid(request)) { CLDAnnounceChangedAction(); return; }
        UIControl *button = request.control;
        id currentTarget = request.target;
        if (!button || !currentTarget) return;
        CLDActionConfirmation *previous = gReplaying;
        gReplaying = request;
        @try { [button sendAction:request.action to:currentTarget forEvent:nil]; }
        @catch (__unused NSException *error) { CLDAnnounceChangedAction(); }
        @finally { gReplaying = previous; }
    }]];
    alert.preferredAction = cancel;
    alert.view.tintColor = CLDTheme.shared.accentBright;
    [host presentViewController:alert animated:YES completion:nil];
}

static void CLDCancelPendingConfirmations(UIScene *scene) {
    for (UIWindow *window in gPending.keyEnumerator.allObjects) {
        if (scene && window.windowScene != scene) continue;
        CLDActionConfirmation *request = [gPending objectForKey:window];
        [gPending removeObjectForKey:window];
        if (request.alert.presentingViewController) [request.alert dismissViewControllerAnimated:NO completion:nil];
    }
}

%group ConfirmFeed
%hook AWEFeedVideoButton
- (void)sendAction:(SEL)action to:(id)target forEvent:(UIEvent *)event {
    UIControl *control = (UIControl *)self;
    if (NSThread.isMainThread && CLDIsFeedLikeControl(control)) {
        BOOL replaying = CLDIsReplaying(control, action, target);
        BOOL userAction = CLDUserStartedAction(control, event);
        if (userAction && !replaying && [CLDSettings.shared boolForKey:CLDConfirmSetting(CLDConfirmLike)]) {
            CLDConfirmNativeAction(control, action, target, CLDConfirmLike);
            return;
        }
        %orig;
        if (replaying || userAction) {
            CLDSpawnSakuraBurst(control);
            CLDPlayUISound(CLDSoundLike);
        }
        return;
    }
    %orig;
}
%end
%end

%group ConfirmControls
%hook UIControl
- (BOOL)accessibilityActivate {
    if (!NSThread.isMainThread) return %orig;
    UIControl *previous = gAccessibleControl;
    gAccessibleControl = (UIControl *)self;
    @try { return %orig; }
    @finally { gAccessibleControl = previous; }
}
- (void)sendAction:(SEL)action to:(id)target forEvent:(UIEvent *)event {
    UIControl *control = (UIControl *)self;
    if (NSThread.isMainThread && !CLDIsReplaying(control, action, target) && CLDUserStartedAction(control, event)) {
        if ([CLDSettings.shared boolForKey:CLDConfirmSetting(CLDConfirmFollow)] && CLDIsFollowControl(control)) {
            CLDConfirmNativeAction(control, action, target, CLDConfirmFollow);
            return;
        }
        if ([CLDSettings.shared boolForKey:CLDConfirmSetting(CLDConfirmRepost)] && CLDIsRepostControl(control)) {
            CLDConfirmNativeAction(control, action, target, CLDConfirmRepost);
            return;
        }
    }
    %orig;
}
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    %init(ConfirmControls);
    if (objc_getClass("AWEFeedVideoButton")) %init(ConfirmFeed);
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *notifications = NSNotificationCenter.defaultCenter;
        [notifications addObserverForName:UISceneWillDeactivateNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(NSNotification *note) { CLDCancelPendingConfirmations(note.object); }];
        [notifications addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) { CLDCancelPendingConfirmations(nil); }];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
