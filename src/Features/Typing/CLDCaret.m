// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDTheme.h"

BOOL CLDModDisabled(void);
BOOL CLDTypingCanDecorate(UIView *input);

@interface CLDCaret : NSObject
@property (nonatomic, weak) UIView *native;
@property (nonatomic, strong) CALayer *decoration;
@property (nonatomic, strong) CALayer *mask;
@end
@implementation CLDCaret @end

static __weak UIView *CLDEditingInput;
static CLDCaret *CLDActiveCaret;
static CADisplayLink *CLDCaretLink;

static UIView *CLDNativeCaret(UIView *input) {
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:input];
    NSUInteger next = 0;
    while (next < views.count && next < 240) {
        UIView *view = views[next++];
        NSString *name = NSStringFromClass(view.class);
        if ([name isEqualToString:@"UITextSelectionView"]) {
            Ivar caret = class_getInstanceVariable(view.class, "m_caretView");
            const char *type = caret ? ivar_getTypeEncoding(caret) : NULL;
            id candidate = type && type[0] == '@' ? object_getIvar(view, caret) : nil;
            if ([candidate isKindOfClass:UIView.class] && [candidate isDescendantOfView:input]) return candidate;
        }
        if ([name hasSuffix:@"CursorView"] && [name hasPrefix:@"UI"] && ![name containsString:@"Floating"]) return view;
        [views addObjectsFromArray:view.subviews];
    }
    return nil;
}

static void CLDCaretRestore(CLDCaret *caret) {
    if (!caret.decoration.superlayer && caret.native.layer.mask != caret.mask) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (caret.native.layer.mask == caret.mask) caret.native.layer.mask = nil;
    [caret.decoration removeFromSuperlayer];
    [caret.decoration removeAllAnimations];
    [CATransaction commit];
}

static void CLDCaretStop(void) {
    [CLDCaretLink invalidate];
    CLDCaretLink = nil;
    if (CLDActiveCaret) CLDCaretRestore(CLDActiveCaret);
    CLDActiveCaret = nil;
}

static BOOL CLDCaretEnabled(void) {
    id enabled = [CLDSettings.shared objectForKey:@"typing.caret"];
    return enabled == nil || ([enabled isKindOfClass:NSNumber.class] && [enabled boolValue]);
}

@interface CLDCaretObserver : NSObject
@end

@implementation CLDCaretObserver

+ (void)tick:(__unused CADisplayLink *)link {
    UIView *input = CLDEditingInput;
    CLDCaret *caret = CLDActiveCaret;
    UIView *native = caret.native;
    UIView *host = native.superview;
    if (!input || !input.window || !input.isFirstResponder || !native || !host || ![native isDescendantOfView:input] ||
        !CLDCaretEnabled() || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) {
        CLDCaretStop();
        return;
    }
    UITextRange *selection = [(id<UITextInput>)input selectedTextRange];
    CGRect rect = native.frame;
    CALayer *visibleLayer = native.layer.presentationLayer ?: native.layer;
    if (!CLDTypingCanDecorate(input) || !selection.isEmpty || native.hidden || visibleLayer.opacity < 0.02 ||
        CGRectIsNull(rect) || CGRectIsInfinite(rect) || CGRectGetHeight(rect) < 4 ||
        (native.layer.mask && native.layer.mask != caret.mask)) {
        CLDCaretRestore(caret);
        return;
    }
    NSInteger style = [CLDSettings.shared integerForKey:@"typing.caretStyle"];
    BOOL underline = style == 2;
    CGFloat height = CGRectGetHeight(rect);
    CGFloat width = underline ? MIN(13, height * 0.66) : MAX(3, MIN(5, height * 0.20));
    CGFloat top = underline ? CGRectGetMaxY(rect) - 2.5 : CGRectGetMinY(rect);
    CGRect target = CGRectMake(CGRectGetMidX(rect) - width * 0.5, top, width, underline ? 2.5 : height);
    CALayer *bar = caret.decoration;
    BOOL attached = bar.superlayer == host.layer;
    CGPoint old = (bar.presentationLayer ?: bar).position;
    CGPoint next = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    UIColor *tint = underline ? CLDTheme.shared.accentBright : (native.tintColor ?: input.tintColor);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (!attached) {
        [bar removeFromSuperlayer];
        [host.layer insertSublayer:bar above:native.layer];
    }
    if (!CGRectEqualToRect(bar.frame, target)) {
        bar.frame = target;
        bar.cornerRadius = MIN(CGRectGetWidth(target), CGRectGetHeight(target)) * 0.5;
        if (style == 0 && attached && fabs(old.y - next.y) < 2 && fabs(old.x - next.x) > 0.5) {
            CABasicAnimation *slide = [CABasicAnimation animationWithKeyPath:@"position"];
            slide.fromValue = [NSValue valueWithCGPoint:old];
            slide.toValue = [NSValue valueWithCGPoint:next];
            slide.duration = 0.15;
            slide.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            [bar addAnimation:slide forKey:@"cld.caret.position"];
        } else {
            [bar removeAnimationForKey:@"cld.caret.position"];
        }
    }
    bar.backgroundColor = (tint ?: UIColor.systemGreenColor).CGColor;
    bar.opacity = visibleLayer.opacity;
    if (native.layer.mask != caret.mask) native.layer.mask = caret.mask;
    [CATransaction commit];
}

