// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
UIFont *CLDFontAdjusted(UIFont *f);
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSettings.h"

static const void *kPrevTextKey = &kPrevTextKey;
static const void *kPrevAttrKey = &kPrevAttrKey;
static const void *kAnimsKey = &kAnimsKey;
static const void *kSavedMaskKey = &kSavedMaskKey;
static NSHashTable<UIView *> *CLDTypingInputs;
BOOL CLDModDisabled(void);

static BOOL CLDShortTypingRange(NSString *text, NSRange range) {
    if (range.length > 48 || !NSEqualRanges(range, [text rangeOfComposedCharacterSequencesForRange:range])) return NO;
    __block NSUInteger count = 0;
    [text enumerateSubstringsInRange:range options:NSStringEnumerationByComposedCharacterSequences | NSStringEnumerationSubstringNotRequired
                         usingBlock:^(__unused NSString *part, __unused NSRange substringRange, __unused NSRange enclosingRange, BOOL *stop) {
        *stop = ++count > 3;
    }];
    return count <= 3;
}

static NSUInteger CLDTypingCaretOffset(id<UITextInput> input) {
    UITextRange *selection = input.selectedTextRange;
    if (!selection.isEmpty) return NSNotFound;
    NSInteger offset = [input offsetFromPosition:input.beginningOfDocument toPosition:selection.start];
    return offset >= 0 ? (NSUInteger)offset : NSNotFound;
}

static NSRange CLDTypingChangedRange(NSString *longer, NSString *shorter, NSUInteger preferred) {
    NSUInteger length = longer.length - shorter.length;
    if (preferred <= shorter.length && [longer hasPrefix:[shorter substringToIndex:preferred]] &&
        [[longer substringFromIndex:preferred + length] isEqualToString:[shorter substringFromIndex:preferred]]) {
        return NSMakeRange(preferred, length);
    }
    NSUInteger prefix = 0;
    while (prefix < shorter.length && [longer characterAtIndex:prefix] == [shorter characterAtIndex:prefix]) prefix++;
    if (![[longer substringFromIndex:prefix + length] isEqualToString:[shorter substringFromIndex:prefix]])
        return NSMakeRange(NSNotFound, 0);
    return NSMakeRange(prefix, length);
}

@interface CLDTypeAnim : NSObject
@property (nonatomic, weak) UIView *canvas;
@property (nonatomic) CGRect hole;
@property (nonatomic, strong) UIView *ghost;
@property (nonatomic, weak) CALayer *effectLayer;
@end
@implementation CLDTypeAnim @end

@interface CLDTypingAnim : NSObject
@end

@implementation CLDTypingAnim

+ (NSInteger)style {
    NSInteger style = [CLDSettings.shared integerForKey:@"typing.style"];
    return style >= 0 && style <= 7 ? style : 0;
}
+ (NSInteger)deleteMode {
    id v = [CLDSettings.shared objectForKey:@"typing.delete"];
    NSInteger mode = [v isKindOfClass:NSNumber.class] ? [v integerValue] : 1;
    return mode >= 0 && mode <= 2 ? mode : 1;
}
+ (double)speed {
    id value = [CLDSettings.shared objectForKey:@"typing.speed"];
    double speed = [value isKindOfClass:NSNumber.class] ? [value doubleValue] : 1.0;
    return isfinite(speed) ? MIN(2.0, MAX(0.5, speed)) : 1.0;
}

+ (UIView *)canvasOf:(UIView *)space {
    for (NSString *want in @[@"TextLayoutCanvasView", @"TextContainerView", @"TextFieldCanvasView"]) {
        NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:space];
        for (int d = 0; d < 5 && level.count; d++) {
            NSMutableArray *next = [NSMutableArray array];
            for (UIView *v in level) {
                if ([NSStringFromClass(v.class) containsString:want]) return v;
                [next addObjectsFromArray:v.subviews];
            }
            level = next;
        }
    }
    return nil;
}

+ (NSString *)textOf:(UIView *)input {
    id t = [input isKindOfClass:UITextField.class] ? ((UITextField *)input).text : ((UITextView *)input).text;
    return [t isKindOfClass:NSString.class] ? t : @"";
}

