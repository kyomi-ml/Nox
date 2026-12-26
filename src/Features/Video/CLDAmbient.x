// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <CoreImage/CoreImage.h>
#import <CoreVideo/CoreVideo.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <os/lock.h>
#import <math.h>
#import <stdint.h>
#import "CLDAmbient.h"
#import "CLDAmbientContinuity.h"
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDTheme.h"

typedef NS_ENUM(NSUInteger, CLDAmbientEdge) {
    CLDAmbientTop,
    CLDAmbientBottom,
    CLDAmbientLeft,
    CLDAmbientRight,
    CLDAmbientEdgeCount,
};

typedef NS_ENUM(NSInteger, CLDAmbientPower) {
    CLDAmbientPowerAuto,
    CLDAmbientPowerSaver,
    CLDAmbientPowerAlways,
};

static os_unfair_lock gEnginesLock = OS_UNFAIR_LOCK_INIT;
static NSHashTable *gEngines;
static NSHashTable<UIViewController *> *gAlbums;
static BOOL gAmbientSuspended;

static NSArray *CLDAmbientEnginesSnapshot(void) {
    os_unfair_lock_lock(&gEnginesLock);
    NSArray *engines = gEngines.allObjects;
    os_unfair_lock_unlock(&gEnginesLock);
    return engines;
}

static NSInteger CLDAmbientOption(NSString *key) {
    NSInteger value = [CLDSettings.shared integerForKey:key];
    return value >= 0 && value <= 2 ? value : 0;
}

CLDAmbientStyle CLDAmbientCurrentStyle(void) {
    static const CGFloat intensity[] = {0.63, 0.36, 0.88};
    static const CGFloat extent[] = {0.72, 0.42, 0.96};
    static const NSTimeInterval transition[] = {1.35, 0.50, 2.40};
    NSTimeInterval duration = transition[CLDAmbientOption(@"video.ambient.response")];
    if (UIAccessibilityIsReduceMotionEnabled() || [CLDSettings.shared boolForKey:@"cld.reduceMotion"]) {
        duration = MAX(duration, 1.35);
    }
    return (CLDAmbientStyle){
        CLDAmbientOption(@"video.ambient.palette"),
        intensity[CLDAmbientOption(@"video.ambient.strength")],
        extent[CLDAmbientOption(@"video.ambient.spread")],
        duration,
    };
}

UIColor *CLDAmbientJadeColor(void) {
    return [UIColor colorWithRed:71.0 / 255 green:167.0 / 255 blue:106.0 / 255 alpha:1];
}

static NSTimeInterval CLDAmbientInterval(void) {
    UIApplication *app = UIApplication.sharedApplication;
    if (gAmbientSuspended || app.applicationState != UIApplicationStateActive || !app.protectedDataAvailable ||
        ![CLDSettings.shared boolForKey:@"video.ambient"]) return 0;
    CLDAmbientPower mode = CLDAmbientOption(@"video.ambient.power");
    return CLDAmbientPollingInterval(mode == CLDAmbientPowerSaver, mode == CLDAmbientPowerAuto,
                                     NSProcessInfo.processInfo.isLowPowerModeEnabled);
}

static CGRect CLDAmbientZone(CGRect bounds, CGRect band, CLDAmbientEdge edge) {
    switch (edge) {
        case CLDAmbientTop:
            return CGRectMake(CGRectGetMinX(bounds), CGRectGetMinY(bounds),
                              CGRectGetWidth(bounds), CGRectGetMinY(band) - CGRectGetMinY(bounds));
        case CLDAmbientBottom:
            return CGRectMake(CGRectGetMinX(bounds), CGRectGetMaxY(band),
                              CGRectGetWidth(bounds), CGRectGetMaxY(bounds) - CGRectGetMaxY(band));
        case CLDAmbientLeft:
            return CGRectMake(CGRectGetMinX(bounds), CGRectGetMinY(band),
                              CGRectGetMinX(band) - CGRectGetMinX(bounds), CGRectGetHeight(band));
        case CLDAmbientRight:
            return CGRectMake(CGRectGetMaxX(band), CGRectGetMinY(band),
                              CGRectGetMaxX(bounds) - CGRectGetMaxX(band), CGRectGetHeight(band));
        case CLDAmbientEdgeCount:
            return CGRectZero;
    }
    return CGRectZero;
}

static CGFloat CLDAmbientColorDistance(UIColor *a, UIColor *b) {
    CGFloat r1 = 0, g1 = 0, b1 = 0, r2 = 0, g2 = 0, b2 = 0;
    [a getRed:&r1 green:&g1 blue:&b1 alpha:NULL];
    [b getRed:&r2 green:&g2 blue:&b2 alpha:NULL];
    return MAX(fabs(r1 - r2), MAX(fabs(g1 - g2), fabs(b1 - b2)));
}

@interface CLDAmbientGlow : UIView
@property (nonatomic, strong) NSArray<CAGradientLayer *> *edges;
@property (nonatomic, strong) NSArray<UIColor *> *colors;
@property (nonatomic, weak) id engine;
@property (nonatomic, weak) UIView *sourceView;
@property (nonatomic, weak) UIView *slideCell;
@property (nonatomic, copy) NSIndexPath *slideIndex;
@property (nonatomic, weak) UIImage *photo;
@property (nonatomic, copy) NSString *mediaID;
@property (nonatomic) BOOL videoSample;
@property (nonatomic) CLDAmbientPalette palette;
@property (nonatomic) CGFloat intensity;
@property (nonatomic) CGFloat spread;
- (void)applyBand:(CGRect)band colors:(NSArray<UIColor *> *)colors style:(CLDAmbientStyle)style;
- (void)setGlowVisible:(BOOL)visible duration:(NSTimeInterval)duration;
@end

