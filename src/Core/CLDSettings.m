// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDSettings.h"
#import "CLDLogger.h"
#import <os/lock.h>

BOOL CLDIntegrityOK(void);
BOOL CLDModDisabled(void);
static inline BOOL CLDGuardOK(void) { return !CLDModDisabled() && CLDIntegrityOK(); }

static BOOL CLDFeatureKey(NSString *k) {
    return [k hasPrefix:@"feature."] || [k hasPrefix:@"fun."];
}

NSString * const CLDSettingsDidChangeNotification = @"CLDSettingsDidChangeNotification";

static NSString * const kSuite  = @"com.claudetok.ios.settings";
static NSString * const kMode   = @"cld.mode";
static NSString * const kAccent = @"cld.accent";
static NSString * const kBeniMigration = @"cld.beniMigration";
static NSString * const kHubMigration = @"cld.hubMigration";
static NSString * const kLegacyTikTokAppearance = @"app.tiktokAppearance";
static NSString * const kRetiredGravity = @"fun.zeroG";

static id CLDWithoutLegacyLookAppearance(NSString *key, id value) {
    if (![key hasPrefix:@"cld.appearance."] || ![value isKindOfClass:NSDictionary.class]) return value;
    NSMutableDictionary *cleaned = nil;
    for (id slot in value) {
        id look = value[slot];
        if (![look isKindOfClass:NSDictionary.class]) continue;
        id prefs = look[@"prefs"];
        if (![prefs isKindOfClass:NSDictionary.class] || !prefs[kLegacyTikTokAppearance]) continue;
        NSMutableDictionary *keepPrefs = [prefs mutableCopy];
        [keepPrefs removeObjectForKey:kLegacyTikTokAppearance];
        NSMutableDictionary *keepLook = [look mutableCopy];
        keepLook[@"prefs"] = keepPrefs;
        if (!cleaned) cleaned = [value mutableCopy];
        cleaned[slot] = keepLook;
    }
    return cleaned ?: value;
}

static void CLDMigrateDefaultAccent(NSUserDefaults *settings, NSDictionary *stored) {
    if ([settings boolForKey:kBeniMigration]) return;

    id custom = stored[@"accent.custom"];
    BOOL legacyCustom = !custom || ([custom isKindOfClass:NSString.class] &&
        (![custom length] || [custom caseInsensitiveCompare:@"47A76A"] == NSOrderedSame));
    BOOL previousDefault = [stored[@"cld.ccEdition"] isEqual:@YES] &&
        [stored[kAccent] isEqual:@(CLDAccentGreen)] &&
        (!stored[@"accent.saturation"] || [stored[@"accent.saturation"] isEqual:@1.0]) &&
        !stored[@"theme.custom"] && !stored[@"accent.scene"] && legacyCustom;
    if (previousDefault) [settings removeObjectForKey:kAccent];
    [settings setBool:YES forKey:kBeniMigration];
}

static void CLDMigrateHubScene(NSUserDefaults *settings, NSDictionary *stored) {
    if ([settings boolForKey:kHubMigration]) return;
    // Registered defaults are not stored. Only remove an exact copy of the
    // previous factory scene, for example after restoring a cc-205 export.
    NSDictionary *oldScene = @{@"mode": @1, @"colors": @[@"#E65269", @"#FF6A00", @"#B92D5D", @"#CC805A"]};
    if (!stored[@"accent.scene"] && [settings objectForKey:kAccent] &&
        ![[settings objectForKey:kAccent] isEqual:@(CLDAccentBeni)]) {
        // A single, explicitly chosen colour from before the scene editor.
        [settings setObject:@{@"mode": @0} forKey:@"accent.scene"];
    } else if ([stored[@"accent.scene"] isEqual:oldScene] &&
        (!stored[kAccent] || [stored[kAccent] isEqual:@(CLDAccentBeni)]) &&
        (!stored[@"accent.custom"] || [stored[@"accent.custom"] isEqual:@"E65269"]) &&
        (!stored[@"accent.saturation"] || [stored[@"accent.saturation"] isEqual:@1]) &&
        !stored[@"theme.custom"]) {
        [settings removeObjectForKey:@"accent.scene"];
    }
    [settings setBool:YES forKey:kHubMigration];
}

static os_unfair_lock gCacheLock = OS_UNFAIR_LOCK_INIT;
static NSMutableDictionary *gCache;
static void CLDCacheClear(void) {
    os_unfair_lock_lock(&gCacheLock);
    [gCache removeAllObjects];
    os_unfair_lock_unlock(&gCacheLock);
}

