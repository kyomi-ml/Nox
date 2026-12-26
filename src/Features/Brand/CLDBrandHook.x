// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDTheme.h"

BOOL CLDModDisabled(void);

// The system launch and the host's short placeholder use the same portrait.
// Never hold up startup or change unrelated UIImageViews on the first frame.
@interface CLDLaunchArtwork : UIImageView
@end

@implementation CLDLaunchArtwork
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.image = [UIImage imageNamed:@"KyoLaunch"];
        self.contentMode = UIViewContentModeScaleAspectFill;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        self.clipsToBounds = YES;
        self.layer.name = @"cld.launch";
        self.layer.zPosition = 100;
    }
    return self;
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window || CLDTheme.shared.reduceMotion || NSProcessInfo.processInfo.lowPowerModeEnabled ||
        self.bounds.size.width > self.bounds.size.height) return;
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (w < 1 || h < 1) return;
    // A brief silver reflection across the artwork. No timer, polling or gesture handlers.
    CAGradientLayer *light = [CAGradientLayer layer];
    light.name = @"cld.launch.light";
    light.frame = CGRectMake(w*.19, h*.604, w*.62, h*.205);
    light.colors = @[(id)UIColor.clearColor.CGColor,(id)[CLDTheme colorFromHex:0xDCE5F1 alpha:.18].CGColor,(id)UIColor.clearColor.CGColor];
    light.startPoint = CGPointMake(.5,0);
    light.endPoint = CGPointMake(.5,.3);
    CAGradientLayer *mask = [CAGradientLayer layer];
    mask.frame = light.bounds;
    mask.startPoint = CGPointMake(0,.5); mask.endPoint = CGPointMake(1,.5);
    mask.colors = @[(id)UIColor.clearColor.CGColor,(id)UIColor.whiteColor.CGColor,(id)UIColor.clearColor.CGColor];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    light.mask = mask;
    [self.layer addSublayer:light];
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ [light removeFromSuperlayer]; }];
    for (NSString *key in @[@"startPoint", @"endPoint"]) {
        CABasicAnimation *sweep = [CABasicAnimation animationWithKeyPath:key];
        sweep.fromValue = [light valueForKey:key];
        sweep.toValue = [NSValue valueWithCGPoint:CGPointMake(.5, [key isEqualToString:@"startPoint"] ? .7 : 1)];
        sweep.duration = 1.05;
        [light addAnimation:sweep forKey:key];
    }
    CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
    fade.values = @[@0,@1,@0];
    fade.duration = 1.05;
    [light addAnimation:fade forKey:@"opacity"];
    [CATransaction commit];


}
@end

static const char kLaunchArtwork;
%hook AWESplashFakeLaunchScreenView
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    CLDLaunchArtwork *art = objc_getAssociatedObject(v, &kLaunchArtwork);
    if (!v.window) {
        [art removeFromSuperview];
        objc_setAssociatedObject(v, &kLaunchArtwork, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (art) return;
    art = [[CLDLaunchArtwork alloc] initWithFrame:v.bounds];
    if (!art.image) return;
    objc_setAssociatedObject(v, &kLaunchArtwork, art, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [v addSubview:art];
}
%end

%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
