// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAccentBackdrop.h"
#import "CLDAppearanceEditors.h"
#import "CLDLoc.h"
#import "CLDPickerHost.h"
#import "CLDTheme.h"
#import "CLDVisualActivity.h"
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#include <float.h>
#include <math.h>
#import <objc/runtime.h>

typedef NS_ENUM(NSInteger, CLDAccentMode) {
    CLDAccentSolid,
    CLDAccentCorners,
    CLDAccentAnimated,
    CLDAccentHub,
};

static NSString *const CLDAccentSceneKey = @"accent.scene";
static const void *CLDBackdropKey = &CLDBackdropKey;

static NSDictionary *CLDAccentScene(void) {
    id saved = [CLDSettings.shared objectForKey:CLDAccentSceneKey];
    return [saved isKindOfClass:NSDictionary.class] ? saved : @{};
}

static CLDAccentMode CLDModeOfScene(NSDictionary *scene) {
    id mode = scene[@"mode"];
    if ([mode isEqual:@(CLDAccentCorners)]) return CLDAccentCorners;
    if ([mode isEqual:@(CLDAccentAnimated)]) return CLDAccentAnimated;
    if ([mode isEqual:@(CLDAccentHub)]) return CLDAccentHub;
    return CLDAccentSolid;
}

static uint32_t CLDCornerRGB(NSDictionary *scene, NSUInteger corner) {
    static const uint32_t defaults[] = {0xE65269, 0xF39BA9, 0xA74F74, 0xCC805A};
    id corners = scene[@"colors"];
    id hex = [corners isKindOfClass:NSArray.class] && [corners count] == 4 ? corners[corner] : nil;
    if (![hex isKindOfClass:NSString.class] || [hex length] != 7 || ![hex hasPrefix:@"#"])
        return defaults[corner];
    uint32_t rgb = 0;
    for (NSUInteger index = 1; index < 7; index++) {
        unichar digit = [hex characterAtIndex:index];
        if (digit >= '0' && digit <= '9') rgb = (rgb << 4) | (digit - '0');
        else if (digit >= 'a' && digit <= 'f') rgb = (rgb << 4) | (digit - 'a' + 10);
        else if (digit >= 'A' && digit <= 'F') rgb = (rgb << 4) | (digit - 'A' + 10);
        else return defaults[corner];
    }
    return rgb;
}

static UIColor *CLDCornerColor(NSDictionary *scene, NSUInteger corner) {
    return [CLDTheme colorFromHex:CLDCornerRGB(scene, corner)];
}

static NSArray<NSString *> *CLDAccentModeTitles(void) {
    return @[CLDLocalized(@"Solid", @"Один цвет", @"単色"),
             CLDLocalized(@"Four corners", @"Четыре угла", @"四隅"),
             CLDLocalized(@"Animated", @"Перелив", @"アニメーション"), @"Nox"];
}

BOOL CLDHubAccentEnabled(void) {
    return CLDModeOfScene(CLDAccentScene()) == CLDAccentHub;
}

BOOL CLDMultiAccentEnabled(void) {
    return CLDModeOfScene(CLDAccentScene()) != CLDAccentSolid;
}

int32_t CLDConfiguredCornerRGB(void) {
    NSDictionary *scene = CLDAccentScene();
    CLDAccentMode mode = CLDModeOfScene(scene);
    return mode == CLDAccentCorners || mode == CLDAccentAnimated ? (int32_t)CLDCornerRGB(scene, 0) : -1;
}

NSString *CLDAccentModeTitle(void) {
    return CLDAccentModeTitles()[CLDModeOfScene(CLDAccentScene())];
}

void CLDResetAccentMode(void) {
    NSDictionary *scene = CLDAccentScene();
    if (CLDModeOfScene(scene) == CLDAccentSolid) return;
    NSMutableDictionary *saved = [scene mutableCopy];
    saved[@"mode"] = @(CLDAccentSolid);
    [CLDSettings.shared setObject:saved forKey:CLDAccentSceneKey];
}

#pragma mark - KyoHub contours

