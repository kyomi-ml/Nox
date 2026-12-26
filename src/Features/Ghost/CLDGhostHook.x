// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <os/lock.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDAvatarHook.h"
#import "CLDLogger.h"
#import "CLDRegistry.h"

static BOOL CLDGhostFor(NSString *kind) {
    if (![CLDSettings.shared boolForKey:@"feature.ghost"]) return NO;
    id v = [CLDSettings.shared objectForKey:[@"ghost." stringByAppendingString:kind]];
    return ![v respondsToSelector:@selector(boolValue)] || [v boolValue];
}

BOOL CLDGhostReadProtected(void) { return CLDGhostFor(@"read"); }

static os_unfair_lock gGhostLock = OS_UNFAIR_LOCK_INIT;
static __weak id gReadOperator;
static void CLDRememberReadOperator(id op) {
    os_unfair_lock_lock(&gGhostLock);
    gReadOperator = op;
    os_unfair_lock_unlock(&gGhostLock);
}

id CLDGhostReadOperator(void) {
    os_unfair_lock_lock(&gGhostLock);
    id result = gReadOperator;
    os_unfair_lock_unlock(&gGhostLock);
    return result;
}
static BOOL CLDKeepDeleted(void) { return [CLDSettings.shared boolForKey:@"feature.keepDeleted"]; }

static void CLDGhostNote(NSString *what) {
    static NSMutableSet *seen;
    os_unfair_lock_lock(&gGhostLock);
    if (!seen) seen = [NSMutableSet set];
    BOOL first = ![seen containsObject:what];
    if (first) [seen addObject:what];
    os_unfair_lock_unlock(&gGhostLock);
    if (first) CLDLog(@"ghost: %@ not sent", what);
}

#pragma mark - read

%hook TIMMessageMarkAsReadOperator
- (void)clientMarkConversationAsRead:(id)c sendToServer:(BOOL)server {
    CLDRememberReadOperator(self);
    if (server && CLDGhostFor(@"read")) { CLDGhostNote(@"read"); server = NO; }
    %orig(c, server);
}
- (void)clientMarkConversationAsRead:(id)c tillMessagePullIndex:(long long)idx serverMessageID:(long long)mid sendToServer:(BOOL)server {
    CLDRememberReadOperator(self);
    if (server && CLDGhostFor(@"read")) { CLDGhostNote(@"read"); server = NO; }
    %orig(c, idx, mid, server);
}
- (long long)clientMarkAllConversationsAsReadWithSendToServer:(BOOL)server {
    CLDRememberReadOperator(self);
    if (server && CLDGhostFor(@"read")) { CLDGhostNote(@"read all"); server = NO; }
    return %orig(server);
}
- (void)clientBatchMarkConversationsAsRead:(id)c sendToServer:(BOOL)server {
    CLDRememberReadOperator(self);
    if (server && CLDGhostFor(@"read")) { CLDGhostNote(@"read"); server = NO; }
    %orig(c, server);
}
- (void)p_clientUpdateReadIndexWithEntry:(id)e context:(id)ctx currentReadIndex:(long long)ri currentContentReadIndex:(long long)cri oldFakeUnreadCount:(long long)n sendToServer:(BOOL)server {
    CLDRememberReadOperator(self);
    if (server && CLDGhostFor(@"read")) { CLDGhostNote(@"read"); server = NO; }
    %orig(e, ctx, ri, cri, n, server);
}
- (void)p_clientBatchUpdateReadIndexWithUpdate:(id)u context:(id)ctx cidToOldFakeUnreadCountMap:(id)map sendToServer:(BOOL)server {
    CLDRememberReadOperator(self);
    if (server && CLDGhostFor(@"read")) { CLDGhostNote(@"read"); server = NO; }
    %orig(u, ctx, map, server);
}
- (void)p_sendBatchMarkReadRequestWithUpdate:(id)u context:(id)ctx cidToOldFakeUnreadCountMap:(id)map {
    if (CLDGhostFor(@"read")) { CLDGhostNote(@"read batch"); return; }
    %orig;
}
%end

#pragma mark - typing

%hook TIMInputStatusManager
- (void)sendInputStatusWithConversationID:(id)cid inputStatus:(int)status {
    if (CLDGhostFor(@"typing")) { CLDGhostNote(@"typing"); return; }
    %orig;
}
%end

