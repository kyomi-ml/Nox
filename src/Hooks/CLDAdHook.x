// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "Claudetok.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDSafeKV.h"
#import <objc/runtime.h>
#import <objc/message.h>

static BOOL CLDAdFlag(id value) {
    if ([value isKindOfClass:NSNumber.class]) return [value isEqualToNumber:@1];
    return [value isKindOfClass:NSString.class] && ([value isEqual:@"1"] || [value caseInsensitiveCompare:@"true"] == NSOrderedSame);
}

static BOOL CLDAdHasID(id data, NSArray<NSString *> *keys) {
    for (NSString *key in keys) {
        id value = CLDSafeKV(data, key);
        if ([value isKindOfClass:NSNumber.class] && [value doubleValue] > 0) return YES;
        if ([value isKindOfClass:NSString.class] && [value length] && [value length] <= 24 &&
            [value rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location == NSNotFound &&
            [value rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"123456789"]].location != NSNotFound) return YES;
    }
    return NO;
}

static BOOL CLDIsPaidPlacement(id model) {
    if (CLDAdFlag(CLDSafeKV(model, @"isAds")) || CLDAdFlag(CLDSafeKV(model, @"isAdsOrPseudoAds")) ||
        CLDAdFlag(CLDSafeKV(CLDSafeKV(model, @"promoteTagInfo"), @"isPromoteAdLabel"))) return YES;
    return CLDAdHasID(CLDSafeKV(model, @"rawAdData"), @[@"creativeID", @"creativeId", @"adID", @"adId"]);
}

static BOOL CLDIsPaidPlacementDictionary(NSDictionary *data) {
    if (![data isKindOfClass:NSDictionary.class]) return NO;
    if (CLDAdFlag(data[@"is_ads"]) || CLDAdFlag(data[@"is_ad"])) return YES;
    return CLDAdHasID(data[@"raw_ad_data"], @[@"creative_id", @"ad_id"]);
}

static BOOL CLDHasCommercialDisclosure(id model) {
    id disclosure = CLDSafeKV(model, @"commercialVideoInfo");
    return CLDAdFlag(CLDSafeKV(model, @"isPaidPartnerShip")) || CLDAdFlag(CLDSafeKV(model, @"isBrandedContent")) ||
        CLDAdFlag(CLDSafeKV(disclosure, @"isPaidPartnerShip")) || CLDAdFlag(CLDSafeKV(disclosure, @"isBrandedContent"));
}

static BOOL CLDIsLive(id a) {
    @try {
        if ([a respondsToSelector:@selector(isLive)] && ((BOOL (*)(id, SEL))objc_msgSend)(a, @selector(isLive))) return YES;
        id t = [a valueForKey:@"awemeType"];
        return [t respondsToSelector:@selector(integerValue)] && [t integerValue] == 101;
    } @catch (__unused NSException *e) { return NO; }
}

static BOOL CLDIsAI(id a) {
    @try {
        id info = [a valueForKey:@"aigcInfoModel"];
        if (!info) return NO;
        return [[info valueForKey:@"createByAI"] boolValue] || [[info valueForKey:@"aigcLabelType"] integerValue] > 0;
    } @catch (__unused NSException *e) { return NO; }
}

static NSArray<NSString *> *CLDBlockedTags(void) {
    if (![CLDSettings.shared boolForKey:@"feature.hashtagFilter"]) return nil;
    id v = [CLDSettings.shared objectForKey:@"feed.hashtags"];
    return [v isKindOfClass:NSArray.class] && [v count] ? v : nil;
}

static BOOL CLDHasBlockedTag(id a, NSArray<NSString *> *tags) {
    NSMutableSet<NSString *> *have = [NSMutableSet set];
    @try {
        for (NSString *k in @[@"textExtras", @"textExtra"]) {
            id list = [a respondsToSelector:NSSelectorFromString(k)] ? [a valueForKey:k] : nil;
            if (![list isKindOfClass:NSArray.class]) continue;
            for (id e in (NSArray *)list) {
                id n = [e respondsToSelector:NSSelectorFromString(@"hashtagName")] ? [e valueForKey:@"hashtagName"] : nil;
                if ([n isKindOfClass:NSString.class] && [n length]) [have addObject:[n lowercaseString]];
            }
        }
        for (NSString *k in @[@"descriptionString", @"desc", @"itemTitle"]) {
            id t = [a respondsToSelector:NSSelectorFromString(k)] ? [a valueForKey:k] : nil;
            if (![t isKindOfClass:NSString.class]) continue;
            for (NSString *w in [[t lowercaseString] componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet])
                if ([w hasPrefix:@"#"] && w.length > 1) [have addObject:[w substringFromIndex:1]];
        }
    } @catch (__unused NSException *e) {}
    for (NSString *t in tags) if ([have containsObject:t]) return YES;
    return NO;
}

