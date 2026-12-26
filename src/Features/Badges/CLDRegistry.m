// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDSafeKV.h"
#import "CLDRegistry.h"
#import "CLDAvatarHook.h"
#import "CLDLoc.h"
#import "CLDTheme.h"
NSDictionary *CLDSocialMe(NSString *uid);
NSDictionary *CLDSocialRec(NSString *uid);
BOOL CLDSocialKnows(NSString *uid);
NSString *CLDSocialImageURL(NSString *path);
void CLDSocialRefresh(void);
#import "CLDLoc.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import <objc/message.h>

#import "CLDNoxStyle.h"
#import "CLDServerConfig.h"
#import "CLDAPITransport.h"
NSString * const CLDBadgesFeedURL = KYOTOK_DEFAULT_SERVER @"/badges.json";
static NSString * const kServerURL = @"badges.serverURL";

static NSString * const kSuite     = @"com.claudetok.ios.settings";
static NSString * const kUIDMap    = @"badges.byUID";
static NSString * const kOldMap    = @"badges.byUsername";
static NSString * const kSharedMap = @"badges.shared";
NSString * const CLDRegistrySharedChangedNotification = @"CLDRegistrySharedChanged";
static NSString * const kSharedOwner = @"badges.sharedOwner";
static NSString * const kToken     = @"badges.ghToken";
static NSString *const kNicknamePresentation = @"badges.nicknamePresentation";
static NSString * const kNames     = @"badges.displayNames";
static NSString * const kLocalFormat = @"badges.localFormat";
static NSString * const kDeleted   = @"_deleted";

@interface CLDBadgeDef ()
@property (nonatomic, copy) NSArray<NSString *> *nameByLanguage;
@property (nonatomic, copy) NSArray<NSString *> *descriptionByLanguage;
@end

@implementation CLDBadgeDef
@synthesize title = _title;
@synthesize desc = _desc;

- (NSString *)title {
    NSArray<NSString *> *names = self.nameByLanguage;
    return names ? CLDLocalized(names[0], names[1], names[2]) : _title;
}

- (NSString *)desc {
    NSArray<NSString *> *descriptions = self.descriptionByLanguage;
    return descriptions ? CLDLocalized(descriptions[0], descriptions[1], descriptions[2]) : _desc;
}
@end
@implementation CLDUserStyle @end

@implementation CLDRegistry {
    NSUserDefaults *_db;
    NSDictionary<NSString *, CLDBadgeDef *> *_catalog;
    NSArray<NSString *> *_catalogOrder;
    NSString *_publishStatus;
    BOOL _publishQueued;
    NSMutableDictionary<NSString *, NSString *> *_names;
    NSSet<NSString *> *_styledUIDs;
    NSData *_lastFeed;
    NSUInteger _localGen;
    dispatch_source_t _poll;
}

+ (instancetype)shared {
    static CLDRegistry *s; static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CLDRegistry new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _db = [[NSUserDefaults alloc] initWithSuiteName:kSuite] ?: NSUserDefaults.standardUserDefaults;
        _catalog = [self buildCatalog];
        if ([_db objectForKey:kOldMap]) [_db removeObjectForKey:kOldMap];
        if ([_db integerForKey:kLocalFormat] < 2) {
            [_db removeObjectForKey:kUIDMap];
            [_db setInteger:2 forKey:kLocalFormat];
        }
        id n = [_db dictionaryForKey:kNames];
        _names = [n isKindOfClass:NSDictionary.class] ? [n mutableCopy] : [NSMutableDictionary dictionary];
        _styledUIDs = [NSSet setWithArray:[_db dictionaryForKey:kSharedMap].allKeys ?: @[]];
        [self refreshShared];
        _poll = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(_poll, dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC), 30 * NSEC_PER_SEC, 3 * NSEC_PER_SEC);
        __weak typeof(self) ws = self;
        dispatch_source_set_event_handler(_poll, ^{
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) [ws refreshShared];
        });
        dispatch_resume(_poll);
    }
    return self;
}

- (NSDictionary<NSString *, CLDBadgeDef *> *)buildCatalog {
    NSMutableDictionary<NSString *, CLDBadgeDef *> *catalog = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *order = [NSMutableArray array];
    void (^add)(NSString *, NSString *, NSString *, uint32_t, uint32_t, NSArray<NSString *> *, NSArray<NSString *> *) =
    ^(NSString *bid, NSString *symbol, NSString *group, uint32_t c1, uint32_t c2, NSArray<NSString *> *names, NSArray<NSString *> *descriptions) {
        CLDBadgeDef *d = [CLDBadgeDef new];
        d.bid = bid;
        d.symbol = symbol;
        d.group = group;
        d.c1 = c1;
        d.c2 = c2;
        d.nameByLanguage = names;
        d.descriptionByLanguage = descriptions;
        catalog[bid] = d;
        [order addObject:bid];
    };
#define CLD_BADGE(key, bid, symbol, group, c1, c2, en, ru, ja, descEN, descRU, descJA) add(bid, symbol, group, c1, c2, @[en, ru, ja], @[descEN, descRU, descJA]);
#define CLD_BADGE_ART(key, ...)
#include "CLDBadgeCatalog.inc"
#undef CLD_BADGE
#undef CLD_BADGE_ART
    _catalogOrder = [order copy];
    return [catalog copy];
}

- (CLDBadgeDef *)badgeForID:(NSString *)bid { return bid ? _catalog[bid] : nil; }
- (NSArray<NSString *> *)catalogIDs { return _catalogOrder; }
- (BOOL)isCustomID:(NSString *)bid { return [bid hasPrefix:@"c"] && !_catalog[bid]; }
- (BOOL)isPrivileged:(NSString *)bid {
    return [bid isEqualToString:@"owner"] || [bid isEqualToString:@"developer"] || [bid isEqualToString:@"qa"] || [bid isEqualToString:@"friend"] ||
           [bid isEqualToString:@"sweet"] || [bid isEqualToString:@"zhyrny"] || [self isCustomID:bid];
}

static NSString *CLDMigrateID(NSString *bid) {
    if ([bid isEqualToString:@"beta"]) return @"developer";
    if ([bid isEqualToString:@"early"]) return @"old";
    return bid;
}

#pragma mark - identity

