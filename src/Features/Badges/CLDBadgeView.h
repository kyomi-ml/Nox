// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
@class CLDBadgeDef;

@interface CLDBadgeView : UIView
- (void)applyBadges:(NSArray<CLDBadgeDef *> *)defs;
- (CGFloat)widthForHeight:(CGFloat)height maxWidth:(CGFloat)maxWidth;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (CGFloat)widthForHeight:(CGFloat)height;
@end

UIImage *CLDBadgeSymbol(CLDBadgeDef *def, CGFloat pointSize);
void CLDBadgeImage(NSString *url, void (^cb)(UIImage *img));

@interface CLDBadgeCard : NSObject
+ (void)showBadges:(NSArray<CLDBadgeDef *> *)defs startingAt:(NSUInteger)index;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