static BOOL CLDHasDramaWord(NSString *t) {
    if (![t isKindOfClass:NSString.class] || !t.length) return NO;
    NSString *l = t.lowercaseString;
    for (NSString *w in @[@"drama", @"playlet", @"pinedrama", @"tiktokminis", @"tiktok minis", @"minis://",
                          @"shortseries", @"short_series", @"сериал", @"мини-сериал"])
        if ([l containsString:w]) return YES;
    return NO;
}
static BOOL CLDAnchorsSayDrama(id anchors) {
    NSArray *list = [anchors isKindOfClass:NSArray.class] ? anchors : (anchors ? @[anchors] : @[]);
    for (id an in list) {
        for (NSString *k in @[@"keyword", @"title", @"schema", @"url", @"extra", @"type", @"anchorType", @"component_key", @"componentKey", @"id"]) {
            id v = nil;
            @try {
                if ([an isKindOfClass:NSDictionary.class]) v = ((NSDictionary *)an)[k];
                else if ([an respondsToSelector:NSSelectorFromString(k)]) v = [an valueForKey:k];
            } @catch (__unused NSException *e) {}
            if ([v isKindOfClass:NSNumber.class]) v = [v stringValue];
            if (CLDHasDramaWord(v)) return YES;
        }
    }
    return NO;
}
static NSSet<NSString *> *CLDOfficialAccounts(void) {
    static NSSet *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [NSSet setWithArray:@[@"tiktok", @"pinedrama", @"pinedrama_official", @"tiktokminis",
                                                       @"tiktok_minis", @"tiktokseries", @"tiktok_series", @"tiktokdrama"]]; });
    return s;
}
static BOOL CLDIsSeriesPromoDict(NSDictionary *d) {
    if (![d isKindOfClass:NSDictionary.class]) return NO;
    for (NSString *k in @[@"short_drama_info", @"shortDramaInfo", @"playlet_info", @"drama_info", @"pine_drama_info", @"minis_info"]) {
        id v = d[k];
        if (v && v != NSNull.null && !([v isKindOfClass:NSDictionary.class] && [(NSDictionary *)v count] == 0)) return YES;
    }
    if (CLDAnchorsSayDrama(d[@"anchors"]) || CLDAnchorsSayDrama(d[@"anchor_info"])) return YES;
    id author = d[@"author"];
    NSString *uid = [author isKindOfClass:NSDictionary.class] ? author[@"unique_id"] : nil;
    if ([uid isKindOfClass:NSString.class] && [CLDOfficialAccounts() containsObject:uid.lowercaseString]) return YES;
    return NO;
}
static BOOL CLDIsSeriesPromo(id a) {
    @try {
        for (NSString *k in @[@"i18nAnchors", @"anchorInfo", @"anchorModel"])
            if ([a respondsToSelector:NSSelectorFromString(k)] && CLDAnchorsSayDrama([a valueForKey:k])) return YES;
        id author = [a respondsToSelector:@selector(author)] ? [a valueForKey:@"author"] : nil;
        id uid = author && [author respondsToSelector:NSSelectorFromString(@"uniqueID")] ? [author valueForKey:@"uniqueID"] : nil;
        if ([uid isKindOfClass:NSString.class] && [CLDOfficialAccounts() containsObject:[uid lowercaseString]]) return YES;
    } @catch (__unused NSException *e) {}
    return NO;
}

static BOOL CLDDrop(id a) {
    CLDSettings *s = CLDSettings.shared;
    return ([s boolForKey:@"feature.hideAds"] && (CLDIsPaidPlacement(a) || CLDIsSeriesPromo(a))) || ([s boolForKey:@"feature.hideLive"] && CLDIsLive(a))
        || ([s boolForKey:@"feature.hideAI"] && CLDIsAI(a));
}

