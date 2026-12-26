// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "CLDTheme.h"

typedef NS_ENUM(NSInteger, CLDChatAppearance) {
    CLDChatJade,
    CLDChatHighContrast,
    CLDChatNative,
    CLDChatInk,
    CLDChatControl,
};

@interface CLDChatDecoration : NSObject
@property(nonatomic, weak) UIView *target;
@property(nonatomic, strong) CALayer *plate;
@property(nonatomic) CGFloat originalRadius;
@property(nonatomic) CGFloat ownedRadius;
@property(nonatomic, copy) CALayerCornerCurve originalCurve;
@property(nonatomic, copy) CALayerCornerCurve ownedCurve;
@property(nonatomic) BOOL roundsCorners;
@property(nonatomic) BOOL originalClipping;
@property(nonatomic) BOOL ownedClipping;
@property(nonatomic, strong) UIColor *originalBackground;
@property(nonatomic) BOOL ownsBackground;
@property(nonatomic, weak) CAShapeLayer *nativeShape;
@property(nonatomic, strong) UIColor *originalShape;
@property(nonatomic, strong) UIColor *ownedShape;
@end

@implementation CLDChatDecoration
@end

static const void *kChatDecoration = &kChatDecoration;
static const void *kChatNavigationButtons = &kChatNavigationButtons;
static NSHashTable<UIView *> *gChatSurfaces;
static NSHashTable *gChatNavigation;

static CLDChatAppearance CLDChatMode(void) {
    NSInteger value = [CLDSettings.shared integerForKey:@"chat.appearance"];
    return value >= CLDChatJade && value <= CLDChatControl ? (CLDChatAppearance)value : CLDChatJade;
}

static BOOL CLDChatViewReady(UIView *owner) {
    if (!NSThread.isMainThread || !owner.window) return NO;
    if (!gChatSurfaces) gChatSurfaces = [NSHashTable weakObjectsHashTable];
    [gChatSurfaces addObject:owner];
    return CLDChatMode() != CLDChatNative;
}

