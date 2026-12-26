// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>

#define CLDLog(fmt, ...)  [CLDLogger log:(fmt), ##__VA_ARGS__]

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@interface CLDLogger : NSObject
+ (void)log:(NSString *)format, ... NS_FORMAT_FUNCTION(1,2);
+ (NSString *)dump;
+ (void)clear;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
