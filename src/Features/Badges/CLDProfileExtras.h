// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

FOUNDATION_EXPORT void CLDProfileExtrasRefresh(void);
FOUNDATION_EXPORT NSNotificationName const CLDTelegramDirectoryDidChangeNotification;
FOUNDATION_EXPORT NSArray<NSDictionary *> *CLDProfileLinksForUID(NSString *uid);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
FOUNDATION_EXPORT NSArray<NSDictionary *> *CLDProfileGiftsForUID(NSString *uid);
FOUNDATION_EXPORT void CLDProfileRequest(NSString *path, NSDictionary *body, void (^done)(NSInteger status, NSDictionary *json));
FOUNDATION_EXPORT void CLDProfileExtrasSaveLinks(NSArray<NSDictionary *> *links, void (^done)(BOOL ok));
FOUNDATION_EXPORT void CLDProfileExtrasOpenLink(NSDictionary *link);
FOUNDATION_EXPORT void CLDProfileExtrasShowGifts(NSArray<NSDictionary *> *gifts, UIViewController *fromVC);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
