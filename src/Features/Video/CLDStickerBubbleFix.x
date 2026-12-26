// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"

BOOL CLDModDisabled(void);

static NSTimeInterval CLDStickerTooltipMinimum(void) {
    switch ([CLDSettings.shared integerForKey:@"stickers.tooltipDuration"]) {
        case 0: return 6.0;
        case 2: return 9.0;
        default: return 0;
    }
}

static NSNumber *CLDStickerTooltipOriginal(id config) {
    Class expected = objc_getClass("TTKStickerDisplayToolTipConfig");
    if (!expected || ![config isKindOfClass:expected] || ![config respondsToSelector:NSSelectorFromString(@"setStayTime:")]) return nil;
    id autoDismiss = CLDSafeKV(config, @"autoDismiss");
    id duration = CLDSafeKV(config, @"stayTime");
    if (![autoDismiss isKindOfClass:NSNumber.class] || ![autoDismiss boolValue] || ![duration isKindOfClass:NSNumber.class]) return nil;
    double seconds = [duration doubleValue];
    return isfinite(seconds) && seconds >= 0 ? duration : nil;
}

static id CLDCopyStickerTooltip(id config) {
    if (![config conformsToProtocol:@protocol(NSCopying)]) return nil;
    @try {
        id copy = [(id<NSCopying>)config copyWithZone:NULL];
        return copy != config && [copy class] == [config class] ? copy : nil;
    } @catch (__unused NSException *error) {
        return nil;
    }
}

static BOOL CLDSetStickerTooltipDuration(id config, NSNumber *duration) {
    @try {
        [config setValue:duration forKey:@"stayTime"];
        return YES;
    } @catch (__unused NSException *error) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        return NO;
    }
}

%hook TTKStickerDisplayBubbleManager
- (void)showToolTipWithConfig:(id)config {
    NSTimeInterval minimum = CLDStickerTooltipMinimum();
    NSNumber *original = minimum > 0 && NSThread.isMainThread ? CLDStickerTooltipOriginal(config) : nil;
    if (!original || original.doubleValue >= minimum) {
        %orig;
        return;
    }
    NSNumber *duration = @(minimum);
    id copy = CLDCopyStickerTooltip(config);
    if (copy && CLDSetStickerTooltipDuration(copy, duration)) {
        %orig(copy);
        return;
    }
    if (!CLDSetStickerTooltipDuration(config, duration)) {
        %orig;
        return;
    }
    @try {
        %orig;
    } @finally {
        if ([CLDSafeKV(config, @"stayTime") isEqual:duration]) CLDSetStickerTooltipDuration(config, original);
    }
}
%end

%ctor {
    if (CLDModDisabled()) return;
    Class manager = objc_getClass("TTKStickerDisplayBubbleManager");
    Method show = class_getInstanceMethod(manager, @selector(showToolTipWithConfig:));
    if (!show || method_getNumberOfArguments(show) != 3) return;
    char result[8] = {0};
    char config[8] = {0};
    method_getReturnType(show, result, sizeof(result));
    method_getArgumentType(show, 2, config, sizeof(config));
    if (result[0] != 'v' || config[0] != '@') return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