+ (NSString *)normalizeUsername:(NSString *)raw {
    if (![raw isKindOfClass:NSString.class]) return nil;
    NSString *u = [raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    while ([u hasPrefix:@"@"]) u = [u substringFromIndex:1];
    u = u.lowercaseString;
    return u.length ? u : nil;
}

+ (NSString *)normalizeUID:(NSString *)raw {
    if ([raw isKindOfClass:NSNumber.class]) raw = [(NSNumber *)raw stringValue];
    if (![raw isKindOfClass:NSString.class]) return nil;
    NSString *d = [[raw componentsSeparatedByCharactersInSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet]
                   componentsJoinedByString:@""];
    return d.length ? d : nil;
}

static id CLDKVC(id o, NSString *k) {
    if (!o) return nil;
    return CLDSafeKV(o, k);
}

- (NSString *)usernameFromUser:(id)user {
    for (NSString *k in @[@"customID", @"uniqueIDForShow", @"uniqueId", @"uniqueID", @"unique_id"]) {
        NSString *u = [CLDRegistry normalizeUsername:CLDKVC(user, k)];
        if (u) return u;
    }
    return nil;
}

static NSString *CLDUserModelUID(id user) {
    for (NSString *k in @[@"userID", @"uid", @"userId"]) {
        NSString *u = [CLDRegistry normalizeUID:CLDKVC(user, k)];
        if (u) return u;
    }
    return nil;
}

static id CLDCurrentTikTokUser(void) {
    id cur = nil;
    @try {
        Class cls = objc_getClass("AWEUser");
        SEL sel = sel_registerName("currentUser");
        if (cls && [cls respondsToSelector:sel]) cur = ((id (*)(Class, SEL))objc_msgSend)(cls, sel);
        if (!cur) {
            Class svc = objc_getClass("AWEUserService");
            SEL shared = sel_registerName("sharedService"), login = sel_registerName("currentLoginUser");
            id s = (svc && [svc respondsToSelector:shared]) ? ((id (*)(Class, SEL))objc_msgSend)(svc, shared) : nil;
            if ([s respondsToSelector:login]) cur = ((id (*)(id, SEL))objc_msgSend)(s, login);
        }
    } @catch (__unused NSException *e) { cur = nil; }
    return cur;
}

NSString *CLDCurrentTikTokUID(void) { return CLDUserModelUID(CLDCurrentTikTokUser()); }

- (NSString *)uidFromUser:(id)user { return CLDUserModelUID(user); }
- (id)currentUserModel { return CLDCurrentTikTokUser(); }
- (NSString *)currentUsername { return [self usernameFromUser:[self currentUserModel]]; }
- (NSString *)currentUID      { return [self uidFromUser:[self currentUserModel]]; }

- (BOOL)isOwnerCurrent {
    return [self isOwnerUID:[self currentUID]];
}

- (BOOL)isDeveloperCurrent {
    NSString *me = [self currentUID];
    return me && [[self badgesForUID:me] containsObject:@"developer"];
}

- (BOOL)canGrant:(NSString *)bid {
    if ([self isOwnerCurrent]) return YES;
    return [self isDeveloperCurrent] && ![self isPrivileged:bid];
}

- (BOOL)canCreateCustom { return [self isOwnerCurrent]; }

#pragma mark - maps

static NSDictionary *CLDDict(id m) { return [m isKindOfClass:NSDictionary.class] ? m : @{}; }

- (NSDictionary *)localMap  { return CLDDict([_db objectForKey:kUIDMap]); }
- (NSDictionary *)sharedMap { return CLDDict([_db objectForKey:kSharedMap]); }

- (void)storeSharedMap:(NSDictionary *)map {
    BOOL changed = ![[self sharedMap] isEqualToDictionary:map];
    [CLDSettings.shared setObject:map forKey:kSharedMap];
    if (changed) [NSNotificationCenter.defaultCenter postNotificationName:CLDRegistrySharedChangedNotification object:self];
}

- (NSString *)ownerUID {
    return [CLDRegistry normalizeUID:[_db stringForKey:kSharedOwner]];
}

- (NSString *)ownerName {
    NSString *uid = self.ownerUID;
    return uid ? [CLDRegistry normalizeUsername:self.sharedMap[uid][@"name"]] : nil;
}

- (NSDictionary *)mergedMap {
    NSMutableDictionary *m = [self.sharedMap mutableCopy];
    [self.localMap enumerateKeysAndObjectsUsingBlock:^(id uid, id e, __unused BOOL *stop) {
        if ([CLDDict(e)[kDeleted] boolValue]) [m removeObjectForKey:uid]; else m[uid] = e;
    }];
    return m;
}

- (BOOL)isOwnerUID:(NSString *)uid {
    NSString *o = [self ownerUID];
    return uid && o && [uid isEqualToString:o];
}

- (NSDictionary *)noxCosmeticsForUID:(NSString *)uid {
    // Only the official feed may supply Nox identities. Never inherit these from a local import.
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid || ![[self serverURL] isEqualToString:CLDBadgesFeedURL]) return @{};
    return CLDDict(self.sharedMap[uid]);
}

- (NSDictionary *)entryForUID:(NSString *)uid {
    uid = [CLDRegistry normalizeUID:uid];
    id e = uid ? (self.localMap[uid] ?: self.sharedMap[uid]) : nil;
    if ([e isKindOfClass:NSDictionary.class] && ![e[kDeleted] boolValue]) return e;
    return nil;
}

- (NSArray<NSString *> *)validIDsIn:(NSDictionary *)e uid:(NSString *)uid {
    id raw = e[@"badges"];
    if (![raw isKindOfClass:NSArray.class]) return @[];
    NSDictionary *grants = CLDDict(e[@"grants"]);
    NSString *owner = [self ownerUID];
    NSMutableOrderedSet *ids = [NSMutableOrderedSet orderedSet];
    for (id b in raw) if ([b isKindOfClass:NSString.class]) [ids addObject:CLDMigrateID(b)];
    NSMutableArray *out = [NSMutableArray array];
    NSMutableArray *custom = [NSMutableArray array];
    for (NSString *bid in ids) {
        BOOL known = _catalog[bid] || ([self isCustomID:bid] && [CLDDict(e[@"custom"])[bid] isKindOfClass:NSDictionary.class]);
        if (!known) continue;
        if ([self isPrivileged:bid]) {
            NSString *by = [CLDRegistry normalizeUID:CLDDict(grants[bid])[@"by"]];
            BOOL ownerSelf = [bid isEqualToString:@"owner"] && [self isOwnerUID:uid];
            if (!ownerSelf && !(by && owner && [by isEqualToString:owner])) continue;
        }
        [([self isCustomID:bid] ? custom : out) addObject:bid];
    }
    NSMutableArray *sorted = [NSMutableArray array];
    for (NSString *bid in self.catalogIDs) if ([out containsObject:bid]) [sorted addObject:bid];
    [sorted addObjectsFromArray:custom];
    return sorted;
}

