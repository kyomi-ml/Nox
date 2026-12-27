// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDRegistry.h"
#import "CLDBadgeView.h"
#import "CLDLoc.h"
#import "CLDAPITransport.h"
#import <Security/Security.h>

static NSDictionary *gMe, *gRec;
static NSUInteger gMeRevision, gMeRead, gMeAppliedRead, gRecAppliedRead;

static NSString *CLDSocialBase(void) {
    id o = [CLDSettings.shared objectForKey:@"badges.serverURL"];
    NSString *feed = [o isKindOfClass:NSString.class] && [(NSString *)o length] && ![(NSString *)o containsString:@".workers.dev"]
                   ? o : CLDBadgesFeedURL;
    if (![feed hasPrefix:@"https://"] && ![feed hasPrefix:@"http://"]) return nil;
    NSRange r = [feed rangeOfString:@"/" options:NSBackwardsSearch];
    return r.location != NSNotFound && r.location > 8 ? [feed substringToIndex:r.location] : nil;
}

NSString *CLDSocialServerBase(void) { return CLDSocialBase(); }

NSString *CLDVerifyToken(NSString *uid);
void CLDVerifyForget(NSString *uid);
BOOL CLDVerifyAvailable(void);
static BOOL gNeedsVerify;
BOOL CLDSocialNeedsVerify(void) { return gNeedsVerify; }

// A 429/503 JSON error must never replace a good snapshot (notably framePick=off).
static BOOL CLDValidSocialMap(NSDictionary *doc, BOOL complete) {
    if (![doc isKindOfClass:NSDictionary.class] || (!doc.count && !complete)) return NO;
    static NSCharacterSet *invalidUID;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        invalidUID = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet;
    });
    for (NSString *uid in doc) {
        if (![uid isKindOfClass:NSString.class] || !uid.length || uid.length > 30 ||
            [uid rangeOfCharacterFromSet:invalidUID].location != NSNotFound) return NO;
        NSDictionary *entry = doc[uid];
        if (![entry isKindOfClass:NSDictionary.class] || entry[@"error"] || (!entry.count && !complete)) return NO;
        id frame = entry[@"framePick"];
        if (frame && (![frame isKindOfClass:NSString.class] || ![frame length])) return NO;
        if (entry[@"order"] && ![entry[@"order"] isKindOfClass:NSArray.class]) return NO;
        if (entry[@"custom"] && ![entry[@"custom"] isKindOfClass:NSDictionary.class]) return NO;
    }
    return [NSPropertyListSerialization propertyList:doc isValidForFormat:NSPropertyListBinaryFormat_v1_0];
}

static void CLDFetch(NSString *path, void (^done)(NSDictionary *)) {
    NSString *base = CLDSocialBase();
    if (!base) return;
    NSString *url = [NSString stringWithFormat:@"%@%@?t=%lld", base, path, (long long)(NSDate.date.timeIntervalSince1970 / 20)];
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:url]
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
    CLDAPITransportRequest(req, ^(NSData *d, NSURLResponse *r, NSError *e) {
        NSHTTPURLResponse *http = [r isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)r : nil;
        if (e || http.statusCode != 200 || !d.length) return;
        BOOL complete = [[http valueForHTTPHeaderField:@"X-Nox-Snapshot"] isEqual:@"complete"];
        id j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
        if (!CLDValidSocialMap(j, complete)) return;
        dispatch_async(dispatch_get_main_queue(), ^{ done(j); });
    });
}