@implementation CLDAmbientGlow
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        self.clipsToBounds = YES;
        self.layer.name = @"cld.ambient";
        self.layer.opacity = 0;
        NSMutableArray<CAGradientLayer *> *edges = [NSMutableArray arrayWithCapacity:CLDAmbientEdgeCount];
        for (CLDAmbientEdge edge = 0; edge < CLDAmbientEdgeCount; edge++) {
            CAGradientLayer *layer = [CAGradientLayer layer];
            layer.name = @"cld.accent.ambientEdge";
            [self.layer addSublayer:layer];
            [edges addObject:layer];
        }
        self.edges = edges;
    }
    return self;
}

- (void)setGlowVisible:(BOOL)visible duration:(NSTimeInterval)duration {
    float target = visible ? 1 : 0;
    if (self.layer.opacity == target) return;
    CALayer *onscreen = self.layer.presentationLayer;
    float previous = onscreen ? onscreen.opacity : self.layer.opacity;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.layer.opacity = target;
    CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue = @(previous);
    fade.toValue = @(target);
    fade.duration = duration;
    fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    [self.layer addAnimation:fade forKey:@"ambientVisibility"];
    [CATransaction commit];
}

- (void)applyBand:(CGRect)band colors:(NSArray<UIColor *> *)colors style:(CLDAmbientStyle)style {
    BOOL inside = CLDAmbientInsideMedia(CGRectGetWidth(self.bounds), CGRectGetHeight(self.bounds),
                                        CGRectGetWidth(band), CGRectGetHeight(band));
    CGRect outer = inside ? band : self.bounds;
    CGRect inner = inside ? CGRectInset(band, CLDAmbientEdgeDepth(CGRectGetWidth(band)),
                                        CLDAmbientEdgeDepth(CGRectGetHeight(band))) : band;
    CGFloat intensity = inside ? style.intensity * 0.52 : style.intensity;
    CGPoint outside[] = {CGPointMake(0.5, 0), CGPointMake(0.5, 1), CGPointMake(0, 0.5), CGPointMake(1, 0.5)};
    BOOL spreadChanged = self.spread != style.spread;
    NSArray<NSNumber *> *stops = spreadChanged ? @[@0, @(style.spread * 0.42), @(style.spread), @1] : nil;
    NSMutableArray<UIColor *> *applied = self.colors ? [self.colors mutableCopy] : [colors mutableCopy];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CLDAmbientEdge edge = 0; edge < CLDAmbientEdgeCount; edge++) {
        CAGradientLayer *layer = self.edges[edge];
        CGRect zone = CLDAmbientZone(outer, inner, edge);
        if (!CGRectEqualToRect(layer.frame, zone)) layer.frame = zone;
        CGPoint inward = CGPointMake(1 - outside[edge].x, 1 - outside[edge].y);
        layer.startPoint = inside ? outside[edge] : inward;
        layer.endPoint = inside ? inward : outside[edge];
        if (stops) layer.locations = stops;
        UIColor *next = colors[edge];
        if (layer.colors && self.intensity == intensity &&
            CLDAmbientColorDistance(applied[edge], next) < 0.025) continue;
        applied[edge] = next;
        UIColor *transparent = [next colorWithAlphaComponent:0];
        NSArray *target = @[(__bridge id)[next colorWithAlphaComponent:intensity].CGColor,
                            (__bridge id)[next colorWithAlphaComponent:intensity * 0.32].CGColor,
                            (__bridge id)transparent.CGColor, (__bridge id)transparent.CGColor];
        CAGradientLayer *visible = layer.presentationLayer;
        NSArray *previous = visible.colors ?: layer.colors;
        layer.colors = target;
        if (previous) {
            CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"colors"];
            fade.fromValue = previous;
            fade.toValue = target;
            fade.duration = style.duration;
            fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [layer addAnimation:fade forKey:@"ambientPalette"];
        }
    }
    [CATransaction commit];
    self.colors = applied;
    self.intensity = intensity;
    self.spread = style.spread;
}
@end

