// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDAuthFix.h"



%hook NSFileManager
- (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)identifier {
    NSURL *url = %orig;
    if (url) return url;
    if (![identifier isEqualToString:@"group.com.zhiliaoapp.shared"]) return nil;
    @try {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        NSURL *base = [self URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
        if (!base) return url;
        NSURL *fallback = [base URLByAppendingPathComponent:@"CLDGroupFallback" isDirectory:YES];
        [self createDirectoryAtURL:fallback withIntermediateDirectories:YES attributes:nil error:nil];
        return fallback;
    } @catch (__unused NSException *e) {
        return url;
    }
}
%end

void CLDAuthFixInit(void) {
    CLDLog(@"auth fix init (app-group fallback only, always on)");
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