- (CLDBadgeDef *)defFor:(NSString *)bid entry:(NSDictionary *)e {
    CLDBadgeDef *base = _catalog[bid];
    CLDBadgeDef *d = [CLDBadgeDef new];
    if (base) {
        d.bid = bid; d.title = base.title; d.desc = base.desc; d.symbol = base.symbol; d.group = base.group; d.c1 = base.c1; d.c2 = base.c2;
    } else {
        NSDictionary *c = CLDDict(CLDDict(e[@"custom"])[bid]);
        d.bid = bid; d.custom = YES; d.symbol = @"cld:custom"; d.c1 = 0xA78BFA; d.c2 = 0xF472B6;
        d.title = [c[@"title"] isKindOfClass:NSString.class] ? c[@"title"] : CLDL(@"Бейдж");
        d.desc = [c[@"desc"] isKindOfClass:NSString.class] ? c[@"desc"] : @"";
        if ([c[@"img"] isKindOfClass:NSString.class] && [c[@"img"] hasPrefix:@"https://"]) d.imageURL = c[@"img"];
    }
    NSDictionary *g = CLDDict(CLDDict(e[@"grants"])[bid]);
    NSString *note = [g[@"note"] isKindOfClass:NSString.class] ? g[@"note"] : nil;
    if ([bid isEqualToString:@"idea"] && note.length)
        d.desc = [NSString stringWithFormat:CLDLocalized(@"Proposed “%@”, now a KyoTok feature.", @"Предложил «%@» — эта идея стала функцией KyoTok.", @"KyoTokに採用された「%@」を提案しました。"), note];
    NSString *byName = [g[@"byName"] isKindOfClass:NSString.class] ? g[@"byName"] : nil;
    if (!byName.length && [self isOwnerUID:[CLDRegistry normalizeUID:g[@"by"]]]) byName = self.ownerName;
    d.grantedBy = byName;
    double at = [g[@"at"] respondsToSelector:@selector(doubleValue)] ? [g[@"at"] doubleValue] : 0;
    d.grantedAt = at > 0 ? [NSDate dateWithTimeIntervalSince1970:at] : nil;
    return d;
}

- (NSArray<CLDBadgeDef *> *)badgeDefsForUID:(NSString *)uid {
    NSDictionary *e = [self entryForUID:uid];
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *bid in [self validIDsIn:e uid:[CLDRegistry normalizeUID:uid]]) [out addObject:[self defFor:bid entry:e]];
    return out;
}

static NSMutableOrderedSet *CLDRecordedFrameIDs(NSDictionary *entry) {
    NSMutableOrderedSet *ids = [NSMutableOrderedSet orderedSet];
    if ([entry[@"frame"] isKindOfClass:NSString.class]) [ids addObject:entry[@"frame"]];
    NSArray *owned = [entry[@"frames"] isKindOfClass:NSArray.class] ? entry[@"frames"] : @[];
    [ids addObjectsFromArray:owned];
    return ids;
}

- (NSArray<NSString *> *)frameIDsForUID:(NSString *)uid {
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid.length) return @[];
    NSDictionary *entry = [self entryForUID:uid];
    NSMutableOrderedSet *ids = CLDRecordedFrameIDs(entry);
    if (self.localMap[uid]) {
        NSArray *exclusive = CLDAvatarExclusiveFrameIDs();
        [ids removeObjectsInArray:exclusive];
        for (id frame in CLDRecordedFrameIDs(CLDDict(self.sharedMap[uid]))) {
            if ([exclusive containsObject:frame]) [ids addObject:frame];
        }
    }
    id supporterAt = CLDDict(CLDDict(entry[@"grants"])[@"supporter"])[@"at"];
    if ([[self badgesForUID:uid] containsObject:@"supporter"] && [supporterAt respondsToSelector:@selector(doubleValue)] &&
        [supporterAt doubleValue] > 0) [ids addObject:@"rays"];
    return [ids.array filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id value, __unused NSDictionary *bindings) {
        return CLDAvatarFrameKind(value) > 0;
    }]];
}

- (NSString *)frameIDForUID:(NSString *)uid {
    NSArray *given = [self frameIDsForUID:uid];
    if (!given.count) return nil;
    NSString *pick = CLDSocialMe(uid)[@"framePick"];
    if ([pick isEqual:@"off"]) return nil;
    return [pick isKindOfClass:NSString.class] && [given containsObject:pick] ? pick : given.firstObject;
}
- (BOOL)anyFrames {
    for (NSDictionary *m in @[self.sharedMap ?: @{}, self.localMap ?: @{}])
        for (id e in m.allValues) {
            if (![e isKindOfClass:NSDictionary.class]) continue;
            if (CLDAvatarFrameKind(e[@"frame"]) > 0) return YES;
            if ([e[@"frames"] isKindOfClass:NSArray.class])
                for (id frame in e[@"frames"]) if (CLDAvatarFrameKind(frame) > 0) return YES;
            id b = e[@"badges"];
            id at = CLDDict(CLDDict(e[@"grants"])[@"supporter"])[@"at"];
            if ([b isKindOfClass:NSArray.class] && [b containsObject:@"supporter"] && [at respondsToSelector:@selector(doubleValue)] && [at doubleValue] > 0) return YES;
        }
    return NO;
}
- (NSDictionary *)frameInfoForUID:(NSString *)uid {
    NSDictionary *e = [self entryForUID:uid];
    NSString *frame = [self frameIDForUID:uid];
    if (!frame) return nil;
    NSMutableDictionary *o = [NSMutableDictionary dictionaryWithObject:frame forKey:@"frame"];
    if ([e[@"frameAt"] respondsToSelector:@selector(doubleValue)]) o[@"at"] = e[@"frameAt"];
    if ([e[@"frameBy"] isKindOfClass:NSString.class]) o[@"by"] = e[@"frameBy"];
    return o;
}

- (NSArray<NSString *> *)badgesForUID:(NSString *)uid {
    NSDictionary *e = [self entryForUID:uid];
    return [self validIDsIn:e uid:[CLDRegistry normalizeUID:uid]];
}

- (NSString *)nameForUID:(NSString *)uid {
    NSString *fresh = CLDSocialMe([CLDRegistry normalizeUID:uid])[@"name"];
    if ([fresh isKindOfClass:NSString.class] && fresh.length) return fresh;
    NSString *n = [self entryForUID:uid][@"name"];
    return [n isKindOfClass:NSString.class] && n.length ? n : nil;
}

- (NSString *)nickForUID:(NSString *)uid {
    NSString *n = [self entryForUID:uid][@"nick"];
    return [n isKindOfClass:NSString.class] && n.length ? n : nil;
}