static NSMutableDictionary<NSString *, NSArray *> *gRecOverrides;
static NSDictionary *CLDRecWithOverrides(NSDictionary *j) {
    if (!gRecOverrides.count) return j;
    NSMutableDictionary *m = [j mutableCopy] ?: [NSMutableDictionary dictionary];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    for (NSString *uid in gRecOverrides.allKeys) {
        NSArray *o = gRecOverrides[uid];
        if ([o[1] doubleValue] < now) { [gRecOverrides removeObjectForKey:uid]; continue; }
        if (o[0] == NSNull.null) [m removeObjectForKey:uid]; else m[uid] = o[0];
    }
    return m;
}
static void CLDRecOverride(NSString *uid, NSDictionary *entry) {
    if (!uid.length) return;
    if (!gRecOverrides) gRecOverrides = [NSMutableDictionary dictionary];
    gRecOverrides[uid] = @[entry ?: (id)NSNull.null, @(NSDate.date.timeIntervalSince1970 + 180)];
    gRec = CLDRecWithOverrides(gRec);
    [CLDSettings.shared setObject:gRec forKey:@"social.recCache"];
    [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
}

void CLDSocialRefresh(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDSocialRefresh(); });
        return;
    }
    NSUInteger revision = gMeRevision, read = ++gMeRead;
    CLDFetch(@"/me.json", ^(NSDictionary *j) {
        if (revision != gMeRevision || read < gMeAppliedRead) return;
        gMeAppliedRead = read;
        gMe = j;
        [CLDSettings.shared setObject:j forKey:@"social.meCache"];
        [CLDRegistry.shared indexHandlesFrom:j];
        [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
    });
    CLDFetch(@"/rec.json", ^(NSDictionary *j) {
        if (read < gRecAppliedRead) return;
        gRecAppliedRead = read;
        gRec = CLDRecWithOverrides(j);
        [CLDSettings.shared setObject:j forKey:@"social.recCache"];
        [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
    });
}

static void CLDSocialLoadCache(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        id m = [CLDSettings.shared objectForKey:@"social.meCache"], r = [CLDSettings.shared objectForKey:@"social.recCache"];
        if (!gMe && CLDValidSocialMap(m, YES)) gMe = m;
        if (!gRec && CLDValidSocialMap(r, YES)) gRec = r;
    });
}

NSDictionary *CLDSocialMe(NSString *uid) {
    CLDSocialLoadCache();
    id e = uid ? gMe[uid] : nil;
    return [e isKindOfClass:NSDictionary.class] ? e : nil;
}

NSDictionary *CLDSocialRec(NSString *uid) {
    CLDSocialLoadCache();
    id e = uid ? gRec[uid] : nil;
    return [e isKindOfClass:NSDictionary.class] ? e : nil;
}

NSArray<NSString *> *CLDSocialRecUIDs(void) {
    CLDSocialLoadCache();
    return gRec.allKeys ?: @[];
}

BOOL CLDSocialKnows(NSString *uid) { return CLDSocialMe(uid) != nil || CLDSocialRec(uid) != nil; }

NSString *CLDSocialImageURL(NSString *path) {
    NSString *base = CLDSocialBase();
    return base && [path hasPrefix:@"/img/"] ? [base stringByAppendingString:path] : nil;
}