%hook TIMOInputStatusManager
- (void)sendInputStatusWithConversationID:(id)cid inputStatus:(int)status {
    if (CLDGhostFor(@"typing")) { CLDGhostNote(@"typing"); return; }
    %orig;
}
%end

#pragma mark - online

%hook AWEIMActivityStatusReportManager
- (BOOL)p_enableReportOnlineStatus {
    return CLDGhostFor(@"online") ? NO : %orig;
}
- (void)p_reportOnlineIfNeededWithScene:(unsigned long long)scene {
    if (CLDGhostFor(@"online")) { CLDGhostNote(@"online"); return; }
    %orig;
}
- (void)p_reportActivityStatusIfNeededWithParams:(id)params {
    if (CLDGhostFor(@"online")) { CLDGhostNote(@"online"); return; }
    %orig;
}
- (void)p_reportActivityStatusWithParams:(id)params {
    if (CLDGhostFor(@"online")) { CLDGhostNote(@"online"); return; }
    %orig;
}
- (void)reportActivityStatusForRegularIfNeeded {
    if (CLDGhostFor(@"online")) return;
    %orig;
}
- (void)reportActivityStatusForColdLaunchIfNeeded {
    if (CLDGhostFor(@"online")) return;
    %orig;
}
- (void)reportActivityStatusForSwitchAccountIfNeeded {
    if (CLDGhostFor(@"online")) return;
    %orig;
}
%end

%hook AWEIMActivityStatusReportNetworkService
+ (void)requestReportCurrentUserActivityStatusWithType:(unsigned long long)type sceneType:(unsigned long long)scene onCompletion:(id)completion {
    if (CLDGhostFor(@"online")) { CLDGhostNote(@"online (request)"); return; }
    %orig;
}
%end

#pragma mark - story views

%hook TTKStoryNetworkService
+ (void)reportStoryViewedWithStoryID:(id)sid uid:(id)uid completion:(id)completion {
    @try { CLDStoryNoteWatched(uid); } @catch (__unused NSException *e) {}
    if (CLDGhostFor(@"story")) { CLDGhostNote(@"story view"); return; }
    %orig;
}
+ (void)reportStoryViewedWithStoryID:(id)sid uid:(id)uid unlocked:(id)unlocked completion:(id)completion {
    @try { CLDStoryNoteWatched(uid); } @catch (__unused NSException *e) {}
    if (CLDGhostFor(@"story")) { CLDGhostNote(@"story view"); return; }
    %orig;
}
%end

#pragma mark - profile visits

%hook TTKProfileViewsVisitor
- (BOOL)p_shouldReportProfileView {
    return CLDGhostFor(@"profile") ? NO : %orig;
}
- (BOOL)p_shouldReportHasVeiwedProfileForUser:(id)user {
    return CLDGhostFor(@"profile") ? NO : %orig;
}
- (void)reportProfileView {
    if (CLDGhostFor(@"profile")) { CLDGhostNote(@"profile visit"); return; }
    %orig;
}
%end

#pragma mark - deleted messages

static NSString * const kKeptKey = @"deleted.kept";
static const void *kKeptMsgKey = &kKeptMsgKey;
static const void *kDimmedKey = &kDimmedKey;

static id CLDKV(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

static NSString *CLDMsgID(id msg) {
    id sid = CLDKV(msg, @"serverMessageID");
    if ([sid respondsToSelector:@selector(longLongValue)] && [sid longLongValue] > 0) return [sid description];
    id mid = CLDKV(msg, @"messageID");
    return [mid isKindOfClass:NSString.class] && [(NSString *)mid length] ? mid : nil;
}

static NSMutableOrderedSet<NSString *> *CLDKeptIDs(void) {
    static NSMutableOrderedSet *set;
    if (!set) {
        NSArray *a = [CLDSettings.shared objectForKey:kKeptKey];
        set = [NSMutableOrderedSet orderedSetWithArray:[a isKindOfClass:NSArray.class] ? a : @[]];
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    return set;
}

static void CLDRememberKept(id msg) {
    if (!msg) return;
    objc_setAssociatedObject(msg, kKeptMsgKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSString *mid = CLDMsgID(msg);
    if (!mid) return;
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDRememberKept(msg); });
        return;
    }
    NSMutableOrderedSet *set = CLDKeptIDs();
    if ([set containsObject:mid]) return;
    [set addObject:mid];
    while (set.count > 1500) [set removeObjectAtIndex:0];
    [CLDSettings.shared setObject:set.array forKey:kKeptKey];
}