// Listen on the mod page only. This recognizer never recognizes a gesture,
// never holds a touch, and cannot win against the scroll view or a control.
@interface CLDHubTouch : UIGestureRecognizer
@property (nonatomic) CGPoint targetPoint;
@property (nonatomic) CFTimeInterval relaxAfter;
@end
@implementation CLDHubTouch
- (BOOL)canPreventGestureRecognizer:(UIGestureRecognizer *)other { return NO; }
- (BOOL)canBePreventedByGestureRecognizer:(UIGestureRecognizer *)other { return NO; }
- (void)track:(UITouch *)touch {
    CGSize size = self.view.bounds.size;
    if (size.width <= 0 || size.height <= 0) return;
    CGPoint p = [touch locationInView:self.view];
    self.targetPoint = CGPointMake(MIN(1, MAX(0, p.x / size.width)) - .5,
                                   MIN(1, MAX(0, p.y / size.height)) - .5);
    self.relaxAfter = DBL_MAX;
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self track:touches.anyObject]; }
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self track:touches.anyObject]; }
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.relaxAfter = CACurrentMediaTime() + .22;
    self.state = UIGestureRecognizerStateFailed;
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.relaxAfter = 0;
    self.state = UIGestureRecognizerStateFailed;
}
@end

@class CLDHubLight;
@interface CLDHubClock : NSObject
@property (nonatomic, weak) CLDHubLight *owner;
- (void)tick:(CADisplayLink *)link;
@end

@interface CLDHubLight : UIView
- (void)run:(BOOL)animate onHost:(UIView *)host;
- (void)advance:(CFTimeInterval)time;
@end

@implementation CLDHubClock
- (void)tick:(CADisplayLink *)link {
    CLDHubLight *owner = self.owner;
    if (owner) [owner advance:link.timestamp];
    else [link invalidate];
}
@end


// Port of the Hub's hub-optics.js. A small bilinearly filtered texture keeps the
// native glass sampling the moving backdrop without capturing any interface.
static float CLDSmooth(float value) {
    value = fminf(1, fmaxf(0, value));
    return value * value * (3 - 2 * value);
}

static CGImageRef CLDHubTexture(float aspectRatio, CGPoint point, float elapsed, float presence) {
    const size_t width = 56, height = 88;
    uint8_t pixels[56 * 88 * 4];
    float aspect = aspectRatio;
    float t = elapsed * .24f;
    float leftShift = .34f - .11f * sinf(.91f * t);
    float rightShift = -.4f + .12f * cosf(.63f * t);
    for (size_t y = 0; y < height; y++) {
        float v = 1 - (float)y / (height - 1);
        for (size_t x = 0; x < width; x++) {
            float u = (float)x / (width - 1);
            float dx = (u - point.x) * aspect;
            float dy = v - point.y;
            float near = presence * expf(-4.5f * (dx*dx + dy*dy));
            float qx = u - .5f - near * (.19f * dx + .09f) / aspect;
            float qy = v - .5f - near * (.19f * dy - .058f);
            qx += .065f * sinf(4.2f*qy + t) + .036f * cosf(5*qx - .73f*t);
            qy += .1f * sinf(5.2f*qx + .76f*t) - .055f * cosf(4*qy - t);
            float sweep = qy - .54f*qx + .14f * sinf(4.6f*qx - .53f*t);
            float key = 1 - CLDSmooth(hypotf((qx + leftShift)*1.62f, (sweep - .29f)*3.32f));
            float fill = 1 - CLDSmooth(hypotf((qx + rightShift)*1.86f, (sweep + .32f)*2.92f));
            // Keep the readable centre dark. Soft ridges stay at the edges of the sheet.
            float rim = powf(fabsf(2*u-1), 2.4f);
            float fold = expf(-45.f * fabsf(sweep + .12f*sinf(t*.65f + 3.f*qx)));
            float satin = .5f + .5f * cosf(38.f * sweep + .9f*t);
            float silver = (.12f + .21f*rim) * (key+fill) * (.66f + .34f*satin)
                         + (.045f + .16f*rim + .05f*near)*fold;
            size_t i = 4*(y*width+x);
            pixels[i] = pixels[i+1] = pixels[i+2] = (uint8_t)(fminf(.32f, silver)*255);
            pixels[i+3] = 255;
        }
    }
    static CGColorSpaceRef colorSpace;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ colorSpace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB); });
    CFDataRef data = CFDataCreate(NULL, pixels, sizeof pixels);
    if (!data) return NULL;
    CGDataProviderRef provider = CGDataProviderCreateWithCFData(data);
    CGImageRef image = provider ? CGImageCreate(width, height, 8, 32, width*4, colorSpace,
        kCGBitmapByteOrder32Big | kCGImageAlphaNoneSkipLast, provider, NULL, YES, kCGRenderingIntentDefault) : NULL;
    if (provider) CGDataProviderRelease(provider);
    CFRelease(data);
    return image;
}

