// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import "CLDRegistry.h"
#import "CLDBadgeView.h"
#import "CLDAvatarHook.h"
#import "CLDSettings.h"
#import "CLDInfoCard.h"
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDLogger.h"

NSDictionary *CLDSocialRec(NSString *uid);
BOOL CLDSocialRecIsBad(NSDictionary *rec);
BOOL CLDModDisabled(void);

static NSString *CLDRecState(NSDictionary *rec) {
    if (![rec isKindOfClass:NSDictionary.class]) return @"none";
    return CLDSocialRecIsBad(rec) ? @"bad" : @"good";
}

static void CLDTellUser(NSString *title, NSString *body, UIImage *icon, UIColor *tint) {
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        [CLDInfoCard showWithIcon:icon tint:tint title:title body:body details:nil];
        return;
    }
    UNMutableNotificationContent *c = [UNMutableNotificationContent new];
    c.title = title;
    c.body = body ?: @"";
    UNNotificationRequest *r = [UNNotificationRequest requestWithIdentifier:[@"kyotok.grant." stringByAppendingString:NSUUID.UUID.UUIDString]
                                                                    content:c trigger:nil];
    [UNUserNotificationCenter.currentNotificationCenter addNotificationRequest:r withCompletionHandler:nil];
}

static NSString *CLDNoticeList(NSArray<NSString *> *names) {
    NSUInteger count = MIN((NSUInteger)5, names.count);
    NSString *list = [[names subarrayWithRange:NSMakeRange(0, count)] componentsJoinedByString:@", "];
    return names.count > count ? [list stringByAppendingFormat:@" · +%lu", (unsigned long)(names.count - count)] : list;
}

static void CLDTellCosmetics(NSArray<CLDBadgeDef *> *badges, NSArray<NSString *> *frames) {
    if (!badges.count && !frames.count) return;
    if (badges.count == 1 && !frames.count) {
        CLDBadgeDef *badge = badges.firstObject;
        NSString *title = [NSString stringWithFormat:CLDLocalized(@"You earned the “%@” badge",
            @"Тебе выдали бейдж «%@»", @"バッジ「%@」を獲得しました"), badge.title ?: badge.bid];
        CLDTellUser(title, badge.desc, CLDBadgeSymbol(badge, 56), [CLDTheme colorFromHex:badge.c1]);
        return;
    }
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    if (badges.count) {
        NSMutableArray<NSString *> *names = [NSMutableArray arrayWithCapacity:badges.count];
        for (CLDBadgeDef *badge in badges) [names addObject:badge.title.length ? badge.title : badge.bid];
        [lines addObject:[NSString stringWithFormat:CLDLocalized(@"Badges: %@", @"Бейджи: %@", @"バッジ：%@"), CLDNoticeList(names)]];
    }
    if (frames.count) {
        NSMutableArray<NSString *> *names = [NSMutableArray arrayWithCapacity:frames.count];
        for (NSString *frame in frames) [names addObject:CLDAvatarFrameName(frame)];
        [lines addObject:[NSString stringWithFormat:CLDLocalized(@"Frames: %@", @"Рамки: %@", @"フレーム：%@"), CLDNoticeList(names)]];
    }
    CLDTellUser(CLDLocalized(@"New profile cosmetics", @"Новая косметика профиля", @"新しいプロフィール装飾"),
                [lines componentsJoinedByString:@"\n"], [UIImage systemImageNamed:@"sparkles"], CLDTheme.shared.accentBright);
}

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static void CLDGrantCheck(void) {
    CLDRegistry *reg = CLDRegistry.shared;
    NSString *uid = reg.currentUID;
    if (!uid.length) return;
    NSArray<CLDBadgeDef *> *defs = [reg badgeDefsForUID:uid];
    NSArray<NSString *> *now = [defs valueForKey:@"bid"] ?: @[];
    NSArray<NSString *> *framesNow = [reg frameIDsForUID:uid] ?: @[];
    NSDictionary *rec = CLDSocialRec(uid);
    NSString *recNow = CLDRecState(rec);
    NSString *key = [@"notice.seen." stringByAppendingString:uid];
    NSDictionary *seen = [CLDSettings.shared objectForKey:key];
    if (![seen isKindOfClass:NSDictionary.class]) {
        if (!now.count && !framesNow.count && !rec && CACurrentMediaTime() < 40) return;
        [CLDSettings.shared setObject:@{ @"badges": now, @"frames": framesNow, @"rec": recNow } forKey:key];
        return;
    }
    NSArray *had = [seen[@"badges"] isKindOfClass:NSArray.class] ? seen[@"badges"] : @[];
    NSString *recHad = [seen[@"rec"] isKindOfClass:NSString.class] ? seen[@"rec"] : @"none";
    NSSet<NSString *> *oldBadges = [NSSet setWithArray:had];
    NSMutableArray<CLDBadgeDef *> *newBadges = [NSMutableArray array];
    for (CLDBadgeDef *badge in defs) if (![oldBadges containsObject:badge.bid]) [newBadges addObject:badge];
    NSArray *previousFrames = [seen[@"frames"] isKindOfClass:NSArray.class] ? seen[@"frames"] : nil;
    NSMutableArray<NSString *> *newFrames = [NSMutableArray array];
    if (previousFrames)
        for (NSString *frame in framesNow) if (![previousFrames containsObject:frame]) [newFrames addObject:frame];
    BOOL changed = ![now isEqualToArray:had] || ![framesNow isEqualToArray:previousFrames];
    CLDTellCosmetics(newBadges, newFrames);
    if (![recNow isEqualToString:recHad]) {
        changed = YES;
        NSString *reason = [rec[@"reason"] isKindOfClass:NSString.class] ? rec[@"reason"] : @"";
        BOOL recommended = [recNow isEqualToString:@"good"];
        if (recommended || [recNow isEqualToString:@"bad"]) {
            NSString *title = recommended
                ? CLDLocalized(@"Profile recommended", @"Профиль рекомендован", @"おすすめのプロフィールに選ばれました")
                : CLDLocalized(@"Profile marked as not recommended", @"Профиль не рекомендован", @"プロフィールが非推奨になりました");
            NSString *message = reason.length
                ? [NSString stringWithFormat:CLDLocalized(@"Reason: %@", @"Причина: %@", @"理由：%@"), reason]
                : CLDLocalized(@"KyoTok moderators updated the recommendation on this profile.", @"Модераторы KyoTok обновили рекомендацию для этого профиля.", @"KyoTokの管理者がプロフィールのおすすめステータスを更新しました。");
            UIImage *icon = [UIImage systemImageNamed:(recommended ? @"checkmark.seal.fill" : @"minus.circle.fill")];
            CLDTellUser(title, message, icon, recommended ? CLDTheme.shared.accentBright : UIColor.systemRedColor);
        }
        CLDLog(@"grant notice: rec %@ → %@", recHad, recNow);
    }
    if (changed) [CLDSettings.shared setObject:@{ @"badges": now, @"frames": framesNow, @"rec": recNow } forKey:key];
}

@interface CLDGrantClock : NSObject
@end
@implementation CLDGrantClock
+ (void)tick:(__unused NSTimer *)t { @try { CLDGrantCheck(); } @catch (__unused NSException *e) {} }
@end

__attribute__((constructor)) static void CLDGrantNoticeInit(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (CLDModDisabled()) return;
        NSTimer *t = [NSTimer timerWithTimeInterval:30 target:CLDGrantClock.class selector:@selector(tick:) userInfo:nil repeats:YES];
        t.tolerance = 5;
        [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [CLDGrantClock tick:nil]; });
        }];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