static BOOL CLDIsKept(id msg) {
    if (!msg) return NO;
    if (objc_getAssociatedObject(msg, kKeptMsgKey)) return YES;
    NSMutableOrderedSet *set = CLDKeptIDs();
    if (!set.count) return NO;
    NSString *mid = CLDMsgID(msg);
    if (mid && [set containsObject:mid]) return YES;
    id cm = CLDKV(msg, @"messageID");
    return [cm isKindOfClass:NSString.class] && [set containsObject:cm];
}
static void CLDRememberKeptID(NSString *mid) {
    if (!mid.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSMutableOrderedSet *set = CLDKeptIDs();
        if ([set containsObject:mid]) return;
        [set addObject:mid];
        while (set.count > 4000) [set removeObjectAtIndex:0];
        [CLDSettings.shared setObject:set.array forKey:kKeptKey];
    });
}

static BOOL CLDFromOther(id msg) {
    NSString *me = [CLDRegistry.shared currentUID];
    id s = CLDKV(msg, @"senderUid");
    NSString *sender = [s respondsToSelector:@selector(stringValue)] ? [s stringValue] : ([s isKindOfClass:NSString.class] ? s : nil);
    return me.length && sender.length && ![sender isEqualToString:me];
}

static BOOL CLDHasContent(id msg) {
    for (NSString *k in @[@"text", @"content", @"contentDict"]) {
        id v = CLDKV(msg, k);
        if ([v isKindOfClass:NSString.class] && [(NSString *)v length]) return YES;
        if ([v isKindOfClass:NSDictionary.class] && [(NSDictionary *)v count]) return YES;
    }
    return NO;
}

%hook AWEIMMessageConvertor
+ (id)p_createIMMessageFromContentDict:(id)dict msgType:(long long)type contentPb:(id)pb scene:(id)scene isViolatedMessage:(BOOL)violated isRecalled:(BOOL)recalled {
    if (!recalled || violated || !CLDKeepDeleted()) return %orig;
    BOOL notRecalled = NO;
    id real = %orig(dict, type, pb, scene, violated, notRecalled);
    BOOL content = [dict isKindOfClass:NSDictionary.class] && [(NSDictionary *)dict count] > 0 && CLDHasContent(real);
    if (real && content && CLDFromOther(real)) {
        static int n = 0;
        if (n++ < 5) CLDLog(@"deleted: kept a message the sender took back (type %lld)", type);
        CLDRememberKept(real);
        return real;
    }
    static int m = 0;
    if (m++ < 5) CLDLog(@"deleted: no content to keep (type %lld, dict keys %lu)", type,
                        (unsigned long)([dict isKindOfClass:NSDictionary.class] ? [(NSDictionary *)dict count] : 0));
    return %orig;
}
%end

%hook AWEIMMessage
- (void)setRecalled:(BOOL)recalled {
    if (recalled && CLDKeepDeleted() && CLDFromOther(self) && CLDHasContent(self)) {
        CLDLog(@"deleted: kept a message unsent while the chat was open");
        CLDRememberKept(self);
        %orig(NO);
        return;
    }
    %orig;
}
%end

static NSString *CLDRawUID(id selfObj, SEL sel, NSUInteger argIndex, void *raw) {
    Method m = class_getInstanceMethod(object_getClass(selfObj), sel);
    char t[16] = {0};
    if (m) method_getArgumentType(m, (unsigned)argIndex, t, sizeof t);
    if (t[0] == '@') {
        id o = (__bridge id)raw;
        return [o isKindOfClass:NSString.class] ? o : [o respondsToSelector:@selector(stringValue)] ? [o stringValue] : nil;
    }
    if (t[0] == 'q' || t[0] == 'Q' || t[0] == 'l' || t[0] == 'L') return [NSString stringWithFormat:@"%lld", (long long)(intptr_t)raw];
    return nil;
}