static NSString *CLDAuthorHandle(id a) {
    id u = nil;
    @try { u = [a valueForKey:@"author"]; } @catch (__unused NSException *e) {}
    for (NSString *k in @[@"uniqueID", @"customID", @"uniqueId"]) {
        id v = nil;
        @try { if ([u respondsToSelector:NSSelectorFromString(k)]) v = [u valueForKey:k]; } @catch (__unused NSException *e) {}
        if ([v isKindOfClass:NSString.class] && [v length]) return [(NSString *)v lowercaseString];
    }
    return nil;
}
static NSString *CLDAwemeID(id a) {
    id v = nil;
    @try { v = [a valueForKey:@"awemeId"]; } @catch (__unused NSException *e) {}
    if (!v) @try { v = [a valueForKey:@"awemeID"]; } @catch (__unused NSException *e) {}
    return [v isKindOfClass:NSString.class] ? v : [v respondsToSelector:@selector(stringValue)] ? [v stringValue] : nil;
}
static BOOL CLDInMix(id a) {
    for (NSString *k in @[@"mixInfo", @"playlistInfo"]) {
        id v = nil;
        @try { if ([a respondsToSelector:NSSelectorFromString(k)]) v = [a valueForKey:k]; } @catch (__unused NSException *e) {}
        if (v && v != NSNull.null) return YES;
    }
    return NO;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

static NSString *const kSeenStorageKey = @"cld.feed.seen";
static NSMutableOrderedSet<NSString *> *gSeen;

static void CLDSeenLoadLocked(void) {
    if (!gSeen) {
        NSArray *stored = [NSUserDefaults.standardUserDefaults arrayForKey:kSeenStorageKey];
        gSeen = [NSMutableOrderedSet orderedSetWithArray:stored ?: @[]];
    }
}
void CLDFeedMarkSeen(id aweme) {
    if (![CLDSettings.shared boolForKey:@"feed.noRepeats"]) return;
    NSString *aid = CLDAwemeID(aweme);
    if (!aid.length) return;
    @synchronized (kSeenStorageKey) {
        CLDSeenLoadLocked();
        if ([gSeen containsObject:aid]) return;
        [gSeen addObject:[aid copy]];
        if (gSeen.count > 5000) [gSeen removeObjectsInRange:NSMakeRange(0, gSeen.count - 5000)];
    }
}
static BOOL CLDFeedWasSeen(NSString *aid) {
    @synchronized (kSeenStorageKey) {
        CLDSeenLoadLocked();
        return [gSeen containsObject:aid];
    }
}
static void CLDSeenSave(void) {
    NSArray *snapshot;
    @synchronized (kSeenStorageKey) {
        snapshot = [gSeen.array copy];
    }
    if (snapshot) [NSUserDefaults.standardUserDefaults setObject:snapshot forKey:kSeenStorageKey];
}

static NSArray *CLDFilterFeedOnly(NSArray *list) {
    CLDSettings *st = CLDSettings.shared;
    id blockedObj = [st objectForKey:@"feed.blockedAuthors"];
    NSSet *blocked = [blockedObj isKindOfClass:NSArray.class] && [blockedObj count] ? [NSSet setWithArray:blockedObj] : nil;
    id stopObj = [st objectForKey:@"feed.stopWords"];
    NSArray<NSString *> *stopWords = [stopObj isKindOfClass:NSArray.class] && [stopObj count] ? stopObj : nil;
    BOOL mixes = [st boolForKey:@"feed.hideMixes"], seen = [st boolForKey:@"feed.noRepeats"];
    if ((!blocked && !stopWords && !mixes && !seen) || ![list isKindOfClass:NSArray.class] || !list.count) return list;
    Class awemeCls = objc_getClass("AWEAwemeModel");
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:list.count];
    NSUInteger byAuthor = 0, byWord = 0, byMix = 0, bySeen = 0;
    for (id a in list) {
        if ([a isKindOfClass:awemeCls]) {
            NSString *h = blocked ? CLDAuthorHandle(a) : nil;
            if (h && [blocked containsObject:h]) { byAuthor++; continue; }
            if (stopWords) {
                BOOL hit = NO;
                @try {
                    for (NSString *k in @[@"descriptionString", @"desc", @"itemTitle"]) {
                        id t = [a respondsToSelector:NSSelectorFromString(k)] ? [a valueForKey:k] : nil;
                        if (![t isKindOfClass:NSString.class]) continue;
                        NSString *low = [(NSString *)t lowercaseString];
                        for (NSString *w in stopWords) {
                            if (w.length && [low containsString:w.lowercaseString]) { hit = YES; break; }
                        }
                        if (hit) break;
                    }
                } @catch (__unused NSException *e) {}
                if (hit) { byWord++; continue; }
            }
            if (mixes && CLDInMix(a)) { byMix++; continue; }
            NSString *aid = seen ? CLDAwemeID(a) : nil;
            if (aid && CLDFeedWasSeen(aid)) { bySeen++; continue; }
        }
        [kept addObject:a];
    }
    if (kept.count == list.count) return list;
    if (kept.count == 0) return list;
    static int n; if (n++ < 8) CLDLog(@"feed filter: authors %lu, words %lu, mixes %lu, already seen %lu", (unsigned long)byAuthor, (unsigned long)byWord, (unsigned long)byMix, (unsigned long)bySeen);
    return kept;
}