static void CLDRemoveChatDecoration(UIView *owner) {
    CLDChatDecoration *decoration = objc_getAssociatedObject(owner, kChatDecoration);
    if (!decoration) return;
    CALayer *layer = decoration.target.layer;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CLDRemoveGlassBackdrop(decoration.target);
    [decoration.plate removeFromSuperlayer];
    if (decoration.nativeShape.fillColor && decoration.ownedShape &&
        CGColorEqualToColor(decoration.nativeShape.fillColor, decoration.ownedShape.CGColor))
        decoration.nativeShape.fillColor = decoration.originalShape.CGColor;
    if (decoration.ownsBackground && layer.backgroundColor &&
        CGColorGetAlpha(layer.backgroundColor) == 0) layer.backgroundColor = decoration.originalBackground.CGColor;
    if (decoration.roundsCorners && layer) {
        if (layer.cornerRadius == decoration.ownedRadius) layer.cornerRadius = decoration.originalRadius;
        if ([layer.cornerCurve isEqual:decoration.ownedCurve]) layer.cornerCurve = decoration.originalCurve;
        if (layer.masksToBounds == decoration.ownedClipping) layer.masksToBounds = decoration.originalClipping;
    }
    [CATransaction commit];
    objc_setAssociatedObject(owner, kChatDecoration, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static CLDChatDecoration *CLDChatDecorationFor(UIView *owner, UIView *target) {
    CLDChatDecoration *decoration = objc_getAssociatedObject(owner, kChatDecoration);
    if (decoration && decoration.target == target) return decoration;
    CLDRemoveChatDecoration(owner);
    decoration = [CLDChatDecoration new];
    decoration.target = target;
    objc_setAssociatedObject(owner, kChatDecoration, decoration, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return decoration;
}

static CGFloat CLDChatLinearColor(CGFloat component) {
    CGFloat value = MIN(1, MAX(0, component));
    return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4);
}

static CGFloat CLDChatLuminance(UIColor *color, UIColor *under, UITraitCollection *traits) {
    CGFloat r = 0, g = 0, b = 0, alpha = 0;
    UIColor *resolved = [color resolvedColorWithTraitCollection:traits];
    if (![resolved getRed:&r green:&g blue:&b alpha:&alpha]) return -1;
    if (alpha < 1) {
        CGFloat baseR = 0, baseG = 0, baseB = 0, baseAlpha = 0;
        UIColor *base = [under resolvedColorWithTraitCollection:traits];
        if (![base getRed:&baseR green:&baseG blue:&baseB alpha:&baseAlpha] || baseAlpha < 1) return -1;
        r = r * alpha + baseR * (1 - alpha);
        g = g * alpha + baseG * (1 - alpha);
        b = b * alpha + baseB * (1 - alpha);
    }
    return 0.2126 * CLDChatLinearColor(r) + 0.7152 * CLDChatLinearColor(g) + 0.0722 * CLDChatLinearColor(b);
}

static BOOL CLDChatHasContrast(UIColor *plate, NSArray<UIColor *> *inks, UITraitCollection *traits, CGFloat minimum) {
    CGFloat background = CLDChatLuminance(plate, nil, traits);
    if (background < 0 || !inks.count) return NO;
    for (UIColor *ink in inks) {
        CGFloat foreground = CLDChatLuminance(ink, plate, traits);
        if (foreground < 0) return NO;
        CGFloat ratio = (MAX(foreground, background) + 0.05) / (MIN(foreground, background) + 0.05);
        if (ratio < minimum) return NO;
    }
    return YES;
}

static BOOL CLDChatUsesHighContrast(UITraitCollection *traits) {
    return CLDChatMode() == CLDChatHighContrast || traits.accessibilityContrast == UIAccessibilityContrastHigh ||
        UIAccessibilityDarkerSystemColorsEnabled();
}

static UIColor *CLDChatPlateColor(UIView *view, NSArray<UIColor *> *inks) {
    UITraitCollection *traits = view.traitCollection;
    BOOL dark = traits.userInterfaceStyle == UIUserInterfaceStyleDark;
    BOOL high = CLDChatUsesHighContrast(traits);
    BOOL inkMode = CLDChatMode() == CLDChatInk;
    if (CLDChatMode() == CLDChatControl && !high) {
        UIColor *control = [CLDTheme colorFromHex:0x1D1D26];
        if (CLDChatHasContrast(control, inks, traits, 4.5)) return control;
        UIColor *paper = [CLDTheme colorFromHex:0xF3F5FA];
        return CLDChatHasContrast(paper, inks, traits, 4.5) ? paper : nil;
    }
    UIColor *jade = [CLDTheme colorFromHex:dark ? 0x14251C : 0xE7F1EA];
    UIColor *nearBlack = [CLDTheme colorFromHex:high ? 0x030605 : 0x111814];
    UIColor *nearWhite = [CLDTheme colorFromHex:high ? 0xFCFFFC : 0xF5FAF5];
    UIColor *inkSurface = [CLDTheme colorFromHex:0x070B09];
    NSArray<UIColor *> *candidates = high ? @[dark ? nearBlack : nearWhite, dark ? nearWhite : nearBlack] :
        inkMode ? @[inkSurface, nearWhite] : @[jade, dark ? nearBlack : nearWhite, dark ? nearWhite : nearBlack];
    CGFloat minimum = high ? 7 : 4.5;
    for (UIColor *candidate in candidates)
        if (CLDChatHasContrast(candidate, inks, traits, minimum)) return candidate;
    return nil;
}

static void CLDChatPaintPlate(UIView *owner, UIView *target, NSArray<UIColor *> *inks, CGFloat limit,
                             CGRect frame, BOOL separateBackground) {
    UIColor *fill = target && !target.layer.contents ? CLDChatPlateColor(target, inks) : nil;
    if (!fill || !target || (target != owner && ![target isDescendantOfView:owner]) ||
        CGRectIsEmpty(frame) || MIN(frame.size.width, frame.size.height) < 4) {
        CLDRemoveChatDecoration(owner);
        return;
    }
    CLDChatDecoration *decoration = CLDChatDecorationFor(owner, target);
    CGFloat radius = MIN(limit, MIN(frame.size.width, frame.size.height) / 2);
    UIVisualEffectView *glass = nil;
    if (CLDChatUsesHighContrast(target.traitCollection)) CLDRemoveGlassBackdrop(target);
    else glass = CLDApplyGlassBackdrop(target, frame, radius, [fill colorWithAlphaComponent:.25]);
    if (!decoration.plate) {
        decoration.plate = [CALayer layer];
        decoration.plate.name = @"cld.chat.plate";
        decoration.plate.cornerCurve = kCACornerCurveContinuous;
    }
    CALayer *plate = decoration.plate;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CALayer *targetLayer = target.layer;
    CGColorRef native = targetLayer.backgroundColor;
    if (separateBackground || glass) {
        if (!decoration.ownsBackground || (native && CGColorGetAlpha(native) > 0))
            decoration.originalBackground = native ? [UIColor colorWithCGColor:native] : nil;
        decoration.ownsBackground = YES;
        targetLayer.backgroundColor = UIColor.clearColor.CGColor;
    } else if (decoration.ownsBackground) {
        if (native && CGColorGetAlpha(native) == 0) targetLayer.backgroundColor = decoration.originalBackground.CGColor;
        decoration.ownsBackground = NO;
    }
    if (glass) [plate removeFromSuperlayer];
    else if (plate.superlayer != target.layer) [target.layer insertSublayer:plate atIndex:0];
    plate.frame = frame;
    plate.cornerRadius = radius;
    plate.backgroundColor = fill.CGColor;
    plate.borderWidth = CLDChatMode() == CLDChatControl ? 1 : 0;
    plate.borderColor = [UIColor colorWithWhite:1 alpha:.09].CGColor;
    [CATransaction commit];
}

static UIView *CLDChatSubview(id value, UIView *owner) {
    return [value isKindOfClass:UIView.class] && [(UIView *)value isDescendantOfView:owner] ? value : nil;
}

static void CLDChatCollectLabelInks(UILabel *label, NSMutableArray<UIColor *> *inks) {
    if (![label isKindOfClass:UILabel.class] || label.hidden || label.alpha < 0.05 ||
        !(label.text.length || label.attributedText.length)) return;
    UITraitCollection *traits = label.traitCollection;
    UIColor *fallback = label.textColor ?: UIColor.labelColor;
    void (^append)(UIColor *) = ^(UIColor *ink) {
        UIColor *resolved = [ink resolvedColorWithTraitCollection:traits];
        UIColor *visible = [resolved colorWithAlphaComponent:CGColorGetAlpha(resolved.CGColor) * label.alpha];
        if (![inks containsObject:visible]) [inks addObject:visible];
    };
    NSAttributedString *text = label.attributedText;
    if (!text.length) { append(fallback); return; }
    [text enumerateAttribute:NSForegroundColorAttributeName inRange:NSMakeRange(0, text.length) options:0
        usingBlock:^(id value, __unused NSRange range, BOOL *stop) {
            append([value isKindOfClass:UIColor.class] ? value : fallback);
            if (inks.count > 8) *stop = YES;
        }];
}

static void CLDChatStyleInput(UITextView *editor) {
    if (!CLDChatViewReady(editor) || editor.hidden || editor.alpha < 0.95 || editor.bounds.size.width < 80 ||
        editor.bounds.size.height < 22 || editor.bounds.size.height > 180) {
        CLDRemoveChatDecoration(editor);
        return;
    }
    id typingInk = editor.typingAttributes[NSForegroundColorAttributeName];
    UIColor *ink = [typingInk isKindOfClass:UIColor.class] ? typingInk : editor.textColor ?: UIColor.labelColor;
    UIColor *placeholder = [UIColor.placeholderTextColor resolvedColorWithTraitCollection:editor.traitCollection];
    NSArray *inks = editor.text.length ? @[ink] : @[ink, placeholder];
    BOOL control = CLDChatMode() == CLDChatControl;
    if ((control || CLDTheme.shared.design == CLDDesignGlass) && editor.text.length == 0) inks = @[ink];
    CLDChatPaintPlate(editor, editor, inks, control ? 22 : 16, CGRectInset(editor.bounds, 1, 1), NO);
}

static NSArray<UIColor *> *CLDChatActionInks(UIView *root) {
    NSMutableArray<UIColor *> *inks = [NSMutableArray array];
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    for (NSUInteger index = 0; index < queue.count && index < 32; index++) {
        UIView *view = queue[index];
        if (view.hidden || view.alpha < 0.05) continue;
        if ([view isKindOfClass:UILabel.class]) {
            CLDChatCollectLabelInks((UILabel *)view, inks);
        } else if ([view isKindOfClass:UIImageView.class]) {
            UIImage *image = ((UIImageView *)view).image;
            if (image && image.renderingMode != UIImageRenderingModeAlwaysTemplate && !image.isSymbolImage) return @[];
            if (image && view.tintColor && ![inks containsObject:view.tintColor]) [inks addObject:view.tintColor];
        }
        if (inks.count > 8) return @[];
        [queue addObjectsFromArray:view.subviews];
    }
    return inks;
}

static void CLDChatStyleNavButton(UIView *view) {
    if (!CLDChatViewReady(view) || view.hidden || view.alpha < 0.05 || CGRectGetWidth(view.bounds) < 24 ||
        CGRectGetWidth(view.bounds) > 96 || CGRectGetHeight(view.bounds) < 24 || CGRectGetHeight(view.bounds) > 64) {
        CLDRemoveChatDecoration(view);
        return;
    }
    UIButton *button = [view isKindOfClass:UIButton.class] ? (UIButton *)view : nil;
    BOOL hasBackgroundImage = [button backgroundImageForState:button.state] != nil;
    NSArray<UIColor *> *inks = hasBackgroundImage ? @[] : CLDChatActionInks(view);
    CLDChatPaintPlate(view, view, inks, CLDChatMode() == CLDChatControl ? 22 : 13,
                      CGRectInset(view.bounds, 2.5, 2.5), button && !hasBackgroundImage);
}

static void CLDChatStyleNavigation(id component) {
    if (!NSThread.isMainThread) return;
    if (!gChatNavigation) gChatNavigation = [NSHashTable weakObjectsHashTable];
    [gChatNavigation addObject:component];
    id reported = CLDSafeKV(component, @"navBar");
    UIView *nav = [reported isKindOfClass:UIView.class] ? reported : nil;
    NSHashTable<UIView *> *previous = objc_getAssociatedObject(component, kChatNavigationButtons);
    NSHashTable<UIView *> *current = [NSHashTable weakObjectsHashTable];
    if (nav.window && CLDChatMode() != CLDChatNative) {
        NSMutableArray *candidates = [NSMutableArray array];
        for (NSString *key in @[@"backButton", @"starredButton", @"moreButton", @"voiceCallButton"]) {
            id value = CLDSafeKV(component, key);
            if (value) [candidates addObject:value];
        }
        id trailing = CLDSafeKV(component, @"rightNavBarButtons");
        if ([trailing isKindOfClass:NSArray.class]) {
            NSUInteger count = MIN((NSUInteger)[trailing count], (NSUInteger)8);
            [candidates addObjectsFromArray:[trailing subarrayWithRange:NSMakeRange(0, count)]];
        }
        for (id value in candidates) {
            UIView *button = CLDChatSubview(value, nav);
            if (button && ![current containsObject:button]) {
                [current addObject:button];
                CLDChatStyleNavButton(button);
            }
        }
    }
    for (UIView *old in previous.allObjects)
        if (![current containsObject:old]) CLDRemoveChatDecoration(old);
    objc_setAssociatedObject(component, kChatNavigationButtons, current.count ? current : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDChatStyleQuickAction(UICollectionViewCell *cell) {
    UIView *content = cell.contentView;
    if (!CLDChatViewReady(cell) || !content || cell.hidden || content.hidden || content.alpha < 0.95 ||
        CGRectGetWidth(content.bounds) < 24 || CGRectGetHeight(content.bounds) < 20) {
        CLDRemoveChatDecoration(cell);
        return;
    }
    CLDChatPaintPlate(cell, content, CLDChatActionInks(content), 12, CGRectInset(content.bounds, 2, 2), NO);
}

static NSArray<UIColor *> *CLDBubbleInks(UIView *root) {
    NSMutableArray *inks = [NSMutableArray array];
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:root];
    for (NSUInteger index = 0; index < views.count; index++) {
        if (index >= 40 || inks.count > 8) return @[];
        UIView *v = views[index];
        if (v.hidden || v.alpha < .05 || [v isKindOfClass:UIVisualEffectView.class]) continue;
        if ([v isKindOfClass:UILabel.class]) CLDChatCollectLabelInks((UILabel *)v, inks);
        else if ([v isKindOfClass:UITextView.class] || [NSStringFromClass(v.class) hasSuffix:@"Label"]) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            id ink = CLDSafeKV(v, @"textColor");
            if ([ink isKindOfClass:UIColor.class] && ![inks containsObject:ink]) [inks addObject:ink];
        } else [views addObjectsFromArray:v.subviews];
    }
    return inks;
}

static void CLDChatControlBubble(UIView *owner, UIView *bubble, CAShapeLayer *shape) {
    id model = CLDSafeKV(owner, @"message");
    id sent = CLDSafeKV(model, @"sendFromMe");
    CGRect b = [bubble convertRect:bubble.bounds toView:owner];
    BOOL mine = [sent isKindOfClass:NSNumber.class] ? [sent boolValue] : CGRectGetMidX(b) > CGRectGetMidX(owner.bounds);
    UIColor *a = [CLDTheme colorFromHex:mine ? 0x414A59 : 0x22222E];
    UIColor *z = [CLDTheme colorFromHex:mine ? 0x333B48 : 0x22222E];
    NSArray *inks = CLDBubbleInks(bubble);
    if (!inks.count || !CLDChatHasContrast(a, inks, bubble.traitCollection, 4.5) ||
        !CLDChatHasContrast(z, inks, bubble.traitCollection, 4.5)) {
        // Retain dark custom text, including in the system light appearance.
        a = [CLDTheme colorFromHex:mine ? 0xF0F5FD : 0xF3F5FA];
        z = [CLDTheme colorFromHex:mine ? 0xDCE5F1 : 0xF3F5FA];
        if (!CLDChatHasContrast(a, inks, bubble.traitCollection, 4.5) ||
            !CLDChatHasContrast(z, inks, bubble.traitCollection, 4.5)) {
            CLDRemoveChatDecoration(owner);
            return;
        }
    }
    CLDChatDecoration *decoration = CLDChatDecorationFor(owner, bubble);
    if (decoration.nativeShape != shape || decoration.roundsCorners || (shape && decoration.plate)) {
        CLDRemoveChatDecoration(owner);
        decoration = CLDChatDecorationFor(owner, bubble);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (shape) {
        if (!decoration.ownedShape || !shape.fillColor || !CGColorEqualToColor(decoration.ownedShape.CGColor, shape.fillColor))
            decoration.originalShape = shape.fillColor ? [UIColor colorWithCGColor:shape.fillColor] : nil;
        decoration.nativeShape = shape;
        shape.fillColor = a.CGColor;
        decoration.ownedShape = shape.fillColor ? [UIColor colorWithCGColor:shape.fillColor] : nil;
    } else {
        CAGradientLayer *plate = (CAGradientLayer *)decoration.plate;
        if (!plate) {
            plate = [CAGradientLayer layer];
            plate.name = @"cld.chat.control";
            plate.startPoint = CGPointZero;
            plate.endPoint = CGPointMake(1,1);
            plate.cornerCurve = kCACornerCurveContinuous;
            decoration.plate = plate;
        }
        CALayer *source = bubble.layer;
        CGColorRef native = source.backgroundColor;
        if (!decoration.ownsBackground || (native && CGColorGetAlpha(native) > 0))
            decoration.originalBackground = native ? [UIColor colorWithCGColor:native] : nil;
        decoration.ownsBackground = YES;
        source.backgroundColor = UIColor.clearColor.CGColor;
        if (plate.superlayer != source) [source insertSublayer:plate atIndex:0];
        plate.frame = bubble.bounds;
        plate.cornerRadius = MIN(17, MIN(CGRectGetWidth(bubble.bounds), CGRectGetHeight(bubble.bounds)) / 2);
        plate.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner |
                              (mine ? kCALayerMinXMaxYCorner : kCALayerMaxXMaxYCorner);
        plate.colors = @[(__bridge id)a.CGColor, (__bridge id)z.CGColor];
    }
    [CATransaction commit];
}

static void CLDChatStyleBubble(UIView *owner) {
    if (!CLDChatViewReady(owner)) { CLDRemoveChatDecoration(owner); return; }
    UIView *bubble = CLDChatSubview(CLDSafeKV(owner, @"bubbleView"), owner);
    if (!bubble) bubble = CLDChatSubview(CLDSafeKV(owner, @"mainBubbleView"), owner);
    UIView *image = CLDChatSubview(CLDSafeKV(owner, @"bubbleImageView"), owner);
    BOOL styledImage = image && !image.hidden && image.alpha > 0.05 &&
        (![image isKindOfClass:UIImageView.class] || ((UIImageView *)image).image);
    CALayer *nativePath = CLDSafeKV(owner, @"bubbleLayer");
    BOOL nativeShape = [nativePath isKindOfClass:CAShapeLayer.class] && ((CAShapeLayer *)nativePath).path;
    BOOL shapeInside = nativeShape && nativePath.superlayer == bubble.layer;
    if (CLDTheme.shared.design == CLDDesignGlass && !CLDChatUsesHighContrast(owner.traitCollection)) {
        // For image-backed messages keep the native bubble and its text contrast.
        // On shape-backed messages remove just the opaque fill and restore on reuse.
        UIView *target = styledImage ? image : bubble;
        if (!target || target.hidden || target.bounds.size.width < 26 || target.bounds.size.height < 18) {
            CLDRemoveChatDecoration(owner);
            return;
        }
        CLDChatDecoration *decoration = CLDChatDecorationFor(owner, target);
        CAShapeLayer *shape = !styledImage && shapeInside ? (CAShapeLayer *)nativePath : nil;
        if (decoration.plate || decoration.roundsCorners || decoration.nativeShape != shape) {
            CLDRemoveChatDecoration(owner);
            decoration = CLDChatDecorationFor(owner, target);
        }
        if (shape && shape.fillColor && CGColorGetAlpha(shape.fillColor) > 0) {
            decoration.nativeShape = shape;
            decoration.originalShape = [UIColor colorWithCGColor:shape.fillColor];
            decoration.ownedShape = UIColor.clearColor;
            shape.fillColor = UIColor.clearColor.CGColor;
        }
        BOOL mine = CGRectGetMidX([target convertRect:target.bounds toView:owner]) > CGRectGetMidX(owner.bounds);
        UIColor *native = target.backgroundColor;
        if (!styledImage && native && CGColorGetAlpha(native.CGColor) > .01) {
            decoration.originalBackground = native;
            decoration.ownsBackground = YES;
            target.backgroundColor = UIColor.clearColor;
        }
        BOOL dark = target.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        UIColor *tint = decoration.originalShape ?: decoration.originalBackground ?:
            [CLDTheme colorFromHex:dark ? (mine ? 0x51637E : 0x191B23) : (mine ? 0xAFC4E4 : 0xF5F5FA)];
        CLDApplyGlassBackdrop(target, target.bounds, MIN(18, target.bounds.size.height / 2),
                              [tint colorWithAlphaComponent:styledImage ? .10 : .42]);
        return;
    }
    CLDChatDecoration *old = objc_getAssociatedObject(owner, kChatDecoration);
    if (old && !old.plate && !old.roundsCorners) CLDRemoveChatDecoration(owner);
    if (!bubble || bubble.hidden || bubble.layer.mask || (nativeShape && !shapeInside) || styledImage ||
        bubble.bounds.size.width < 28 || bubble.bounds.size.height < 18) {
        CLDRemoveChatDecoration(owner);
        return;
    }

    if (CLDChatMode() == CLDChatControl && !CLDChatUsesHighContrast(bubble.traitCollection) && !bubble.layer.contents) {
        CLDChatControlBubble(owner, bubble, shapeInside ? (CAShapeLayer *)nativePath : nil);
        return;
    }
    CLDChatDecoration *decoration = CLDChatDecorationFor(owner, bubble);
    if (decoration.plate || decoration.ownedShape) {
        CLDRemoveChatDecoration(owner);
        decoration = CLDChatDecorationFor(owner, bubble);
    }
    CALayer *layer = bubble.layer;
    if (!decoration.roundsCorners || layer.cornerRadius != decoration.ownedRadius) decoration.originalRadius = layer.cornerRadius;
    if (!decoration.roundsCorners || ![layer.cornerCurve isEqual:decoration.ownedCurve]) decoration.originalCurve = layer.cornerCurve;
    if (!decoration.roundsCorners || layer.masksToBounds != decoration.ownedClipping) decoration.originalClipping = layer.masksToBounds;
    decoration.roundsCorners = YES;
    decoration.ownedClipping = shapeInside || decoration.originalClipping;
    CGFloat narrow = MIN(bubble.bounds.size.width, bubble.bounds.size.height);
    decoration.ownedRadius = MIN(narrow / 2, CLDChatUsesHighContrast(bubble.traitCollection) ? 16 : 20);
    decoration.ownedCurve = kCACornerCurveContinuous;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (layer.cornerRadius != decoration.ownedRadius) layer.cornerRadius = decoration.ownedRadius;
    if (![layer.cornerCurve isEqual:decoration.ownedCurve]) layer.cornerCurve = decoration.ownedCurve;
    if (layer.masksToBounds != decoration.ownedClipping) layer.masksToBounds = decoration.ownedClipping;
    [CATransaction commit];
}

%group ChatComposerGlass
%hook CLDChatComposerHost
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    if (CLDChatViewReady(v) && !CLDChatUsesHighContrast(v.traitCollection) &&
        CLDTheme.shared.design == CLDDesignGlass && v.bounds.size.width > 100 &&
        v.bounds.size.height >= 28 && v.bounds.size.height < 170) {
        CLDChatDecorationFor(v, v);
        CLDApplyGlassBackdrop(v, v.bounds, MIN(23, v.bounds.size.height / 2), nil);
    } else CLDRemoveChatDecoration(v);
}
- (void)didMoveToWindow {
    %orig;
    [(UIView *)self setNeedsLayout];
}
%end
%end

%group ChatEditor
%hook CLDNativeChatInputTextView
- (void)layoutSubviews {
    %orig;
    CLDChatStyleInput((UITextView *)self);
}
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    %orig;
    if (![((UIView *)self).traitCollection isEqual:previousTraitCollection]) [(UIView *)self setNeedsLayout];
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) CLDRemoveChatDecoration((UIView *)self);
    else [(UIView *)self setNeedsLayout];
}
%end
%end

