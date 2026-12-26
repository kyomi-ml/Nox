// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>

#define KYOTOK_DEFAULT_SERVER @"https://api.yukihoshi.online:60000"
#define KYOTOK_RELEASE_PAGE @"https://edge.yukihoshi.online:60000/#release"

static inline NSString *CLDServerBaseURL(void) {
    id v = [NSBundle.mainBundle objectForInfoDictionaryKey:@"KyoTokServerBase"];
    if ([v isKindOfClass:NSString.class] && [(NSString *)v length] > 8) {
        NSString *s = (NSString *)v;
        NSURL *url = [NSURL URLWithString:s];
        if (![url.scheme.lowercaseString isEqualToString:@"https"] || !url.host.length || url.user.length || url.password.length) return KYOTOK_DEFAULT_SERVER;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        while ([s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
        return s;
    }
    return KYOTOK_DEFAULT_SERVER;
}

static inline NSString *CLDServerURL(NSString *path) {
    NSString *base = CLDServerBaseURL();
    if (!path.length) return base;
    return [path hasPrefix:@"/"] ? [base stringByAppendingString:path]
                                  : [NSString stringWithFormat:@"%@/%@", base, path];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
