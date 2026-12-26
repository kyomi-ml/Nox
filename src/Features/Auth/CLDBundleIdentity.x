// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <dlfcn.h>
#include <string.h>
#import "CLDRebind.h"
#import "CLDLogger.h"

static NSString * const CLDOriginalBundleID = @"com.zhiliaoapp.musically";
static NSBundle *gIdentityBundle;
static CFBundleRef gIdentityCFBundle;
static CFDictionaryRef gIdentityCFInfo;
static NSString *gInstalledBundleID;
static _Thread_local BOOL gUseInstalledIdentity;
static CFStringRef (*gBundleIdentifier)(CFBundleRef) = CFBundleGetIdentifier;
static CFTypeRef (*gBundleValue)(CFBundleRef, CFStringRef) = CFBundleGetValueForInfoDictionaryKey;
static CFDictionaryRef (*gBundleInfo)(CFBundleRef) = CFBundleGetInfoDictionary;

NSString *CLDInstalledBundleID(void) { return gInstalledBundleID; }
BOOL CLDBundleIdentityActive(void) { return gIdentityBundle != nil; }

void CLDWithInstalledBundleIdentity(dispatch_block_t operation) {
    BOOL previous = gUseInstalledIdentity;
    gUseInstalledIdentity = YES;
    @try { operation(); }
    @finally { gUseInstalledIdentity = previous; }
}

static NSDictionary *CLDIdentityInfo(NSDictionary *info, NSString *identifier) {
    if (!info) return nil;
    if ([info[@"CFBundleIdentifier"] isEqual:identifier]) return info;
    NSMutableDictionary *copy = [info mutableCopy];
    copy[@"CFBundleIdentifier"] = identifier;
    return copy;
}

static CFStringRef CLDGetBundleIdentifier(CFBundleRef bundle) {
    if (!gUseInstalledIdentity && bundle == gIdentityCFBundle) return (__bridge CFStringRef)CLDOriginalBundleID;
    return gBundleIdentifier(bundle);
}
static CFTypeRef CLDGetBundleValue(CFBundleRef bundle, CFStringRef key) {
    if (!gUseInstalledIdentity && bundle == gIdentityCFBundle && key && CFEqual(key, CFSTR("CFBundleIdentifier")))
        return (__bridge CFStringRef)CLDOriginalBundleID;
    return gBundleValue(bundle, key);
}
static CFDictionaryRef CLDGetBundleInfo(CFBundleRef bundle) {
    if (!gUseInstalledIdentity && bundle == gIdentityCFBundle && gIdentityCFInfo) return gIdentityCFInfo;
    return gBundleInfo(bundle);
}

// System frameworks may resolve the identifier on another queue long after
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
// setAlternateIconName: returns. Let them see the actual installed app.
static BOOL CLDAppBundleCaller(const void *caller) {
    Dl_info image;
    if (gUseInstalledIdentity || !dladdr(caller, &image) || !image.dli_fname) return NO;
    return strstr(image.dli_fname, ".app/") != NULL;
}
#define CLD_APP_CALLER() CLDAppBundleCaller(__builtin_extract_return_addr(__builtin_return_address(0)))

%group CLDBundleIdentity
%hook NSBundle
- (NSString *)bundleIdentifier {
    if (self == gIdentityBundle) return CLD_APP_CALLER() ? CLDOriginalBundleID : gInstalledBundleID;
    return %orig;
}
- (id)objectForInfoDictionaryKey:(NSString *)key {
    if (self == gIdentityBundle && [key isEqualToString:@"CFBundleIdentifier"]) return CLD_APP_CALLER() ? CLDOriginalBundleID : gInstalledBundleID;
    return %orig;
}
- (NSDictionary *)infoDictionary {
    NSDictionary *info = %orig;
    return self == gIdentityBundle ? CLDIdentityInfo(info, CLD_APP_CALLER() ? CLDOriginalBundleID : gInstalledBundleID) : info;
}
- (NSDictionary *)localizedInfoDictionary {
    NSDictionary *info = %orig;
    return self == gIdentityBundle && info[@"CFBundleIdentifier"] ? CLDIdentityInfo(info, CLD_APP_CALLER() ? CLDOriginalBundleID : gInstalledBundleID) : info;
}
%end
%end

void CLDBundleIdentityInit(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSBundle *main = NSBundle.mainBundle;
        NSDictionary *disk = [NSDictionary dictionaryWithContentsOfFile:[main.bundlePath stringByAppendingPathComponent:@"Info.plist"]];
        gInstalledBundleID = [disk[@"CFBundleIdentifier"] copy];
        if (![gInstalledBundleID isKindOfClass:NSString.class] || !gInstalledBundleID.length ||
            ![disk[@"CFBundleExecutable"] isEqualToString:@"TikTok"]) return;
        gIdentityBundle = main;
        gIdentityCFBundle = CFBundleGetMainBundle();
        NSDictionary *cfInfo = CLDIdentityInfo((__bridge NSDictionary *)gBundleInfo(gIdentityCFBundle), CLDOriginalBundleID);
        if (cfInfo) gIdentityCFInfo = CFBridgingRetain(cfInfo);
        %init(CLDBundleIdentity);
        CLDRebinding rb[] = {
            {"CFBundleGetIdentifier", (void *)CLDGetBundleIdentifier, NULL},
            {"CFBundleGetValueForInfoDictionaryKey", (void *)CLDGetBundleValue, NULL},
            {"CFBundleGetInfoDictionary", (void *)CLDGetBundleInfo, NULL},
        };
        int count = CLDRebindSymbols(rb, sizeof(rb)/sizeof(rb[0]), main.bundlePath.fileSystemRepresentation, "KyoTok.dylib");
        CLDLog(@"bundle compatibility: installed=%@ runtime=%@ CF slots=%d; signature unchanged", gInstalledBundleID, CLDOriginalBundleID, count);
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