static double CLDAmbientNumber(id engine, NSString *name) {
    SEL selector = NSSelectorFromString(name);
    Method method = class_getInstanceMethod(object_getClass(engine), selector);
    if (!method || method_getNumberOfArguments(method) != 2) return -1;
    char type[16] = {0};
    method_getReturnType(method, type, sizeof type);
    switch (type[0]) {
        case 'c': return ((char (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'C': return ((unsigned char (*)(id, SEL))objc_msgSend)(engine, selector);
        case 's': return ((short (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'S': return ((unsigned short (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'i': return ((int (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'I': return ((unsigned (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'l': return ((long (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'L': return ((unsigned long (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'q': return (double)((long long (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'Q': return (double)((unsigned long long (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'f': return ((float (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'd': return ((double (*)(id, SEL))objc_msgSend)(engine, selector);
        case 'B': return ((BOOL (*)(id, SEL))objc_msgSend)(engine, selector);
        default: return -1;
    }
}

static UIView *CLDAmbientHost(UIView *player) {
    UIWindow *window = player.window;
    if (!window) return nil;
    CGRect viewport = window.bounds;
    for (UIView *view = player; view && view != window; view = view.superview) {
        if (view.isHidden || view.alpha < 0.05) return nil;
        CGRect rect = [view convertRect:view.bounds toView:window];
        CGRect visible = CGRectIntersection(rect, viewport);
        if (!CGRectIsNull(visible) && fabs(CGRectGetWidth(rect) - CGRectGetWidth(viewport)) < 4 &&
            fabs(CGRectGetMinX(rect) - CGRectGetMinX(viewport)) < 4 &&
            CGRectGetHeight(visible) >= CGRectGetHeight(viewport) * 0.55) return view;
    }
    return nil;
}

static CGRect CLDAmbientVisibleRect(UIView *view, UIWindow *window) {
    CGRect rect = CGRectIntersection([view convertRect:view.bounds toView:window], window.bounds);
    for (UIView *ancestor = view; ancestor && ancestor != window; ancestor = ancestor.superview) {
        if (ancestor.isHidden || ancestor.alpha < 0.05) return CGRectNull;
        if (ancestor.clipsToBounds)
            rect = CGRectIntersection(rect, [ancestor convertRect:ancestor.bounds toView:window]);
    }
    return rect;
}

static BOOL CLDAmbientSurfaceVisible(UIView *player, UIView *host) {
    UIWindow *window = host.window;
    if (!player || player.window != window || !window.isKeyWindow ||
        (player != host && ![player isDescendantOfView:host]) || (window.windowScene &&
        window.windowScene.activationState != UISceneActivationStateForegroundActive)) return NO;
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    UIView *root = top.viewIfLoaded;
    if (root && host != root && ![host isDescendantOfView:root]) return NO;
    CGRect rect = CLDAmbientVisibleRect(host, window);
    return !CGRectIsEmpty(CLDAmbientVisibleRect(player, window)) &&
           !CGRectIsEmpty(rect) && CGRectGetHeight(rect) >= CGRectGetHeight(window.bounds) * 0.55 &&
           CGRectContainsPoint(rect, CGPointMake(CGRectGetMidX(window.bounds), CGRectGetMidY(window.bounds)));
}

static BOOL CLDAmbientResting(UIView *player) {
    UIWindow *window = player.window;
    for (UIView *view = player; view && view != window; view = view.superview) {
        if ([view isKindOfClass:UIScrollView.class]) {
            UIScrollView *scroll = (UIScrollView *)view;
            if (scroll.isTracking || scroll.isDragging || scroll.isDecelerating) return NO;
            CALayer *presentation = scroll.layer.presentationLayer;
            if (presentation && (fabs(presentation.bounds.origin.x - scroll.bounds.origin.x) > 2 ||
                                 fabs(presentation.bounds.origin.y - scroll.bounds.origin.y) > 2)) return NO;
        }
    }
    return YES;
}

static CVPixelBufferRef CLDAmbientCopyFrame(id engine) CF_RETURNS_RETAINED;
static CVPixelBufferRef CLDAmbientCopyFrame(id engine) {
    SEL selector = NSSelectorFromString(@"copyPixelBuffer");
    Method method = class_getInstanceMethod(object_getClass(engine), selector);
    if (!method || method_getNumberOfArguments(method) != 2) return NULL;
    char encoding[32] = {0};
    method_getReturnType(method, encoding, sizeof encoding);
    if (strcmp(encoding, "^{__CVBuffer=}") != 0) return NULL;
    return ((CVPixelBufferRef (*)(id, SEL))objc_msgSend)(engine, selector);
}

static CGSize CLDAmbientVideoSize(id engine, CVPixelBufferRef pixels) {
    if (pixels) {
        size_t width = CVPixelBufferGetWidth(pixels), height = CVPixelBufferGetHeight(pixels);
        if (width > 8 && height > 8) return CGSizeMake(width, height);
    }
    double width = CLDAmbientNumber(engine, @"getVideoWidth");
    double height = CLDAmbientNumber(engine, @"getVideoHeight");
    return isfinite(width) && isfinite(height) && width > 8 && height > 8 ? CGSizeMake(width, height) : CGSizeZero;
}

static UIImage *CLDAmbientThumbnail(UIImage *photo) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.scale = 1;
    format.opaque = YES;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGRect rect = CGRectMake(0, 0, 24, 24);
        [UIColor.blackColor setFill];
        [context fillRect:rect];
        [photo drawInRect:rect];
    }];
}

static CGImageRef CLDAmbientCopySample(CVPixelBufferRef pixels) CF_RETURNS_RETAINED;
static CGImageRef CLDAmbientCopySample(CVPixelBufferRef pixels) {
    size_t width = CVPixelBufferGetWidth(pixels), height = CVPixelBufferGetHeight(pixels);
    if (width <= 8 || height <= 8) return NULL;
    static CIContext *context;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ context = [CIContext contextWithOptions:@{kCIContextCacheIntermediates: @NO}]; });
    CIImage *image = [CIImage imageWithCVPixelBuffer:pixels];
    CIFilter *filter = [CIFilter filterWithName:@"CILanczosScaleTransform"];
    [filter setValue:image forKey:kCIInputImageKey];
    [filter setValue:@(24.0 / height) forKey:kCIInputScaleKey];
    [filter setValue:@(height * 1.0 / width) forKey:kCIInputAspectRatioKey];
    CIImage *sample = filter.outputImage;
    return sample ? [context createCGImage:sample fromRect:CGRectMake(0, 0, 24, 24)] : NULL;
}

static UIColor *CLDAmbientSampleColor(CGImageRef image) {
    if (!image) return nil;
    enum { side = 8, channels = 4 };
    uint8_t pixels[side * side * channels] = {0};
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    if (!space) return nil;
    CGContextRef context = CGBitmapContextCreate(pixels, side, side, 8, side * channels, space,
                                                 kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return nil;
    CGContextSetInterpolationQuality(context, kCGInterpolationMedium);
    CGContextDrawImage(context, CGRectMake(0, 0, side, side), image);
    CGContextRelease(context);
    CGFloat red = 0, green = 0, blue = 0, total = 0;
    for (NSUInteger i = 0; i < side * side * channels; i += channels) {
        CGFloat r = pixels[i] / 255.0, g = pixels[i + 1] / 255.0, b = pixels[i + 2] / 255.0;
        CGFloat brightest = MAX(r, MAX(g, b)), darkest = MIN(r, MIN(g, b));
        CGFloat weight = 0.22 + 1.55 * (brightest - darkest);
        red += r * weight;
        green += g * weight;
        blue += b * weight;
        total += weight;
    }
    UIColor *color = [UIColor colorWithRed:red / total green:green / total blue:blue / total alpha:1];
    CGFloat hue = 0, saturation = 0, brightness = 0;
    if (![color getHue:&hue saturation:&saturation brightness:&brightness alpha:NULL]) return color;
    return [UIColor colorWithHue:hue saturation:MIN(1, saturation * 1.16)
                      brightness:MIN(0.78, brightness * 0.93) alpha:1];
}

static NSArray<UIColor *> *CLDAmbientColors(CGImageRef image, CLDAmbientPalette palette) {
    if (palette == CLDAmbientJade) {
        UIColor *jade = CLDAmbientJadeColor();
        return @[jade, jade, jade, jade];
    }
    if (!image) return nil;
    NSMutableArray<UIColor *> *colors = [NSMutableArray arrayWithCapacity:CLDAmbientEdgeCount];
    if (palette == CLDAmbientAverage) {
        UIColor *color = CLDAmbientSampleColor(image);
        if (color) [colors addObjectsFromArray:@[color, color, color, color]];
    } else {
        CGFloat width = CGImageGetWidth(image), height = CGImageGetHeight(image);
        CGFloat dx = ceil(width * 0.26), dy = ceil(height * 0.26);
        CGRect edges[] = {CGRectMake(0, 0, width, dy), CGRectMake(0, height - dy, width, dy),
                          CGRectMake(0, 0, dx, height), CGRectMake(width - dx, 0, dx, height)};
        for (CLDAmbientEdge edge = 0; edge < CLDAmbientEdgeCount; edge++) {
            CGImageRef region = CGImageCreateWithImageInRect(image, edges[edge]);
            UIColor *color = CLDAmbientSampleColor(region);
            if (region) CGImageRelease(region);
            if (!color) break;
            [colors addObject:color];
        }
    }
    return colors.count == CLDAmbientEdgeCount ? colors : nil;
}

static __weak UIView *gHost;
static CLDAmbientGlow *gGlow;
static NSTimer *gAmbientTimer;
static NSTimer *gAmbientWakeTimer;
static CLDAmbientContinuity gContinuity;

static void CLDAmbientClear(void) {
    [gGlow removeFromSuperview];
    gGlow = nil;
    gHost = nil;
    CLDAmbientSampleReady(&gContinuity);
}

static void CLDAmbientHold(UIView *surface) {
    if (!gGlow) return;
    if (!CLDAmbientSurfaceVisible(gHost, gHost)) CLDAmbientClear();
    else if ((surface && gGlow.sourceView != surface) || !CLDAmbientSurfaceVisible(gGlow.sourceView, gHost))
        [gGlow setGlowVisible:NO duration:0.16];
}

static BOOL CLDAmbientRetainSample(UIView *surface, UIView *host, BOOL sameSelection) {
    if (!gGlow) return NO;
    if (!CLDAmbientSurfaceVisible(gHost, gHost)) { CLDAmbientClear(); return NO; }
    BOOL visible = host == gHost && CLDAmbientSurfaceVisible(surface, host);
    BOOL keep = CLDAmbientKeepSample(&gContinuity, visible, sameSelection, CACurrentMediaTime());
    if (!keep)
        [gGlow setGlowVisible:NO duration:0.16];
    return keep;
}

static BOOL CLDAmbientPreferPlayer(CGFloat distance, CGFloat bestDistance, BOOL current, BOOL bestIsCurrent) {
    if (fabs(distance - bestDistance) <= 1 && current != bestIsCurrent) return current;
    return distance < bestDistance;
}

static CGRect CLDAmbientImageRect(CGRect bounds, CGSize size) {
    CGFloat factor = MIN(CGRectGetWidth(bounds) / size.width, CGRectGetHeight(bounds) / size.height);
    CGSize fitted = CGSizeMake(size.width * factor, size.height * factor);
    return CGRectMake(CGRectGetMidX(bounds) - fitted.width / 2, CGRectGetMidY(bounds) - fitted.height / 2, fitted.width, fitted.height);
}

static void CLDAmbientPresent(UIView *anchor, UIView *surface, UIView *host, CGRect band,
                              NSArray<UIColor *> *colors, CLDAmbientStyle style, BOOL sameSelection) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (host != gHost && gHost.window != host.window) CLDAmbientClear();
    BOOL reduced = UIAccessibilityIsReduceMotionEnabled() || [CLDSettings.shared boolForKey:@"cld.reduceMotion"];
    NSTimeInterval handoff = CLDAmbientSwitchDuration(style.duration, reduced);
    if (!sameSelection) style.duration = handoff;
    if (!gGlow) {
        gGlow = [[CLDAmbientGlow alloc] initWithFrame:host.bounds];
    }
    gHost = host;
    if (host == anchor) {
        if (gGlow.superview != host) [host insertSubview:gGlow atIndex:0];
    } else {
        UIView *branch = anchor;
        while (branch.superview && branch.superview != host) branch = branch.superview;
        if (branch.superview != host) { CLDAmbientClear(); return; }
        NSArray<UIView *> *siblings = host.subviews;
        if ([siblings indexOfObjectIdenticalTo:gGlow] != [siblings indexOfObjectIdenticalTo:branch] + 1) {
            [host insertSubview:gGlow aboveSubview:branch];
        }
    }
    if (!CGRectEqualToRect(gGlow.frame, host.bounds)) gGlow.frame = host.bounds;
    CGRect localBand = [host convertRect:band toView:gGlow];
    gGlow.sourceView = surface;
    gGlow.palette = style.palette;
    [gGlow applyBand:localBand colors:colors style:style];
    [gGlow setGlowVisible:YES duration:handoff];
    CLDAmbientSampleReady(&gContinuity);
}

static UIViewController *CLDAmbientVisibleAlbum(void) {
    UIViewController *album = nil;
    CGFloat bestHeight = 0;
    for (UIViewController *candidate in gAlbums) {
        UIView *root = candidate.viewIfLoaded;
        if (!root.window) continue;
        UIView *host = CLDAmbientHost(root);
        if (!CLDAmbientSurfaceVisible(root, host)) continue;
        CGRect visible = CLDAmbientVisibleRect(root, root.window);
        CGRect viewport = root.window.bounds;
        if (!CGRectContainsPoint(visible, CGPointMake(CGRectGetMidX(viewport), CGRectGetMidY(viewport)))) continue;
        CGFloat height = CGRectGetHeight(visible);
        if (height < bestHeight || (height == bestHeight && root != gGlow.sourceView)) continue;
        bestHeight = height;
        album = candidate;
    }
    return album;
}

static UIView *CLDAmbientAlbumCell(UIViewController *album) {
    UIView *root = album.viewIfLoaded;
    id reportedCollection = CLDSafeKV(album, @"albumCollectionView");
    if ([reportedCollection isKindOfClass:UICollectionView.class]) {
        UICollectionView *collection = reportedCollection;
        if (collection.window == root.window && [collection isDescendantOfView:root]) {
            if (!CLDAmbientResting(collection)) return nil;
            CGRect viewport = CLDAmbientVisibleRect(collection, root.window);
            if (!CGRectIsEmpty(viewport)) {
                CGPoint center = CGPointMake(CGRectGetMidX(viewport), CGRectGetMidY(viewport));
                NSIndexPath *indexPath = [collection indexPathForItemAtPoint:[root.window convertPoint:center toView:collection]];
                UICollectionViewCell *centered = indexPath ? [collection cellForItemAtIndexPath:indexPath] : nil;
                NSArray<UICollectionViewCell *> *visible = collection.visibleCells;
                if (centered && [visible containsObject:centered]) return centered;
                CGFloat bestHeight = 0;
                for (UICollectionViewCell *candidate in visible) {
                    CGRect rect = CLDAmbientVisibleRect(candidate, root.window);
                    if (CGRectIsEmpty(rect) || center.x < CGRectGetMinX(rect) || center.x >= CGRectGetMaxX(rect)) continue;
                    if (CGRectGetHeight(rect) <= bestHeight) continue;
                    centered = candidate;
                    bestHeight = CGRectGetHeight(rect);
                }
                if (visible.count) return bestHeight > 0 ? centered : nil;
            }
        }
    }

    UIView *cell = CLDSafeKV(album, @"currentDisplayedCell");
    if (![cell isKindOfClass:UIView.class] || ![cell isDescendantOfView:root] || cell.window != root.window) return nil;
    CGRect visible = CLDAmbientVisibleRect(cell, root.window);
    CGRect viewport = CLDAmbientVisibleRect(root, root.window);
    CGFloat centerX = CGRectGetMidX(viewport);
    return !CGRectIsEmpty(visible) && centerX >= CGRectGetMinX(visible) && centerX < CGRectGetMaxX(visible) ? cell : nil;
}

static NSIndexPath *CLDAmbientAlbumIndex(UIView *cell, UIView *root) {
    if (![cell isKindOfClass:UICollectionViewCell.class]) return nil;
    for (UIView *parent = cell.superview; parent; parent = parent.superview) {
        if ([parent isKindOfClass:UICollectionView.class]) {
            return [(UICollectionView *)parent indexPathForCell:(UICollectionViewCell *)cell];
        }
        if (parent == root) break;
    }
    return nil;
}

static UIImageView *CLDAmbientAlbumImage(UIView *cell, UIWindow *window) {
    id reported = CLDSafeKV(cell, @"imageView");
    if ([reported isKindOfClass:UIImageView.class]) {
        UIImageView *imageView = reported;
        if (imageView.image && imageView.window == window && [imageView isDescendantOfView:cell] &&
            !CGRectIsEmpty(CLDAmbientVisibleRect(imageView, window))) return imageView;
    }

    CGRect viewport = CLDAmbientVisibleRect(cell, window);
    if (CGRectIsEmpty(viewport)) return nil;
    CGPoint center = CGPointMake(CGRectGetMidX(viewport), CGRectGetMidY(viewport));
    CGFloat bestArea = CGRectGetWidth(viewport) * CGRectGetHeight(viewport) * 0.18;
    UIImageView *best = nil;
    NSMutableArray<UIView *> *pending = [NSMutableArray arrayWithObject:cell];
    for (NSUInteger scanned = 0; pending.count && scanned < 96; scanned++) {
        UIView *view = pending.lastObject;
        [pending removeLastObject];
        CGRect rect = CGRectIntersection(CLDAmbientVisibleRect(view, window), viewport);
        if (CGRectIsEmpty(rect)) continue;
        if ([view isKindOfClass:UIImageView.class]) {
            UIImageView *candidate = (UIImageView *)view;
            CGFloat area = CGRectGetWidth(rect) * CGRectGetHeight(rect);
            if (candidate.image && area > bestArea && CGRectContainsPoint(rect, center)) {
                best = candidate;
                bestArea = area;
            }
        }
        [pending addObjectsFromArray:view.subviews];
    }
    return best;
}

// Copy a single visible source on the main queue. Decode only a thumbnail
// on a serial queue, independently of the optional ambient glow effect.
void CLDReadMediaAccent(UIImage *poster, void (^reply)(UIColor *)) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("nosociety.media-accent", DISPATCH_QUEUE_SERIAL); });
    UIImage *photo = poster;
    id frame = nil;
    if (!photo) {
        UIViewController *album = CLDAmbientVisibleAlbum();
        UIView *cell = album ? CLDAmbientAlbumCell(album) : nil;
        if (cell && CLDAmbientResting(cell))
            photo = CLDAmbientAlbumImage(cell, cell.window).image;
        if (!photo) {
            for (id engine in CLDAmbientEnginesSnapshot()) {
                if (CLDAmbientNumber(engine, @"playbackState") != 1) continue;
                UIView *view = CLDSafeKV(engine, @"playerView");
                if (![view isKindOfClass:UIView.class] || !view.window.isKeyWindow || !CLDAmbientResting(view)) continue;
                CGRect area = CLDAmbientVisibleRect(view, view.window);
                if (!CGRectContainsPoint(area, CGPointMake(CGRectGetMidX(view.window.bounds), CGRectGetMidY(view.window.bounds)))) continue;
                frame = CFBridgingRelease(CLDAmbientCopyFrame(engine));
                if (frame) break;
            }
        }
    }
    if (!photo && !frame) { reply(nil); return; }
    dispatch_async(queue, ^{
        @autoreleasepool {
            UIColor *color = nil;
            CGImageRef sample = NULL;
            @try {
                sample = frame ? CLDAmbientCopySample((__bridge CVPixelBufferRef)frame) : CGImageRetain(photo.CGImage);
                if (sample) color = CLDAmbientSampleColor(sample);
            } @catch (__unused NSException *exception) {}
            if (sample) CGImageRelease(sample);
            dispatch_async(dispatch_get_main_queue(), ^{ reply(color); });
        }
    });
}

static BOOL CLDAmbientPresentAlbum(UIViewController *album, UIView *cell, NSIndexPath *index, BOOL sameSlide,
                                    CLDAmbientStyle style) {
    UIView *root = album.viewIfLoaded;
    UIView *host = CLDAmbientHost(root);
    if (!host || !cell) return NO;
    UIImageView *imageView = CLDAmbientAlbumImage(cell, root.window);
    if (!imageView) return NO;
    if (!CLDAmbientResting(imageView)) return NO;
    UIImage *photo = imageView.image;
    if (CGRectIsEmpty((CGRect){CGPointZero, photo.size})) return NO;
    CGRect rect = imageView.contentMode == UIViewContentModeScaleAspectFit ?
        CLDAmbientImageRect(imageView.bounds, photo.size) : imageView.bounds;
    rect = CGRectIntersection(rect, imageView.bounds);
    CGRect band = CGRectIntersection([imageView convertRect:rect toView:host], host.bounds);
    CGRect visible = CLDAmbientVisibleRect(imageView, root.window);
    band = CGRectIntersection(band, [root.window convertRect:visible toView:host]);
    if (CGRectIsEmpty(band)) return NO;
    NSArray<UIColor *> *colors = gHost == host && gGlow.photo == photo && gGlow.palette == style.palette ? gGlow.colors : nil;
    if (!colors) {
        UIImage *sample = style.palette == CLDAmbientJade ? nil : CLDAmbientThumbnail(photo);
        colors = CLDAmbientColors(sample.CGImage, style.palette);
    }
    if (!colors) return NO;
    CLDAmbientPresent(imageView, root, host, band, colors, style, sameSlide && gGlow.photo == photo);
    gGlow.engine = nil;
    gGlow.slideCell = cell;
    gGlow.slideIndex = index;
    gGlow.photo = photo;
    gGlow.mediaID = nil;
    gGlow.videoSample = NO;
    return YES;
}

static NSString *CLDAmbientMediaID(id engine) {
    id value = CLDSafeKV(engine, @"playSourceId");
    if ([value isKindOfClass:NSNumber.class]) return [value stringValue];
    return [value isKindOfClass:NSString.class] ? value : nil;
}

static BOOL CLDAmbientTick(void) {
    if (CLDAmbientInterval() <= 0) { CLDAmbientClear(); return YES; }
    CLDAmbientStyle style = CLDAmbientCurrentStyle();
    UIViewController *album = CLDAmbientVisibleAlbum();
    UIView *albumRoot = album.viewIfLoaded;
    UIView *albumHost = CLDAmbientHost(albumRoot);
    UIView *albumCell = album ? CLDAmbientAlbumCell(album) : nil;
    if (album && (!albumCell || [CLDSafeKV(album, @"isInFullPageTransition") boolValue] || !CLDAmbientResting(albumCell))) {
        CLDAmbientHold(albumRoot);
        return NO;
    }
    NSIndexPath *albumIndex = CLDAmbientAlbumIndex(albumCell, albumRoot);
    BOOL sameSlide = album && gGlow.sourceView == albumRoot &&
        (albumIndex && gGlow.slideIndex ? [albumIndex isEqual:gGlow.slideIndex] : gGlow.slideCell == albumCell);
    id live = CLDSafeKV(albumCell, @"livePhotoPlayerVC");
    BOOL liveVisible = [CLDSafeKV(live, @"isPlayerActive") boolValue] &&
                       [CLDSafeKV(live, @"isPlayerReadyToDisplay") boolValue] &&
                       ![CLDSafeKV(live, @"forceToHidePlayer") boolValue];
    BOOL sameLiveSlide = sameSlide && gGlow.videoSample && gGlow.palette == style.palette;
    if (album && !liveVisible) {
        if (!sameLiveSlide && CLDAmbientPresentAlbum(album, albumCell, albumIndex, sameSlide, style)) return !sameSlide;
        CLDAmbientRetainSample(albumRoot, albumHost, sameSlide);
        return NO;
    }
    UIView *liveRoot = [live isKindOfClass:UIViewController.class] ? ((UIViewController *)live).viewIfLoaded : nil;
    if (![liveRoot isDescendantOfView:albumRoot]) liveRoot = nil;
    UIView *player = nil;
    UIView *host = nil;
    id engine = nil;
    CGFloat bestDistance = CGFLOAT_MAX;
    for (id candidate in CLDAmbientEnginesSnapshot()) {
        if (CLDAmbientNumber(candidate, @"playbackState") != 1) continue;
        UIView *view = CLDSafeKV(candidate, @"playerView");
        if (![view isKindOfClass:UIView.class] || !view.window.isKeyWindow || CGRectIsEmpty(view.bounds)) continue;
        if (albumCell && ![view isDescendantOfView:albumCell] &&
            (!liveRoot || ![view isDescendantOfView:liveRoot])) continue;
        UIView *container = albumHost ?: CLDAmbientHost(view.superview) ?: CLDAmbientHost(view);
        if (!CLDAmbientSurfaceVisible(view, container) || !CLDAmbientResting(view)) continue;
        CGRect onscreen = CLDAmbientVisibleRect(view, view.window);
        CGFloat distance = fabs(CGRectGetMidY(onscreen) - CGRectGetMidY(view.window.bounds)) +
                           fabs(CGRectGetMidX(onscreen) - CGRectGetMidX(view.window.bounds));
        if (!CLDAmbientPreferPlayer(distance, bestDistance, candidate == gGlow.engine, engine && engine == gGlow.engine)) continue;
        bestDistance = distance;
        engine = candidate;
        player = view;
        host = container;
    }
    if (!engine) {
        if (!album) {
            UIView *lastPlayer = gGlow.sourceView;
            NSString *currentID = CLDAmbientMediaID(gGlow.engine);
            BOOL mediaChanged = currentID.length && gGlow.mediaID.length && ![currentID isEqualToString:gGlow.mediaID];
            CLDAmbientRetainSample(lastPlayer, gHost, !mediaChanged);
        } else {
            if (!sameLiveSlide && CLDAmbientPresentAlbum(album, albumCell, albumIndex, sameSlide, style)) return !sameSlide;
            CLDAmbientRetainSample(albumRoot, albumHost, sameSlide);
        }
        return NO;
    }

    UIView *surface = albumRoot ?: player;
    NSString *mediaID = CLDAmbientMediaID(engine);
    BOOL samePlayer = gGlow.sourceView == surface && gGlow.engine == engine && (!album || sameSlide);
    BOOL sameStream = samePlayer && (!mediaID.length || !gGlow.mediaID.length || [mediaID isEqualToString:gGlow.mediaID]);
    if (!mediaID.length && samePlayer) mediaID = gGlow.mediaID;
    BOOL fillsPlayer = CLDAmbientNumber(engine, @"scaleMode") >= 2;
    CGSize size = CLDAmbientVideoSize(engine, NULL);
    BOOL needsFrame = style.palette != CLDAmbientJade || (!fillsPlayer && CGSizeEqualToSize(size, CGSizeZero));
    __attribute__((objc_precise_lifetime)) id frameOwner = needsFrame ? CFBridgingRelease(CLDAmbientCopyFrame(engine)) : nil;
    CVPixelBufferRef frame = (__bridge CVPixelBufferRef)frameOwner;
    if (frame && CGSizeEqualToSize(size, CGSizeZero)) size = CLDAmbientVideoSize(engine, frame);
    CGRect rect = fillsPlayer || CGSizeEqualToSize(size, CGSizeZero) ? player.bounds : CLDAmbientImageRect(player.bounds, size);
    CGRect visible = CLDAmbientVisibleRect(player, player.window);
    CGRect band = CGRectIntersection([player convertRect:rect toView:host], [player.window convertRect:visible toView:host]);
    band = CGRectIntersection(band, host.bounds);
    BOOL hasBand = !CGRectIsEmpty(band);
    CGImageRef sample = hasBand && frame && style.palette != CLDAmbientJade ? CLDAmbientCopySample(frame) : NULL;
    NSArray<UIColor *> *colors = hasBand ? CLDAmbientColors(sample, style.palette) : nil;
    if (sample) CGImageRelease(sample);
    BOOL videoSample = colors != nil;
    if (!videoSample) {
        if (album && !sameLiveSlide && CLDAmbientPresentAlbum(album, albumCell, albumIndex, sameSlide, style)) return !sameSlide;
        BOOL kept = CLDAmbientRetainSample(surface, host, sameStream || sameSlide);
        if (!hasBand || (kept && gGlow.palette == style.palette)) return NO;
        UIColor *fallback = CLDTheme.shared.accentBright;
        colors = @[fallback, fallback, fallback, fallback];
    }
    BOOL hadVideoSample = gGlow.videoSample;
    BOOL sameSelectedColors = hadVideoSample && (sameStream || sameSlide);
    CLDAmbientPresent(player, surface, host, band, colors, style, sameSelectedColors);
    gGlow.engine = engine;
    gGlow.slideCell = albumCell;
    gGlow.slideIndex = albumIndex;
    gGlow.photo = nil;
    gGlow.mediaID = mediaID.length ? mediaID : nil;
    gGlow.videoSample = videoSample;
    return videoSample && !sameSelectedColors;
}

static BOOL CLDAmbientTickSafely(void) {
    @try { return CLDAmbientTick(); }
    @catch (__unused NSException *exception) { CLDAmbientHold(nil); return NO; }
}

static void CLDAmbientScheduleWake(unsigned attempt) {
    NSTimeInterval delay = CLDAmbientWakeDelay(attempt);
    if (!delay || gAmbientWakeTimer || CLDAmbientInterval() <= 0) return;
    gAmbientWakeTimer = [NSTimer timerWithTimeInterval:delay repeats:NO block:^(NSTimer *timer) {
        if (gAmbientWakeTimer != timer) return;
        gAmbientWakeTimer = nil;
        if (!CLDAmbientTickSafely()) CLDAmbientScheduleWake(attempt + 1);
    }];
    [NSRunLoop.mainRunLoop addTimer:gAmbientWakeTimer forMode:NSRunLoopCommonModes];
}

void CLDAmbientRequestSample(void) {
    if (NSThread.isMainThread) CLDAmbientScheduleWake(0);
    else dispatch_async(dispatch_get_main_queue(), ^{ CLDAmbientScheduleWake(0); });
}

static void CLDAmbientStop(void) {
    [gAmbientTimer invalidate];
    gAmbientTimer = nil;
    [gAmbientWakeTimer invalidate];
    gAmbientWakeTimer = nil;
    CLDAmbientClear();
}

static void CLDAmbientSchedule(void) {
    NSTimeInterval interval = CLDAmbientInterval();
    if (interval <= 0) { CLDAmbientStop(); return; }
    CLDAmbientRequestSample();
    if (gAmbientTimer && gAmbientTimer.timeInterval == interval) return;
    [gAmbientTimer invalidate];
    gAmbientTimer = [NSTimer timerWithTimeInterval:interval repeats:YES block:^(__unused NSTimer *timer) {
        CLDAmbientTickSafely();
    }];
    gAmbientTimer.tolerance = 0.08;
    [NSRunLoop.mainRunLoop addTimer:gAmbientTimer forMode:NSRunLoopCommonModes];
}

id CLDPlayingEngine(void) {
    id fallback = nil;
    for (id engine in CLDAmbientEnginesSnapshot()) {
        if (CLDAmbientNumber(engine, @"playbackState") != 1) continue;
        if (!fallback) fallback = engine;
        if (!NSThread.isMainThread) continue;
        UIView *player = CLDSafeKV(engine, @"playerView");
        if ([player isKindOfClass:UIView.class] && player.window.isKeyWindow) return engine;
    }
    return fallback;
}

%group CLDAmbientVideo
%hook TTVideoEngine
- (void)play {
    %orig;
    os_unfair_lock_lock(&gEnginesLock);
    if (!gEngines) gEngines = [NSHashTable hashTableWithOptions:NSPointerFunctionsWeakMemory |
                                                              NSPointerFunctionsObjectPointerPersonality];
    [gEngines addObject:self];
    os_unfair_lock_unlock(&gEnginesLock);
    CLDAmbientRequestSample();
}
%end
%end

static void CLDAmbientTrackAlbum(UIViewController *album) {
    if (!NSThread.isMainThread) return;
    if (!gAlbums) gAlbums = [NSHashTable weakObjectsHashTable];
    [gAlbums addObject:album];
    CLDAmbientRequestSample();
}

%group CLDAmbientAlbumDisplay
%hook AWEPlayPhotoAlbumViewController
- (void)containerDidFullyDisplayWithReason:(NSInteger)reason {
    %orig;
    CLDAmbientTrackAlbum((UIViewController *)self);
}
%end
%end

%group CLDAmbientAlbumLifecycle
%hook AWEPlayPhotoAlbumViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    CLDAmbientTrackAlbum((UIViewController *)self);
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    if (objc_getClass("TTVideoEngine")) %init(CLDAmbientVideo);
    Class album = objc_getClass("AWEPlayPhotoAlbumViewController");
    if ([album isSubclassOfClass:UIViewController.class]) {
        %init(CLDAmbientAlbumLifecycle);
        if (class_getInstanceMethod(album, @selector(containerDidFullyDisplayWithReason:))) %init(CLDAmbientAlbumDisplay);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIApplicationProtectedDataDidBecomeAvailable]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                             usingBlock:^(__unused NSNotification *note) {
                UIApplication *app = UIApplication.sharedApplication;
                if (app.applicationState != UIApplicationStateActive || !app.protectedDataAvailable) return;
                gAmbientSuspended = NO;
                CLDAmbientSchedule();
            }];
        }
        for (NSNotificationName name in @[CLDSettingsDidChangeNotification, NSProcessInfoPowerStateDidChangeNotification]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                CLDAmbientSchedule();
            }];
        }
        for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                          UIApplicationProtectedDataWillBecomeUnavailable]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                gAmbientSuspended = YES;
                CLDAmbientStop();
            }];
        }
        CLDAmbientSchedule();
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
