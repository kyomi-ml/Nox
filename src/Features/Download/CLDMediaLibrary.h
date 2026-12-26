// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDDownloader.h"

// Main-thread model. Only local asset identifiers and metadata are persisted.
// In particular, media URLs, verification tokens and retry payloads stay out of storage.
FOUNDATION_EXPORT NSString *CLDMediaOwner(void);
FOUNDATION_EXPORT NSArray<NSDictionary *> *CLDMediaHistory(NSString *owner);
FOUNDATION_EXPORT void CLDMediaRemember(NSString *owner, NSDictionary *record);
FOUNDATION_EXPORT void CLDMediaPresent(UIViewController *host);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
FOUNDATION_EXPORT void CLDMediaNotify(void);

@interface CLDDownloader (LibraryActions)
- (NSArray<NSDictionary *> *)queueRows;
- (void)cancelJob:(NSString *)identifier;
- (void)retryJob:(NSString *)identifier;
- (void)forgetJob:(NSString *)identifier;
- (BOOL)canRetryJob:(NSString *)identifier;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
