// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
@interface CLDPickerHost : NSObject
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
+ (void)present:(UIViewController *)picker from:(UIViewController *)host;
@end

void CLDPickLocalFile(UIViewController *host, NSString *title, NSArray<NSString *> *exts,
                      void (^done)(NSURL *url), void (^system)(void));
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
