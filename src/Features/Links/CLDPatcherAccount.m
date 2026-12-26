// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import <UIKit/UIKit.h>
#import "CLDRegistry.h"
#import "CLDSettings.h"
#import "CLDSheet.h"
#import "CLDLoc.h"
#import "CLDLogger.h"
#import "CLDDownloadHUD.h"
#import "CLDServerConfig.h"
#import "CLDProfileExtras.h"
NSString *CLDVerifyToken(NSString *uid);



static UIViewController *CLDAccTop(void) {
    UIWindow *w = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class]) for (UIWindow *x in ((UIWindowScene *)s).windows) if (x.isKeyWindow) w = x;
    UIViewController *top = w.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top;
}

static void CLDAccPost(NSString *path, NSDictionary *body, void (^done)(NSInteger code, NSDictionary *json)) {
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(path)]];
    r.HTTPMethod = @"POST";
    r.timeoutInterval = 20;
    [r setValue:@"application/json" forHTTPHeaderField:@"content-type"];
    if ([path isEqualToString:@"/account/tg/visibility"] || [path isEqualToString:@"/account/refresh"]) {
        NSString *proof = CLDVerifyToken(body[@"uid"]);
        if (proof.length) [r setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
    }
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    CLDAPITransportRequest(r, ^(NSData *d, NSURLResponse *resp, NSError *err) {
        NSInteger code = [resp isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        id json = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        if (err) CLDLog(@"patcher account: %@ failed (%@)", path, err.localizedDescription);
        dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(code, [json isKindOfClass:NSDictionary.class] ? json : nil); });
    });
}

static void CLDOpenPatcher(NSString *code, BOOL cancel) {
    NSString *u = [NSString stringWithFormat:@"kyotokpatcher://login?code=%@%@", code, cancel ? @"&cancel=1" : @""];
    [UIApplication.sharedApplication openURL:[NSURL URLWithString:u] options:@{} completionHandler:^(BOOL ok) {
        if (!ok) CLDLog(@"patcher account: Kyo Patcher did not open");
    }];
}

static void CLDAccProfile(void (^done)(NSDictionary *profile)) {
    CLDRegistry *reg = CLDRegistry.shared;
    NSString *uid = reg.currentUID, *handle = reg.currentUsername;
    if (!uid.length || !handle.length) { done(nil); return; }
    id user = reg.currentUserModel;
    NSString *nick = nil;
    NSArray *urls = nil;
    @try {
        id n = [user valueForKey:@"nickname"];
        if ([n isKindOfClass:NSString.class]) nick = n;
        urls = [[user valueForKey:@"avatarThumb"] valueForKey:@"originURLList"];
    } @catch (__unused NSException *e) {}
    NSMutableDictionary *p = [@{ @"uid": uid, @"handle": handle, @"nick": nick ?: handle } mutableCopy];
    NSString *au = [urls isKindOfClass:NSArray.class] && [urls.firstObject isKindOfClass:NSString.class] ? urls.firstObject : nil;
    if (!au.length) { done(p); return; }
    [[NSURLSession.sharedSession dataTaskWithURL:[NSURL URLWithString:au] completionHandler:^(NSData *d, __unused NSURLResponse *r, __unused NSError *e) {
        UIImage *img = d ? [UIImage imageWithData:d] : nil;
        NSString *b64 = nil;
        if (img.size.width > 1) {
            CGFloat side = 160;
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
            fmt.scale = 1;
            UIImage *small = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:fmt] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
                [img drawInRect:CGRectMake(0, 0, side, side)];
            }];
            NSData *jpg = nil;
            for (CGFloat q = 0.8; q >= 0.3; q -= 0.1) { jpg = UIImageJPEGRepresentation(small, q); if (jpg.length <= 120 * 1024) break; }
            if (jpg.length <= 120 * 1024) b64 = [jpg base64EncodedStringWithOptions:0];
        }
        dispatch_async(dispatch_get_main_queue(), ^{ if (b64) p[@"avatar"] = b64; done(p); });
    }] resume];
}

static NSString *CLDLoginCode(NSURL *url) {
    NSURLComponents *c = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    for (NSURLQueryItem *q in c.queryItems) {
        if (![q.name isEqualToString:@"code"]) continue;
        NSString *v = q.value.lowercaseString ?: @"";
        NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789"].invertedSet;
        if (v.length == 16 && [v rangeOfCharacterFromSet:bad].location == NSNotFound) return v;
    }
    return nil;
}

