// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <os/lock.h>
#import "CLDVersion.h"
#import "CLDLogger.h"
#import "CLDLoc.h"
#import "CLDRegistry.h"
#import "CLDServerConfig.h"
#import "CLDSettings.h"
#import "CLDStartupNotice.h"
#import "CLDAPITransport.h"

BOOL CLDIntegrityOK(void);
BOOL CLDModDisabled(void);
void CLDVersionGateShow(void);
NSString *CLDVerifyToken(NSString *uid);

typedef NS_ENUM(NSInteger, CLDGateRestriction) {
    CLDGateNone,
    CLDGateRelease,
    CLDGateAccount,
};

static NSString *const kStatusURL = KYOTOK_DEFAULT_SERVER @"/versions/status.json";
static NSString *const kAccountStatusURL = KYOTOK_DEFAULT_SERVER @"/account/version-status";
static NSString *const kStatusSnapshot = @"cld.versionGate.status";
static os_unfair_lock gPolicyLock = OS_UNFAIR_LOCK_INIT;
static BOOL gReleaseRevoked;
static NSSet<NSString *> *gAccountRevocations;
static NSString *gLastUID;

static UIWindow *gGateWindow;
static CLDGateRestriction gVisibleRestriction;
static CLDGateRestriction gLastRestriction;
static BOOL gDismissed;
static BOOL gRequestInFlight;

static NSString *CLDGateKey(void) { return [@"cld.versionGate.revoked." stringByAppendingString:CLD_RELEASE_ID]; }

static NSSet<NSString *> *CLDStatusIDs(id rules) {
    NSDictionary *mapping = [rules isKindOfClass:NSDictionary.class] ? rules : nil;
    NSArray *keys = mapping ? mapping.allKeys : [rules isKindOfClass:NSArray.class] ? rules : nil;
    if (!keys) return nil;
    NSMutableSet<NSString *> *ids = [NSMutableSet setWithCapacity:keys.count];
    for (id key in keys) {
        if (![key isKindOfClass:NSString.class] || ![key length]) return nil;
        id record = mapping[key];
        if (record == NSNull.null || ([record isKindOfClass:NSNumber.class] && ![record boolValue])) continue;
        [ids addObject:key];
    }
    return [ids copy];
}

static void CLDGateLoad(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        NSDictionary *snapshot = [defaults dictionaryForKey:kStatusSnapshot];
        NSSet<NSString *> *releases = CLDStatusIDs(snapshot[@"releases"]);
        gReleaseRevoked = releases ? [releases containsObject:CLD_RELEASE_ID] : [defaults boolForKey:CLDGateKey()];
        gAccountRevocations = CLDStatusIDs(snapshot[@"accounts"]) ?: [NSSet set];
    });
}

static CLDGateRestriction CLDGateReason(void) {
    CLDGateLoad();
    os_unfair_lock_lock(&gPolicyLock);
    BOOL release = gReleaseRevoked;
    NSSet<NSString *> *accounts = gAccountRevocations;
    NSString *uid = gLastUID;
    os_unfair_lock_unlock(&gPolicyLock);
    if (release) return CLDGateRelease;
    if (!accounts.count) return CLDGateNone;
    if (NSThread.isMainThread) {
        uid = CLDCurrentTikTokUID();
        os_unfair_lock_lock(&gPolicyLock);
        gLastUID = uid;
        os_unfair_lock_unlock(&gPolicyLock);
    }
    return uid.length && [accounts containsObject:uid] ? CLDGateAccount : CLDGateNone;
}

BOOL CLDModDisabled(void) { return CLDGateReason() != CLDGateNone; }

static void CLDGateClose(void) {
    gGateWindow.hidden = YES;
    gGateWindow = nil;
    gVisibleRestriction = CLDGateNone;
}

void CLDVersionGateShow(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDVersionGateShow(); });
        return;
    }
    CLDGateRestriction reason = CLDGateReason();
    if (reason == CLDGateNone || !CLDIntegrityOK()) { CLDGateClose(); return; }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (gGateWindow.windowScene && gVisibleRestriction == reason &&
        gGateWindow.windowScene.activationState == UISceneActivationStateForegroundActive) return;
    CLDGateClose();

    NSString *useTikTok = CLDLocalized(@"Continue in TikTok", @"Продолжить в TikTok", @"TikTokを使い続ける");
    dispatch_block_t dismiss = ^{ gDismissed = YES; CLDGateClose(); };
    if (reason == CLDGateAccount) {
        NSString *title = CLDLocalized(@"KyoTok paused for this account", @"KyoTok приостановлен для этого аккаунта", @"このアカウントではKyoTokは一時停止中です");
        NSString *message = CLDLocalized(@"You can continue browsing in TikTok.", @"Можно продолжить пользоваться TikTok.", @"TikTokは引き続き利用できます。");
        gGateWindow = CLDMakeStartupNotice(UIWindowLevelAlert + 900, @"person.crop.circle.badge.exclamationmark",
                                           title, message, useTikTok, dismiss, nil, nil);
    } else {
        NSString *title = CLDLocalized(@"This build is no longer supported", @"Сборка больше не поддерживается", @"このビルドはサポートを終了しました");
        NSString *message = CLDLocalized(@"Install the current public build to use KyoTok again.",
                                         @"Установи актуальную сборку из каталога, чтобы снова пользоваться KyoTok.",
                                         @"KyoTokを再び使うには、配布ページから最新のビルドをインストールしてください。");
        NSString *open = CLDLocalized(@"Open IPA catalog", @"Открыть каталог IPA", @"IPA一覧を開く");
        gGateWindow = CLDMakeStartupNotice(UIWindowLevelAlert + 900, @"arrow.down.circle", title, message, open, ^{
            [UIApplication.sharedApplication openURL:[NSURL URLWithString:KYOTOK_RELEASE_PAGE] options:@{} completionHandler:nil];
        }, useTikTok, dismiss);
    }
    if (!gGateWindow) return;
    gVisibleRestriction = reason;
    gDismissed = NO;
    gGateWindow.hidden = NO;
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
}

