// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDSurfaceView : UIView
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) BOOL elevated;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@property (nonatomic, assign) BOOL light;
@property (nonatomic, assign) BOOL bare;
- (instancetype)initWithRadius:(CGFloat)radius;
- (void)applyTheme;
- (void)setGlassVisible:(BOOL)visible;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
