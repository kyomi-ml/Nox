// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDFiles.h"
#import "CLDVersion.h"
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDLoc.h"
#import "CLDBurnInGuard.h"
#import "CLDFontHook.h"
#import "CLDAvatarHook.h"
#import "CLDRegionHook.h"
#import "CLDAuthFix.h"
#import "CLDStreak.h"
#import "CLDUpdate.h"
#import "CLDKyoTok.h"
#import <objc/runtime.h>

void CLDKeychainFixInit(void);
void CLDBundleIdentityInit(void);
void CLDTelegramNoticeRelayStart(void);
BOOL CLDModDisabled(void);

%group NativeLanguage
%hook AWELanguageManager
- (void)setCurrentLanguage:(id)language {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{ CLDRefreshLanguage(); });
}
%end
%end

static BOOL CLDCanObserveNativeLanguage(Class manager) {
    Method setter = class_getInstanceMethod(manager, @selector(setCurrentLanguage:));
    if (!setter || method_getNumberOfArguments(setter) != 3) return NO;
    char result[8] = {0}, argument[32] = {0};
    method_getReturnType(setter, result, sizeof result);
    method_getArgumentType(setter, 2, argument, sizeof argument);
    return result[0] == 'v' && argument[0] == '@';
}

%ctor {
    @autoreleasepool {
        CLDBundleIdentityInit();
        if (CLDModDisabled()) {
            CLDLog(@"kyotok %@: version revoked on the server — mod off, TikTok runs plain", CLDVersionString());
            CLDAuthFixInit();
            CLDKeychainFixInit();
            return;
        }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        [CLDSettings.shared registerDefaults:@{
            @"cld.accent"            : @(CLDAccentBeni),
            @"cld.compactOLED"        : @YES,
            @"accent.custom"         : @"E65269",
            @"ui.pattern"            : @1,
            @"accent.saturation"     : @1.0,
            @"accent.scene"          : @{@"mode": @3, @"colors": @[@"#E65269", @"#FF6A00", @"#B92D5D", @"#CC805A"]},
            @"app.language"          : @"auto",
            @"avatar.border"         : @NO,
            @"avatar.borderColor"    : @"000000",
            @"avatar.hideThoughts"   : @YES,
            @"avatar.shape"          : @0,
            @"avatar.spin"           : @NO,
            @"avatar.spinSpeed"      : @15,
            @"chat.exactTime"        : @YES,
            @"chat.appearance"        : @4,
            @"comments.copyNoAt"     : @YES,
            @"comments.expandAll"    : @NO,
            @"comments.repost"       : @YES,
            @"comments.bgMotion"      : @0,
            @"comments.bgShade"       : @40,
            @"comments.surfaceStyle"  : @1,
            @"covers.radius"         : @12,
            @"emoji.font"            : @"",
            @"feature.accentSurfaces": @YES,
            @"feature.accentText"    : @YES,
            @"feature.accentTint"    : @YES,
            @"appearance.mediaAccent": @YES,
            @"feed.autoContrast"     : @YES,
            @"feed.holdToFocus"      : @NO,
            @"feed.swipeSeek"        : @0,
            @"video.resume"          : @NO,
            @"ui.tileSize"           : @0,
            @"feature.autoScroll"    : @NO,
            @"feature.avatarShape"   : @YES,
            @"feature.badges"        : @YES,
            @"feature.chatFolders"   : @NO,
            @"feature.confirmFollow" : @YES,
            @"feature.confirmLike"   : @NO,
            @"feature.confirmRepost" : @NO,
            @"feature.descInfo"      : @NO,
            @"feature.downloads"     : @YES,
            @"feature.durationFilter": @NO,
            @"feature.exactDates"    : @YES,
            @"feature.feedTopTabs"   : @YES,
            @"feature.fillVideo"     : @YES,
            @"feature.ghost"         : @NO,
            @"feature.globalFont"    : @YES,
            @"feature.hashtagFilter" : @NO,
            @"feature.hideAds"       : @YES,
            @"feature.hideBrandedContent": @NO,
            @"feature.hideAI"        : @NO,
            @"feature.hideLive"      : @YES,
            @"feature.keepDeleted"   : @YES,
            @"feature.kyotok"        : @YES,
            @"feature.loader"        : @YES,
            @"feature.m3Profile"     : @YES,
            @"feature.m3TabBar"      : @YES,
            @"feature.mood"          : @NO,
            @"feature.oledShift"     : @NO,
            @"feature.profileBanner" : @YES,
            @"feature.readAll"       : @YES,
            @"feature.regionSpoof"   : @YES,
            @"feature.roundCovers"   : @NO,
            @"feature.seekWave"      : @YES,
            @"feature.streak"        : @YES,
            @"feature.translateComments": @NO,
            @"feature.undoSend"      : @NO,
            @"feature.videoMeta"     : @YES,
            @"feed.noRepeats"        : @YES,
            @"story.likeCount"       : @YES,
            @"feed.hashtags"         : @[],
            @"feed.maxDuration"      : @0,
            @"feed.minDuration"      : @5,
            @"feed.noPullRefresh"    : @YES,
            @"feed.scrollAnim"       : @2,
            @"cld.customFeedPreset"  : @{
                @"feature.autoScroll": @NO, @"feed.scrollAnim": @2, @"fun.motionBlur": @YES,
                @"video.ambient": @YES, @"video.antiHDR": @NO,
            },
            @"feed.stopWords"        : @[],
            @"feed.hideMixes"         : @NO,
            @"font.custom"           : @"KyoTok-Onest.ttf",
            @"font.customCyrillic"   : @YES,
            @"font.family"           : @4,
            @"font.nunitoDefault"    : @YES,
            @"font.scalePct"         : @100,
            @"fun.motionBlur"        : @YES,
            @"fun.motionCues"        : @NO,
            @"fun.proMotion"         : @YES,
            @"like.accent"           : @YES,
            @"like.anim"             : @0,
            @"like.sakuraParticles"  : @YES,
            @"links.cleanShare"      : @YES,
            @"links.cleanShareWide"  : @YES,
            @"links.clipboard"       : @YES,
            @"mood.feed"             : @YES,
            @"mood.vibe"             : @0,
            @"offline.count"         : @0,
            @"oled.intensity"        : @2,
            @"pip.keep"              : @YES,
            @"privacy.protect"       : @YES,
            @"privacy.contacts"      : @YES,
            @"privacy.location"      : @YES,
            @"privacy.appQueries"    : @YES,
            @"region.index"          : @0,
            @"sponsor.skip"          : @YES,
            @"stickers.round"        : @NO,
            @"streak.schedule.hour"  : @12,
            @"streak.schedule.minute": @0,
            @"streak.stickerID"      : @"",
            @"streak.stickerURL"     : @"",
            @"streak.text"           : @"\U0001F525",
            @"streak.thresholdHours" : @8,
            @"tabbar.plus"           : @1,
            @"tabbar.glassMotion"    : @0,
            @"tabbar.layout"         : @{@"order": @[@"home", @"profile", @"inbox", @"friends", @"create", @"shop", @"explore"]},
            @"typing.caret"          : @YES,
            @"typing.delete"         : @1,
            @"typing.speed"          : @1.0,
            @"typing.style"          : @1,
            @"ui.customSounds"       : @NO,
            @"ui.liveWallpaper"      : @YES,
            @"video.ambient"         : @YES,
            @"videoMeta.region"      : @YES,
            @"video.antiHDR"         : @NO,
            @"video.descBlurIsland"  : @NO,
            @"video.noLoop"          : @NO,
            @"video.ambient.palette"  : @0,
            @"video.ambient.response" : @0,
            @"video.ambient.spread"   : @0,
            @"video.ambient.strength" : @1,
            @"videoMeta.format"      : @0,
            @"video.profileBanner.motion": @0,
            @"autoScroll.mode"       : @0,
            @"autoScroll.seconds"    : @15,
            @"autoScroll.photos"     : @YES,
            @"autoScroll.photoSeconds": @3,
            @"autoScroll.countdown"  : @YES,
            @"nick.shimmer"          : @YES,
            @"nick.particles"        : @YES,
            @"profile.avatarSide"    : @1,
            @"profile.bannerFit"      : @0,
            @"profile.bannerShade"    : @0,
            @"topTabs.new"           : @YES,
            @"update.notify"         : @NO,
            @"download.fps"           : @1,
            @"download.res"           : @1,
            @"hide.tako"              : @YES,
            @"hide.topTabs"           : @[@"action:live"],
            @"inbox.hideGroups"       : @NO,
            @"loader.style"           : @0,
            @"seekWave.ticks"         : @NO,
        }];
        for (NSString *k in @[@"feature.mood", @"feature.adaptiveUI", @"fx.follow", @"fx.lists"])
            if ([CLDSettings.shared boolForKey:k]) [CLDSettings.shared setBool:NO forKey:k];
        if ([CLDSettings.shared integerForKey:@"avatar.frame"] != 0) [CLDSettings.shared setInteger:0 forKey:@"avatar.frame"];
        if ([CLDSettings.shared boolForKey:@"avatar.border"]) [CLDSettings.shared setBool:NO forKey:@"avatar.border"];
        id language = [CLDSettings.shared objectForKey:@"app.language"];
        if ([language isEqual:@"uk"] || [language isEqual:@"be"])
            [CLDSettings.shared setObject:@"auto" forKey:@"app.language"];
        CLDLog(@"kyotok %@ (сборка %d) loaded (mode=%ld accent=%ld custom=%@)", CLDVersionString(), CLD_BUILD,
               (long)CLDSettings.shared.mode, (long)CLDSettings.shared.accent, [CLDSettings.shared objectForKey:@"accent.custom"] ?: @"-");

        CLDFilesDir(nil);

        CLDFontHookInit();
        CLDAvatarInit();
        CLDRegionInit();
        CLDAuthFixInit();
        CLDKeychainFixInit();
        CLDBundleCheckStart();
        CLDTelegramNoticeRelayStart();
        Class languageManager = objc_getClass("AWELanguageManager");
        if (CLDCanObserveNativeLanguage(languageManager)) %init(NativeLanguage, AWELanguageManager = languageManager);
        CLDLocalizationStart();

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [CLDBurnInGuard.shared refresh];
            [CLDStreak.shared startAutoRenew];
            CLDKyoTokInit();
        });
        [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification
                                                        object:nil queue:nil
                                                    usingBlock:^(__unused NSNotification *n) {
            [CLDStreak.shared settingsChanged];
        }];
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