static void CLDRefreshGate(void) {
    CLDGateRestriction reason = CLDGateReason();
    if (gLastRestriction != reason) {
        gLastRestriction = reason;
        gDismissed = NO;
        if (gGateWindow && gVisibleRestriction != reason) CLDGateClose();
        [NSNotificationCenter.defaultCenter postNotificationName:CLDSettingsDidChangeNotification object:nil];
    }
    if (reason != CLDGateNone && !gDismissed) CLDVersionGateShow();
}

// Both routes finish on main. Each owns only its part of the persisted snapshot.
static void CLDApplyGateStatus(NSSet<NSString *> *releases, NSSet<NSString *> *accounts) {
    CLDGateLoad();
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSMutableDictionary *snapshot = [[defaults dictionaryForKey:kStatusSnapshot] mutableCopy] ?: [NSMutableDictionary dictionary];
    if (releases) {
        snapshot[@"releases"] = releases.allObjects;
        snapshot[@"checkedAt"] = @(NSDate.date.timeIntervalSince1970);
    }
    if (accounts) snapshot[@"accounts"] = accounts.allObjects;
    [defaults setObject:snapshot forKey:kStatusSnapshot];
    os_unfair_lock_lock(&gPolicyLock);
    if (releases) gReleaseRevoked = [releases containsObject:CLD_RELEASE_ID];
    if (accounts) gAccountRevocations = [accounts copy];
    os_unfair_lock_unlock(&gPolicyLock);
    CLDRefreshGate();
}

static void CLDCheckCurrentAccount(BOOL force) {
    static NSString *lastAttempt;
    static NSTimeInterval retryAt;
    static NSUInteger generation;
    NSString *uid = CLDCurrentTikTokUID();
    NSString *proof = CLDVerifyToken(uid);
    if (!proof.length) { generation++; lastAttempt = nil; return; }
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (!force && [lastAttempt isEqual:uid] && now < retryAt) return;
    lastAttempt = [uid copy];
    retryAt = now + 60;
    NSUInteger attempt = ++generation;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:kAccountStatusURL]
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
    [request setValue:uid forHTTPHeaderField:@"X-KyoTok-UID"];
    [request setValue:proof forHTTPHeaderField:@"X-KyoTok-Verify"];
    CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)response : nil;
        if (error || http.statusCode != 200 || !data.length) return;
        id result = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![result isKindOfClass:NSDictionary.class] || ![result[@"uid"] isEqual:uid]) return;
        id revoked = result[@"revoked"];
        if (revoked != (__bridge id)kCFBooleanTrue && revoked != (__bridge id)kCFBooleanFalse) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (generation != attempt || ![uid isEqual:CLDCurrentTikTokUID()] || ![proof isEqual:CLDVerifyToken(uid)]) return;
            retryAt = NSProcessInfo.processInfo.systemUptime + 900;
            NSMutableSet *accounts = [gAccountRevocations mutableCopy] ?: [NSMutableSet set];
            if ([revoked boolValue]) [accounts addObject:uid];
            else [accounts removeObject:uid];
            CLDApplyGateStatus(nil, accounts);
        });
    });
}

static void CLDVersionGateCheck(void) {
    if (gRequestInFlight) return;
    gRequestInFlight = YES;
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:kStatusURL]
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
    CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger code = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        id json = data.length && code == 200 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSDictionary *status = [json isKindOfClass:NSDictionary.class] ? json : nil;
        NSSet<NSString *> *releases = CLDStatusIDs(status[@"revoked"]);
        dispatch_async(dispatch_get_main_queue(), ^{
            gRequestInFlight = NO;
            if (!error && releases) CLDApplyGateStatus(releases, nil);
            else if (code != 404) CLDLog(@"version gate: keeping last verified policy (%ld %@)", (long)code, error.localizedDescription ?: @"");
        });
    });
}

static void CLDVersionGateStart(void) {
    CLDRefreshGate();
    CLDVersionGateCheck();
    CLDCheckCurrentAccount(NO);
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[@"CLDVerifyChanged", @"CLDSocialChanged"]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(NSNotification *note) {
            CLDRefreshGate();
            CLDCheckCurrentAccount([note.name isEqual:@"CLDVerifyChanged"]);
        }];
    }
    [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                   usingBlock:^(__unused NSNotification *note) {
        CLDRefreshGate();
        CLDCheckCurrentAccount(NO);
        id value = [NSUserDefaults.standardUserDefaults dictionaryForKey:kStatusSnapshot][@"checkedAt"];
        double last = [value isKindOfClass:NSNumber.class] ? [value doubleValue] : 0;
        if (NSDate.date.timeIntervalSince1970 - last > 6 * 3600) CLDVersionGateCheck();
    }];
}

__attribute__((constructor))
static void cld_version_gate_ctor(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ CLDVersionGateStart(); });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
