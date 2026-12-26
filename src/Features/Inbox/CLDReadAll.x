// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDSafeKV.h"
#import "CLDLoc.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdatomic.h>
#import "CLDSettings.h"
#import "CLDRegistry.h"
#import "CLDLogger.h"
#import "CLDSheet.h"
#import "CLDDownloadHUD.h"

extern BOOL CLDGhostReadProtected(void);
extern id CLDGhostReadOperator(void);
BOOL CLDModDisabled(void);

static id CLDKV(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

static BOOL CLDReadAllOn(void) { return [CLDSettings.shared boolForKey:@"feature.readAll"]; }

typedef NS_ENUM(NSInteger, CLDInboxReadScope) {
    CLDInboxReadAsk,
    CLDInboxReadBoth,
    CLDInboxReadChats,
    CLDInboxReadActivity,
    CLDInboxReadLocal
};

static atomic_uint gReadEpoch, gReadIdentityChanges;
static __weak id gListFlow, gFlowSDK, gObservedReadOperator, gObservedReadSDK;
static NSString *gFlowUID, *gObservedReadUID;
static unsigned gFlowEpoch, gObservedReadEpoch;
static const void *kReadFlowUID = &kReadFlowUID;
static const void *kReadSDKUID = &kReadSDKUID;

static id CLDReadSDK(void) {
    id manager = CLDKV(NSClassFromString(@"IESIMIMSDKInstanceManager"), @"sharedInstance");
    return CLDKV(manager, @"currentSDK");
}

static NSString *CLDReadUID(void) {
    if (!NSThread.isMainThread || atomic_load(&gReadIdentityChanges) ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return nil;
    NSString *uid = CLDRegistry.shared.currentUID;
    Class cls = objc_getClass("AWEUserService");
    if (cls && class_getInstanceMethod(cls, NSSelectorFromString(@"currentLoginUser"))) {
        id native = CLDKV(CLDKV(cls, @"sharedService"), @"currentLoginUser");
        if (![uid isEqualToString:[CLDRegistry.shared uidFromUser:native]]) return nil;
    }
    return uid.length ? uid : nil;
}

static BOOL CLDReadCurrent(NSString *uid, unsigned epoch) {
    return CLDReadAllOn() && epoch == atomic_load(&gReadEpoch) && [uid isEqualToString:CLDReadUID()];
}

static NSString *CLDReadBoundUID(id source) {
    id value = CLDKV(source, @"accountUID") ?: CLDKV(source, @"accountUserID") ?: CLDKV(source, @"loginUserID");
    if ([value isKindOfClass:NSNumber.class]) return [value stringValue];
    return [value isKindOfClass:NSString.class] ? value : nil;
}

static id CLDActiveReadSDK(NSString *uid) {
    id sdk = CLDReadSDK();
    if (!uid || !sdk) return nil;
    NSString *owner = CLDReadBoundUID(sdk);
    if (owner && ![owner isEqualToString:uid]) return nil;
    NSString *bound = objc_getAssociatedObject(sdk, kReadSDKUID);
    if (bound && ![bound isEqualToString:uid] && !owner) return nil;
    if (![bound isEqualToString:uid]) objc_setAssociatedObject(sdk, kReadSDKUID, uid, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return sdk;
}

static void CLDCaptureReadFlow(id flow, id configuration) {
    NSString *uid = CLDReadUID();
    id sdk = CLDActiveReadSDK(uid);
    if (!uid || !sdk) return;
    NSString *owner = CLDReadBoundUID(configuration) ?: CLDReadBoundUID(flow);
    if (owner && ![owner isEqualToString:uid]) return;
    NSString *bound = objc_getAssociatedObject(flow, kReadFlowUID);
    if (bound && ![bound isEqualToString:uid] && !owner) return;
    objc_setAssociatedObject(flow, kReadFlowUID, uid, OBJC_ASSOCIATION_COPY_NONATOMIC);
    gListFlow = flow;
    gFlowSDK = sdk;
    gFlowUID = uid;
    gFlowEpoch = atomic_load(&gReadEpoch);
}

%hook TTKIMFlowConversationListFlowAdapter
- (id)makeDataControllerWithConfiguration:(id)configuration {
    CLDCaptureReadFlow(self, configuration);
    return %orig;
}
- (void)firstWithConfiguration:(id)configuration completion:(id)completion {
    CLDCaptureReadFlow(self, configuration);
    %orig;
}
%end

%group CLDReadIdentity
%hook AWEUserService
- (void)updateCurrentUser:(id)user {
    NSString *next = [CLDRegistry.shared uidFromUser:user];
    NSString *before = NSThread.isMainThread ? CLDRegistry.shared.currentUID : nil;
    if (next.length && [next isEqualToString:before]) {
        %orig;
        return;
    }
    atomic_fetch_add(&gReadIdentityChanges, 1);
    atomic_fetch_add(&gReadEpoch, 1);
    @try { %orig; } @finally { atomic_fetch_sub(&gReadIdentityChanges, 1); }
}
%end
%end

static id CLDShared(NSString *cls) {
    return CLDKV(NSClassFromString(cls), @"sharedInstance");
}

static NSNumber *CLDReadNumber(id value) {
    if ([value isKindOfClass:NSNumber.class]) {
        long long val = [value longLongValue];
        return val >= 0 && val == [value doubleValue] ? @(val) : nil;
    }
    if (![value isKindOfClass:NSString.class] || ![value length] || [value length] > 18) return nil;
    static NSCharacterSet *nondigits;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ nondigits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet; });
    if ([value rangeOfCharacterFromSet:nondigits].location != NSNotFound) return nil;
    return @([value longLongValue]);
}

static NSOrderedSet<NSNumber *> *CLDNoticeFilters(id manager) {
    NSMutableOrderedSet<NSNumber *> *out = [NSMutableOrderedSet orderedSet];
    id service = CLDKV(manager, @"countService");
    id dict = CLDKV(service, @"inboxFilterGroupsDict");
    if ([dict isKindOfClass:NSDictionary.class]) {
        for (id k in (NSDictionary *)dict) {
            NSNumber *group = CLDReadNumber(k);
            if (group) [out addObject:group];
        }
    }
    id arr = CLDKV(service, @"inboxFilterGroupsArray");
    if ([arr isKindOfClass:NSArray.class]) {
        for (id o in (NSArray *)arr) {
            NSNumber *group = CLDReadNumber(o) ?: CLDReadNumber(CLDKV(o, @"filterType"));
            if (group) [out addObject:group];
        }
    }
    return out;
}

static Method CLDReadMethod(id receiver, SEL action, const char *returns, const char *arguments) {
    if (!receiver) return NULL;
    Method method = class_getInstanceMethod(object_getClass(receiver), action);
    if (!method || method_getNumberOfArguments(method) != 2 + strlen(arguments)) return NULL;
    char type[24] = {0};
    method_getReturnType(method, type, sizeof type);
    if (!type[0] || !strchr(returns, type[0])) return NULL;
    for (unsigned i = 0; arguments[i]; ++i) {
        method_getArgumentType(method, 2 + i, type, sizeof type);
        switch (arguments[i]) {
            case '@': if (type[0] != '@') return NULL; break;
            case '?': if (type[0] != '@' || type[1] != '?') return NULL; break;
            case 'b': if (type[0] != 'B' && type[0] != 'c') return NULL; break;
            case 'i': if (!type[0] || !strchr("sSiIlLqQ", type[0])) return NULL; break;
        }
    }
    return method;
}

static void CLDObserveReadOperator(id op, id conversation) {
    NSString *uid = CLDReadUID();
    id sdk = CLDActiveReadSDK(uid);
    if (!uid || !sdk) return;
    NSString *bound = CLDReadBoundUID(op) ?: CLDReadBoundUID(conversation);
    if (bound && ![bound isEqualToString:uid]) return;
    if (!bound) {
        id identifier = CLDKV(conversation, @"conversationID") ?: CLDKV(conversation, @"conversationId") ?: CLDKV(conversation, @"identifier");
        if (![identifier isKindOfClass:NSString.class] || [identifier length] > 100) return;
        id peer = CLDKV(conversation, @"peerID") ?: CLDKV(conversation, @"peerUserID");
        if ([peer isKindOfClass:NSNumber.class]) peer = [peer stringValue];
        if (![peer isKindOfClass:NSString.class] || ![peer length] || [peer isEqualToString:uid]) return;
        NSArray<NSString *> *parts = [identifier componentsSeparatedByString:@":"];
        if (parts.count != 4 || !CLDReadNumber(parts[0]) || !CLDReadNumber(parts[1])) return;
        BOOL directed = ([parts[2] isEqualToString:uid] && [parts[3] isEqualToString:peer]) ||
                        ([parts[3] isEqualToString:uid] && [parts[2] isEqualToString:peer]);
        if (!directed) return;
    }
    gObservedReadOperator = op;
    gObservedReadSDK = sdk;
    gObservedReadUID = uid;
    gObservedReadEpoch = atomic_load(&gReadEpoch);
}

%group CLDReadObserveOperator
%hook TIMMessageMarkAsReadOperator
- (void)clientMarkConversationAsRead:(id)conversation sendToServer:(BOOL)send {
    CLDObserveReadOperator(self, conversation);
    %orig;
}
%end
%end

static BOOL CLDReadActivity(NSString *uid, unsigned epoch) {
    BOOL submitted = NO;
    id manager = CLDShared(@"TTKNoticeUnreadCountManager");
    SEL markFilter = NSSelectorFromString(@"markReadForFilter:");
    NSOrderedSet<NSNumber *> *filters = CLDNoticeFilters(manager);
    if (CLDReadMethod(manager, markFilter, "v", "i")) {
        for (NSNumber *f in filters) {
            if (!CLDReadCurrent(uid, epoch)) return submitted;
            @try { ((void (*)(id, SEL, long long))objc_msgSend)(manager, markFilter, f.longLongValue); submitted = YES; }
            @catch (__unused NSException *e) {}
        }
    }

    id service = CLDKV(manager, @"countService");
    id groupsDict = CLDKV(service, @"countModelDict");
    SEL markGroup = NSSelectorFromString(@"markReadNotice:");
    SEL unreadOf = NSSelectorFromString(@"getNoticeUnreadCountWithGroup:");
    if ([groupsDict isKindOfClass:NSDictionary.class] && CLDReadMethod(manager, markGroup, "v", "i")) {
        BOOL hasCounts = CLDReadMethod(service, unreadOf, "q", "i") != NULL;
        for (id k in [(NSDictionary *)groupsDict allKeys]) {
            if (!CLDReadCurrent(uid, epoch)) return submitted;
            NSNumber *group = CLDReadNumber(k);
            if (!group) continue;
            @try {
                if (hasCounts && ((long long (*)(id, SEL, long long))objc_msgSend)(service, unreadOf, group.longLongValue) <= 0) continue;
                ((void (*)(id, SEL, long long))objc_msgSend)(manager, markGroup, group.longLongValue);
                submitted = YES;
            } @catch (__unused NSException *e) {}
        }
    }

    id entranceDict = CLDKV(service, @"entranceCountModelDict");
    SEL markEntrance = NSSelectorFromString(@"markReadEntranceID:subEntranceKey:");
    if ([entranceDict isKindOfClass:NSDictionary.class] && CLDReadMethod(manager, markEntrance, "v", "i@")) {
        NSMutableArray *models = [NSMutableArray array];
        for (id v in [(NSDictionary *)entranceDict allValues]) {
            if ([v isKindOfClass:NSDictionary.class]) [models addObjectsFromArray:[(NSDictionary *)v allValues]];
            else if ([v isKindOfClass:NSArray.class]) [models addObjectsFromArray:v];
            else if (v) [models addObject:v];
        }
        NSMutableSet *seen = [NSMutableSet set];
        for (id m in models) {
            if (!CLDReadCurrent(uid, epoch)) return submitted;
            NSNumber *eid = CLDReadNumber(CLDKV(m, @"entranceID") ?: CLDKV(m, @"entranceId"));
            NSNumber *unread = CLDReadNumber(CLDKV(m, @"unreadCount"));
            if (!eid || (unread && unread.longLongValue == 0)) continue;
            id sub = CLDKV(m, @"subEntranceKey");
            if (![sub isKindOfClass:NSString.class]) sub = nil;
            NSArray *key = @[eid, sub ?: NSNull.null];
            if ([seen containsObject:key]) continue;
            [seen addObject:key];
            @try { ((void (*)(id, SEL, long long, id))objc_msgSend)(manager, markEntrance, eid.longLongValue, sub); submitted = YES; }
            @catch (__unused NSException *e) {}
        }
    }
    for (NSString *cn in @[@"TTKInboxNewFollowersPreloadManager", @"TTKInboxActivityPreloadManager"]) {
        if (!CLDReadCurrent(uid, epoch)) return submitted;
        id pm = CLDKV(NSClassFromString(cn), @"sharedManager");
        SEL mr = NSSelectorFromString(@"markReadForCachedNoticeIfNeeded");
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        if (CLDReadMethod(pm, mr, "v", "")) @try { ((void (*)(id, SEL))objc_msgSend)(pm, mr); } @catch (__unused NSException *e) {}
    }

    return submitted;
}

static id CLDCurrentReadOperator(id sdk, NSString *uid, unsigned epoch, SEL action) {
    id proxy = CLDKV(sdk, @"sdkProxy");
    if (sdk) {
        for (id parent in @[sdk, proxy ?: sdk, CLDKV(sdk, @"messageManager") ?: sdk]) {
            for (NSString *key in @[@"markAsReadOperator", @"messageMarkAsReadOperator", @"readOperator"]) {
                id candidate = CLDKV(parent, key);
                NSString *owner = CLDReadBoundUID(candidate);
                if ((!owner || [owner isEqualToString:uid]) && CLDReadMethod(candidate, action, "q", "b")) return candidate;
            }
        }
    }
    id fallback = CLDGhostReadOperator();
    if (!CLDReadMethod(fallback, action, "q", "b")) return nil;
    if ([uid isEqualToString:CLDReadBoundUID(fallback)]) return fallback;
    if (fallback == gObservedReadOperator && sdk == gObservedReadSDK &&
        epoch == gObservedReadEpoch && [uid isEqualToString:gObservedReadUID]) return fallback;
    return nil;
}

static NSString *CLDReadChats(NSString *uid, unsigned epoch, BOOL localChats) {
    id sdk = CLDActiveReadSDK(uid);
    id proxy = CLDKV(sdk, @"sdkProxy");
    SEL all = NSSelectorFromString(@"clientMarkAllConversationsAsReadWithSendToServer:");
    id op = CLDCurrentReadOperator(sdk, uid, epoch, all);
    localChats = localChats || CLDGhostReadProtected();
    NSString *queued = CLDLocalized(@"Chat read request submitted", @"Запрос на прочтение чатов отправлен", @"チャットの既読リクエストを送信しました");
    if (op && CLDActiveReadSDK(uid) == sdk && CLDReadCurrent(uid, epoch)) {
        @try {
            long long changed = ((long long (*)(id, SEL, BOOL))objc_msgSend)(op, all, !localChats);
            if (changed >= 0) {
                if (!localChats) return queued;
                NSString *format = CLDLocalized(@"Chats marked on this device: %lld", @"Чатов отмечено на устройстве: %lld", @"端末内で既読にしたチャット：%lld件");
                return [NSString stringWithFormat:format, changed];
            }
        } @catch (__unused NSException *e) {}
    }
    if (localChats || CLDGhostReadProtected() || !sdk || !CLDReadCurrent(uid, epoch)) return nil;
    id reader = CLDShared(@"AWEIMMessageAddedReadManager");
    SEL list = NSSelectorFromString(@"conversationsWithInboxes:");
    SEL batch = NSSelectorFromString(@"batchMarkConversationsAsReadWithConversationIDs:completion:");
    if (CLDReadMethod(reader, batch, "v", "@?") && CLDReadMethod(proxy, list, "@", "@")) {
        NSMutableOrderedSet<NSString *> *ids = [NSMutableOrderedSet orderedSet];
        @try {
            for (NSArray *boxes in @[@[@0, @1, @2], @[@0]]) {
                id rows = ((id (*)(id, SEL, id))objc_msgSend)(proxy, list, boxes);
                if (![rows isKindOfClass:NSArray.class] || ![rows count]) continue;
                for (id row in rows) {
                    id unread = CLDKV(row, @"unreadCount");
                    id cid = CLDKV(row, @"identifier") ?: CLDKV(row, @"conversationID") ?: CLDKV(row, @"conversationId");
                    if ([cid isKindOfClass:NSString.class] && [cid length] &&
                        [unread isKindOfClass:NSNumber.class] && [unread longLongValue] > 0) [ids addObject:cid];
                }
                break;
            }
            if (ids.count && CLDActiveReadSDK(uid) == sdk && !CLDGhostReadProtected() && CLDReadCurrent(uid, epoch)) {
                ((void (*)(id, SEL, id, id))objc_msgSend)(reader, batch, ids.array, ^{});
                return queued;
            }
        } @catch (__unused NSException *e) {}
    }
    id flow = gListFlow;
    SEL mark = NSSelectorFromString(@"markAllReadWithCompletion:");
    if (flow && gFlowSDK == sdk && gFlowEpoch == epoch && [uid isEqualToString:gFlowUID] &&
        CLDActiveReadSDK(uid) == sdk && !CLDGhostReadProtected() && CLDReadCurrent(uid, epoch) && CLDReadMethod(flow, mark, "v", "?")) {
        @try {
            ((void (*)(id, SEL, id))objc_msgSend)(flow, mark, ^{});
            return queued;
        } @catch (__unused NSException *e) {}
    }
    return nil;
}

static void CLDReadAllNow(CLDInboxReadScope scope, NSString *uid, unsigned epoch, BOOL localWhenAsked) {
    if (!CLDReadCurrent(uid, epoch)) return;
    BOOL chats = scope == CLDInboxReadBoth || scope == CLDInboxReadChats || scope == CLDInboxReadLocal;
    BOOL activity = scope == CLDInboxReadBoth || scope == CLDInboxReadActivity;
    BOOL local = localWhenAsked || scope == CLDInboxReadLocal || CLDGhostReadProtected();
    BOOL activitySubmitted = activity && CLDReadActivity(uid, epoch);
    NSString *chatResult = chats ? CLDReadChats(uid, epoch, local) : nil;
    if (!CLDReadCurrent(uid, epoch)) return;
    CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
    if (!chatResult && !activitySubmitted) {
        NSString *retry = local && chats
            ? CLDLocalized(@"Open a chat in Inbox and try again", @"Открой чат во «Входящих» и повтори", @"受信トレイでチャットを開いて再試行してください")
            : CLDLocalized(@"Open Inbox and try again", @"Открой «Входящие» и повтори", @"受信トレイを開いて再試行してください");
        [hud failWithTitle:retry];
        return;
    }
    NSMutableArray<NSString *> *results = [NSMutableArray array];
    if (chats) [results addObject:chatResult ?: CLDLocalized(@"Chat read controls unavailable", @"Отметка прочтения чатов недоступна", @"チャットを既読にする操作が利用できません")];
    if (activity) [results addObject:activitySubmitted
        ? CLDLocalized(@"Activity read requests submitted", @"Запросы на прочтение уведомлений отправлены", @"通知の既読リクエストを送信しました")
        : CLDLocalized(@"Activity read controls unavailable", @"Отметка прочтения уведомлений недоступна", @"通知を既読にする操作が利用できません")];
    [hud finishWithTitle:results.firstObject subtitle:results.count > 1 ? results.lastObject : nil];
}

static void CLDAskReadAll(UIView *source) {
    if (!source.window || !CLDReadAllOn()) return;
    NSString *uid = CLDReadUID();
    UIViewController *top = source.window.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!uid || !top || [top isKindOfClass:CLDSheet.class]) return;
    unsigned epoch = atomic_load(&gReadEpoch);
    BOOL ghost = CLDGhostReadProtected();
    NSInteger preferred = [CLDSettings.shared integerForKey:@"inbox.readAllScope"];
    if (preferred < CLDInboxReadAsk || preferred > CLDInboxReadLocal) preferred = CLDInboxReadAsk;
    NSArray<NSString *> *names = @[
        CLDLocalized(@"Chats and activity", @"Чаты и уведомления", @"チャットと通知"),
        CLDLocalized(@"Chats only", @"Только чаты", @"チャットのみ"),
        CLDLocalized(@"Activity only", @"Только уведомления", @"通知のみ"),
        CLDLocalized(@"Chats on this device", @"Чаты на этом устройстве", @"この端末内のチャット")
    ];
    NSString *title = CLDLocalized(@"Mark as read", @"Отметить прочитанным", @"既読にする");
    NSString *localNote = CLDLocalized(@"Chat read receipts stay on this device.",
        @"Отметки о прочтении чатов остаются на устройстве.", @"チャットの既読情報はこの端末内に留まります。");
    NSString *mixedNote = CLDLocalized(@"Chat receipts stay on this device. Activity read status syncs to your TikTok account.",
        @"Отметки в чатах остаются на устройстве, прочтение уведомлений синхронизируется с TikTok.",
        @"チャットの既読情報は端末内に留まり、通知の既読状態はTikTokに同期されます。");
    NSString *syncNote = CLDLocalized(@"TikTok updates read status on your account.",
        @"TikTok обновит статус прочтения в аккаунте.", @"TikTokがアカウントの既読状態を更新します。");
    __weak UIWindow *window = source.window;
    void (^read)(CLDInboxReadScope) = ^(CLDInboxReadScope scope) {
        UIWindow *expectedWindow = window;
        if (!expectedWindow || (expectedWindow.windowScene &&
            expectedWindow.windowScene.activationState != UISceneActivationStateForegroundActive)) return;
        @try { CLDReadAllNow(scope, uid, epoch, ghost); }
        @catch (__unused NSException *e) { CLDLog(@"read all: operation interrupted"); }
    };
    if (preferred == CLDInboxReadAsk) {
        [CLDSheet showActionsFrom:top title:title subtitle:ghost ? mixedNote : nil actions:names
                         symbols:@[@"checkmark.circle", @"bubble.left.and.bubble.right", @"bell", @"iphone"]
                     destructive:-1 onPick:^(NSInteger index) {
            if (index >= 0 && index < (NSInteger)names.count) read((CLDInboxReadScope)(index + 1));
        }];
    } else {
        NSString *note = syncNote;
        if (preferred == CLDInboxReadLocal || (ghost && preferred == CLDInboxReadChats)) note = localNote;
        if (ghost && preferred == CLDInboxReadBoth) note = mixedNote;
        [CLDSheet showConfirmFrom:top title:names[(NSUInteger)preferred - 1] message:note confirmTitle:title
                      cancelTitle:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル")
                       onConfirm:^{ read((CLDInboxReadScope)preferred); }];
    }
}