@implementation CLDHubLight {
    CAShapeLayer *_strands;
    BOOL _renderPending;
    NSUInteger _generation;
    CLDHubTouch *_touch;
    CADisplayLink *_clock;
    CFTimeInterval _last;
    float _elapsed, _presence;
    CGPoint _point;
    CGSize _size;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.layer.magnificationFilter = kCAFilterLinear;
        self.layer.contentsGravity = kCAGravityResize;
        _point = CGPointMake(.58, .57);
        _strands = [CAShapeLayer layer];
        _strands.name = @"cld.silver.wave";
        _strands.fillColor = UIColor.clearColor.CGColor;
        _strands.strokeColor = [UIColor colorWithWhite:1 alpha:.105].CGColor;
        _strands.lineWidth = .82;
        _strands.lineCap = kCALineCapRound;
        [self.layer addSublayer:_strands];
    }
    return self;
}
- (void)dealloc { [_clock invalidate]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    if (CGSizeEqualToSize(_size, self.bounds.size)) return;
    _size = self.bounds.size;
    [self advance:0];
}
- (void)advance:(CFTimeInterval)time {
    if (_size.width <= 0 || _size.height <= 0) return;
    float delta = time > _last && _last > 0 ? (float)MIN(.05, time - _last) : 0;
    _last = time;
    _elapsed += delta;
    BOOL touching = _touch && time > 0 && time < _touch.relaxAfter;
    float gain = 1 - expf(-delta * 8);
    if (touching) {
        _point.x += (_touch.targetPoint.x + .5 - _point.x) * gain;
        _point.y += (.5 - _touch.targetPoint.y - _point.y) * gain;
    }
    _presence += ((touching ? 1 : 0) - _presence) * gain;
    // A single vector path for the whole ribbon. No additional display link.
    if (!_renderPending || !time) {
        CGFloat width = _size.width, height = _size.height;
        CGFloat phase = _elapsed * .37;
        CGFloat turn = height * (.20 + .055*sin(phase) + .09*_presence*(_point.y-.5));
        CGFloat mid = width * (.55 + .1*cos(phase*.71) + .2*_presence*(_point.x-.5));
        CGMutablePathRef path = CGPathCreateMutable();
        for (NSInteger line = 0; line < 15; line++) {
            CGFloat d = line / 14.;
            CGPathMoveToPoint(path, NULL, -5, turn + (d-.5)*height*.33);
            CGPathAddCurveToPoint(path, NULL, mid*.83, turn-height*(.31-.23*d),
                                  mid+width*.13, turn+height*(.33-.47*d),
                                  width+6, turn+height*(.11-.075*d));
        }
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _strands.frame = self.bounds;
        _strands.path = path;
        [CATransaction commit];
        CGPathRelease(path);
    }
    // Keep at most one texture in flight. Drop outdated work on rotation/detach.
    if (_renderPending && time > 0) return;
    float aspect = _size.width / _size.height;
    if (!time) {
        ++_generation;
        CGImageRef still = CLDHubTexture(aspect, _point, _elapsed, _presence);
        if (still) { self.layer.contents = (__bridge id)still; CGImageRelease(still); }
        return;
    }
    _renderPending = YES;
    NSUInteger generation = _generation;
    CGPoint point = _point;
    float elapsed = _elapsed, presence = _presence;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        CGImageRef image = CLDHubTexture(aspect, point, elapsed, presence);
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_renderPending = NO;
            if (!image) return;
            if (self->_clock && generation == self->_generation && self.window) {
                [CATransaction begin];
                [CATransaction setDisableActions:YES];
                self.layer.contents = (__bridge id)image;
                [CATransaction commit];
            }
            CGImageRelease(image);
        });
    });
}
- (void)run:(BOOL)animate onHost:(UIView *)host {
    if (!animate || !host || !self.window) {
        [_touch.view removeGestureRecognizer:_touch];
        _touch = nil;
        if (!_clock) return;
        [_clock invalidate];
        _clock = nil;
        _last = 0;
        _presence = 0;
        if (self.window) [self advance:0];
        return;
    }
    if (_touch.view != host) {
        [_touch.view removeGestureRecognizer:_touch];
        _touch = [[CLDHubTouch alloc] initWithTarget:nil action:NULL];
        _touch.cancelsTouchesInView = NO;
        _touch.delaysTouchesBegan = NO;
        _touch.delaysTouchesEnded = NO;
        [host addGestureRecognizer:_touch];
    }
    if (_clock) return;
    CLDHubClock *proxy = [CLDHubClock new];
    proxy.owner = self;
    _clock = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(tick:)];
    _clock.preferredFramesPerSecond = 30;
    [_clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
@end

@interface CLDAccentBackdrop : UIView
@property (nonatomic) BOOL native;
@property (nonatomic) BOOL onPage;
@property (nonatomic, copy) NSArray<UIColor *> *preview;
@property (nonatomic) CLDAccentMode previewMode;
- (void)refresh;
@end

@implementation CLDAccentBackdrop {
    CAGradientLayer *_top;
    CAGradientLayer *_bottom;
    CAGradientLayer *_verticalBlend;
    CLDHubLight *_hub;
    NSArray<UIColor *> *_shownColors;
    BOOL _animating;
    BOOL _paused;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        self.onPage = YES;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.layer.name = @"cld.accentBackdrop";
        _top = [CAGradientLayer layer];
        _bottom = [CAGradientLayer layer];
        _verticalBlend = [CAGradientLayer layer];
        _top.name = @"cld.accentTop";
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        _bottom.name = @"cld.accentBottom";
        _verticalBlend.name = @"cld.accentBlend";
        for (CAGradientLayer *layer in @[_top, _bottom]) {
            layer.startPoint = CGPointMake(0, 0.5);
            layer.endPoint = CGPointMake(1, 0.5);
            [self.layer addSublayer:layer];
        }
        _verticalBlend.startPoint = CGPointMake(0.5, 0);
        _verticalBlend.endPoint = CGPointMake(0.5, 1);
        _verticalBlend.colors = @[(id)UIColor.clearColor.CGColor, (id)UIColor.blackColor.CGColor];
        _bottom.mask = _verticalBlend;
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                          NSProcessInfoPowerStateDidChangeNotification, NSProcessInfoThermalStateDidChangeNotification,
                                          UIApplicationDidBecomeActiveNotification, UIApplicationProtectedDataDidBecomeAvailable,
                                          UISceneDidActivateNotification])
            [center addObserver:self selector:@selector(appearanceChanged:) name:name object:nil];
        for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                          UIApplicationProtectedDataWillBecomeUnavailable, UISceneWillDeactivateNotification])
            [center addObserver:self selector:@selector(appearancePaused:) name:name object:nil];
    }
    return self;
}