@implementation CLDSettings {
    NSUserDefaults *_db;
}

+ (instancetype)shared {
    static CLDSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CLDSettings new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _db = [[NSUserDefaults alloc] initWithSuiteName:kSuite] ?: NSUserDefaults.standardUserDefaults;
        NSDictionary *stored = [_db persistentDomainForName:kSuite];
        CLDMigrateDefaultAccent(_db, stored);
        CLDMigrateHubScene(_db, stored);
        for (NSString *key in stored) {
            if ([key hasPrefix:@"konata."] || [key isEqualToString:@"feature.konata"] ||
                [key isEqualToString:@"fun.lags"] || [key hasPrefix:kRetiredGravity] || [key isEqualToString:@"design.style"] ||
                [key isEqualToString:kLegacyTikTokAppearance]) {
                [_db removeObjectForKey:key];
            } else {
                id value = stored[key];
                id cleaned = CLDWithoutLegacyLookAppearance(key, value);
                if (cleaned != value) [_db setObject:cleaned forKey:key];
            }
        }
        if ([_db objectForKey:@"verify.author"]) [_db removeObjectForKey:@"verify.author"];
        gCache = [NSMutableDictionary dictionary];
        [NSNotificationCenter.defaultCenter addObserverForName:NSUserDefaultsDidChangeNotification object:nil queue:nil
                                                    usingBlock:^(__unused NSNotification *n) { CLDCacheClear(); }];
        NSUserDefaults *db = _db;
        for (NSString *n in @[@"UIApplicationDidEnterBackgroundNotification", @"UIApplicationWillTerminateNotification", @"UIApplicationWillResignActiveNotification"])
            [NSNotificationCenter.defaultCenter addObserverForName:n object:nil queue:nil usingBlock:^(__unused NSNotification *x) { [db synchronize]; }];
        [NSNotificationCenter.defaultCenter addObserverForName:@"UIApplicationDidReceiveMemoryWarningNotification" object:nil queue:nil
                                                    usingBlock:^(__unused NSNotification *x) { CLDCacheClear(); }];
    }
    return self;
}

static volatile int gPerf = -1;
static BOOL CLDHeavyBool(NSString *k) {
    static NSSet<NSString *> *keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        keys = [NSSet setWithArray:@[@"fun.motionBlur", @"fun.motionCues",
                                     @"feature.adaptiveUI", @"video.ambient", @"nick.shimmer", @"nick.particles"]];
    });
    return k && [keys containsObject:k];
}
static BOOL CLDHeavyInt(NSString *k) { return [k isEqualToString:@"feed.scrollAnim"]; }

- (void)notifyChanged {
    gPerf = -1;
    CLDCacheClear();
    [NSNotificationCenter.defaultCenter postNotificationName:CLDSettingsDidChangeNotification object:self];
}

#pragma mark - Appearance

- (CLDMode)mode     { return (CLDMode)[_db integerForKey:kMode]; }
- (CLDAccent)accent {
    return [_db objectForKey:kAccent] ? (CLDAccent)[_db integerForKey:kAccent] : CLDAccentBeni;
}

- (void)setMode:(CLDMode)mode {
    [_db setInteger:mode forKey:kMode];
    [self notifyChanged];
}
- (void)setAccent:(CLDAccent)accent {
    [_db setInteger:accent forKey:kAccent];
    [self notifyChanged];
}

#pragma mark - Generic flags