BOOL CLDPatcherLoginURL(NSURL *url, double delay) {
    if (![url.scheme.lowercaseString isEqualToString:@"kyotok"] || ![url.host.lowercaseString isEqualToString:@"patcher-login"]) return NO;
    NSString *code = CLDLoginCode(url);
    if (!code) { CLDLog(@"patcher account: login link without a valid code"); return YES; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIViewController *top = CLDAccTop();
        NSString *handle = CLDRegistry.shared.currentUsername;
        if (!top) return;
        if (!CLDRegistry.shared.currentUID.length || !handle.length) {
            [CLDSheet showActionsFrom:top title:CLDL(@"Сначала войди в TikTok") subtitle:CLDL(@"В Kyo Patcher входят через аккаунт TikTok, открытый в KyoTok.")
                              actions:@[CLDL(@"Понятно")] symbols:@[@"person.crop.circle.badge.exclamationmark"] destructive:-1 onPick:^(__unused NSInteger i) {
                CLDOpenPatcher(code, YES);
            }];
            return;
        }
        [CLDSheet showActionsFrom:top title:[NSString stringWithFormat:CLDL(@"Войти в Kyo Patcher как @%@?"), handle]
                         subtitle:CLDL(@"Патчер получит твой @юзернейм, ник и аватарку. Пароль и вход TikTok остаются в TikTok.")
                          actions:@[CLDL(@"Войти"), CLDL(@"Отмена")] symbols:@[@"checkmark.circle", @"xmark"] destructive:-1 onPick:^(NSInteger i) {
            if (i != 0) {
                CLDAccPost(@"/account/login/cancel", @{ @"code": code }, nil);
                CLDOpenPatcher(code, YES);
                return;
            }
            CLDAccProfile(^(NSDictionary *profile) {
                if (!profile) { CLDOpenPatcher(code, YES); return; }
                NSMutableDictionary *body = [profile mutableCopy];
                body[@"code"] = code;
                NSString *proof = [profile[@"uid"] isKindOfClass:NSString.class] ? CLDVerifyToken(profile[@"uid"]) : nil;
                if (proof) body[@"verify"] = proof;
                CLDAccPost(@"/account/login/confirm", body, ^(NSInteger http, NSDictionary *json) {
                    if (http == 200 && [json[@"ok"] boolValue]) {
                        [CLDSettings.shared setObject:profile[@"uid"] forKey:@"patcher.accountUID"];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
                        CLDLog(@"patcher account: logged in as @%@", profile[@"handle"]);
                        CLDOpenPatcher(code, NO);
                        return;
                    }
                    NSString *why = http == 410 ? CLDL(@"Код входа устарел. Начни вход в Kyo Patcher заново.")
                                  : http == 409 ? CLDL(@"Этот код входа уже использован. Начни вход в Kyo Patcher заново.")
                                  : http == 400 ? CLDL(@"Профиль не прочитался. Открой свой профиль в TikTok и попробуй снова.")
                                                : CLDL(@"Сервер не ответил. Проверь интернет и попробуй снова.");
                    CLDLog(@"patcher account: login refused (%ld %@)", (long)http, json[@"error"] ?: @"");
                    UIViewController *t2 = CLDAccTop();
                    [CLDSheet showActionsFrom:t2 title:CLDL(@"Не получилось войти") subtitle:why actions:@[CLDL(@"Понятно")] symbols:@[@"exclamationmark.triangle"]
                                  destructive:-1 onPick:^(__unused NSInteger k) { CLDOpenPatcher(code, YES); }];
                });
            });
        }];
    });
    return YES;
}

#pragma mark - profile refresh

