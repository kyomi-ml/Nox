// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import <CommonCrypto/CommonDigest.h>
#import "CLDLoc.h"
#import "CLDProfileExtras.h"
#import "CLDRegistry.h"

BOOL CLDIntegrityOK(void);
BOOL CLDModDisabled(void);
NSString *CLDVerifyToken(NSString *uid);

static NSTimer *gNoticeTimer;
static NSString *gNoticeUID;
static NSMutableOrderedSet<NSString *> *gAcceptedNoticeIDs;
static NSTimeInterval gNextNoticeScan;
static BOOL gNoticeScanning;

static NSString *CLDNotificationDigest(UNNotification *notice, NSInteger at) {
    NSString *key = [NSString stringWithFormat:@"%ld:%@", (long)at, notice.request.identifier];
    NSData *value = [key dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char bytes[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(value.bytes, (CC_LONG)value.length, bytes);
    NSMutableString *digest = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (NSUInteger i = 0; i < sizeof(bytes); ++i) [digest appendFormat:@"%02x", bytes[i]];
    return digest;
}

static NSArray<NSDictionary *> *CLDNoticeEvents(NSArray<UNNotification *> *notices, NSInteger since) {
    NSMutableArray *events = [NSMutableArray arrayWithCapacity:24];
    for (UNNotification *notice in notices.reverseObjectEnumerator) {
        NSInteger at = (NSInteger)notice.date.timeIntervalSince1970;
        if (at < since || !notice.request.identifier.length ||
            ![notice.request.trigger isKindOfClass:UNPushNotificationTrigger.class]) continue;
        NSString *digest = CLDNotificationDigest(notice, at);
        if ([gAcceptedNoticeIDs containsObject:digest]) continue;
        [events addObject:@{@"id": digest, @"at": @(at)}];
        if (events.count == 24) break;
    }
    return events;
}

static void CLDScanTelegramNotices(void) {
    if (gNoticeScanning || CLDModDisabled() || !CLDIntegrityOK()) return;
    NSString *uid = CLDRegistry.shared.currentUID;
    if (!uid.length || !CLDVerifyToken(uid).length) return;
    if (![uid isEqualToString:gNoticeUID]) {
        gNoticeUID = uid;
        gAcceptedNoticeIDs = [NSMutableOrderedSet orderedSet];
        gNextNoticeScan = 0;
    }
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (now < gNextNoticeScan) return;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    gNextNoticeScan = now + 30;
    gNoticeScanning = YES;
    NSInteger floor = (NSInteger)NSDate.date.timeIntervalSince1970 - 3 * 24 * 60 * 60;
    [UNUserNotificationCenter.currentNotificationCenter getDeliveredNotificationsWithCompletionHandler:^(NSArray<UNNotification *> *notices) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (![CLDRegistry.shared.currentUID isEqualToString:uid] || !CLDNoticeEvents(notices, floor).count) {
                gNoticeScanning = NO;
                return;
            }
            CLDProfileRequest(@"/account/telegram", @{@"action": @"status"}, ^(NSInteger status, NSDictionary *account) {
                if (![CLDRegistry.shared.currentUID isEqualToString:uid] || status != 200 || ![account[@"notifications"] boolValue]) {
                    gNoticeScanning = NO;
                    gNextNoticeScan = NSProcessInfo.processInfo.systemUptime + 90;
                    return;
                }
                NSArray *events = CLDNoticeEvents(notices, MAX(floor, [account[@"notificationSince"] integerValue]));
                if (!events.count) { gNoticeScanning = NO; return; }
                CLDProfileRequest(@"/account/telegram", @{@"action": @"relay", @"events": events, @"language": CLDLang() ?: @"en"},
                                  ^(NSInteger result, NSDictionary *response) {
                    gNoticeScanning = NO;
                    if (result != 200 || ![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
                    id accepted = response[@"accepted"];
                    if (![accepted isKindOfClass:NSArray.class]) return;
                    [gAcceptedNoticeIDs addObjectsFromArray:accepted];
                    if (gAcceptedNoticeIDs.count > 360)
                        [gAcceptedNoticeIDs removeObjectsInRange:NSMakeRange(0, gAcceptedNoticeIDs.count - 360)];
                });
            });
        });
    }];
}

void CLDTelegramNoticeRelayStart(void) {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[UIApplicationDidFinishLaunchingNotification, UIApplicationWillEnterForegroundNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            CLDScanTelegramNotices();
        }];
    }
    [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                  usingBlock:^(__unused NSNotification *note) {
        CLDScanTelegramNotices();
        if (gNoticeTimer) return;
        gNoticeTimer = [NSTimer scheduledTimerWithTimeInterval:45 repeats:YES block:^(__unused NSTimer *timer) {
            CLDScanTelegramNotices();
        }];
    }];
    [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                  usingBlock:^(__unused NSNotification *note) {
        [gNoticeTimer invalidate];
        gNoticeTimer = nil;
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
