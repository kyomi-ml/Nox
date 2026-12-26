// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <sys/utsname.h>
#import "CLDSettings.h"
#import "CLDLogger.h"

static BOOL gPro = NO;
static CFStringRef const kKey = CFSTR("CADisableMinimumFrameDurationOnPhone");

BOOL CLDDeviceHas120Hz(void) {
    if (UIScreen.mainScreen.maximumFramesPerSecond >= 100) return YES;
    struct utsname u;
    uname(&u);
    NSString *m = [NSString stringWithUTF8String:u.machine];
    for (NSString *p in @[@"iPhone14,2", @"iPhone14,3", @"iPhone15,2", @"iPhone15,3", @"iPhone16,1", @"iPhone16,2",
                          @"iPhone17,1", @"iPhone17,2", @"iPhone18,"])
        if ([m hasPrefix:p] && ([p hasSuffix:@","] || m.length == p.length)) return YES;
    return NO;
}


// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
%hook NSBundle
- (id)objectForInfoDictionaryKey:(NSString *)key {
    if (gPro && self == NSBundle.mainBundle && [key isEqualToString:(__bridge NSString *)kKey]) return @YES;
    return %orig;
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    gPro = [CLDSettings.shared boolForKey:@"fun.proMotion"] && CLDDeviceHas120Hz();
    if (!gPro) return;
    @try {
        NSDictionary *info = NSBundle.mainBundle.infoDictionary;
        if ([info isKindOfClass:NSMutableDictionary.class]) [(NSMutableDictionary *)info setObject:@YES forKey:(__bridge NSString *)kKey];
    } @catch (__unused NSException *e) {}
    %init;
    CLDLog(@"ProMotion: 120 Hz asked for (screen max %ld)", (long)UIScreen.mainScreen.maximumFramesPerSecond);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
