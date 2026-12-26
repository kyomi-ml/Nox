// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <string.h>
#import "CLDLogger.h"

void *CLDSponsorEngineWrap(void *inner);
BOOL CLDSponsorAudioWanted(void);
static const void *kTapKey = &kTapKey;

%group FeedLaunchVolume
%hook TTKFeedInteractionAutoAdjustSystemVolumeManager
+ (BOOL)p_shouldAutoAdjustSystemVolumeAfterColdLaunchIfNeeded {
    return NO;
}
%end
%end

%hook TTVideoEngine
- (void)setAudioProcessor:(void *)wrapper {
    objc_setAssociatedObject(self, kTapKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!CLDSponsorAudioWanted()) { %orig; return; }
    void *mine = CLDSponsorEngineWrap(wrapper);
    static int n;
    if (n++ < 3) CLDLog(@"sponsor sound: player audio processor %@", wrapper && mine != wrapper ? @"in front of TikTok's" : @"set");
    %orig(mine);
}
- (void)play {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (CLDSponsorAudioWanted() && !objc_getAssociatedObject(self, kTapKey)) {
        objc_setAssociatedObject(self, kTapKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        void *mine = CLDSponsorEngineWrap(NULL);
        if (mine) ((void (*)(id, SEL, void *))objc_msgSend)(self, NSSelectorFromString(@"setAudioProcessor:"), mine);
    }
    %orig;
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class manager = objc_getClass("TTKFeedInteractionAutoAdjustSystemVolumeManager");
    Method volumeGate = manager ? class_getClassMethod(manager, @selector(p_shouldAutoAdjustSystemVolumeAfterColdLaunchIfNeeded)) : NULL;
    if (volumeGate && method_getNumberOfArguments(volumeGate) == 2) {
        char type[8] = {0};
        method_getReturnType(volumeGate, type, sizeof type);
        if (strcmp(type, @encode(BOOL)) == 0) {
            %init(FeedLaunchVolume);
            CLDLog(@"audio: native cold-launch volume boost disabled");
        }
    }
    Class e = objc_getClass("TTVideoEngine");
    Method m = e ? class_getInstanceMethod(e, NSSelectorFromString(@"setAudioProcessor:")) : NULL;
    if (!m || !class_getInstanceMethod(e, NSSelectorFromString(@"play"))) return;
    const char *types = method_getTypeEncoding(m);
    if (!types || !strstr(types, "EngineAudioWrapper=^?^?^?^?^v")) { CLDLog(@"sponsor sound: unknown player processor %s, not used", types ?: "?"); return; }
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
