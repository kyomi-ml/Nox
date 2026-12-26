// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDSettings.h"

typedef NS_ENUM(NSInteger, CLDDesign) {
    CLDDesignMaterial = 0,
    CLDDesignGlass    = 1,
    CLDDesignNothing  = 2,
};
FOUNDATION_EXPORT NSString * const CLDDesignDidChangeNotification;

@interface CLDTheme : NSObject

+ (instancetype)shared;

@property (nonatomic, readonly) CLDMode   mode;
@property (nonatomic, readonly) CLDAccent accent;

@property (nonatomic, readonly) UIColor *bg;
@property (nonatomic, readonly) UIColor *glow;
@property (nonatomic, readonly) UIColor *surface;
@property (nonatomic, readonly) UIColor *surface2;
@property (nonatomic, readonly) UIColor *accentBright;
@property (nonatomic, readonly) UIColor *accentPillBg;
@property (nonatomic, readonly) UIColor *accentPillFg;
@property (nonatomic, readonly) UIColor *textPrimary;
@property (nonatomic, readonly) UIColor *textMuted;
@property (nonatomic, readonly) UIColor *hairline;

@property (nonatomic, readonly) CGFloat cardRadius;
@property (nonatomic, readonly) CGFloat groupRadius;
@property (nonatomic, readonly) CGFloat rowHeight;
@property (nonatomic, readonly) CGFloat chipSize;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (UIFont *)displayFontOfSize:(CGFloat)size weight:(UIFontWeight)weight;
- (UIFont *)bodyFontOfSize:(CGFloat)size weight:(UIFontWeight)weight;

@property (nonatomic, readonly) BOOL usesBlur;
@property (nonatomic, readonly) BOOL hub;
@property (nonatomic, readonly) BOOL reduceMotion;

@property (nonatomic, readonly) CLDDesign design;
@property (nonatomic, readonly) NSString *designName;
@property (nonatomic, readonly) BOOL nothingLight;
@property (nonatomic, readonly) UIColor *controlOn;
@property (nonatomic, readonly) UIColor *controlOnFg;
@property (nonatomic, readonly) UIColor *nothingRed;
+ (BOOL)hasNativeGlass;
+ (UIVisualEffect *)glassEffectTint:(UIColor *)tint clear:(BOOL)clear interactive:(BOOL)interactive;
+ (UIImage *)dotMatrixText:(NSString *)text height:(CGFloat)height color:(UIColor *)color;
+ (NSString *)styled:(NSString *)text;

+ (UIColor *)colorFromHex:(uint32_t)hex;
+ (UIColor *)colorFromHex:(uint32_t)hex alpha:(CGFloat)alpha;
+ (UIColor *)foregroundForFill:(UIColor *)fill;

+ (CGFloat)accentSaturation;
+ (UIColor *)adjustSaturation:(UIColor *)c by:(CGFloat)factor;

@end

FOUNDATION_EXPORT void CLDThemeSetLiveAccent(UIColor *c);
FOUNDATION_EXPORT UIColor *CLDThemeLiveAccent(void);
FOUNDATION_EXPORT UIVisualEffectView *CLDApplyGlassBackdrop(UIView *host, CGRect frame, CGFloat radius, UIColor *tint);
FOUNDATION_EXPORT void CLDGlassCorners(UIView *view, CGFloat radius);
FOUNDATION_EXPORT void CLDRemoveGlassBackdrop(UIView *host);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