- (void)appearanceChanged:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        __weak CLDAccentBackdrop *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf appearanceChanged:note]; });
        return;
    }
    BOOL sceneActivated = [note.name isEqual:UISceneDidActivateNotification];
    if (sceneActivated && note.object != self.window.windowScene) return;
    if ((sceneActivated || [note.name isEqual:UIApplicationDidBecomeActiveNotification] ||
         [note.name isEqual:UIApplicationProtectedDataDidBecomeAvailable]) && CLDVisualWindowReady(self.window))
        _paused = NO;
    [self refresh];
}

- (void)appearancePaused:(NSNotification *)note {
    if (!NSThread.isMainThread) {
        __weak CLDAccentBackdrop *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf appearancePaused:note]; });
        return;
    }
    if ([note.name isEqual:UISceneWillDeactivateNotification] && note.object != self.window.windowScene) return;
    _paused = YES;
    [self refresh];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    _paused = !CLDVisualWindowReady(self.window);
    [self refresh];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (previousTraitCollection.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self refresh];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _top.frame = self.bounds;
    _bottom.frame = self.bounds;
    _verticalBlend.frame = _bottom.bounds;
    _hub.frame = self.bounds;
    [CATransaction commit];
}

static NSArray *CLDGradientColors(NSArray<UIColor *> *colors, BOOL bottom, NSUInteger phase) {
    NSUInteger left = (phase + (bottom ? 3 : 0)) % 4;
    NSUInteger right = (phase + (bottom ? 2 : 1)) % 4;
    return @[(id)colors[left].CGColor, (id)colors[right].CGColor];
}

