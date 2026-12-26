// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import <string.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"

static const NSInteger kFillAspectFit = 1;
static const NSInteger kFillAspectFill = 2;
static const void *kFillBandState = &kFillBandState;
static const void *kFillBandOwner = &kFillBandOwner;
static NSHashTable *gFillElements;
static void CLDFillRestoreBand(id token, UIView *band);

@interface CLDFillBands : NSObject
@property (nonatomic, strong) NSObject *token;
@property (nonatomic, weak) UIView *top;
@property (nonatomic, weak) UIView *bottom;
@end

@implementation CLDFillBands
- (instancetype)init {
    if ((self = [super init])) _token = [NSObject new];
    return self;
}

- (void)dealloc {
    NSObject *token = _token;
    UIView *top = _top, *bottom = _bottom;
    if (!top && !bottom) return;
    void (^restore)(void) = ^{
        CLDFillRestoreBand(token, top);
        CLDFillRestoreBand(token, bottom);
    };
    if (NSThread.isMainThread) restore();
    else dispatch_async(dispatch_get_main_queue(), restore);
}
@end

static UIView *CLDFillViewport(id element) {
    if ([element isKindOfClass:UIView.class]) return element;
    for (NSString *key in @[@"view", @"containerView", @"playerContainerView", @"contentView"]) {
        UIView *view = CLDSafeKV(element, key);
        if ([view isKindOfClass:UIView.class]) return view;
    }
    return nil;
}

static CGSize CLDFillVideoSize(id element) {
    @try {
        id boxed = [element valueForKey:@"videoSize"];
        if ([boxed isKindOfClass:NSValue.class] && strcmp([boxed objCType], @encode(CGSize)) == 0) {
            return [boxed CGSizeValue];
        }
    } @catch (__unused NSException *exception) {}
    return CGSizeZero;
}

static BOOL CLDFillCropAllowed(CGSize source, CGSize viewport, NSInteger mode) {
    if (!isfinite(source.width) || !isfinite(source.height) ||
        !isfinite(viewport.width) || !isfinite(viewport.height) ||
        source.width <= 1 || source.height <= source.width ||
        viewport.width <= 1 || viewport.height <= viewport.width) return NO;
    CGFloat sourceAspect = source.height / source.width;
    CGFloat viewportAspect = viewport.height / viewport.width;
    CGFloat crop = 1 - MIN(sourceAspect / viewportAspect, viewportAspect / sourceAspect);
    CGFloat ceiling = mode == 1 ? 0.06 : mode == 2 ? 0.30 : 0.14;
    return crop <= ceiling;
}

static void CLDFillRestoreBand(id token, UIView *band) {
    if (!band || objc_getAssociatedObject(band, kFillBandOwner) != token) return;
    if (band.hidden) band.hidden = NO;
    objc_setAssociatedObject(band, kFillBandOwner, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDFillRestoreContents(CLDFillBands *state) {
    CLDFillRestoreBand(state.token, state.top);
    CLDFillRestoreBand(state.token, state.bottom);
    state.top = nil;
    state.bottom = nil;
}

static void CLDFillRestore(id element) {
    CLDFillBands *state = objc_getAssociatedObject(element, kFillBandState);
    if (!state) return;
    CLDFillRestoreContents(state);
    objc_setAssociatedObject(element, kFillBandState, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static UIView *CLDFillHideBand(CLDFillBands *state, id value) {
    if (![value isKindOfClass:UIView.class]) return nil;
    UIView *band = value;
    id owner = objc_getAssociatedObject(band, kFillBandOwner);
    if (owner == state.token) {
        band.hidden = YES;
        return band;
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (owner || band.hidden) return nil;
    objc_setAssociatedObject(band, kFillBandOwner, state.token, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    band.hidden = YES;
    return band;
}

static void CLDFillApplyBands(id element) {
    CLDFillBands *state = objc_getAssociatedObject(element, kFillBandState);
    if (!state) {
        state = [CLDFillBands new];
        objc_setAssociatedObject(element, kFillBandState, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIView *top = CLDSafeKV(element, @"topImageGaussianBlurView");
    UIView *bottom = CLDSafeKV(element, @"bottomImageGaussianBlurView");
    if (state.top != top) CLDFillRestoreBand(state.token, state.top);
    if (state.bottom != bottom) CLDFillRestoreBand(state.token, state.bottom);
    state.top = CLDFillHideBand(state, top);
    state.bottom = CLDFillHideBand(state, bottom);
}

static BOOL CLDFillWantsCrop(id element) {
    if (![CLDSettings.shared boolForKey:@"feature.fillVideo"]) return NO;
    UIView *view = CLDFillViewport(element);
    if (!view) return NO;
    return CLDFillCropAllowed(CLDFillVideoSize(element), view.bounds.size,
                              [CLDSettings.shared integerForKey:@"video.fillMode"]);
}

static NSInteger CLDFillEffectiveMode(id element, NSInteger nativeMode) {
    if (!NSThread.isMainThread) return nativeMode;
    [gFillElements addObject:element];
    if (nativeMode == kFillAspectFit && CLDFillWantsCrop(element)) {
        CLDFillApplyBands(element);
        return kFillAspectFill;
    }
    CLDFillRestore(element);
    return nativeMode;
}

static char CLDFillReturnType(Class owner, SEL selector) {
    Method method = owner ? class_getInstanceMethod(owner, selector) : NULL;
    if (!method || method_getNumberOfArguments(method) != 2) return 0;
    char type[16] = {0};
    method_getReturnType(method, type, sizeof type);
    return type[0];
}

%group FillNativeInteger
%hook TTKFeedInteractionPlayerContainerElement
- (NSInteger)p_effectivePlayerScalingMode {
    NSInteger native = %orig;
    return CLDFillEffectiveMode(self, native);
}
%end
%end

%group FillNativeInt
%hook TTKFeedInteractionPlayerContainerElement
- (int)p_effectivePlayerScalingMode {
    int native = %orig;
    return (int)CLDFillEffectiveMode(self, native);
}
%end
%end

%group FillBandLayout
%hook TTKFeedInteractionPlayerContainerElement
- (void)p_updateCoverImageFrameForDynamicLayout {
    CLDFillBands *previous = NSThread.isMainThread ? objc_getAssociatedObject(self, kFillBandState) : nil;
    if (previous) CLDFillRestoreContents(previous);
    %orig;
    if (previous && previous == objc_getAssociatedObject(self, kFillBandState)) {
        if (CLDFillWantsCrop(self)) CLDFillApplyBands(self);
        else CLDFillRestore(self);
    }
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class owner = objc_getClass("TTKFeedInteractionPlayerContainerElement");
    char modeType = CLDFillReturnType(owner, NSSelectorFromString(@"p_effectivePlayerScalingMode"));
    if (modeType != @encode(NSInteger)[0] && modeType != @encode(int)[0]) return;
    gFillElements = [NSHashTable weakObjectsHashTable];
    if (modeType == @encode(NSInteger)[0]) %init(FillNativeInteger);
    if (modeType == @encode(int)[0]) %init(FillNativeInt);
    if (CLDFillReturnType(owner, NSSelectorFromString(@"p_updateCoverImageFrameForDynamicLayout")) == 'v') %init(FillBandLayout);

    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                               usingBlock:^(__unused NSNotification *note) {
        for (id element in gFillElements.allObjects) {
            BOOL crop = CLDFillWantsCrop(element);
            if (!crop) CLDFillRestore(element);
            [CLDFillViewport(element) setNeedsLayout];
        }
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