+ (NSAttributedString *)attributedOf:(UIView *)input {
    return [input isKindOfClass:UITextField.class] ? ((UITextField *)input).attributedText : ((UITextView *)input).attributedText;
}

+ (void)updateMaskOf:(UIView *)canvas anims:(NSArray<CLDTypeAnim *> *)anims {
    CALayer *layer = canvas.layer;
    CAShapeLayer *m = objc_getAssociatedObject(canvas, kSavedMaskKey);
    NSMutableArray *holes = [NSMutableArray array];
    for (CLDTypeAnim *a in anims) if (a.canvas == canvas) [holes addObject:[NSValue valueWithCGRect:a.hole]];
    if (!holes.count) {
        if (m) {
            if (layer.mask == m) layer.mask = nil;
            objc_setAssociatedObject(canvas, kSavedMaskKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    if (layer.mask && layer.mask != m) return;
    if (!m) {
        m = [CAShapeLayer layer];
        m.fillRule = kCAFillRuleEvenOdd;
        m.fillColor = UIColor.blackColor.CGColor;
        objc_setAssociatedObject(canvas, kSavedMaskKey, m, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGRect b = layer.bounds;
    m.frame = b;
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:CGRectInset(CGRectMake(0, 0, b.size.width, b.size.height), -4000, -4000)];
    for (NSValue *h in holes) {
        CGRect r = h.CGRectValue;
        [p appendPath:[UIBezierPath bezierPathWithRect:CGRectOffset(r, -b.origin.x, -b.origin.y)]];
    }
    m.path = p.CGPath;
    if (layer.mask != m) layer.mask = m;
    [CATransaction commit];
}

+ (void)finish:(CLDTypeAnim *)a of:(UIView *)input {
    NSMutableArray *anims = objc_getAssociatedObject(input, kAnimsKey);
    [a.ghost removeFromSuperview];
    [a.effectLayer removeFromSuperlayer];
    [anims removeObject:a];
    if (a.canvas) [self updateMaskOf:a.canvas anims:anims];
}

+ (NSMutableArray<CLDTypeAnim *> *)animsOf:(UIView *)input {
    NSMutableArray *anims = objc_getAssociatedObject(input, kAnimsKey);
    if (!anims) {
        anims = [NSMutableArray array];
        objc_setAssociatedObject(input, kAnimsKey, anims, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return anims;
}

+ (void)cancelAllOf:(UIView *)input {
    NSMutableArray *anims = [objc_getAssociatedObject(input, kAnimsKey) copy];
    for (CLDTypeAnim *a in anims) { [a.ghost.layer removeAllAnimations]; [self finish:a of:input]; }
}

BOOL CLDInVideoEditor(UIView *v) {
    for (int d = 0; v && d < 14; d++, v = v.superview) {
        NSString *n = NSStringFromClass(v.class);
        if ([n hasPrefix:@"ACC"] || [n hasPrefix:@"CKE"] || [n containsString:@"Studio"] || [n containsString:@"TextSticker"]
            || [n containsString:@"TextEditor"] || [n containsString:@"CoverText"]) return YES;
    }
    return NO;
}

BOOL CLDTypingCanDecorate(UIView *input) {
    if (![NSThread isMainThread] || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        UIAccessibilityIsReduceMotionEnabled() || UIAccessibilityIsVoiceOverRunning() ||
        [CLDSettings.shared storedBoolForKey:@"cld.reduceMotion"]) return NO;
    if (![input isKindOfClass:UITextField.class] && ![input isKindOfClass:UITextView.class]) return NO;
    if (!input.window || !input.isFirstResponder || input.hidden || CLDInVideoEditor(input)) return NO;
    id<UITextInput> textInput = (id<UITextInput>)input;
    if ([textInput respondsToSelector:@selector(isSecureTextEntry)] && textInput.isSecureTextEntry) return NO;
    NSString *contentType = [textInput respondsToSelector:@selector(textContentType)] ? textInput.textContentType : nil;
    return !textInput.markedTextRange && ![contentType isEqualToString:UITextContentTypePassword] &&
           ![contentType isEqualToString:UITextContentTypeNewPassword] && ![contentType isEqualToString:UITextContentTypeOneTimeCode];
}

+ (void)forget:(UIView *)input {
    [self cancelAllOf:input];
    objc_setAssociatedObject(input, kPrevTextKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(input, kPrevAttrKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [CLDTypingInputs removeObject:input];
}

+ (void)record:(UIView *)input text:(NSString *)text {
    objc_setAssociatedObject(input, kPrevTextKey, text, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(input, kPrevAttrKey, [self attributedOf:input], OBJC_ASSOCIATION_COPY_NONATOMIC);
    [CLDTypingInputs addObject:input];
}

+ (void)changed:(NSNotification *)n {
    UIView *input = n.object;
    if (![NSThread isMainThread] || ![input isKindOfClass:UIView.class]) return;
    NSInteger style = [self style];
    if (style == 0 || !CLDTypingCanDecorate(input)) { [self forget:input]; return; }
    NSString *now = [self textOf:input];
    if (now.length > 4096) { [self forget:input]; return; }
    NSString *was = objc_getAssociatedObject(input, kPrevTextKey);
    NSAttributedString *wasAttr = objc_getAssociatedObject(input, kPrevAttrKey);
    [self record:input text:now];
    if (!was) return;
    id<UITextInput> ti = (id<UITextInput>)input;
    NSUInteger gone = now.length < was.length ? was.length - now.length : 0;
    if (gone) {
        [self cancelAllOf:input];
        NSInteger mode = [self deleteMode];
        if ((mode == 0 && gone <= 48) || (mode == 1 && gone <= 400)) {
            [self deleted:input was:was wasAttr:wasAttr now:now style:style dust:mode == 1];
        }
        return;
    }
    NSUInteger added = now.length > was.length ? now.length - was.length : 0;
    if (added == 0 || added > 48) { [self cancelAllOf:input]; return; }
    NSUInteger caretOffset = CLDTypingCaretOffset(ti);
    NSUInteger preferred = caretOffset != NSNotFound && caretOffset >= added ? caretOffset - added : NSNotFound;
    NSRange r = CLDTypingChangedRange(now, was, preferred);
    if (r.location == NSNotFound || !CLDShortTypingRange(now, r)) { [self cancelAllOf:input]; return; }
    NSString *chars = [now substringWithRange:r];
    if (![chars stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) return;

    UITextPosition *a = [ti positionFromPosition:ti.beginningOfDocument offset:(NSInteger)r.location];
    UITextPosition *b = a ? [ti positionFromPosition:a offset:(NSInteger)r.length] : nil;
    UITextRange *tr = (a && b) ? [ti textRangeFromPosition:a toPosition:b] : nil;
    if (!tr) return;
    CGRect rect = [ti firstRectForRange:tr];
    if (CGRectIsNull(rect) || CGRectIsInfinite(rect) || rect.size.width < 1 || rect.size.height < 1) return;
    UIView *space = [ti respondsToSelector:@selector(textInputView)] ? ti.textInputView : input;
    if (![space isKindOfClass:UIView.class] || ![space isDescendantOfView:input.window]) return;
    UIView *canvas = [self canvasOf:space];
    UIView *host = space;
    if (canvas && (host == canvas || [host isDescendantOfView:canvas])) host = canvas.superview;
    if (!canvas || !host) return;
    if (canvas.layer.mask && canvas.layer.mask != objc_getAssociatedObject(canvas, kSavedMaskKey)) return;

    NSAttributedString *full = [self attributedOf:input];
    NSAttributedString *piece = r.location + r.length <= full.length ? [full attributedSubstringFromRange:r] : nil;
    UIFont *font = piece.length ? [piece attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] : nil;
    if (![font isKindOfClass:UIFont.class]) return;
    UIFont *mod = CLDFontAdjusted(font);
    if (mod && mod != font) {
        NSMutableAttributedString *m = [piece mutableCopy];
        [m addAttribute:NSFontAttributeName value:mod range:NSMakeRange(0, m.length)];
        piece = m;
        font = mod;
    }
    UILabel *ghost = [UILabel new];
    ghost.attributedText = piece;
    [ghost sizeToFit];
    CGRect caret = [ti caretRectForPosition:b];
    CGFloat baseline = CGRectIsNull(caret) || caret.size.height < 1 ? CGRectGetMidY(rect) + (font.ascender + font.descender) / 2.0
                                                                     : CGRectGetMaxY(caret) + font.descender;
    CGFloat lead = (ghost.bounds.size.height - font.lineHeight) / 2.0;
    CGRect inInput = CGRectMake(rect.origin.x, baseline - font.ascender - lead, ghost.bounds.size.width, ghost.bounds.size.height);
    ghost.frame = [space convertRect:inInput toView:host];
    ghost.userInteractionEnabled = NO;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [host addSubview:ghost];

    CLDTypeAnim *anim = [CLDTypeAnim new];
    anim.canvas = canvas;
    anim.hole = CGRectInset([space convertRect:rect toView:canvas], -0.5, 0);
    anim.ghost = ghost;
    NSMutableArray *anims = [self animsOf:input];
    for (CLDTypeAnim *previous in [anims copy]) {
        if (previous.canvas == canvas && CGRectIntersectsRect(previous.hole, anim.hole)) [self finish:previous of:input];
    }
    [anims addObject:anim];
    [self updateMaskOf:canvas anims:anims];

    double dur = (style == 2 ? 0.34 : 0.3) / [self speed];
    __weak UIView *winput = input;
    [CATransaction begin];
    [CATransaction setCompletionBlock:^{ UIView *i = winput; if (i) [CLDTypingAnim finish:anim of:i]; else [anim.ghost removeFromSuperview]; }];
    if (style == 1) {
        CABasicAnimation *rise = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
        rise.duration = dur;
        rise.fromValue = @(font.lineHeight * 0.55);
        rise.toValue = @0;
        rise.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.2 :0.9 :0.25 :1.0];
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
        fade.duration = dur;
        fade.fromValue = @0;
        fade.toValue = @1;
        fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        CAAnimationGroup *g = [CAAnimationGroup animation];
        g.animations = @[ rise, fade ];
        g.duration = dur;
        [ghost.layer addAnimation:g forKey:@"cld.type"];
    } else if (style >= 3) {
        [ghost.layer addAnimation:[self extraStyle:style font:font duration:dur appear:YES] forKey:@"cld.type"];
    } else {
        Class filterCls = NSClassFromString(@"CAFilter");
        SEL make = NSSelectorFromString(@"filterWithType:");
        id blur = [filterCls respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(filterCls, make, @"gaussianBlur") : nil;
        NSMutableArray *parts = [NSMutableArray array];
        @try {
            [blur setValue:@0 forKey:@"inputRadius"];
            [blur setValue:@"cldBlur" forKey:@"name"];
        } @catch (__unused NSException *e) { blur = nil; }
        if (blur) {
            ghost.layer.filters = @[ blur ];
            CABasicAnimation *rad = [CABasicAnimation animationWithKeyPath:@"filters.cldBlur.inputRadius"];
            rad.fromValue = @(MAX(4.0, font.pointSize * 0.33));
            rad.toValue = @0;
            rad.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            [parts addObject:rad];
        }
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
        fade.fromValue = @0.15;
        fade.toValue = @1;
        [parts addObject:fade];
        CABasicAnimation *grow = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
        grow.fromValue = @1.12;
        grow.toValue = @1;
        grow.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [parts addObject:grow];
        for (CAAnimation *part in parts) part.duration = dur;
        CAAnimationGroup *g = [CAAnimationGroup animation];
        g.animations = parts;
        g.duration = dur;
        [ghost.layer addAnimation:g forKey:@"cld.type"];
    }
    [CATransaction commit];
}

+ (void)deleted:(UIView *)input was:(NSString *)was wasAttr:(NSAttributedString *)wasAttr now:(NSString *)now style:(NSInteger)style dust:(BOOL)dust {
    id<UITextInput> ti = (id<UITextInput>)input;
    NSRange r = CLDTypingChangedRange(was, now, CLDTypingCaretOffset(ti));
    if (r.location == NSNotFound) return;
    if (dust ? !NSEqualRanges(r, [was rangeOfComposedCharacterSequencesForRange:r]) : !CLDShortTypingRange(was, r)) return;
    if (!wasAttr || r.location + r.length > wasAttr.length || ![wasAttr.string isEqualToString:was]) return;
    if (![[[was substringWithRange:r] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] length]) return;
    NSAttributedString *piece = [wasAttr attributedSubstringFromRange:r];
    UIFont *font = [piece attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL];
    if (![font isKindOfClass:UIFont.class]) return;
    UITextPosition *a = [ti positionFromPosition:ti.beginningOfDocument offset:(NSInteger)MIN(r.location, now.length)];
    if (!a) return;
    CGRect caret = [ti caretRectForPosition:a];
    if (CGRectIsNull(caret) || CGRectIsInfinite(caret) || caret.size.height < 1) return;
    UIView *space = [ti respondsToSelector:@selector(textInputView)] ? ti.textInputView : input;
    UIView *host = space;
    if (![space isKindOfClass:UIView.class] || !host || ![space isDescendantOfView:input.window]) return;
    UILabel *ghost = [UILabel new];
    ghost.attributedText = piece;
    if (dust && (piece.length > 4 || [piece.string rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location != NSNotFound)) {
        ghost.numberOfLines = 0;
        ghost.preferredMaxLayoutWidth = MAX(40.0, space.bounds.size.width - caret.origin.x - 4);
        CGSize fit = [ghost sizeThatFits:CGSizeMake(ghost.preferredMaxLayoutWidth, CGFLOAT_MAX)];
        ghost.bounds = CGRectMake(0, 0, fit.width, fit.height);
    } else [ghost sizeToFit];
    ghost.userInteractionEnabled = NO;
    CGFloat baseline = CGRectGetMaxY(caret) + font.descender, lead = (MIN(ghost.bounds.size.height, font.lineHeight * 1.3) - font.lineHeight) / 2.0;
    CGRect inInput = CGRectMake(caret.origin.x, baseline - font.ascender - lead, ghost.bounds.size.width, ghost.bounds.size.height);
    ghost.frame = inInput;
    [host addSubview:ghost];
    if (dust) {
        CALayer *CLDDustBurst(UIView *host, UIView *ghost, double speed);
        CALayer *layer = CLDDustBurst(host, ghost, [self speed]);
        [ghost removeFromSuperview];
        if (layer) {
            CLDTypeAnim *anim = [CLDTypeAnim new];
            anim.effectLayer = layer;
            [[self animsOf:input] addObject:anim];
        }
        return;
    }
    CLDTypeAnim *anim = [CLDTypeAnim new];
    anim.ghost = ghost;
    [[self animsOf:input] addObject:anim];
    __weak UIView *weakInput = input;
    void (^finish)(void) = ^{
        UIView *owner = weakInput;
        if (owner) [self finish:anim of:owner];
        else [anim.ghost removeFromSuperview];
    };
    double dur = (style == 2 ? 0.34 : 0.3) / [self speed];
    NSMutableArray *parts = [NSMutableArray array];
    CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue = @1;
    fade.toValue = @0;
    fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
    [parts addObject:fade];
    if (style >= 3) {
        CAAnimationGroup *x = [self extraStyle:style font:font duration:dur appear:NO];
        x.fillMode = kCAFillModeForwards;
        x.removedOnCompletion = NO;
        [CATransaction begin];
        [CATransaction setCompletionBlock:finish];
        [ghost.layer addAnimation:x forKey:@"cld.type"];
        [CATransaction commit];
        return;
    }
    if (style == 1) {
        CABasicAnimation *sink = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
        sink.fromValue = @0;
        sink.toValue = @(font.lineHeight * 0.55);
        sink.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.75 :0 :0.8 :0.1];
        [parts addObject:sink];
    } else {
        Class filterCls = NSClassFromString(@"CAFilter");
        SEL make = NSSelectorFromString(@"filterWithType:");
        id blur = [filterCls respondsToSelector:make] ? ((id (*)(id, SEL, id))objc_msgSend)(filterCls, make, @"gaussianBlur") : nil;
        @try {
            [blur setValue:@0 forKey:@"inputRadius"];
            [blur setValue:@"cldBlur" forKey:@"name"];
        } @catch (__unused NSException *e) { blur = nil; }
        if (blur) {
            ghost.layer.filters = @[ blur ];
            CABasicAnimation *rad = [CABasicAnimation animationWithKeyPath:@"filters.cldBlur.inputRadius"];
            rad.fromValue = @0;
            rad.toValue = @(MAX(4.0, font.pointSize * 0.33));
            rad.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
            [parts addObject:rad];
        }
        CABasicAnimation *grow = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
        grow.fromValue = @1;
        grow.toValue = @1.12;
        grow.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
        [parts addObject:grow];
    }
    CAAnimationGroup *g = [CAAnimationGroup animation];
    for (CAAnimation *part in parts) part.duration = dur;
    g.animations = parts;
    g.duration = dur;
    g.fillMode = kCAFillModeForwards;
    g.removedOnCompletion = NO;
    [CATransaction begin];
    [CATransaction setCompletionBlock:finish];
    [ghost.layer addAnimation:g forKey:@"cld.type"];
    [CATransaction commit];
}

+ (CAAnimationGroup *)extraStyle:(NSInteger)style font:(UIFont *)font duration:(double)dur appear:(BOOL)appear {
    NSMutableArray *parts = [NSMutableArray array];
    CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
    fade.fromValue = appear ? @0 : @1;
    fade.toValue = appear ? @1 : @0;
    fade.duration = dur * (appear ? 0.5 : 1);
    [parts addObject:fade];
    CAKeyframeAnimation *k = nil;
    if (style == 3) {
        k = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
        k.values = appear ? @[@0.2, @1.3, @0.9, @1.05, @1.0] : @[@1.0, @1.15, @0.2];
    } else if (style == 4) {
        k = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.y"];
        CGFloat h = font.lineHeight;
        k.values = appear ? @[@(-h * 0.9), @0, @(-h * 0.18), @0, @(-h * 0.05), @0] : @[@0, @(-h * 0.2), @(h * 0.9)];
    } else if (style == 5) {
        k = [CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
        k.values = appear ? @[@(-M_PI_2), @(0.15), @0] : @[@0, @(M_PI_2)];
        CABasicAnimation *sc = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
        sc.fromValue = appear ? @0.4 : @1;
        sc.toValue = appear ? @1 : @0.4;
        sc.duration = dur;
        [parts addObject:sc];
    } else if (style == 6) {
        k = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
        k.values = appear ? @[@1.6, @0.92, @1.0] : @[@1.0, @1.5];
        k.keyTimes = appear ? @[@0, @0.45, @1] : @[@0, @1];
        fade.duration = dur * 0.25;
    }
    if (k) {
        k.duration = dur;
        k.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [parts addObject:k];
    } else {
        fade.duration = dur;
        fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    }
    CAAnimationGroup *g = [CAAnimationGroup animation];
    g.animations = parts;
    g.duration = dur;
    return g;
}

+ (void)began:(NSNotification *)n {
    UIView *input = n.object;
    if (![self style] || !CLDTypingCanDecorate(input)) return;
    NSString *text = [self textOf:input];
    if (text.length <= 4096) [self record:input text:text];
}

+ (void)ended:(NSNotification *)n {
    if ([NSThread isMainThread] && [n.object isKindOfClass:UIView.class]) [self forget:n.object];
}

+ (void)load {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (CLDModDisabled()) return;
        CLDTypingInputs = [NSHashTable weakObjectsHashTable];
        NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
        [c addObserver:self selector:@selector(began:) name:UITextFieldTextDidBeginEditingNotification object:nil];
        [c addObserver:self selector:@selector(began:) name:UITextViewTextDidBeginEditingNotification object:nil];
        [c addObserver:self selector:@selector(changed:) name:UITextFieldTextDidChangeNotification object:nil];
        [c addObserver:self selector:@selector(changed:) name:UITextViewTextDidChangeNotification object:nil];
        [c addObserver:self selector:@selector(ended:) name:UITextFieldTextDidEndEditingNotification object:nil];
        [c addObserver:self selector:@selector(ended:) name:UITextViewTextDidEndEditingNotification object:nil];
        for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                          UIAccessibilityVoiceOverStatusDidChangeNotification, CLDSettingsDidChangeNotification]) {
            [c addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                for (UIView *input in CLDTypingInputs.allObjects) [self forget:input];
            }];
        }
    });
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