- (void)refresh {
    NSDictionary *scene = CLDAccentScene();
    CLDAccentMode mode = self.preview ? self.previewMode : CLDModeOfScene(scene);
    // Only the mod UI runs a display link. Profile, inbox and conversation
    // backgrounds get a single, subdued pose, without a gesture recognizer.
    BOOL nativeStill = self.native && [CLDSettings.shared boolForKey:@"feature.accentSurfaces"] &&
        self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    if (mode == CLDAccentHub && self.onPage && (!self.native || nativeStill)) {
        self.hidden = NO;
        _top.hidden = _bottom.hidden = YES;
        [_top removeAnimationForKey:@"cld.cornerColors"];
        [_bottom removeAnimationForKey:@"cld.cornerColors"];
        _shownColors = nil;
        _animating = NO;
        if (!_hub) {
            _hub = [[CLDHubLight alloc] initWithFrame:self.bounds];
            if (_hub) [self addSubview:_hub];
        }
        _hub.alpha = UIAccessibilityIsReduceTransparencyEnabled() ? 0 : self.native ? .34 : 1;
        BOOL move = _hub.alpha > 0 && !self.native && !_paused && CLDVisualWindowReady(self.window) && !UIAccessibilityIsReduceMotionEnabled() &&
            ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] && !CLDPerfMode() &&
            !NSProcessInfo.processInfo.lowPowerModeEnabled && NSProcessInfo.processInfo.thermalState < NSProcessInfoThermalStateSerious;
        UIView *host = self.superview;
        if ([host.superview isKindOfClass:UITableView.class] &&
            ((UITableView *)host.superview).backgroundView == host) host = host.superview;
        [_hub run:move onHost:host];
        return;
    }
    if (_hub) {
        [_hub run:NO onHost:nil];
        [_hub removeFromSuperview];
        _hub = nil;
    }
    _top.hidden = _bottom.hidden = NO;
    BOOL permitted = self.onPage && (self.preview || (mode != CLDAccentSolid &&
        mode != CLDAccentHub &&
        (!self.native || ([CLDSettings.shared boolForKey:@"feature.accentSurfaces"] &&
                          self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark))));
    self.hidden = !permitted;
    BOOL motion = permitted && mode == CLDAccentAnimated && !_paused && CLDVisualWindowReady(self.window) &&
        !UIAccessibilityIsReduceMotionEnabled() && ![CLDSettings.shared boolForKey:@"cld.reduceMotion"] && !CLDPerfMode();
    if (!permitted) {
        [_top removeAnimationForKey:@"cld.cornerColors"];
        [_bottom removeAnimationForKey:@"cld.cornerColors"];
        _shownColors = nil;
        _animating = NO;
        return;
    }

    NSMutableArray<UIColor *> *colors = [NSMutableArray arrayWithCapacity:4];
    for (NSUInteger corner = 0; corner < 4; corner++) {
        UIColor *color = mode == CLDAccentSolid ? CLDTheme.shared.accentBright :
            (self.preview ? self.preview[corner] : CLDCornerColor(scene, corner));
        if (mode != CLDAccentSolid) color = [CLDTheme adjustSaturation:color by:[CLDTheme accentSaturation]];
        if (!self.preview) {
            CGFloat r = 0, g = 0, b = 0;
            [color getRed:&r green:&g blue:&b alpha:NULL];
            color = [[UIColor alloc] initWithRed:r * 0.22 green:g * 0.22 blue:b * 0.22 alpha:1];
        }
        [colors addObject:color];
    }
    if (_animating == motion && [_shownColors isEqualToArray:colors]) return;

    _shownColors = colors.copy;
    _animating = motion;
    CFTimeInterval now = CACurrentMediaTime();
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CAGradientLayer *layer in @[_top, _bottom]) {
        BOOL bottom = layer == _bottom;
        [layer removeAnimationForKey:@"cld.cornerColors"];
        layer.colors = CLDGradientColors(colors, bottom, 0);
        if (!motion) continue;
        NSMutableArray *steps = [NSMutableArray arrayWithCapacity:5];
        for (NSUInteger phase = 0; phase <= 4; phase++) [steps addObject:CLDGradientColors(colors, bottom, phase)];
        CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:@"colors"];
        animation.values = steps;
        animation.calculationMode = kCAAnimationLinear;
        animation.duration = 16;
        animation.beginTime = [layer convertTime:now fromLayer:nil];
        animation.timeOffset = fmod(now, animation.duration);
        animation.repeatCount = HUGE_VALF;
        [layer addAnimation:animation forKey:@"cld.cornerColors"];
    }
    [CATransaction commit];
}
@end