@interface CLDReadAllPress : NSObject
@end
@implementation CLDReadAllPress
+ (instancetype)shared {
    static CLDReadAllPress *p;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [CLDReadAllPress new]; });
    return p;
}
- (void)pressed:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) CLDAskReadAll(g.view);
}
@end

static const void *kPressKey = &kPressKey;

static NSString *CLDTabTitleOf(UIView *btn) {
    id l = CLDKV(CLDKV(btn, @"contentView"), @"textLabel");
    NSString *t = [l isKindOfClass:UILabel.class] ? ((UILabel *)l).text : nil;
    if (!t.length && [btn isKindOfClass:UIButton.class]) t = ((UIButton *)btn).titleLabel.text;
    if (!t.length) {
        for (UIView *s in btn.subviews)
            for (UIView *x in s.subviews)
                if ([x isKindOfClass:UILabel.class] && ((UILabel *)x).text.length > 2) { t = ((UILabel *)x).text; break; }
    }
    return t.lowercaseString ?: @"";
}

static BOOL CLDIsInboxTitle(NSString *title) {
    NSString *label = [[title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] lowercaseString];
    for (NSString *inbox in @[@"входящие", @"inbox", @"受信トレイ"]) {
        if ([label isEqualToString:inbox] || [label hasPrefix:[inbox stringByAppendingString:@","]] ||
            [label hasPrefix:[inbox stringByAppendingString:@"，"]]) return YES;
    }
    return NO;
}