static NSArray *CLDFilterAds(NSArray *list) {
    CLDSettings *st = CLDSettings.shared;
    NSArray<NSString *> *tags = CLDBlockedTags();
    BOOL hideCommercial = [st boolForKey:@"feature.hideBrandedContent"];
    if (![st boolForKey:@"feature.hideAds"] && ![st boolForKey:@"feature.hideLive"] && ![st boolForKey:@"feature.hideAI"] && !tags && !hideCommercial) return list;
    if (![list isKindOfClass:NSArray.class] || list.count == 0) return list;

    Class awemeCls = objc_getClass("AWEAwemeModel");
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:list.count];
    NSUInteger removed = 0;
    for (id a in list) {
        if ([a isKindOfClass:awemeCls] && (CLDDrop(a) || (hideCommercial && CLDHasCommercialDisclosure(a)) ||
            (tags && CLDHasBlockedTag(a, tags)))) { removed++; continue; }
        [kept addObject:a];
    }
    if (!removed) return list;
    if (kept.count == 0) return list;
    CLDLog(@"hid %lu ad / LIVE / AI / hashtag item(s) from feed", (unsigned long)removed);
    return kept;
}

%hook AWEAwemeResponseModel
- (void)setAwemeList:(NSArray *)awemeList {
    %orig(CLDFilterAds(awemeList));
}
%end

%hook TTKFeedBaseResponseModel
- (void)setAwemeList:(NSArray *)awemeList {
    %orig(CLDFilterFeedOnly(CLDFilterAds(awemeList)));
}
%end

%hook TTKFeedDataResponseResult
- (void)setAwemeList:(NSArray *)awemeList {
    %orig(CLDFilterFeedOnly(CLDFilterAds(awemeList)));
}
%end

%hook AWEAwemeModel
- (id)initWithDictionary:(NSDictionary *)dict error:(NSError **)error {
    id m = %orig;
    @try {
        if (m && [CLDSettings.shared boolForKey:@"feature.hideAds"] &&
            (CLDIsPaidPlacementDictionary(dict) || CLDIsSeriesPromoDict(dict))) {
            static int k; if (k++ < 5) CLDLog(@"dropped TikTok series/drama promo at parse (author %@)", [dict[@"author"] isKindOfClass:NSDictionary.class] ? dict[@"author"][@"unique_id"] : @"?");
            return nil;
        }
        if (m && CLDDrop(m)) { static int n; if (n++ < 5) CLDLog(@"dropped a feed item at parse (ad/LIVE/AI)"); return nil; }
    } @catch (__unused NSException *e) {}
    return m;
}
%end

static NSArray *CLDFilterNotices(NSArray *list) {
    CLDSettings *st = CLDSettings.shared;
    BOOL likes = [st boolForKey:@"notices.hideLikes"], comments = [st boolForKey:@"notices.hideComments"],
         follows = [st boolForKey:@"notices.hideFollows"], ats = [st boolForKey:@"notices.hideMentions"];
    if (!(likes || comments || follows || ats) || ![list isKindOfClass:NSArray.class] || !list.count) return list;
    NSIndexSet *drop = [list indexesOfObjectsPassingTest:^BOOL(id o, __unused NSUInteger i, __unused BOOL *stop) {
        @try {
            if (likes && [o respondsToSelector:NSSelectorFromString(@"diggNotice")] && [o valueForKey:@"diggNotice"]) return YES;
            if (comments && [o respondsToSelector:NSSelectorFromString(@"commentNotice")] && [o valueForKey:@"commentNotice"]) return YES;
            if (follows && [o respondsToSelector:NSSelectorFromString(@"followNotice")] && [o valueForKey:@"followNotice"]) return YES;
            if (ats && [o respondsToSelector:NSSelectorFromString(@"atNotice")] && [o valueForKey:@"atNotice"]) return YES;
        } @catch (__unused NSException *e) {}
        return NO;
    }];
    if (!drop.count) return list;
    NSMutableArray *m = [list mutableCopy];
    [m removeObjectsAtIndexes:drop];
    return m;
}
%hook TTKClassifiedNoticeListResponse
- (void)setNoticeList:(NSArray *)list { %orig(CLDFilterNotices(list)); }
%end

%hook AWEPlayInteractionAuthorElement
- (void)containerWillDisplay {
    %orig;
    @try { CLDFeedMarkSeen([[(id)self valueForKey:@"viewModel"] valueForKey:@"model"]); } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) { CLDSeenSave(); }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