- (NSString *)uidForUsername:(NSString *)raw {
    NSString *want = [CLDRegistry normalizeUsername:raw];
    if (!want) return nil;
    id meAll = [CLDSettings.shared objectForKey:@"social.meCache"];
    if ([meAll isKindOfClass:NSDictionary.class])
        for (NSString *u in (NSDictionary *)meAll) {
            id e = ((NSDictionary *)meAll)[u];
            if ([e isKindOfClass:NSDictionary.class] && [[e[@"name"] description].lowercaseString isEqualToString:want]) return u;
        }
    NSDictionary *m = self.mergedMap;
    for (NSString *u in m) if ([[CLDDict(m[u])[@"name"] description].lowercaseString isEqualToString:want]) return u;
    NSDictionary *seen = self.lastViewed;
    if ([[seen[@"name"] description].lowercaseString isEqualToString:want]) return seen[@"uid"];
    return nil;
}

- (NSDate *)lastGrantForUID:(NSString *)uid {
    double t = 0;
    for (id g in CLDDict([self entryForUID:uid][@"grants"]).allValues) t = MAX(t, [CLDDict(g)[@"at"] doubleValue]);
    return t > 0 ? [NSDate dateWithTimeIntervalSince1970:t] : nil;
}

- (NSString *)granterSummaryForUID:(NSString *)uid {
    CLDBadgeDef *last = nil;
    for (CLDBadgeDef *d in [self badgeDefsForUID:uid])
        if (d.grantedBy && (!last || [d.grantedAt compare:last.grantedAt ?: NSDate.distantPast] == NSOrderedDescending)) last = d;
    return last ? [CLDL(@"выдал @") stringByAppendingString:last.grantedBy] : nil;
}

- (NSArray<NSString *> *)allUIDs {
    NSDictionary *m = self.mergedMap;
    return [m.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        double ta = 0, tb = 0;
        for (NSDictionary *g in CLDDict(CLDDict(m[a])[@"grants"]).allValues) ta = MAX(ta, [CLDDict(g)[@"at"] doubleValue]);
        for (NSDictionary *g in CLDDict(CLDDict(m[b])[@"grants"]).allValues) tb = MAX(tb, [CLDDict(g)[@"at"] doubleValue]);
        if (ta != tb) return ta > tb ? NSOrderedAscending : NSOrderedDescending;
        return [a compare:b];
    }];
}

- (void)storeLocal:(NSDictionary *)m {
    NSDictionary *shared = self.sharedMap;
    NSMutableDictionary *local = [NSMutableDictionary dictionary];
    [m enumerateKeysAndObjectsUsingBlock:^(id uid, id e, __unused BOOL *stop) {
        if (![e isEqual:shared[uid]]) local[uid] = e;
    }];
    for (id uid in shared) if (!m[uid]) local[uid] = @{ kDeleted: @YES };
    [CLDSettings.shared setObject:local forKey:kUIDMap];
    _localGen++;
}

- (void)saveMap:(NSDictionary *)m {
    [self storeLocal:m];
    [self schedulePublish];
}

- (NSMutableDictionary *)editableEntry:(NSString *)uid in:(NSDictionary *)m name:(NSString *)name nick:(NSString *)nick {
    NSMutableDictionary *e = [CLDDict(m[uid]) mutableCopy];
    if (![e[@"grants"] isKindOfClass:NSDictionary.class]) {
        NSMutableDictionary *g = [NSMutableDictionary dictionary];
        NSString *owner = [self ownerUID];
        for (id b in CLDDict(e)[@"badges"] ?: @[]) if ([b isKindOfClass:NSString.class] && owner)
            if (![self isPrivileged:CLDMigrateID(b)]) g[CLDMigrateID(b)] = @{ @"by": owner, @"at": @0 };
        e[@"grants"] = g;
    }
    NSMutableArray *ids = [NSMutableArray array];
    for (id b in [e[@"badges"] isKindOfClass:NSArray.class] ? e[@"badges"] : @[])
        if ([b isKindOfClass:NSString.class] && ![ids containsObject:CLDMigrateID(b)]) [ids addObject:CLDMigrateID(b)];
    e[@"badges"] = ids;
    [e removeObjectForKey:@"nicks"]; [e removeObjectForKey:@"nick2"];
    NSString *n = [CLDRegistry normalizeUsername:name] ?: [self nameForUID:uid];
    if (n) e[@"name"] = n;
    if ([nick isKindOfClass:NSString.class] && nick.length) e[@"nick"] = nick;
    return e;
}

- (BOOL)setBadge:(NSString *)bid granted:(BOOL)on forUID:(NSString *)uid name:(NSString *)name nick:(NSString *)nick {
    return [self setBadge:bid granted:on forUID:uid name:name nick:nick note:nil];
}

- (BOOL)setBadge:(NSString *)bid granted:(BOOL)on forUID:(NSString *)uid name:(NSString *)name nick:(NSString *)nick note:(NSString *)note {
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid || !bid || ![self canGrant:bid]) { CLDLog(@"registry: grant of %@ refused", bid); return NO; }
    NSMutableDictionary *m = [self.mergedMap mutableCopy];
    NSMutableDictionary *e = [self editableEntry:uid in:m name:name nick:nick];
    NSMutableArray *ids = e[@"badges"];
    NSMutableDictionary *grants = [CLDDict(e[@"grants"]) mutableCopy];
    if (on && ![ids containsObject:bid]) {
        [ids addObject:bid];
        NSMutableDictionary *g = [@{ @"by": [self currentUID] ?: @"", @"byName": [self currentUsername] ?: @"",
                                     @"at": @((long long)NSDate.date.timeIntervalSince1970) } mutableCopy];
        if (note.length) g[@"note"] = [note substringToIndex:MIN(note.length, (NSUInteger)60)];
        grants[bid] = g;
    } else if (!on) {
        [ids removeObject:bid];
        [grants removeObjectForKey:bid];
        if ([self isCustomID:bid]) { NSMutableDictionary *c = [CLDDict(e[@"custom"]) mutableCopy]; [c removeObjectForKey:bid]; e[@"custom"] = c; }
    }
    e[@"grants"] = grants;
    m[uid] = e;
    [self saveMap:m];
    CLDLog(@"registry: uid %@ %@ %@ by @%@", uid, on ? @"+" : @"-", bid, [self currentUsername]);
    return YES;
}

