// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

BOOL CLDModDisabled(void);

static const void *kPresenceAperture = &kPresenceAperture;

static UIColor *CLDStatusColor(UIView *view) {
    if (view.backgroundColor) return view.backgroundColor;
    if (![view.layer isKindOfClass:CAShapeLayer.class]) return nil;
    CGColorRef fill = ((CAShapeLayer *)view.layer).fillColor;
    return fill ? [UIColor colorWithCGColor:fill] : nil;
}

static BOOL CLDVisiblePresence(UIView *view, CGSize size) {
    if (view.hidden || view.layer.hidden || view.alpha < 0.1 || view.layer.opacity < 0.1 ||
        size.width < 5 || size.width > 20 || fabs(size.width - size.height) > 2 || view.subviews.count > 2) return NO;
    NSString *name = NSStringFromClass(view.class).lowercaseString;
    if ([name containsString:@"onlinedot"] || [name containsString:@"onlineindicator"] ||
        [name containsString:@"activestatusdot"] || [name containsString:@"activestatusindicator"]) return YES;
    if ([view isKindOfClass:UIControl.class] || [view isKindOfClass:UIImageView.class] || [view isKindOfClass:UILabel.class]) return NO;
    CGFloat hue = 0, saturation = 0, brightness = 0, alpha = 0;
    return [CLDStatusColor(view) getHue:&hue saturation:&saturation brightness:&brightness alpha:&alpha] &&
        alpha > 0.85 && saturation > 0.42 && brightness > 0.48 && hue > 0.23 && hue < 0.44;
}

static BOOL CLDAvatarInPresenceWrapper(UIView *wrapper, UIView *status, CGRect rect, NSUInteger depth) {
    for (UIView *view in wrapper.subviews) {
        if (view == status || view.hidden || view.alpha < 0.1) continue;
        CGRect image = [view convertRect:view.bounds toView:status.superview];
        CGSize size = image.size;
        CGPoint center = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
        if ([view isKindOfClass:UIImageView.class] && ((UIImageView *)view).image &&
            size.width >= 24 && size.width <= 96 && fabs(size.width - size.height) <= 8 &&
            CGRectContainsPoint(CGRectInset(image, -8, -8), center)) {
            CGFloat horizontal = fabs(center.x - CGRectGetMidX(image)) / size.width;
            CGFloat vertical = fabs(center.y - CGRectGetMidY(image)) / size.height;
            if (horizontal >= 0.23 && vertical >= 0.23) return YES;
        }
        if (depth && CLDAvatarInPresenceWrapper(view, status, rect, depth - 1)) return YES;
    }
    return NO;
}

static CAShapeLayer *CLDPresenceMask(UIView *status, UIView *cell, CGRect *aperture) {
    CGRect rect = [status convertRect:status.bounds toView:status.superview];
    for (UIView *wrapper = status.superview; wrapper && wrapper != cell; wrapper = wrapper.superview) {
        if (wrapper.hidden || wrapper.alpha < 0.1 || wrapper.bounds.size.width > 112 || wrapper.bounds.size.height > 112) return nil;
        CALayer *layer = wrapper.layer.mask;
        if (![layer isKindOfClass:CAShapeLayer.class] || ![layer.name isEqualToString:@"cld.mask"]) continue;
        if (!CLDAvatarInPresenceWrapper(wrapper, status, rect, 3)) return nil;
        CAShapeLayer *mask = (CAShapeLayer *)layer;
        if (!CATransform3DIsIdentity(mask.transform)) return nil;
        CGRect local = [status convertRect:status.bounds toView:wrapper];
        CGRect maskRect = CGRectOffset(local, mask.bounds.origin.x - mask.frame.origin.x,
                                              mask.bounds.origin.y - mask.frame.origin.y);
        if (CGRectIsNull(maskRect) || CGRectIsInfinite(maskRect) || CGRectIsEmpty(maskRect)) return nil;
        if (![mask animationForKey:@"cld.spin"] && mask.path) {
            CGFloat x = CGRectGetMidX(maskRect), y = CGRectGetMidY(maskRect);
            CGPoint edge[] = {CGPointMake(CGRectGetMinX(maskRect), y), CGPointMake(CGRectGetMaxX(maskRect), y),
                              CGPointMake(x, CGRectGetMinY(maskRect)), CGPointMake(x, CGRectGetMaxY(maskRect))};
            BOOL covered = YES;
            BOOL evenOdd = [mask.fillRule isEqualToString:kCAFillRuleEvenOdd];
            for (NSUInteger i = 0; i < sizeof edge / sizeof edge[0]; i++)
                covered &= CGPathContainsPoint(mask.path, NULL, edge[i], evenOdd);
            if (covered) return nil;
        }
        *aperture = CGRectOffset(maskRect, -mask.bounds.origin.x, -mask.bounds.origin.y);
        return mask;
    }
    return nil;
}