static void CLDAccRefresh(void) {
    NSString *acc = [CLDSettings.shared objectForKey:@"patcher.accountUID"];
    NSString *uid = CLDRegistry.shared.currentUID;
    if (![acc isKindOfClass:NSString.class] || !acc.length || ![acc isEqualToString:uid] || !CLDVerifyToken(uid).length) return;
    CLDAccProfile(^(NSDictionary *profile) {
        if (!profile || ![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
        CLDAccPost(@"/account/refresh", profile, ^(NSInteger http, __unused NSDictionary *json) {
            if (http == 404) { [CLDSettings.shared setObject:nil forKey:@"patcher.accountUID"]; CLDLog(@"patcher account: no account on the server, refresh off"); }
        });
    });
}

#pragma mark - Telegram

static NSDictionary *gTG;
static CFAbsoluteTime gTGAt;
static BOOL gTGLoading;
static BOOL gTGReloadPending;

NSNotificationName const CLDTelegramDirectoryDidChangeNotification = @"CLDTelegramDirectoryDidChange";

static void CLDTGUpdate(NSDictionary *directory) {
    if ([(gTG ?: @{}) isEqualToDictionary:directory]) return;
    gTG = directory;
    [NSNotificationCenter.defaultCenter postNotificationName:CLDTelegramDirectoryDidChangeNotification object:nil];
}

static void CLDTGLoad(BOOL refresh) {
    if (gTGLoading) {
        gTGReloadPending |= refresh;
        return;
    }
    if (!refresh && CFAbsoluteTimeGetCurrent() - gTGAt < 60) return;
    gTGLoading = YES;
    NSString *path = refresh ? [NSString stringWithFormat:@"/tg.json?t=%.0f", NSDate.date.timeIntervalSince1970] : @"/tg.json";
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(path)]
                                                   cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
    if (refresh) [r setValue:@"no-cache" forHTTPHeaderField:@"Cache-Control"];
    CLDAPITransportRequest(r, ^(NSData *d, NSURLResponse *resp, __unused NSError *e) {
        NSInteger code = [resp isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        id json = d && code == 200 ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            gTGLoading = NO;
            if (gTGReloadPending) {
                gTGReloadPending = NO;
                CLDTGLoad(YES);
                return;
            }
            gTGAt = CFAbsoluteTimeGetCurrent();
            if ([json isKindOfClass:NSDictionary.class]) CLDTGUpdate(json);
        });
    });
}

NSString *CLDTelegramFor(NSString *uid) {
    CLDTGLoad(NO);
    id u = uid ? gTG[uid] : nil;
    if (![u isKindOfClass:NSString.class]) return nil;
    NSString *name = [(NSString *)u stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"@ "]];
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"].invertedSet;
    return name.length >= 4 && name.length <= 40 && [name rangeOfCharacterFromSet:bad].location == NSNotFound ? name : nil;
}

void CLDTelegramOpen(NSString *username) {
    if (!username.length) return;
    NSURL *u = [NSURL URLWithString:[@"https://t.me/" stringByAppendingString:username]];
    if (u) [UIApplication.sharedApplication openURL:u options:@{} completionHandler:nil];
}

void CLDTelegramSetHidden(BOOL hidden, void (^done)(BOOL ok, NSString *msg)) {
    NSString *uid = CLDRegistry.shared.currentUID;
    if (!uid.length) { if (done) done(NO, CLDL(@"Сначала войди в TikTok.")); return; }
    CLDAccPost(@"/account/tg/visibility", @{ @"uid": uid, @"hidden": @(hidden) }, ^(NSInteger http, NSDictionary *json) {
        if (http == 200 && [json[@"ok"] boolValue]) {
            [CLDSettings.shared setBool:hidden forKey:@"tg.hidden"];
            if (hidden && gTG[uid]) {
                NSMutableDictionary *directory = [gTG mutableCopy];
                [directory removeObjectForKey:uid];
                CLDTGUpdate([directory copy]);
            }
            CLDTGLoad(YES);
            if (done) done(YES, nil);
        } else if (done) done(NO, http == 404 ? CLDLocalized(@"Link Telegram under Mod settings → Profile → Telegram.",
                                                             @"Привяжи Telegram в разделе «Настройки мода → Профиль → Telegram».",
                                                             @"「KyoTokの設定 → プロフィール → Telegram」で連携してください。")
                                         : CLDL(@"Сервер не ответил. Проверь интернет и попробуй снова."));
    });
}

BOOL CLDModDisabled(void);
__attribute__((constructor)) static void CLDPatcherAccountInit(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (CLDModDisabled()) return;
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) {
            static BOOL once;
            CLDTGLoad(YES);
            CLDProfileExtrasRefresh();
            if (once) return;
            once = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDAccRefresh(); });
        }];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