- (BOOL)setFrame:(NSString *)frameID forUID:(NSString *)uid name:(NSString *)name {
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid || ![self canCreateCustom] || (frameID.length && [CLDAvatarExclusiveFrameIDs() containsObject:frameID])) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        CLDLog(@"registry: frame change refused");
        return NO;
    }
    NSMutableDictionary *m = [self.mergedMap mutableCopy];
    NSMutableDictionary *e = [self editableEntry:uid in:m name:name nick:nil];
    if (frameID.length) {
        e[@"frame"] = frameID;
        e[@"frameAt"] = @((long long)NSDate.date.timeIntervalSince1970);
        e[@"frameBy"] = [self currentUsername] ?: @"";
    } else {
        [e removeObjectsForKeys:@[@"frame", @"frameAt", @"frameBy"]];
    }
    m[uid] = e;
    [self saveMap:m];
    CLDLog(@"registry: uid %@ frame %@", uid, frameID ?: @"-");
    return YES;
}

- (NSString *)createCustomBadgeTitled:(NSString *)title desc:(NSString *)desc forUID:(NSString *)uid
                                 name:(NSString *)name nick:(NSString *)nick {
    uid = [CLDRegistry normalizeUID:uid];
    title = [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!uid || !title.length || ![self canCreateCustom]) return nil;
    NSString *cid = [NSString stringWithFormat:@"c%lld", (long long)(NSDate.date.timeIntervalSince1970 * 1000)];
    NSMutableDictionary *m = [self.mergedMap mutableCopy];
    NSMutableDictionary *e = [self editableEntry:uid in:m name:name nick:nick];
    NSMutableDictionary *c = [CLDDict(e[@"custom"]) mutableCopy];
    c[cid] = @{ @"title": [title substringToIndex:MIN(title.length, 32)], @"desc": desc ?: @"" };
    e[@"custom"] = c;
    m[uid] = e;
    [self storeLocal:m];
    return [self setBadge:cid granted:YES forUID:uid name:name nick:nick] ? cid : nil;
}

- (BOOL)setCustomBadge:(NSString *)cid title:(NSString *)title desc:(NSString *)desc forUID:(NSString *)uid {
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid || !cid || ![self canCreateCustom]) return NO;
    NSMutableDictionary *m = [self.mergedMap mutableCopy];
    NSMutableDictionary *e = [self editableEntry:uid in:m name:nil nick:nil];
    NSMutableDictionary *c = [CLDDict(e[@"custom"]) mutableCopy];
    NSMutableDictionary *one = [CLDDict(c[cid]) mutableCopy];
    if (title) one[@"title"] = [title substringToIndex:MIN(title.length, (NSUInteger)32)];
    if (desc) one[@"desc"] = desc;
    c[cid] = one;
    e[@"custom"] = c;
    m[uid] = e;
    [self saveMap:m];
    return YES;
}

- (NSArray<CLDBadgeDef *> *)customDefsForUID:(NSString *)uid {
    NSMutableArray *out = [NSMutableArray array];
    for (CLDBadgeDef *d in [self badgeDefsForUID:uid]) if (d.custom) [out addObject:d];
    return out;
}

static NSData *CLDBadgePNG(UIImage *img) {
    CGSize s = img.size;
    CGFloat side = MIN(s.width, s.height);
    if (side < 1) return nil;
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
    f.scale = 1;
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(96, 96) format:f];
    return [r PNGDataWithActions:^(__unused UIGraphicsImageRendererContext *c) {
        CGFloat k = 96.0 / side;
        [img drawInRect:CGRectMake(-(s.width - side) / 2.0 * k, -(s.height - side) / 2.0 * k, s.width * k, s.height * k)];
    }];
}

- (void)setImage:(UIImage *)image forCustomBadge:(NSString *)cid uid:(NSString *)uid done:(void (^)(BOOL, NSString *))done {
    void (^finish)(BOOL, NSString *) = ^(BOOL ok, NSString *msg) {
        dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok, msg); });
    };
    uid = [CLDRegistry normalizeUID:uid];
    NSString *token = [_db stringForKey:kToken], *feed = [self serverURL];
    if (!uid || ![self isCustomID:cid] || ![self canCreateCustom]) { finish(NO, CLDL(@"только владелец, только кастомный бейдж")); return; }
    if (!token.length || ![feed hasSuffix:@"/badges.json"]) { finish(NO, @"нужны «Сервер значков» и «Токен сервера»"); return; }
    NSData *png = image ? CLDBadgePNG(image) : nil;
    if (!png) { finish(NO, CLDL(@"не удалось прочитать картинку")); return; }
    NSString *name = [NSString stringWithFormat:@"%@-%lld.png", cid, (long long)NSDate.date.timeIntervalSince1970];
    NSString *url = [[feed substringToIndex:feed.length - @"badges.json".length] stringByAppendingFormat:@"img/%@", name];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    r.HTTPMethod = @"PUT";
    r.HTTPBody = png;
    [r setValue:@"image/png" forHTTPHeaderField:@"Content-Type"];
    [r setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    __weak typeof(self) ws = self;
    [[NSURLSession.sharedSession dataTaskWithRequest:r completionHandler:^(NSData *d, NSURLResponse *resp, NSError *err) {
        NSInteger code = [resp isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        if (code != 200) { finish(NO, code == 401 ? CLDL(@"токен не подходит") : [NSString stringWithFormat:CLDL(@"сервер ответил %ld"), (long)code]); return; }
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDRegistry *s = ws;
            if (!s) return;
            NSMutableDictionary *m = [s.mergedMap mutableCopy];
            NSMutableDictionary *e = [CLDDict(m[uid]) mutableCopy];
            NSMutableDictionary *c = [CLDDict(e[@"custom"]) mutableCopy];
            NSMutableDictionary *def = [CLDDict(c[cid]) mutableCopy];
            if (!def.count) { finish(NO, CLDL(@"бейдж не найден")); return; }
            def[@"img"] = url;
            c[cid] = def; e[@"custom"] = c; m[uid] = e;
            [s saveMap:m];
            finish(YES, CLDL(@"картинка сохранена"));
        });
    }] resume];
}

- (void)removeUID:(NSString *)uid {
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid || ![self isOwnerCurrent]) return;
    NSMutableDictionary *m = [self.mergedMap mutableCopy];
    [m removeObjectForKey:uid];
    [self saveMap:m];
}

- (NSString *)exportJSON {
    NSMutableDictionary *m = [self.mergedMap mutableCopy];
    NSString *o = [self ownerUID];
    if (o) m[@"_owner"] = o;
    NSData *d = [NSJSONSerialization dataWithJSONObject:m options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:nil];
    return d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : @"{}";
}

- (NSString *)serverURL {
    id o = [_db objectForKey:kServerURL];
    if ([o isKindOfClass:NSString.class] && [(NSString *)o containsString:@".workers.dev"]) return CLDBadgesFeedURL;
    return [o isKindOfClass:NSString.class] && [(NSString *)o length] ? o : CLDBadgesFeedURL;
}

