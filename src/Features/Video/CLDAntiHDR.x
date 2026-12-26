// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "CLDSettings.h"

typedef NS_ENUM(NSInteger, CLDVideoHDRMode) {
    CLDVideoHDRAlwaysSDR,
    CLDVideoHDRLowPowerSDR,
    CLDVideoHDRBrightnessOnly,
};

typedef NS_OPTIONS(NSUInteger, CLDVideoHDRRestriction) {
    CLDVideoHDRUnchanged = 0,
    CLDVideoHDRRestrictFormat = 1 << 0,
    CLDVideoHDRRestrictBrightness = 1 << 1,
};

static CLDVideoHDRRestriction CLDVideoHDRPolicy(BOOL enabled, NSInteger mode, BOOL lowPower) {
    if (!enabled || (mode == CLDVideoHDRLowPowerSDR && !lowPower)) return CLDVideoHDRUnchanged;
    if (mode == CLDVideoHDRBrightnessOnly) return CLDVideoHDRRestrictBrightness;
    return CLDVideoHDRRestrictFormat | CLDVideoHDRRestrictBrightness;
}

static CLDVideoHDRRestriction CLDVideoHDRCurrentPolicy(void) {
    CLDSettings *settings = CLDSettings.shared;
    BOOL enabled = [settings boolForKey:@"video.antiHDR"];
    NSInteger mode = [settings integerForKey:@"video.antiHDR.mode"];
    BOOL lowPower = enabled && mode == CLDVideoHDRLowPowerSDR && NSProcessInfo.processInfo.isLowPowerModeEnabled;
    return CLDVideoHDRPolicy(enabled, mode, lowPower);
}

static char CLDVideoHDRBaseType(const char *encoding) {
    while (*encoding == 'r' || *encoding == 'n' || *encoding == 'N' || *encoding == 'o' ||
           *encoding == 'O' || *encoding == 'R' || *encoding == 'V') {
        encoding++;
    }
    return *encoding;
}

static BOOL CLDVideoHDRSupports(Class owner, SEL selector, BOOL takesBoolean) {
    if (!owner) return NO;
    Method method = class_getInstanceMethod(owner, selector);
    if (!method || method_getNumberOfArguments(method) != (takesBoolean ? 3 : 2)) return NO;

    char result[16] = {0}, receiver[16] = {0}, command[16] = {0};
    method_getReturnType(method, result, sizeof result);
    method_getArgumentType(method, 0, receiver, sizeof receiver);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    method_getArgumentType(method, 1, command, sizeof command);
    if (CLDVideoHDRBaseType(result) != 'v' || CLDVideoHDRBaseType(receiver) != '@' ||
        CLDVideoHDRBaseType(command) != ':') return NO;
    if (!takesBoolean) return YES;

    char argument[16] = {0};
    method_getArgumentType(method, 2, argument, sizeof argument);
    char type = CLDVideoHDRBaseType(argument);
    return type == 'B' || type == 'c';
}

%group AntiHDRVideoEngine
%hook TTVideoEngine
- (void)setPreferSpdl4HDR:(BOOL)prefer {
    BOOL allowed = prefer && !(CLDVideoHDRCurrentPolicy() & CLDVideoHDRRestrictFormat);
    %orig(allowed);
}
%end
%end

%group AntiHDRVideoFormat
%hook TTKMediaHDRComponent
- (void)setEnablePlayHDRMode {
    if (CLDVideoHDRCurrentPolicy() & CLDVideoHDRRestrictFormat) return;
    %orig;
}
%end
%end

%group AntiHDRVideoBrightness
%hook TTKMediaHDRComponent
- (void)p_adjustBrightnessWhenPlayed {
    if (CLDVideoHDRCurrentPolicy() & CLDVideoHDRRestrictBrightness) return;
    %orig;
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class engine = objc_getClass("TTVideoEngine");
    Class component = objc_getClass("TTKMediaHDRComponent");
    if (CLDVideoHDRSupports(engine, NSSelectorFromString(@"setPreferSpdl4HDR:"), YES)) %init(AntiHDRVideoEngine);
    if (CLDVideoHDRSupports(component, NSSelectorFromString(@"setEnablePlayHDRMode"), NO)) %init(AntiHDRVideoFormat);
    if (CLDVideoHDRSupports(component, NSSelectorFromString(@"p_adjustBrightnessWhenPlayed"), NO)) %init(AntiHDRVideoBrightness);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