static void CLDSetAccentBackdrop(UIView *host, BOOL native, BOOL visible) {
    if (!host) return;
    CLDAccentBackdrop *backdrop = objc_getAssociatedObject(host, CLDBackdropKey);
    if (!backdrop && (!visible || (!native && !CLDMultiAccentEnabled()))) return;
    if (!backdrop) {
        backdrop = [[CLDAccentBackdrop alloc] initWithFrame:host.bounds];
        backdrop.native = native;
        objc_setAssociatedObject(host, CLDBackdropKey, backdrop, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if ([host isKindOfClass:UICollectionView.class]) {
        UICollectionView *collection = (UICollectionView *)host;
        UIView *background = collection.backgroundView;
        if (!background) collection.backgroundView = backdrop;
        else if (background != backdrop && backdrop.superview != background) {
            backdrop.frame = background.bounds;
            [background insertSubview:backdrop atIndex:0];
        }
    } else if (backdrop.superview != host) {
        [host insertSubview:backdrop atIndex:0];
    }
    backdrop.onPage = visible;
    [backdrop refresh];
}

void CLDInstallAccentBackdrop(UIView *host) {
    CLDSetAccentBackdrop(host, NO, YES);
}

void CLDUpdateNativeAccentBackdrop(UIView *host, BOOL visible) {
    CLDSetAccentBackdrop(host, YES, visible);
}

static NSString *CLDCornerHex(UIColor *color) {
    CGFloat r = 0, g = 0, b = 0;
    if (![color getRed:&r green:&g blue:&b alpha:NULL]) return nil;
    return [NSString stringWithFormat:@"#%02X%02X%02X", (unsigned)lround(MIN(1, MAX(0, r)) * 255),
                                      (unsigned)lround(MIN(1, MAX(0, g)) * 255), (unsigned)lround(MIN(1, MAX(0, b)) * 255)];
}

@interface CLDAccentEditor : UIViewController <UIColorPickerViewControllerDelegate>
@property (nonatomic, copy) dispatch_block_t applied;
@end

@implementation CLDAccentEditor {
    UISegmentedControl *_modes;
    CLDAccentBackdrop *_preview;
    NSMutableArray<UIColor *> *_colors;
    NSArray<UIButton *> *_buttons;
    NSUInteger _pickedCorner;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    NSDictionary *scene = CLDAccentScene();
    _colors = [NSMutableArray arrayWithCapacity:4];
    for (NSUInteger index = 0; index < 4; index++) [_colors addObject:CLDCornerColor(scene, index)];
    UILayoutGuide *content = CLDEditorChrome(self,
        CLDLocalized(@"Accent style", @"Режим акцента", @"アクセントの種類"),
        @[CLDLocalized(@"Cancel", @"Отмена", @"キャンセル"), CLDLocalized(@"Apply", @"Применить", @"適用")],
        @[@"cancel", @"apply"], nil);
    _modes = [[UISegmentedControl alloc] initWithItems:@[
        CLDLocalized(@"Solid", @"Цвет", @"単色"), CLDLocalized(@"Corners", @"Углы", @"四隅"),
        CLDLocalized(@"Flow", @"Перелив", @"変化"), @"Nox"
    ]];
    _modes.selectedSegmentTintColor = CLDTheme.shared.controlOn;
    [_modes setTitleTextAttributes:@{NSForegroundColorAttributeName:CLDTheme.shared.controlOnFg} forState:UIControlStateSelected];
    _modes.selectedSegmentIndex = CLDModeOfScene(scene);
    [_modes addTarget:self action:@selector(updatePreview) forControlEvents:UIControlEventValueChanged];
    _modes.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_modes];

    UIView *card = [UIView new];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = CLDTheme.shared.hub ? 16 : 24;
    card.clipsToBounds = YES;
    [self.view addSubview:card];
    _preview = [[CLDAccentBackdrop alloc] initWithFrame:card.bounds];
    [card addSubview:_preview];
    NSArray<NSString *> *names = @[
        CLDLocalized(@"Top left", @"Верх слева", @"左上"),
        CLDLocalized(@"Top right", @"Верх справа", @"右上"),
        CLDLocalized(@"Bottom right", @"Низ справа", @"右下"),
        CLDLocalized(@"Bottom left", @"Низ слева", @"左下"),
    ];
    NSMutableArray<UIButton *> *buttons = [NSMutableArray arrayWithCapacity:4];
    for (NSUInteger index = 0; index < 4; index++) {
        UIButtonConfiguration *style = UIButtonConfiguration.filledButtonConfiguration;
        style.title = names[index];
        style.baseForegroundColor = CLDTheme.shared.textPrimary;
        style.baseBackgroundColor = [CLDTheme.shared.bg colorWithAlphaComponent:0.9];
        style.cornerStyle = UIButtonConfigurationCornerStyleMedium;
        UIButton *button = [UIButton buttonWithConfiguration:style primaryAction:nil];
        button.tag = (NSInteger)index;
        [button addTarget:self action:@selector(pickCorner:) forControlEvents:UIControlEventTouchUpInside];
        [buttons addObject:button];
    }
    _buttons = buttons.copy;
    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[_buttons[0], _buttons[1]]];
    UIStackView *bottom = [[UIStackView alloc] initWithArrangedSubviews:@[_buttons[3], _buttons[2]]];
    for (UIStackView *row in @[top, bottom]) {
        row.translatesAutoresizingMaskIntoConstraints = NO;
        row.distribution = UIStackViewDistributionFillEqually;
        row.spacing = 8;
        [card addSubview:row];
        [NSLayoutConstraint activateConstraints:@[
            [row.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
            [row.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
            [row.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        ]];
    }
    [NSLayoutConstraint activateConstraints:@[
        [_modes.topAnchor constraintEqualToAnchor:content.topAnchor],
        [_modes.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16],
        [_modes.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [_modes.heightAnchor constraintEqualToConstant:42],
        [card.topAnchor constraintEqualToAnchor:_modes.bottomAnchor constant:12],
        [card.leadingAnchor constraintEqualToAnchor:_modes.leadingAnchor],
        [card.trailingAnchor constraintEqualToAnchor:_modes.trailingAnchor],
        [card.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [top.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [bottom.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
        [bottom.topAnchor constraintGreaterThanOrEqualToAnchor:top.bottomAnchor constant:8],
    ]];
    [self updatePreview];
}

- (void)updatePreview {
    _preview.preview = _colors.copy;
    _preview.previewMode = _modes.selectedSegmentIndex;
    [_preview refresh];
    for (NSUInteger index = 0; index < _buttons.count; index++) {
        UIButton *button = _buttons[index];
        button.hidden = _preview.previewMode == CLDAccentSolid || _preview.previewMode == CLDAccentHub;
        button.accessibilityValue = CLDCornerHex(_colors[index]);
    }
}

- (void)pickCorner:(UIButton *)sender {
    _pickedCorner = (NSUInteger)sender.tag;
    UIColorPickerViewController *picker = [UIColorPickerViewController new];
    picker.supportsAlpha = NO;
    picker.selectedColor = _colors[_pickedCorner];
    picker.delegate = self;
    [CLDPickerHost present:picker from:self];
}

- (void)colorPickerViewController:(UIColorPickerViewController *)viewController didSelectColor:(UIColor *)color continuously:(BOOL)continuously {
    (void)viewController;
    if (continuously) return;
    _colors[_pickedCorner] = color;
    [self updatePreview];
}

- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)viewController {
    _colors[_pickedCorner] = viewController.selectedColor;
    [self updatePreview];
}

- (void)cancel {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)apply {
    NSMutableArray<NSString *> *hex = [NSMutableArray arrayWithCapacity:4];
    for (UIColor *color in _colors) {
        NSString *value = CLDCornerHex(color);
        if (!value) return;
        [hex addObject:value];
    }
    [CLDSettings.shared setObject:@{@"mode":@(_modes.selectedSegmentIndex), @"colors":hex.copy} forKey:CLDAccentSceneKey];
    [CLDSettings.shared flush];
    [self dismissViewControllerAnimated:YES completion:self.applied];
}
@end

void CLDPresentAccentEditor(UIViewController *presenter, dispatch_block_t applied) {
    if (!presenter) return;
    CLDAccentEditor *editor = [CLDAccentEditor new];
    editor.applied = applied;
    CLDPresentEditor(editor, presenter);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