- (void)setServerURL:(NSString *)url {
    NSString *t = [url stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (t.length && ![t hasPrefix:@"https://"]) return;
    [CLDSettings.shared setObject:(t.length ? t : nil) forKey:kServerURL];
    [self refreshShared];
}

- (void)refreshShared {
    dispatch_async(dispatch_get_main_queue(), ^{ CLDSocialRefresh(); });
    NSString *su = [self serverURL];
    NSURL *url = su.length ? [NSURL URLWithString:su] : nil;
    if (!url) return;
    NSURLRequest *req = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                     timeoutInterval:15];
    CLDAPITransportRequest(req, ^(NSData *data, NSURLResponse *resp, NSError *err) {
        NSInteger code = [resp isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        if (data && code == 200) {
            @synchronized (self) {
                if ([data isEqualToData:self->_lastFeed]) return;
                self->_lastFeed = data;
            }
        }
        id json = (data && code == 200) ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (![json isKindOfClass:NSDictionary.class]) { CLDLog(@"registry: shared list not loaded (%ld %@)", (long)code, err); return; }
        NSMutableDictionary *clean = [NSMutableDictionary dictionary];
        [(NSDictionary *)json enumerateKeysAndObjectsUsingBlock:^(id k, id v, __unused BOOL *stop) {
            if (![k isKindOfClass:NSString.class] || [k hasPrefix:@"_"]) return;
            NSString *uid = [CLDRegistry normalizeUID:k];
            if (uid && [v isKindOfClass:NSDictionary.class]) clean[uid] = v;
        }];
        NSString *owner = [CLDRegistry normalizeUID:((NSDictionary *)json)[@"_owner"]];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (owner) [self->_db setObject:owner forKey:kSharedOwner];
            else [self->_db removeObjectForKey:kSharedOwner];
            [self storeSharedMap:clean];
            [self indexNamesFrom:clean];
            CLDLog(@"registry: shared list %lu users", (unsigned long)clean.count);
        });
    });
}

- (void)noteViewedUser:(id)user {
    [self learnUser:user];
    NSString *uid = [self uidFromUser:user];
    if (!uid || [uid isEqualToString:[self currentUID]]) return;
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithObject:uid forKey:@"uid"];
    NSString *name = [self usernameFromUser:user];
    if (name) d[@"name"] = name;
    id nick = CLDKVC(user, @"nickname");
    if ([nick isKindOfClass:NSString.class]) d[@"nick"] = nick;
    _lastViewed = d;
}

#pragma mark - display names

static NSString *CLDNameKey(NSString *s) {
    s = [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return s.length >= 3 ? s : nil;
}

- (BOOL)mayBeStyledUID:(NSString *)uid {
    NSSet *s;
    @synchronized (self) { s = _styledUIDs; }
    return uid && ([s containsObject:uid] || CLDSocialKnows(uid));
}

NSString * const CLDRegistryNamesChangedNotification = @"CLDRegistryNamesChanged";
static void CLDAnnounceNames(void) {
    static BOOL queued;
    if (queued) return;
    queued = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        queued = NO;
        [NSNotificationCenter.defaultCenter postNotificationName:CLDRegistryNamesChangedNotification object:nil];
    });
}

- (BOOL)addNamesFrom:(NSDictionary *)map {
    BOOL changed = NO;
    for (NSString *uid in map) {
        NSDictionary *e = CLDDict(map[uid]);
        NSString *k = CLDNameKey([e[@"nick"] isKindOfClass:NSString.class] ? e[@"nick"] : nil);
        if (k && ![_names[k] isEqualToString:uid]) { _names[k] = uid; changed = YES; }
        NSString *h = [e[@"name"] isKindOfClass:NSString.class] && [e[@"name"] length] ? e[@"name"] : nil;
        NSString *hk = h ? CLDNameKey([@"@" stringByAppendingString:h]) : nil;
        if (hk && ![_names[hk] isEqualToString:uid]) { _names[hk] = uid; changed = YES; }
    }
    if (changed) { [_db setObject:_names forKey:kNames]; CLDAnnounceNames(); }
    return changed;
}

- (void)indexNamesFrom:(NSDictionary *)map {
    @synchronized (self) { _styledUIDs = [NSSet setWithArray:map.allKeys]; }
    [self addNamesFrom:map];
    CLDAnnounceNames();
}

- (void)indexHandlesFrom:(NSDictionary *)map {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ [self indexHandlesFrom:map]; }); return; }
    [self addNamesFrom:map];
}

void CLDAvatarLearnUser(id user, NSString *uid);
- (void)learnUser:(id)user {
    if (!user || !NSThread.isMainThread) return;
    NSString *uid = [self uidFromUser:user];
    CLDAvatarLearnUser(user, uid);
    NSString *k = CLDNameKey([CLDKVC(user, @"nickname") isKindOfClass:NSString.class] ? CLDKVC(user, @"nickname") : nil);
    id h = CLDKVC(user, @"uniqueID") ?: CLDKVC(user, @"uniqueId");
    NSString *hk = CLDNameKey([h isKindOfClass:NSString.class] ? [@"@" stringByAppendingString:h] : nil);
    if (uid && hk && ![_names[hk] isEqualToString:uid] && [self badgesForUID:uid].count) {
        [_names removeObjectsForKeys:[[_names allKeysForObject:uid] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF BEGINSWITH '@'"]]];
        _names[hk] = uid;
        [_db setObject:_names forKey:kNames];
        CLDAnnounceNames();
    }
    if (!uid || !k || [_names[k] isEqualToString:uid]) return;
    if (![self badgesForUID:uid].count) return;
    [_names removeObjectsForKeys:[[_names allKeysForObject:uid] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"NOT (SELF BEGINSWITH '@')"]]];
    _names[k] = uid;
    [_db setObject:_names forKey:kNames];
    CLDAnnounceNames();
}

- (NSString *)uidForDisplayName:(NSString *)text {
    NSString *k = CLDNameKey(text);
    if (!k) return nil;
    NSString *uid = _names[k];
    if (uid) return uid;
    if (![k hasPrefix:@"@"] && k.length <= 24 && [k rangeOfString:@" "].location == NSNotFound) {
        uid = _names[[@"@" stringByAppendingString:k]];
        if (uid) return uid;
    }
    static NSString *myNick, *myUID;
    static CFAbsoluteTime at;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - at > 10) {
        at = now;
        id me = [self currentUserModel];
        id n = CLDKVC(me, @"nickname");
        myNick = CLDNameKey([n isKindOfClass:NSString.class] ? n : nil);
        myUID = [self uidFromUser:me];
    }
    return myNick && [myNick isEqualToString:k] ? myUID : nil;
}