static NSDictionary *CLDSecretQuery(NSString *uid) {
    return @{ (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
              (__bridge id)kSecAttrService: @"kyotok.social",
              (__bridge id)kSecAttrAccount: uid };
}
static NSString *CLDKeychainSecret(NSString *uid) {
    NSMutableDictionary *q = [CLDSecretQuery(uid) mutableCopy];
    q[(__bridge id)kSecReturnData] = @YES;
    q[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef out = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &out) != errSecSuccess || !out) return nil;
    NSData *d = (__bridge_transfer NSData *)out;
    NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    return s.length >= 16 ? s : nil;
}
static void CLDKeychainStore(NSString *uid, NSString *secret) {
    SecItemDelete((__bridge CFDictionaryRef)CLDSecretQuery(uid));
    NSMutableDictionary *q = [CLDSecretQuery(uid) mutableCopy];
    q[(__bridge id)kSecValueData] = [secret dataUsingEncoding:NSUTF8StringEncoding];
    q[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlock;
    SecItemAdd((__bridge CFDictionaryRef)q, NULL);
}
static NSString *CLDSecretFor(NSString *uid) {
    NSString *k = [@"social.secret." stringByAppendingString:uid];
    NSString *s = [CLDSettings.shared objectForKey:k];
    NSString *kc = CLDKeychainSecret(uid);
    if ([s isKindOfClass:NSString.class] && s.length >= 16) {
        if (![kc isEqualToString:s]) CLDKeychainStore(uid, s);
        return s;
    }
    if (kc) { [CLDSettings.shared setObject:kc forKey:k]; return kc; }
    uint8_t b[24];
    arc4random_buf(b, sizeof b);
    NSMutableString *hex = [NSMutableString string];
    for (int i = 0; i < 24; i++) [hex appendFormat:@"%02x", b[i]];
    [CLDSettings.shared setObject:hex forKey:k];
    CLDKeychainStore(uid, hex);
    return hex;
}

static NSString *CLDHumanError(NSString *msg) {
    if ([msg isEqualToString:@"uid owned by another device"])
        return CLDL(@"Этот аккаунт уже привязан к KyoTok на другом устройстве (или до переустановки). Перенеси настройки через «Экспорт настроек» или попроси админа сбросить привязку: админ-панель → человек → «Сбросить привязку устройства».");
    if ([msg isEqualToString:@"other_device"])
        return CLDL(@"Этот аккаунт привязан к KyoTok на другом устройстве или в другой установке. Попроси перепривязку (её подтверждают админы KyoTok) или введи код с того устройства: там Мои бейджи → «Код для другого устройства».");
    if ([msg isEqualToString:@"no secret"]) return CLDL(@"Обнови KyoTok: эта версия не умеет подписывать изменения.");
    if ([msg isEqualToString:@"storage full"]) return CLDL(@"Сервер сейчас не принимает новые записи, попробуй позже.");
    if ([msg isEqualToString:@"too_many_requests"]) return CLDL(@"Слишком много изменений подряд, подожди минуту.");
    if ([msg isEqualToString:@"bad description"]) return CLDL(@"В описании есть невидимые символы, убери их.");
    if ([msg isEqualToString:@"reserved name"]) return CLDL(@"Такое название занято бейджем KyoTok, выбери другое.");
    if ([msg isEqualToString:@"not your custom badge"]) return CLDL(@"Этот кастомный бейдж выдан не тебе.");
    return msg;
}

static BOOL gOtherDevice;
BOOL CLDSocialLastWasOtherDevice(void) { return gOtherDevice; }

static void CLDSend(NSString *method, NSString *path, NSDictionary *body, NSString *token, void (^done)(BOOL ok, NSString *msg)) {
    NSString *base = CLDSocialBase();
    if (!base) { if (done) done(NO, @"no server"); return; }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[base stringByAppendingString:path]]];
    req.HTTPMethod = method;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    if (token.length) [req setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    NSString *meUID = [path hasPrefix:@"/me/"] ? [path substringFromIndex:4] : nil;
    NSString *proof = meUID ? CLDVerifyToken(meUID) : nil;
    if (proof) [req setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
    if (body) req.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    CLDAPICompletion finish = ^(NSData *d, NSURLResponse *r, NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        NSDictionary *j = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        NSString *msg = [j isKindOfClass:NSDictionary.class] ? j[@"error"] : nil;
        CLDLog(@"social: %@ %@ → %ld %@", method, path, (long)code, msg ?: @"");
        dispatch_async(dispatch_get_main_queue(), ^{
            gOtherDevice = code == 403 && [msg isEqualToString:@"other_device"];
            gNeedsVerify = code == 428 && ([msg isEqualToString:@"verify"] || [msg isEqualToString:@"verify_required"]);
            if (gNeedsVerify && meUID) CLDVerifyForget(meUID);
            if (done) done(code == 200, CLDHumanError(msg) ?: (code ? [NSString stringWithFormat:@"%ld", (long)code] : e.localizedDescription));
            if (code == 200) CLDSocialRefresh();
        });
    };
    if (meUID.length && proof.length && !token.length) CLDAPITransportRequest(req, finish);
    else [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:finish] resume];
}

NSString *CLDSocialTransferCode(void) {
    NSString *uid = [CLDRegistry.shared currentUID];
    return uid ? CLDSecretFor(uid) : nil;
}
BOOL CLDSocialAdoptCode(NSString *code) {
    NSString *uid = [CLDRegistry.shared currentUID];
    NSString *c = [[code stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] lowercaseString];
    if (!uid || c.length < 16 || c.length > 200) return NO;
    NSCharacterSet *bad = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet];
    if ([c rangeOfCharacterFromSet:bad].location != NSNotFound) return NO;
    [CLDSettings.shared setObject:c forKey:[@"social.secret." stringByAppendingString:uid]];
    CLDKeychainStore(uid, c);
    return YES;
}