- (id)cachedObjectForKey:(NSString *)key {
    if (!key) return nil;
    os_unfair_lock_lock(&gCacheLock);
    id v = gCache[key];
    os_unfair_lock_unlock(&gCacheLock);
    if (v) return v == NSNull.null ? nil : v;
    v = [_db objectForKey:key];
    os_unfair_lock_lock(&gCacheLock);
    if (gCache.count > 600) [gCache removeAllObjects];
    gCache[key] = v ?: NSNull.null;
    os_unfair_lock_unlock(&gCacheLock);
    return v;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

- (BOOL)perfMode {
    int p = gPerf;
    if (p < 0) {
        id v = [self cachedObjectForKey:@"perf.mode"];
        p = [v respondsToSelector:@selector(boolValue)] && [v boolValue] ? 1 : 0;
        gPerf = p;
    }
    return p == 1;
}
- (BOOL)storedBoolForKey:(NSString *)key {
    if (CLDFeatureKey(key) && !CLDGuardOK()) return NO;
    id v = [self cachedObjectForKey:key];
    return [v respondsToSelector:@selector(boolValue)] ? [v boolValue] : NO;
}
- (BOOL)boolForKey:(NSString *)key {
    if (gPerf != 0 && [self perfMode] && CLDHeavyBool(key)) return NO;
    if (([key isEqualToString:@"avatar.spin"] || [key isEqualToString:@"fx.press"] || [key isEqualToString:@"fun.motionBlur"] ||
         [key isEqualToString:@"nick.particles"] || [key isEqualToString:@"nick.shimmer"]) &&
        [self storedBoolForKey:@"cld.reduceMotion"]) return NO;
    return [self storedBoolForKey:key];
}
- (NSInteger)integerForKey:(NSString *)key {
    if (CLDHeavyInt(key) && ((gPerf != 0 && [self perfMode]) || [self storedBoolForKey:@"cld.reduceMotion"])) return 0;
    return [self storedIntegerForKey:key];
}
- (NSInteger)storedIntegerForKey:(NSString *)key {
    id v = [self cachedObjectForKey:key];
    return [v respondsToSelector:@selector(integerValue)] ? [v integerValue] : 0;
}

- (void)setBool:(BOOL)value forKey:(NSString *)key {
    [_db setBool:value forKey:key];
    [self notifyChanged];
}
- (void)setInteger:(NSInteger)value forKey:(NSString *)key {
    [_db setInteger:value forKey:key];
    [self notifyChanged];
}

- (id)objectForKey:(NSString *)key {
    if (CLDFeatureKey(key) && !CLDGuardOK()) return @NO;
    if (gPerf != 0 && [self perfMode] && (CLDHeavyBool(key) || CLDHeavyInt(key))) return @NO;
    return [self cachedObjectForKey:key];
}
- (void)setObject:(id)value forKey:(NSString *)key {
    if (value) [_db setObject:value forKey:key]; else [_db removeObjectForKey:key];
    [self notifyChanged];
}

- (void)flush { [_db synchronize]; }

- (void)registerDefaults:(NSDictionary<NSString *,id> *)defaults {
    [_db registerDefaults:defaults];
    CLDCacheClear();
}

#pragma mark - JSON export / import

static BOOL CLDIsSettingKey(NSString *k) {
    static NSArray *prefixes, *skip;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        prefixes = @[@"cld.", @"app.", @"pip.", @"offline.", @"emoji.", @"links.", @"feature.", @"feed.", @"inbox.", @"stickers.", @"avatar.", @"font.", @"accent.", @"comments.", @"typing.", @"region.", @"videoMeta.", @"notices.", @"privacy.", @"flags.", @"sponsor.", @"chat.", @"video.", @"speed.", @"story.", @"vibe.", @"autoScroll.", @"ui.",
                     @"oled.", @"motionBlur.", @"streak.", @"fun.", @"appIcon.", @"covers.", @"theme.", @"tabbar.", @"menu.", @"perf.", @"hide.", @"topTabs.", @"seekWave.", @"ghost.", @"loader.", @"download."];
        skip = @[@"streak.journal", @"streak.lastCheck", @"streak.state", @"streak.sent", @"streak.consent", @"streak.known",
                 @"streak.contacts", @"streak.convSent", @"streak.lastSent", @"fun.lags", @"feature.konata", @"chat.folders", @"ui.actionBarSkin",
                 @"avatar.banners", @"cld.lock.", kBeniMigration, kHubMigration, kRetiredGravity];
    });
    if (![k isKindOfClass:NSString.class] || [k isEqualToString:kLegacyTikTokAppearance]) return NO;
    for (NSString *s in skip) if ([k hasPrefix:s]) return NO;
    if ([k isEqualToString:@"profile.tabsStyle"] || [k isEqualToString:@"profile.bannerShade"] ||
        [k isEqualToString:@"profile.bannerFit"] || [k isEqualToString:@"profile.avatarSide"] ||
        [k isEqualToString:@"appearance.mediaAccent"] || [k isEqualToString:@"fx.press"]) return YES;
    for (NSString *p in prefixes) if ([k hasPrefix:p]) return YES;
    return NO;
}