static NSString *CLDDeepTitle(UIView *v, int depth) {
    if ([v isKindOfClass:UILabel.class] && ((UILabel *)v).text.length > 2) return ((UILabel *)v).text;
    if (depth <= 0) return nil;
    for (UIView *s in v.subviews) { NSString *t = CLDDeepTitle(s, depth - 1); if (t) return t; }
    return nil;
}

static void CLDSetPress(UIView *v, BOOL on) {
    UILongPressGestureRecognizer *lp = objc_getAssociatedObject(v, kPressKey);
    if (!lp) {
        if (!on) return;
        lp = [[UILongPressGestureRecognizer alloc] initWithTarget:CLDReadAllPress.shared action:@selector(pressed:)];
        lp.minimumPressDuration = 0.5;
        [v addGestureRecognizer:lp];
        objc_setAssociatedObject(v, kPressKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    lp.enabled = on;
}

static void CLDReadAllAttach(UIView *bar) {
    BOOL on = CLDReadAllOn();
    static Class itemCls;
    if (!itemCls) itemCls = NSClassFromString(@"CLDM3Item");
    for (UIView *v in bar.subviews) {
        NSString *n = NSStringFromClass(v.class);
        if ([n containsString:@"TabBarButton"] && ![n containsString:@"Plus"])
            CLDSetPress(v, on && (CLDIsInboxTitle(CLDTabTitleOf(v)) || CLDIsInboxTitle(v.accessibilityLabel)));
        for (UIView *it in v.subviews) {
            if (!itemCls || ![it isKindOfClass:itemCls]) continue;
            CLDSetPress(it, on && [CLDKV(it, @"role") isEqual:@2]);
        }
    }
}

%hook TTKTabBar
- (void)layoutSubviews {
    %orig;
    @try { CLDReadAllAttach((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

static void CLDReadAllAttachSystem(UIView *root, int depth) {
    static Class tabBtn;
    if (!tabBtn) tabBtn = NSClassFromString(@"_UITabButton");
    if (tabBtn && [root isKindOfClass:tabBtn]) {
        BOOL inbox = CLDIsInboxTitle(root.accessibilityLabel) || CLDIsInboxTitle(CLDDeepTitle(root, 5));
        CLDSetPress(root, inbox && CLDReadAllOn());
        return;
    }
    if (depth <= 0) return;
    for (UIView *s in root.subviews) CLDReadAllAttachSystem(s, depth - 1);
}

%hook TTKFakeTabBar
- (void)layoutSubviews {
    %orig;
    @try { CLDReadAllAttachSystem((UIView *)self, 6); } @catch (__unused NSException *e) {}
}
%end

%ctor {
    if (CLDModDisabled()) return;
    %init;
    Class reader = objc_getClass("TIMMessageMarkAsReadOperator");
    if (reader && class_getInstanceMethod(reader, NSSelectorFromString(@"clientMarkConversationAsRead:sendToServer:"))) {
        %init(CLDReadObserveOperator);
    }
    Class owner = objc_getClass("AWEUserService");
    Method update = owner ? class_getInstanceMethod(owner, NSSelectorFromString(@"updateCurrentUser:")) : NULL;
    if (update && method_getNumberOfArguments(update) == 3) {
        char result[8] = {0}, argument[8] = {0};
        method_getReturnType(update, result, sizeof result);
        method_getArgumentType(update, 2, argument, sizeof argument);
        if (result[0] == 'v' && argument[0] == '@') {
            %init(CLDReadIdentity);
        }
    }
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification object:nil
        queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) { atomic_fetch_add(&gReadEpoch, 1); }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