#pragma mark - auto-publish

- (BOOL)hasPublishToken { return [_db stringForKey:kToken].length > 0; }

- (void)setPublishToken:(NSString *)token {
    NSString *t = [token stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (t.length) [_db setObject:t forKey:kToken]; else [_db removeObjectForKey:kToken];
    _publishStatus = t.length ? CLDL(@"токен сохранён") : nil;
    if (t.length) [self publishNow];
}

- (NSString *)publishStatus { return _publishStatus; }

- (void)schedulePublish {
    if (![self hasPublishToken] || _publishQueued) return;
    _publishQueued = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self->_publishQueued = NO;
        [self publishNow];
    });
}

- (void)publishNow {
    NSString *token = [_db stringForKey:kToken];
    NSString *su = [self serverURL];
    NSURL *api = su.length ? [NSURL URLWithString:su] : nil;
    if (!token.length) return;
    if (!api) { _publishStatus = CLDL(@"укажи «Сервер значков»"); return; }
    _publishStatus = CLDL(@"публикуется…");
    NSUInteger gen = _localGen;
    NSDictionary *sent = self.mergedMap;
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:api cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20];
    r.HTTPMethod = @"PUT";
    r.HTTPBody = [[self exportJSON] dataUsingEncoding:NSUTF8StringEncoding];
    [r setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    __weak typeof(self) ws = self;
    [[NSURLSession.sharedSession dataTaskWithRequest:r completionHandler:^(NSData *d, NSURLResponse *resp, NSError *err) {
        NSInteger code = [resp isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)resp).statusCode : 0;
        NSString *status = code == 200 ? CLDL(@"опубликовано")
            : code == 401 ? CLDL(@"ошибка: токен не подходит")
            : [NSString stringWithFormat:CLDL(@"ошибка %ld"), (long)code];
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDRegistry *s = ws;
            if (!s) return;
            s->_publishStatus = status;
            CLDLog(@"registry: publish %@", status);
            if (code == 200 && s->_localGen == gen) {
                [s storeSharedMap:sent];
                [s->_db removeObjectForKey:kUIDMap];
                @synchronized (s) { s->_lastFeed = nil; }
            }
            [NSNotificationCenter.defaultCenter postNotificationName:CLDSettingsDidChangeNotification object:nil];
        });
    }] resume];
}

#pragma mark - own display choice

- (BOOL)isBadgeHidden:(NSString *)bid {
    id order = CLDSocialMe(self.currentUID)[@"order"];
    return bid && [order isKindOfClass:NSArray.class] && [order containsObject:@"_v"] && ![order containsObject:bid];
}

- (NSDictionary *)nicknamePresentationForUID:(NSString *)uid {
    id saved = uid.length ? [_db dictionaryForKey:kNicknamePresentation][uid] : nil;
    return [saved isKindOfClass:NSDictionary.class] ? saved : nil;
}

- (void)setNicknamePalette:(NSString *)bid enabled:(BOOL)enabled {
    NSString *uid = [self currentUID];
    if (!uid.length) return;
    if (bid.length && ![[[self nicknamePalettesForUID:uid] valueForKey:@"bid"] containsObject:bid]) {
        if (enabled) return;
        bid = nil;
    }
    NSMutableDictionary *saved = [[_db dictionaryForKey:kNicknamePresentation] mutableCopy] ?: [NSMutableDictionary dictionary];
    saved[uid] = @{@"gp": bid ?: @"", @"grad": @(enabled)};
    [CLDSettings.shared setObject:saved forKey:kNicknamePresentation];
}

- (void)confirmNicknamePresentation:(NSDictionary *)sent forUID:(NSString *)uid {
    if (!uid.length || !sent.count) return;
    NSMutableDictionary *saved = [[_db dictionaryForKey:kNicknamePresentation] mutableCopy];
    NSMutableDictionary *pending = [[self nicknamePresentationForUID:uid] mutableCopy];
    BOOL changed = NO;
    for (NSString *key in sent) {
        if (![pending[key] isEqual:sent[key]]) continue;
        [pending removeObjectForKey:key];
        changed = YES;
    }
    if (!changed) return;
    if (pending.count) saved[uid] = pending;
    else [saved removeObjectForKey:uid];
    [CLDSettings.shared setObject:saved forKey:kNicknamePresentation];
}

- (NSString *)pickedGradient {
    NSString *uid = [self currentUID];
    id n = [self nicknamePresentationForUID:uid][@"gp"] ?: (uid.length ? CLDSocialMe(uid)[@"gp"] : nil);
    return [n isKindOfClass:NSString.class] && [(NSString *)n length] ? n : nil;
}

- (BOOL)nickGradientOn {
    NSString *uid = [self currentUID];
    id value = [self nicknamePresentationForUID:uid][@"grad"] ?: (uid.length ? CLDSocialMe(uid)[@"grad"] : nil);
    return ![value isEqual:@NO];
}
static BOOL CLDHasNicknamePalette(CLDBadgeDef *badge) {
    return badge.grantedAt || badge.grantedBy.length || [badge.bid isEqualToString:@"owner"];
}

static CLDBadgeDef *CLDIssuedNicknamePalette(NSDictionary *entry) {
    id start = entry[@"color"], end = entry[@"colorEnd"];
    NSString *pattern = @"^#[0-9A-Fa-f]{6}$";
    if (![start isKindOfClass:NSString.class] || [start rangeOfString:pattern options:NSRegularExpressionSearch].location == NSNotFound) return nil;
    CLDBadgeDef *palette = [CLDBadgeDef new];
    palette.bid = @"_issued";
    palette.title = CLDLocalized(@"Administrator palette", @"Палитра администратора", @"管理者からのパレット");
    palette.c1 = (uint32_t)strtoul([start UTF8String] + 1, NULL, 16);
    palette.c2 = [end isKindOfClass:NSString.class] && [end rangeOfString:pattern options:NSRegularExpressionSearch].location != NSNotFound
        ? (uint32_t)strtoul([end UTF8String] + 1, NULL, 16) : palette.c1;
    return palette;
}

- (NSArray<CLDBadgeDef *> *)nicknamePalettesForUID:(NSString *)uid {
    uid = [CLDRegistry normalizeUID:uid];
    if (!uid.length) return @[];
    NSMutableArray<CLDBadgeDef *> *palettes = [NSMutableArray array];
    CLDBadgeDef *issued = CLDIssuedNicknamePalette([self entryForUID:uid]);
    if (issued) [palettes addObject:issued];
    for (CLDBadgeDef *badge in [self badgeDefsForUID:uid])
        if (CLDHasNicknamePalette(badge)) [palettes addObject:badge];
    return palettes;
}

