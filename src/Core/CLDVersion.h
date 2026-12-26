// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#define CLD_VERSION @"1.1.1"
#define CLD_BUILD 225
#define CLD_RELEASE_ID @"cc-225"

#define CLD_UPDATE_NAME @"Nox"
#define CLD_TIKTOK_VERSION @"48.3.0"

#import <Foundation/Foundation.h>
static inline NSString *CLDVersionString(void) {
    id v = [NSBundle.mainBundle objectForInfoDictionaryKey:@"KyoTokDisplayVersion"];
    return [v isKindOfClass:NSString.class] && [(NSString *)v length] && [(NSString *)v length] < 24 ? v : CLD_VERSION;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static inline NSString *CLDUpdateName(void) {
    id v = [NSBundle.mainBundle objectForInfoDictionaryKey:@"KyoTokUpdateName"];
    return [v isKindOfClass:NSString.class] && [(NSString *)v length] && [(NSString *)v length] < 60 ? v : CLD_UPDATE_NAME;
}

static inline NSString *CLDCurrentReleaseLabel(void) {
    return [NSString stringWithFormat:@"%@ · %@", CLDVersionString(), CLD_RELEASE_ID];
}

static inline NSString *CLDActualTikTokVersion(void) {
    id version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return [version isKindOfClass:NSString.class] && [(NSString *)version length] ? version : CLD_TIKTOK_VERSION;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
