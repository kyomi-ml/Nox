// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDDownloadHUD : NSObject

+ (instancetype)showInKeyWindow;

- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (void)hideForShareSheet;
- (void)setProgress:(double)fraction;
- (void)finishWithTitle:(NSString *)title subtitle:(NSString *)subtitle;
- (void)failWithTitle:(NSString *)title;
- (void)failWithTitle:(NSString *)title subtitle:(NSString *)subtitle;

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