static CAShapeLayer *CLDFindPresenceMask(UIView *root, UIView *cell, CGRect *rect, NSUInteger depth) {
    if (root.hidden || root.alpha < 0.1) return nil;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    for (UIView *view in root.subviews) {
        if (view.hidden || view.alpha < 0.1) continue;
        if (CLDVisiblePresence(view, view.bounds.size)) {
            CAShapeLayer *mask = CLDPresenceMask(view, cell, rect);
            if (mask) return mask;
        }
        if (depth) {
            CAShapeLayer *mask = CLDFindPresenceMask(view, cell, rect, depth - 1);
            if (mask) return mask;
        }
    }
    return nil;
}

static void CLDClearPresence(UIView *cell) {
    CALayer *aperture = objc_getAssociatedObject(cell, kPresenceAperture);
    [aperture removeFromSuperlayer];
    objc_setAssociatedObject(cell, kPresenceAperture, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDKeepPresenceStationary(CAShapeLayer *mask, CAShapeLayer *aperture) {
    CAAnimation *spin = [mask animationForKey:@"cld.spin"];
    CAAnimation *counter = [aperture animationForKey:@"cld.presence.spin"];
    if (![spin isKindOfClass:CABasicAnimation.class]) {
        if (counter) [aperture removeAnimationForKey:@"cld.presence.spin"];
        return;
    }
    if (counter && spin.duration == counter.duration && spin.beginTime == counter.beginTime) return;
    CABasicAnimation *inverse = (CABasicAnimation *)[spin copy];
    inverse.fromValue = @0;
    inverse.toValue = @(-2 * M_PI);
    [aperture addAnimation:inverse forKey:@"cld.presence.spin"];
}

static void CLDLayoutPresence(UIView *cell) {
    CGRect hole = CGRectZero;
    CAShapeLayer *mask = cell.window ? CLDFindPresenceMask(cell, cell, &hole, 6) : nil;
    if (!mask) { CLDClearPresence(cell); return; }
    CAShapeLayer *aperture = objc_getAssociatedObject(cell, kPresenceAperture);
    if (!aperture) {
        aperture = [CAShapeLayer layer];
        aperture.name = @"cld.presence.aperture";
        aperture.fillColor = UIColor.whiteColor.CGColor;
        objc_setAssociatedObject(cell, kPresenceAperture, aperture, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (aperture.superlayer != mask) {
        [aperture removeFromSuperlayer];
        [mask addSublayer:aperture];
    }
    aperture.frame = mask.bounds;
    aperture.path = [UIBezierPath bezierPathWithOvalInRect:hole].CGPath;
    CLDKeepPresenceStationary(mask, aperture);
    [CATransaction commit];
}

%hook AWEIMInboxChatCollectionViewCell
- (void)layoutSubviews {
    %orig;
    @try { CLDLayoutPresence((UIView *)self); } @catch (__unused NSException *e) { CLDClearPresence((UIView *)self); }
}
- (void)prepareForReuse {
    CLDClearPresence((UIView *)self);
    %orig;
}
- (void)didMoveToWindow {
    %orig;
    if (!((UIView *)self).window) CLDClearPresence((UIView *)self);
}
%end

%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
