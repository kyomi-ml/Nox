// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@interface CLDColorPicker : NSObject
+ (void)showWithTitle:(NSString *)title initial:(UIColor *)initial onPick:(void (^)(UIColor *color))onPick onCancel:(void (^)(void))onCancel;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
