// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDGlobalChatVC : UIViewController
+ (void)presentFrom:(UIViewController *)host;
@end

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@interface CLDWatchPartyHelper : NSObject
+ (NSDictionary *)activity;
+ (void)presentInviteFrom:(UIViewController *)host code:(NSString *)code;
+ (void)presentFrom:(UIViewController *)host awemeID:(NSString *)awemeID;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