%hook TIMMessageUpdater
- (void)localMarkMessageAsRecalledWithMessageID:(void *)mid conversationID:(void *)cid recallUID:(void *)uid completion:(id)completion {
    @try {
        if (CLDKeepDeleted()) {
            NSString *by = CLDRawUID((id)self, _cmd, 4, uid), *me = [CLDRegistry.shared currentUID];
            if (by.length && me.length && ![by isEqualToString:me]) {
                NSString *m = CLDRawUID((id)self, _cmd, 2, mid);
                CLDRememberKeptID(m);
                static int n; if (n++ < 5) CLDLog(@"deleted: recall by %@ of %@ — not marked, kept as it was", by, m ?: @"?");
                return;
            }
        }
    } @catch (__unused NSException *e) {}
    %orig;
}
%end

%group RecallCleanup
%hook TIMMessageUpdater
- (void)permanentlyClearRecalledContentForMessageID:(void *)mid conversationID:(void *)cid {
    if (CLDKeepDeleted()) { static int n; if (n++ < 3) CLDLog(@"deleted: TikTok's wipe of a recalled message skipped"); return; }
    %orig;
}
- (void)p_permanentlyClearRecalledContentOnWriteQueue:(void *)mid conversationID:(void *)cid {
    if (CLDKeepDeleted()) return;
    %orig;
}
- (void)scanAndCleanupRecalledMessages {
    if (CLDKeepDeleted()) { static int n; if (n++ < 3) CLDLog(@"deleted: TikTok's recalled-message cleanup skipped"); return; }
    %orig;
}
%end
%end

static void CLDDimKept(UIView *cell) {
    BOOL kept = CLDKeepDeleted() && CLDIsKept(CLDKV(cell, @"message"));
    BOOL dimmed = objc_getAssociatedObject(cell, kDimmedKey) != nil;
    if (kept) {
        if (cell.alpha > 0.56) cell.alpha = 0.55;
        if (!dimmed) objc_setAssociatedObject(cell, kDimmedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if (dimmed) {
        cell.alpha = 1;
        objc_setAssociatedObject(cell, kDimmedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

%hook AWEIMMessageBaseCellView
- (void)configWithCellViewModel:(id)model {
    %orig;
    @try { CLDDimKept((UIView *)self); } @catch (__unused NSException *e) {}
}
- (void)layoutSubviews {
    %orig;
    @try { CLDDimKept((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

static void CLDInstallViewGhost(void) {
    Class nmc = NSClassFromString(@"TTNetworkManager");
    id nm = [nmc respondsToSelector:@selector(shareInstance)] ? ((id (*)(id, SEL))objc_msgSend)(nmc, @selector(shareInstance)) : nil;
    SEL add = NSSelectorFromString(@"addRequestFilterBlock:");
    if (![nm respondsToSelector:add]) { CLDLog(@"ghost: no TTNet request filter — video views stay visible"); return; }
    void (^filter)(id) = ^(id req) {
        @try {
            if (!CLDGhostFor(@"views") || ![req respondsToSelector:@selector(URL)]) return;
            NSURL *u = [req URL];
            if (![u isKindOfClass:NSURL.class] || ![u.path containsString:@"/aweme/v1/aweme/stats"]) return;
            NSString *s2 = [u.absoluteString stringByReplacingOccurrencesOfString:@"/aweme/v1/aweme/stats" withString:@"/aweme/v1/aweme/cld_ghost_stats"];
            NSURL *nu = [NSURL URLWithString:s2];
            if (nu && [req respondsToSelector:@selector(setURL:)]) { [req setURL:nu]; CLDGhostNote(@"video view hidden (stats request dropped)"); }
        } @catch (__unused NSException *e) {}
    };
    ((void (*)(id, SEL, id))objc_msgSend)(nm, add, filter);
    CLDLog(@"ghost: video-view filter installed");
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    Class up = objc_getClass("TIMMessageUpdater");
    BOOL voidAll = up != Nil;
    for (NSString *sel in @[@"permanentlyClearRecalledContentForMessageID:conversationID:",
                            @"p_permanentlyClearRecalledContentOnWriteQueue:conversationID:", @"scanAndCleanupRecalledMessages"]) {
        Method m = up ? class_getInstanceMethod(up, NSSelectorFromString(sel)) : NULL;
        const char *t = m ? method_getTypeEncoding(m) : NULL;
        if (!t || t[0] != 'v') voidAll = NO;
    }
    if (voidAll) %init(RecallCleanup);
    else CLDLog(@"deleted: no recall cleanup to stop in this TikTok");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDInstallViewGhost(); });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