void CLDSocialRequestRebind(void (^done)(BOOL ok, NSString *msg)) {
    NSString *uid = [CLDRegistry.shared currentUID];
    if (!uid) { if (done) done(NO, CLDL(@"Сначала войди в аккаунт TikTok.")); return; }
    NSDictionary *body = @{@"secret": CLDSecretFor(uid), @"name": [CLDRegistry.shared currentUsername] ?: @""};
    CLDSend(@"POST", [@"/rebind/" stringByAppendingString:uid], body, nil, done);
}

void CLDSocialPublishMe(NSDictionary *fields, void (^done)(BOOL ok, NSString *msg)) {
    NSString *uid = [CLDRegistry.shared currentUID];
    if (!uid) { if (done) done(NO, @"not logged in"); return; }
    gNeedsVerify = NO;
    if (!CLDVerifyToken(uid) && CLDVerifyAvailable()) {
        gNeedsVerify = YES;
        if (done) done(NO, CLDL(@"Сначала подтверди аккаунт."));
        return;
    }
    NSMutableDictionary *body = [fields mutableCopy];
    body[@"secret"] = CLDSecretFor(uid);
    NSString *admin = [CLDSettings.shared objectForKey:@"badges.ghToken"];
    if (![admin isKindOfClass:NSString.class]) admin = nil;
    CLDSend(@"PUT", [@"/me/" stringByAppendingString:uid], body, admin, ^(BOOL ok, NSString *msg) {
        if (ok) {
            CLDSocialLoadCache();
            NSMutableDictionary *all = [gMe mutableCopy] ?: [NSMutableDictionary dictionary];
            NSMutableDictionary *mine = [all[uid] isKindOfClass:NSDictionary.class] ? [all[uid] mutableCopy] : [NSMutableDictionary dictionary];
            [fields enumerateKeysAndObjectsUsingBlock:^(id k, id v, __unused BOOL *stop) {
                if ([k isEqual:@"custom"]) {
                    if (![v isKindOfClass:NSDictionary.class]) return;
                    NSMutableDictionary *cs = [mine[@"custom"] isKindOfClass:NSDictionary.class] ? [mine[@"custom"] mutableCopy] : [NSMutableDictionary dictionary];
                    [(NSDictionary *)v enumerateKeysAndObjectsUsingBlock:^(id bid, id edit, __unused BOOL *st) {
                        if (![edit isKindOfClass:NSDictionary.class]) return;
                        NSMutableDictionary *c = [cs[bid] isKindOfClass:NSDictionary.class] ? [cs[bid] mutableCopy] : [NSMutableDictionary dictionary];
                        for (NSString *f in @[@"title", @"desc", @"grad"]) if (edit[f]) c[f] = edit[f];
                        cs[bid] = c;
                    }];
                    mine[@"custom"] = cs;
                    return;
                }
                if (v == NSNull.null) [mine removeObjectForKey:k]; else mine[k] = v;
            }];
            all[uid] = mine;
            gMeRevision++;
            gMe = all;
            [CLDSettings.shared setObject:gMe forKey:@"social.meCache"];
            [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
        }
        if (done) done(ok, msg);
    });
}

void CLDSocialSetRecKind(NSString *uid, BOOL on, NSString *reason, BOOL bad, void (^done)(BOOL ok, NSString *msg));
void CLDSocialSetRec(NSString *uid, BOOL on, NSString *reason, void (^done)(BOOL ok, NSString *msg)) {
    CLDSocialSetRecKind(uid, on, reason, NO, done);
}
BOOL CLDSocialRecIsBad(NSDictionary *rec) { return [rec isKindOfClass:NSDictionary.class] && [rec[@"kind"] isEqual:@"bad"]; }
void CLDSocialSetRecKind(NSString *uid, BOOL on, NSString *reason, BOOL bad, void (^done)(BOOL ok, NSString *msg)) {
    NSString *token = [CLDSettings.shared objectForKey:@"badges.ghToken"];
    if (![token isKindOfClass:NSString.class] || !token.length) { if (done) done(NO, @"no token"); return; }
    NSDictionary *body = on ? @{@"reason": reason ?: @"", @"byName": [CLDRegistry.shared currentUsername] ?: @"",
                                @"by": [CLDRegistry.shared currentUID] ?: @"", @"kind": bad ? @"bad" : @"good"} : nil;
    CLDSend(on ? @"PUT" : @"DELETE", [@"/rec/" stringByAppendingString:uid], body, token, ^(BOOL ok, NSString *msg) {
        if (ok) {
            NSMutableDictionary *e = [body mutableCopy];
            e[@"at"] = @((long long)NSDate.date.timeIntervalSince1970);
            CLDRecOverride(uid, on ? e : nil);
        }
        if (done) done(ok, msg);
    });
}

void CLDSocialAdminEditCustom(NSString *uid, NSString *cid, NSString *title, NSString *desc, NSData *png, void (^done)(BOOL ok, NSString *msg)) {
    NSString *token = [CLDSettings.shared objectForKey:@"badges.ghToken"];
    if (![token isKindOfClass:NSString.class] || !token.length) { if (done) done(NO, CLDL(@"Нет токена сервера")); return; }
    NSMutableDictionary *c = [NSMutableDictionary dictionary];
    c[@"title"] = title ?: @"";
    c[@"desc"] = desc ?: @"";
    if (png.length) c[@"png"] = [png base64EncodedStringWithOptions:0];
    CLDSend(@"PUT", [@"/me/" stringByAppendingString:uid], @{ @"custom": @{ cid: c } }, token, done);
}

void CLDSocialResetBinding(NSString *uid, void (^done)(BOOL ok, NSString *msg)) {
    NSString *token = [CLDSettings.shared objectForKey:@"badges.ghToken"];
    if (![token isKindOfClass:NSString.class] || !token.length) { if (done) done(NO, CLDL(@"Нет токена сервера")); return; }
    CLDSend(@"DELETE", [@"/sec/" stringByAppendingString:uid], nil, token, done);
}

NSString *CLDRegionJokeKey(void);
static void CLDSocialSyncNickname(NSString *uid) {
    static NSMutableSet<NSString *> *active;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (!uid.length || ![uid isEqualToString:CLDRegistry.shared.currentUID] ||
        !CLDVerifyToken(uid).length || [active containsObject:uid]) return;
    NSDictionary *pending = [[CLDRegistry.shared nicknamePresentationForUID:uid] copy];
    if (!pending.count) return;
    NSMutableDictionary *fields = [NSMutableDictionary dictionary];
    id pick = pending[@"gp"], enabled = pending[@"grad"];
    if ([pick isKindOfClass:NSString.class]) {
        NSArray *palettes = [CLDRegistry.shared nicknamePalettesForUID:uid];
        fields[@"gp"] = [pick length] && [[palettes valueForKey:@"bid"] containsObject:pick] ? pick : NSNull.null;
    }
    if ([enabled isKindOfClass:NSNumber.class]) fields[@"grad"] = @([enabled boolValue]);
    if (!fields.count) return;
    if (!active) active = [NSMutableSet set];
    [active addObject:uid];
    CLDSocialPublishMe(fields, ^(BOOL ok, __unused NSString *message) {
        [active removeObject:uid];
        if (!ok) return;
        [CLDRegistry.shared confirmNicknamePresentation:pending forUID:uid];
        CLDSocialSyncNickname(uid);
    });
}

static void CLDSocialSyncSelf(void) {
    NSString *uid = [CLDRegistry.shared currentUID];
    if (!uid.length || (CLDVerifyAvailable() && !CLDVerifyToken(uid))) return;
    CLDSocialSyncNickname(uid);
    NSMutableDictionary *f = [NSMutableDictionary dictionary];
    NSString *jc = CLDRegionJokeKey() ?: @"";
    id sentJC = [CLDSettings.shared objectForKey:@"social.jcSent"];
    NSString *jcKey = [NSString stringWithFormat:@"%@:%@", uid, jc];
    if (![sentJC isEqual:jcKey] && (jc.length || sentJC)) f[@"jc"] = jc.length ? jc : (id)NSNull.null;
    NSInteger frame = [CLDSettings.shared integerForKey:@"avatar.frame"];
    id sentFrame = [CLDSettings.shared objectForKey:@"social.frameSent"];
    NSString *name = [CLDRegistry.shared currentUsername];
    id sentName = [CLDSettings.shared objectForKey:@"social.nameSent"];
    NSString *frameKey = [NSString stringWithFormat:@"%@:%ld", uid, (long)frame];
    if (![sentFrame isEqual:frameKey] && (frame > 0 || sentFrame)) f[@"frame"] = @(frame);
    NSString *nameKey = name.length ? [NSString stringWithFormat:@"%@:%@", uid, name] : nil;
    if (nameKey && ![sentName isEqual:nameKey] && (CLDSocialMe(uid) || f.count)) f[@"name"] = name;
    if (!f.count) return;
    CLDSocialPublishMe(f, ^(BOOL ok, __unused NSString *msg) {
        if (!ok) return;
        if (f[@"frame"]) [CLDSettings.shared setObject:frameKey forKey:@"social.frameSent"];
        if (f[@"jc"]) [CLDSettings.shared setObject:jcKey forKey:@"social.jcSent"];
        if (f[@"name"]) [CLDSettings.shared setObject:nameKey forKey:@"social.nameSent"];
    });
}

BOOL CLDModDisabled(void);
__attribute__((constructor)) static void CLDSocialStart(void) {
    if (CLDModDisabled()) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        CLDSocialRefresh();
        [NSTimer scheduledTimerWithTimeInterval:90 repeats:YES block:^(__unused NSTimer *t) {
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
                CLDSocialRefresh();
                CLDSocialSyncNickname(CLDRegistry.shared.currentUID);
            }
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDSocialSyncSelf(); });
        [NSNotificationCenter.defaultCenter addObserverForName:@"CLDVerifyChanged" object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) { CLDSocialSyncSelf(); }];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) { CLDSocialSyncNickname(CLDRegistry.shared.currentUID); }];
        [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) {
            static BOOL queued;
            if (queued) return;
            queued = YES;
            dispatch_async(dispatch_get_main_queue(), ^{
                queued = NO;
                static NSArray *previous;
                NSString *uid = CLDRegistry.shared.currentUID;
                NSArray *current = @[uid ?: @"", @([CLDSettings.shared integerForKey:@"avatar.frame"])];
                if ([current isEqualToArray:previous]) {
                    CLDSocialSyncNickname(uid);
                    return;
                }
                previous = current;
                CLDSocialSyncSelf();
            });
        }];
    });
}

