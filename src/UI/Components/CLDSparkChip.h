// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

@interface CLDSparkChip : UIView
@property (nonatomic, strong, readonly) UIImageView *glyph;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@property (nonatomic, assign) BOOL soft;
@property (nonatomic, assign) NSInteger shapeKind;
- (instancetype)initWithSymbol:(NSString *)symbol soft:(BOOL)soft;
- (void)applyTheme;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
