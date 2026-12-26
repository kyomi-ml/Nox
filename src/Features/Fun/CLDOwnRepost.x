// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDRegistry.h"
#import "CLDLogger.h"

static BOOL CLDOwnRepostOn(void) {
    id v = [CLDSettings.shared objectForKey:@"repost.own"];
    return !v || [v boolValue];
}

static BOOL CLDIsOwnAweme(id aweme) {
    if (!aweme) return NO;
    @try {
        id author = [aweme valueForKey:@"author"];
        NSString *uid = author ? [CLDRegistry.shared uidFromUser:author] : nil;
        NSString *me = CLDRegistry.shared.currentUID;
        return uid.length && me.length && [uid isEqualToString:me];
    } @catch (__unused NSException *e) { return NO; }
}

%hook TTKUpvoteConfigImpl
- (BOOL)canCreateRepostWithAvailabilityCheckerModel:(id)model {
    BOOL r = %orig;
    if (r || !CLDOwnRepostOn()) return r;
    id aweme = nil;
    @try { aweme = [model valueForKey:@"awemeModel"]; } @catch (__unused NSException *e) {}
    if (!CLDIsOwnAweme(aweme)) return r;
    static int n; if (n++ < 3) CLDLog(@"own repost: «Репост» allowed for your own video");
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    return YES;
}
%end

%group SelfRepostAB
%hook TTKCIShareABExposeRepostButton
+ (BOOL)enableSelfRepost {
    return CLDOwnRepostOn() ? YES : %orig;
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class ab = objc_getClass("TTKCIShareABExposeRepostButton");
    Method em = ab ? class_getClassMethod(ab, NSSelectorFromString(@"enableSelfRepost")) : NULL;
    if (em) {
        char et[4] = {0};
        method_getReturnType(em, et, sizeof et);
        if (et[0] == 'B' || et[0] == 'c') %init(SelfRepostAB);
    }
    Class c = objc_getClass("TTKUpvoteConfigImpl");
    Method m = c ? class_getInstanceMethod(c, NSSelectorFromString(@"canCreateRepostWithAvailabilityCheckerModel:")) : NULL;
    if (!m || method_getNumberOfArguments(m) != 3) return;
    char rt[4] = {0};
    method_getReturnType(m, rt, sizeof rt);
    if (rt[0] != 'B' && rt[0] != 'c') return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