#pragma mark - badge order by dragging (0.48, owner: «перетаскиваешь в настройках»)

#import "CLDTheme.h"
#import "CLDLoc.h"

@interface CLDOrderChipCell : UICollectionViewCell
@property (nonatomic, strong) UIView *disc;
@property (nonatomic, strong) CAGradientLayer *grad;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UILabel *name;
@property (nonatomic, copy) NSString *bid;
@end
@implementation CLDOrderChipCell
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        CLDTheme *t = CLDTheme.shared;
        _disc = [[UIView alloc] initWithFrame:CGRectMake((f.size.width - 58) / 2, 4, 58, 58)];
        _disc.layer.cornerRadius = 29;
        _disc.clipsToBounds = YES;
        _grad = [CAGradientLayer layer];
        _grad.frame = _disc.bounds;
        _grad.startPoint = CGPointMake(0, 0);
        _grad.endPoint = CGPointMake(1, 1);
        [_disc.layer addSublayer:_grad];
        _icon = [[UIImageView alloc] initWithFrame:CGRectInset(_disc.bounds, 14, 14)];
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        _icon.tintColor = UIColor.whiteColor;
        [_disc addSubview:_icon];
        [self.contentView addSubview:_disc];
        _name = [[UILabel alloc] initWithFrame:CGRectMake(0, 66, f.size.width, 30)];
        _name.font = [t bodyFontOfSize:11 weight:UIFontWeightSemibold];
        _name.textColor = t.textPrimary;
        _name.textAlignment = NSTextAlignmentCenter;
        _name.numberOfLines = 2;
        [self.contentView addSubview:_name];
    }
    return self;
}
@end