#pragma mark - styles

- (CLDUserStyle *)styleForUser:(id)user {
    NSString *uid = [self uidFromUser:user];
    CLDUserStyle *s = [self styleForUID:uid handle:[self usernameFromUser:user]];
    if (s) [self learnUser:user];
    return s;
}

- (CLDUserStyle *)styleForUID:(NSString *)uid {
    uid = [CLDRegistry normalizeUID:uid];
    NSString *handle = (uid && [uid isEqualToString:[self currentUID]]) ? [self currentUsername] : nil;
    return [self styleForUID:uid handle:handle];
}

- (CLDUserStyle *)styleForUID:(NSString *)uid handle:(__unused NSString *)handle {
    uid = [CLDRegistry normalizeUID:uid];
    NSDictionary *e = [self entryForUID:uid];
    NSDictionary *me = CLDSocialMe(uid), *rec = CLDSocialRec(uid);
    if (!e && !me && !rec) return nil;
    NSMutableArray<CLDBadgeDef *> *all = [NSMutableArray array];
    for (NSString *bid in e ? [self validIDsIn:e uid:uid] : @[]) [all addObject:[self defFor:bid entry:e]];
    NSDictionary *own = [me[@"custom"] isKindOfClass:NSDictionary.class] ? me[@"custom"] : nil;
    for (CLDBadgeDef *d in all) {
        NSDictionary *c = d.custom ? own[d.bid] : nil;
        if (![c isKindOfClass:NSDictionary.class]) continue;
        if ([c[@"title"] length]) d.title = c[@"title"];
        if ([c[@"desc"] isKindOfClass:NSString.class]) d.desc = c[@"desc"];
        NSString *img = CLDSocialImageURL(c[@"img"]);
        if (img) d.imageURL = img;
        NSArray *g = [c[@"grad"] isKindOfClass:NSArray.class] ? c[@"grad"] : nil;
        if (g.count == 2 && [g[0] isKindOfClass:NSString.class] && [g[1] isKindOfClass:NSString.class] && [g[0] length] == 7 && [g[1] length] == 7) {
            d.c1 = (uint32_t)strtoul([g[0] UTF8String] + 1, NULL, 16);
            d.c2 = (uint32_t)strtoul([g[1] UTF8String] + 1, NULL, 16);
        }
    }
    NSArray *og = [me[@"ownerGrad"] isKindOfClass:NSArray.class] ? me[@"ownerGrad"] : nil;
    if (og.count == 2 && [og[0] isKindOfClass:NSString.class] && [og[1] isKindOfClass:NSString.class] && [og[0] length] == 7 && [og[1] length] == 7)
        for (CLDBadgeDef *d in all) if ([d.bid isEqualToString:@"owner"]) {
            d.c1 = (uint32_t)strtoul([og[0] UTF8String] + 1, NULL, 16);
            d.c2 = (uint32_t)strtoul([og[1] UTF8String] + 1, NULL, 16);
        }
    NSArray *order = [me[@"order"] isKindOfClass:NSArray.class] ? me[@"order"] : nil;
    if (order.count) {
        [all sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(CLDBadgeDef *a, CLDBadgeDef *b) {
            NSUInteger ia = [order indexOfObject:a.bid], ib = [order indexOfObject:b.bid];
            return ia == ib ? NSOrderedSame : ia < ib ? NSOrderedAscending : NSOrderedDescending;
        }];
    }
    CLDBadgeDef *issued = CLDIssuedNicknamePalette(e);
    NSDictionary *identity = [self noxCosmeticsForUID:uid];
    NSString *alias = CLDNoxDisplayName(identity[@"displayName"]);
    BOOL verified = identity[@"noxVerified"] == (__bridge id)kCFBooleanTrue;
    NSString *effect = [identity[@"nameEffect"] isKindOfClass:NSString.class] ? identity[@"nameEffect"] : nil;
    NSArray *stops = CLDNoxStops(effect);
    if (!all.count && !issued && !rec && !alias && !verified && !stops.count) return nil;

    BOOL mine = uid && [uid isEqualToString:[self currentUID]];
    CLDUserStyle *s = [CLDUserStyle new];
    s.uid = uid;
    s.noxDisplayName = alias;
    s.noxVerified = verified;
    NSMutableArray *shown = [NSMutableArray array], *ids = [NSMutableArray array];
    BOOL strict = [order containsObject:@"_v"];
    for (CLDBadgeDef *d in all) {
        if (strict && ![order containsObject:d.bid]) continue;
        [shown addObject:d]; [ids addObject:d.bid];
    }
    if (verified) {
        CLDBadgeDef *mark = [CLDBadgeDef new];
        mark.bid = @"nox_verified";
        mark.title = CLDLocalized(@"Verified by Nox", @"Подтверждено Nox", @"Nox 認証済み");
        mark.desc = CLDLocalized(@"Only shown in Nox. Independent of TikTok verification.",
            @"Эту отметку видят пользователи Nox. Верификация TikTok оформляется отдельно.",
            @"Nox 内だけの印です。TikTok の認証とは別です。");
        mark.symbol = @"checkmark.seal.fill";
        mark.c1 = 0xA8B5C8; mark.c2 = 0xFAFCFF;
        [shown insertObject:mark atIndex:0]; [ids insertObject:mark.bid atIndex:0];
    }
    s.badges = shown;
    s.badgeIDs = ids;

    BOOL enabled = mine ? [self nickGradientOn] : ![me[@"grad"] isEqual:@NO];
    if (!enabled) return s;
    if (stops.count > 1) {
        s.noxEffect = effect;
        s.nickHex = [stops.firstObject unsignedIntValue];
        s.nickHex2 = [stops.lastObject unsignedIntValue];
        s.nickGradient = YES;
        s.hasNickColor = YES;
        return s;
    }
    id pick = mine ? [self pickedGradient] : me[@"gp"];
    CLDBadgeDef *newest = nil, *chosen = nil;
    for (CLDBadgeDef *d in all) {
        if (!CLDHasNicknamePalette(d)) continue;
        if ([d.bid isEqual:pick]) chosen = d;
        if (!newest || [d.grantedAt ?: NSDate.distantPast compare:newest.grantedAt ?: NSDate.distantPast] != NSOrderedAscending) newest = d;
    }
    CLDBadgeDef *palette = chosen ?: issued ?: newest;
    if (palette) {
        s.hasNickColor = YES;
        s.nickHex = palette.c1;
        s.nickHex2 = palette.c2;
        s.nickGradient = palette.c1 != palette.c2;
        s.nickPaletteID = palette.bid;
    }
    return s;
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