static BOOL CLDIsJSONValue(id v) {
    if ([v isKindOfClass:NSString.class] || [v isKindOfClass:NSNumber.class]) return YES;
    if ([v isKindOfClass:NSArray.class]) { for (id x in v) if (!CLDIsJSONValue(x)) return NO; return YES; }
    if ([v isKindOfClass:NSDictionary.class]) {
        for (id k in v) if (![k isKindOfClass:NSString.class] || !CLDIsJSONValue(v[k])) return NO;
        return YES;
    }
    return NO;
}

- (NSDictionary<NSString *, id> *)exportAll {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    NSDictionary *reg = [_db volatileDomainForName:NSRegistrationDomain];
    for (NSString *k in reg) if (CLDIsSettingKey(k) && CLDIsJSONValue(reg[k])) out[k] = reg[k];
    NSDictionary *mine = [_db persistentDomainForName:kSuite];
    for (NSString *k in mine) if (CLDIsSettingKey(k) && CLDIsJSONValue(mine[k])) out[k] = mine[k];
    return out;
}

- (void)replaceLook:(NSDictionary *)look keys:(NSArray<NSString *> *)keys {
    for (NSString *key in keys) {
        if (!CLDIsSettingKey(key)) continue;
        id value = look[key];
        if (!value) [_db removeObjectForKey:key];
        else if (CLDIsJSONValue(value)) [_db setObject:value forKey:key];
    }
    [self notifyChanged];
    [self flush];
}
- (NSDictionary *)importableChanges:(NSDictionary *)values {
    if (![values isKindOfClass:NSDictionary.class]) return @{};
    NSMutableDictionary *changes = [NSMutableDictionary dictionary];
    NSDictionary *limits = @{@"profile.bannerFit":@1, @"profile.bannerShade":@2, @"profile.avatarSide":@2,
        @"appearance.mediaAccent":@1, @"fx.press":@1, @"ui.tileSize":@2};
    for (NSString *key in values) {
        id value = values[key];
        if (!CLDIsSettingKey(key) || !CLDIsJSONValue(value)) continue;
        NSNumber *limit = limits[key];
        if (limit && (![value isKindOfClass:NSNumber.class] || [value integerValue] < 0 ||
            [value doubleValue] != [value integerValue] || [value integerValue] > limit.integerValue)) continue;
        if (![value isEqual:[_db objectForKey:key]]) changes[key] = value;
    }
    return changes;
}
- (NSUInteger)restoreChanges:(NSDictionary *)values scope:(NSString *)scope {
    NSDictionary *changes = [self importableChanges:values];
    if (!scope.length || !changes.count) return 0;
    NSDictionary *stored = [_db persistentDomainForName:kSuite];
    NSMutableDictionary *before = [NSMutableDictionary dictionary];
    NSMutableArray *absent = [NSMutableArray array];
    for (NSString *k in changes) {
        if (stored[k]) before[k] = stored[k]; else [absent addObject:k];
    }
    // Local, outside the transfer schema. Undo only keys that the import actually changed.
    [_db setObject:@{@"before":before, @"absent":absent, @"scope":scope, @"after":changes} forKey:@"local.restorePoint"];
    NSUInteger count = [self importAll:changes];
    [self flush];
    return count;
}
- (BOOL)canUndoRestore:(NSString *)scope {
    NSDictionary *point = [_db dictionaryForKey:@"local.restorePoint"];
    return scope.length && [point[@"scope"] isEqual:scope];
}
- (BOOL)undoRestore:(NSString *)scope {
    if (![self canUndoRestore:scope]) return NO;
    NSDictionary *point = [_db dictionaryForKey:@"local.restorePoint"];
    NSDictionary *after = point[@"after"];
    for (NSString *k in after) {
        if (!CLDIsSettingKey(k) || ![[_db objectForKey:k] isEqual:after[k]]) continue;
        if ([point[@"absent"] containsObject:k]) [_db removeObjectForKey:k];
        else if (point[@"before"][k]) [_db setObject:point[@"before"][k] forKey:k];
    }
    [_db removeObjectForKey:@"local.restorePoint"];
    [self notifyChanged];
    [self flush];
    return YES;
}

- (NSUInteger)importAll:(NSDictionary<NSString *, id> *)values {
    NSUInteger n = 0;
    for (NSString *k in values) {
        id v = values[k];
        if (!CLDIsSettingKey(k) || !CLDIsJSONValue(v)) continue;
        [_db setObject:CLDWithoutLegacyLookAppearance(k, v) forKey:k];
        n++;
    }
    if (n) [self notifyChanged];
    return n;
}

@end

BOOL CLDPerfMode(void) { return [CLDSettings.shared perfMode]; }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
