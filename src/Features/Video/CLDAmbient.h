// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, CLDAmbientPalette) {
    CLDAmbientVideoEdges,
    CLDAmbientAverage,
    CLDAmbientJade,
};

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
typedef struct {
    CLDAmbientPalette palette;
    CGFloat intensity;
    CGFloat spread;
    NSTimeInterval duration;
} CLDAmbientStyle;

CLDAmbientStyle CLDAmbientCurrentStyle(void);
UIColor *CLDAmbientJadeColor(void);
void CLDAmbientRequestSample(void);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
