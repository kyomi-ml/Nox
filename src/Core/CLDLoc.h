// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>

NSString *CLDL(NSString *ru);
NSString *CLDLang(void);
NSString *CLDLocalized(NSString *english, NSString *russian, NSString *japanese);
NSString *CLDLocalizationKey(NSString *text);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
NSString *CLDLocalizedLabel(NSString *key);
NSArray<NSString *> *CLDLocalizationVariants(NSString *text);
NSString *CLDPreferredLanguageMode(void);
void CLDRefreshLanguage(void);
void CLDLocalizationStart(void);
extern NSNotificationName const CLDLanguageDidChangeNotification;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