+ (void)start {
    UIView *input = CLDEditingInput;
    if (!CLDCaretEnabled() || !CLDTypingCanDecorate(input)) { CLDCaretStop(); return; }
    if (CLDActiveCaret.native && [CLDActiveCaret.native isDescendantOfView:input]) return;
    CLDCaretStop();
    UIView *native = CLDNativeCaret(input);
    if (!native) return;
    CLDCaret *caret = [CLDCaret new];
    caret.native = native;
    caret.decoration = [CALayer layer];
    caret.decoration.contentsScale = native.contentScaleFactor;
    caret.decoration.allowsEdgeAntialiasing = YES;
    caret.mask = [CALayer layer];
    CLDActiveCaret = caret;
    CLDCaretLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    CLDCaretLink.preferredFramesPerSecond = 30;
    [CLDCaretLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    [self tick:CLDCaretLink];
}

+ (void)began:(NSNotification *)note {
    if (![NSThread isMainThread]) return;
    UIView *input = note.object;
    if (![input isKindOfClass:UITextField.class] && ![input isKindOfClass:UITextView.class]) return;
    CLDEditingInput = input;
    [self start];
    if (CLDActiveCaret || !CLDCaretEnabled() || !CLDTypingCanDecorate(input)) return;
    __weak UIView *weakInput = input;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *expected = weakInput;
        if (expected && CLDEditingInput == expected) [self start];
    });
}

+ (void)changed:(NSNotification *)note {
    if (![NSThread isMainThread]) return;
    UIView *input = note.object;
    if (input != CLDEditingInput) [self began:note];
    else if (!CLDActiveCaret) [self start];
}

+ (void)ended:(NSNotification *)note {
    if (![NSThread isMainThread] || note.object != CLDEditingInput) return;
    CLDEditingInput = nil;
    CLDCaretStop();
}

+ (void)load {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (CLDModDisabled()) return;
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSNotificationName name in @[UITextFieldTextDidBeginEditingNotification, UITextViewTextDidBeginEditingNotification])
            [center addObserver:self selector:@selector(began:) name:name object:nil];
        for (NSNotificationName name in @[UITextFieldTextDidChangeNotification, UITextViewTextDidChangeNotification])
            [center addObserver:self selector:@selector(changed:) name:name object:nil];
        for (NSNotificationName name in @[UITextFieldTextDidEndEditingNotification, UITextViewTextDidEndEditingNotification])
            [center addObserver:self selector:@selector(ended:) name:name object:nil];
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) { CLDCaretStop(); }];
        for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                          UIAccessibilityVoiceOverStatusDidChangeNotification, CLDSettingsDidChangeNotification]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                CLDCaretStop();
                [self start];
            }];
        }
    });
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
