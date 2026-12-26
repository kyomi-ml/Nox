// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDAuthFix.h"
#import "CLDSettings.h"
#import "CLDLogger.h"

extern NSString *CLDInstalledBundleID(void);
extern BOOL CLDBundleIdentityActive(void);

static NSString * const kOriginalID = @"com.zhiliaoapp.musically";

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
void CLDBundleCheckStart(void) {
    NSString *bid = CLDInstalledBundleID() ?: NSBundle.mainBundle.bundleIdentifier ?: @"(нет)";
    if (CLDBundleIdentityActive()) {
        CLDLog(@"bundle id: installed %@, runtime %@; login not verified", bid, kOriginalID);
        return;
    }
    BOOL original = [bid isEqualToString:kOriginalID];
    CLDLog(@"bundle id: %@ (%@)", bid, original ? @"оригинальный" : @"ДРУГОЙ — вход и сессия могут не работать");
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
