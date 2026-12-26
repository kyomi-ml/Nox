// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDShapes : NSObject

+ (UIBezierPath *)sparkPathInRect:(CGRect)rect lobes:(NSInteger)lobes amplitude:(CGFloat)amplitude;

+ (UIBezierPath *)chipSparkInRect:(CGRect)rect;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
+ (UIBezierPath *)avatarPathForShape:(NSInteger)shape inRect:(CGRect)rect;

+ (UIBezierPath *)spinPathForShape:(NSInteger)shape inRect:(CGRect)rect;
+ (void)spinLayer:(CALayer *)layer seconds:(double)seconds on:(BOOL)on;
+ (void)spinLayer:(CALayer *)layer seconds:(double)seconds on:(BOOL)on base:(CALayer *)base;

+ (UIImage *)avatarPreviewForShape:(NSInteger)shape side:(CGFloat)side color:(UIColor *)color;

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