@interface CLDBadgeOrderVC : UIViewController <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) NSMutableArray<CLDBadgeDef *> *defs;
@property (nonatomic, copy) void (^done)(NSArray<NSString *> *order);
@end

@implementation CLDBadgeOrderVC {
    UICollectionView *_grid;
    UIStackView *_line;
    NSMutableDictionary<NSString *, UIImage *> *_pictures;
}
static UIImage *CLDOrderGlyph(CLDBadgeDef *d, CGFloat side) {
    return [CLDBadgeSymbol(d, side) imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *t = CLDTheme.shared;
    _pictures = [NSMutableDictionary dictionary];
    self.view.backgroundColor = t.bg;
    UILabel *title = [UILabel new];
    title.text = CLDL(@"Порядок бейджей");
    title.font = [t displayFontOfSize:24 weight:UIFontWeightBold];
    title.textColor = t.textPrimary;
    UILabel *sub = [UILabel new];
    sub.text = CLDL(@"Зажми бейдж и перетащи: так их увидят все");
    sub.font = [t bodyFontOfSize:14 weight:UIFontWeightRegular];
    sub.textColor = t.textMuted;
    sub.numberOfLines = 0;
    UIView *plate = [UIView new];
    plate.backgroundColor = t.surface;
    plate.layer.cornerRadius = 22;
    plate.layer.cornerCurve = kCACornerCurveContinuous;
    UILabel *handle = [UILabel new];
    NSString *me = [CLDRegistry.shared nameForUID:[CLDRegistry.shared currentUID]];
    handle.text = [@"@" stringByAppendingString:me.length ? me : @"kyotok"];
    handle.font = [t displayFontOfSize:17 weight:UIFontWeightBold];
    handle.textColor = t.textPrimary;
    [handle setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _line = [UIStackView new];
    _line.spacing = 4;
    _line.alignment = UIStackViewAlignmentCenter;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[handle, _line]];
    row.spacing = 8;
    row.alignment = UIStackViewAlignmentCenter;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [plate addSubview:row];
    UICollectionViewFlowLayout *lay = [UICollectionViewFlowLayout new];
    lay.itemSize = CGSizeMake(80, 100);
    lay.minimumInteritemSpacing = 6;
    lay.minimumLineSpacing = 12;
    lay.sectionInset = UIEdgeInsetsMake(8, 16, 24, 16);
    _grid = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:lay];
    _grid.backgroundColor = UIColor.clearColor;
    _grid.dataSource = self;
    _grid.delegate = self;
    [_grid registerClass:CLDOrderChipCell.class forCellWithReuseIdentifier:@"c"];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(dragged:)];
    lp.minimumPressDuration = 0.18;
    [_grid addGestureRecognizer:lp];
    UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
    [done setTitle:CLDL(@"Готово") forState:UIControlStateNormal];
    [done setTitleColor:t.accentPillFg forState:UIControlStateNormal];
    done.titleLabel.font = [t bodyFontOfSize:17 weight:UIFontWeightSemibold];
    done.backgroundColor = t.accentBright;
    done.layer.cornerRadius = 26;
    [done addTarget:self action:@selector(finish) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[title, sub, plate, _grid, done]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; }
    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:g.topAnchor constant:22],
        [title.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20],
        [sub.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:4],
        [sub.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [sub.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20],
        [plate.topAnchor constraintEqualToAnchor:sub.bottomAnchor constant:16],
        [plate.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:16],
        [plate.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-16],
        [plate.heightAnchor constraintEqualToConstant:60],
        [row.centerYAnchor constraintEqualToAnchor:plate.centerYAnchor],
        [row.leadingAnchor constraintEqualToAnchor:plate.leadingAnchor constant:18],
        [row.trailingAnchor constraintLessThanOrEqualToAnchor:plate.trailingAnchor constant:-12],
        [_grid.topAnchor constraintEqualToAnchor:plate.bottomAnchor constant:10],
        [_grid.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_grid.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_grid.bottomAnchor constraintEqualToAnchor:done.topAnchor constant:-8],
        [done.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20],
        [done.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20],
        [done.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-12],
        [done.heightAnchor constraintEqualToConstant:52],
    ]];
    for (CLDBadgeDef *d in self.defs) {
        if (!d.imageURL) continue;
        NSString *bid = d.bid;
        __weak typeof(self) ws = self;
        CLDBadgeImage(d.imageURL, ^(UIImage *img) { if (img) { [ws picture:img for:bid]; } });
    }
    [self refreshLine];
}
- (void)picture:(UIImage *)img for:(NSString *)bid {
    _pictures[bid] = img;
    [_grid reloadData];
    [self refreshLine];
}
- (void)refreshLine {
    for (UIView *v in _line.arrangedSubviews) { [_line removeArrangedSubview:v]; [v removeFromSuperview]; }
    NSUInteger n = 0;
    for (CLDBadgeDef *d in self.defs) {
        if (n++ >= 8) break;
        UIImageView *iv = [UIImageView new];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        UIImage *pic = _pictures[d.bid];
        iv.image = pic ?: CLDOrderGlyph(d, 16);
        iv.tintColor = [CLDTheme colorFromHex:d.c1];
        if (pic) { iv.layer.cornerRadius = 5; iv.clipsToBounds = YES; }
        [iv.widthAnchor constraintEqualToConstant:20].active = YES;
        [iv.heightAnchor constraintEqualToConstant:20].active = YES;
        [_line addArrangedSubview:iv];
    }
}
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s { return (NSInteger)self.defs.count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    CLDOrderChipCell *c = [cv dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:ip];
    CLDBadgeDef *d = self.defs[(NSUInteger)ip.item];
    c.bid = d.bid;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    c.grad.colors = @[ (id)[CLDTheme colorFromHex:d.c1].CGColor, (id)[CLDTheme colorFromHex:d.c2 ?: d.c1].CGColor ];
    [CATransaction commit];
    UIImage *pic = _pictures[d.bid];
    c.icon.image = pic ?: CLDOrderGlyph(d, 26);
    c.icon.frame = pic ? c.disc.bounds : CGRectInset(c.disc.bounds, 14, 14);
    c.name.text = d.title ?: d.bid;
    c.accessibilityLabel = d.title;
    return c;
}
- (BOOL)collectionView:(UICollectionView *)cv canMoveItemAtIndexPath:(NSIndexPath *)ip { return YES; }
- (void)collectionView:(UICollectionView *)cv moveItemAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    CLDBadgeDef *d = self.defs[(NSUInteger)from.item];
    [self.defs removeObjectAtIndex:(NSUInteger)from.item];
    [self.defs insertObject:d atIndex:(NSUInteger)to.item];
    [[UISelectionFeedbackGenerator new] selectionChanged];
    [self refreshLine];
}
- (void)dragged:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:_grid];
    switch (g.state) {
        case UIGestureRecognizerStateBegan: {
            NSIndexPath *ip = [_grid indexPathForItemAtPoint:p];
            if (!ip) return;
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
            [_grid beginInteractiveMovementForItemAtIndexPath:ip];
            UICollectionViewCell *c = [_grid cellForItemAtIndexPath:ip];
            [UIView animateWithDuration:0.2 animations:^{ c.transform = CGAffineTransformMakeScale(1.15, 1.15); }];
            break;
        }
        case UIGestureRecognizerStateChanged: [_grid updateInteractiveMovementTargetPosition:p]; break;
        case UIGestureRecognizerStateEnded: [_grid endInteractiveMovement]; [self settle]; break;
        default: [_grid cancelInteractiveMovement]; [self settle]; break;
    }
}
- (void)settle {
    for (UICollectionViewCell *c in _grid.visibleCells)
        [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.6 initialSpringVelocity:0 options:0 animations:^{ c.transform = CGAffineTransformIdentity; } completion:nil];
}
- (void)finish {
    NSMutableArray *order = [NSMutableArray array];
    for (CLDBadgeDef *d in self.defs) [order addObject:d.bid];
    void (^d)(NSArray *) = self.done;
    [self dismissViewControllerAnimated:YES completion:^{ if (d) d(order); }];
}
@end

void CLDShowBadgeOrder(UIViewController *host, NSArray<CLDBadgeDef *> *defs, void (^done)(NSArray<NSString *> *order)) {
    CLDBadgeOrderVC *vc = [CLDBadgeOrderVC new];
    vc.defs = [defs mutableCopy];
    vc.done = done;
    vc.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        vc.sheetPresentationController.prefersGrabberVisible = YES;
        vc.sheetPresentationController.preferredCornerRadius = 32;
    }
    [host presentViewController:vc animated:YES completion:nil];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
