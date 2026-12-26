// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, CLDMorphLoaderStyle) {
    CLDMorphLoaderSumi = 0,
    CLDMorphLoaderJade = 1,
};

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@interface CLDMorphLoader : UIView
@property (nonatomic) CLDMorphLoaderStyle style;
@property (nonatomic) BOOL reduceMotion;
@property (nonatomic, readonly, getter=isRenderable) BOOL renderable;
- (void)startAnimating;
- (void)stopAnimating;
- (void)refreshColor;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