%group ChatBubble
%hook AWEIMTextMessageCellView
- (void)layoutSubviews {
    %orig;
    CLDChatStyleBubble((UIView *)self);
}
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    %orig;
    if (![((UIView *)self).traitCollection isEqual:previousTraitCollection]) [(UIView *)self setNeedsLayout];
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) CLDRemoveChatDecoration((UIView *)self);
    else [(UIView *)self setNeedsLayout];
}
%end
%end

%group ChatSingleNavigation
%hook AWEIMChatRoomSingleChatTitleComponent
- (void)chatRoomDidLayout {
    %orig;
    CLDChatStyleNavigation(self);
}
%end
%end

%group ChatGroupNavigation
%hook AWEIMChatRoomGroupChatTitleComponent
- (void)chatRoomDidLayout {
    %orig;
    CLDChatStyleNavigation(self);
}
%end
%end

%group ChatQuickAction
%hook CLDNativeChatActionCell
- (void)layoutSubviews {
    %orig;
    CLDChatStyleQuickAction((UICollectionViewCell *)self);
}
- (void)prepareForReuse {
    CLDRemoveChatDecoration((UIView *)self);
    %orig;
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) CLDRemoveChatDecoration((UIView *)self);
    else [(UIView *)self setNeedsLayout];
}
%end
%end

%group ChatDuoQuickAction
%hook CLDNativeChatDuoCell
- (void)layoutSubviews {
    %orig;
    CLDChatStyleQuickAction((UICollectionViewCell *)self);
}
- (void)prepareForReuse {
    CLDRemoveChatDecoration((UIView *)self);
    %orig;
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) CLDRemoveChatDecoration((UIView *)self);
    else [(UIView *)self setNeedsLayout];
}
%end
%end

// Use the original notification content host and transitions. TikTok
// continues to control message previews, delivery and swipe actions.
%group InAppBannerGlass
%hook TTKInAppPushContainerView
- (BOOL)p_enableLiquidGlass {
    if ([NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){26, 0, 0}]) {
        if (CLDTheme.shared.design == CLDDesignGlass && !UIAccessibilityIsReduceTransparencyEnabled() &&
            NSClassFromString(@"UIGlassEffect")) return YES;
    }
    return %orig;
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class banner = objc_getClass("TTKInAppPushContainerView");
    Method glass = class_getInstanceMethod(banner, @selector(p_enableLiquidGlass));
    char result[8] = {};
    if (glass) method_getReturnType(glass, result, sizeof(result));
    if (glass && method_getNumberOfArguments(glass) == 2 && result[0] == @encode(BOOL)[0] &&
        class_getInstanceMethod(banner, @selector(p_syncLiquidGlassLayout)) && objc_getClass("TUXLiquidGlassView")) {
        %init(InAppBannerGlass);
    }
    if (objc_getClass("AWEIMTextMessageCellView")) %init(ChatBubble);
    Class direct = objc_getClass("AWEIMChatRoomSingleChatTitleComponent");
    Class group = objc_getClass("AWEIMChatRoomGroupChatTitleComponent");
    if (direct && class_getInstanceMethod(direct, @selector(chatRoomDidLayout))) %init(ChatSingleNavigation);
    if (group && class_getInstanceMethod(group, @selector(chatRoomDidLayout))) %init(ChatGroupNavigation);
    Class composer = objc_getClass("_TtC17TikTokIMImplSwift27ChatInputPlainContainerView");
    if ([composer isSubclassOfClass:UIView.class]) %init(ChatComposerGlass, CLDChatComposerHost=composer);
    Class editor = objc_getClass("_TtC17TikTokIMImplSwiftP33_0440A4F47D4EC7CA59C3FD900FF502E217ChatInputTextView");
    if ([editor isSubclassOfClass:UITextView.class]) {
        %init(ChatEditor, CLDNativeChatInputTextView=editor);
    }
    Class action = objc_getClass("_TtC17TikTokIMImplSwift23ChatActionBarHybridCell");
    if ([action isSubclassOfClass:UICollectionViewCell.class]) %init(ChatQuickAction, CLDNativeChatActionCell=action);
    Class duo = objc_getClass("_TtC17TikTokIMImplSwift30ChatActionBarDuoIconHybridCell");
    if ([duo isSubclassOfClass:UICollectionViewCell.class]) %init(ChatDuoQuickAction, CLDNativeChatDuoCell=duo);
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSNotificationName name in @[CLDSettingsDidChangeNotification, CLDDesignDidChangeNotification,
                                           UIAccessibilityDarkerSystemColorsStatusDidChangeNotification]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
                BOOL native = CLDChatMode() == CLDChatNative;
                for (UIView *owner in gChatSurfaces.allObjects) {
                    if (native) CLDRemoveChatDecoration(owner);
                    else [owner setNeedsLayout];
                }
                for (id component in gChatNavigation.allObjects) CLDChatStyleNavigation(component);
            }];
        }
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
