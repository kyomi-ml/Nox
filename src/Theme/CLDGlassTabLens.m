// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDGlassTabLens.h"
#import "CLDTheme.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>

// Spring integration and motion constants adapted from Liquid Glass UI
// (engine.ts and glass-lens.tsx), © 2026 Bilal Abdullah Gürşen, MIT.
// https://github.com/bilalgursen/liquid-glass
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

typedef struct { double x, velocity; } CLDGlassSpring;

static BOOL CLDGlassSpringStep(CLDGlassSpring *spring, double target, double omega, double zeta, double dt) {
    double offset = spring->x - target;
    double frequency = omega * sqrt(1 - zeta * zeta);
    double coefficient = (spring->velocity + zeta * omega * offset) / frequency;
    double envelope = exp(-zeta * omega * dt);
    double cosine = cos(frequency * dt), sine = sin(frequency * dt);
    double displacement = (offset * cosine + coefficient * sine) * envelope;
    spring->x = target + displacement;
    spring->velocity = envelope * frequency * (coefficient * cosine - offset * sine) - zeta * omega * displacement;
    double scale = fmax(1, fabs(target));
    if (fabs(displacement) >= .0005 * scale || fabs(spring->velocity) >= .005 * scale) return YES;
    *spring = (CLDGlassSpring){target, 0};
    return NO;
}

@implementation CLDGlassTabLens {
    UIVisualEffectView *_material;
    CADisplayLink *_clock;
    CGRect _target;
    CLDGlassSpring _x, _y, _width, _height, _press;
    CFTimeInterval _lastFrame;
    BOOL _dragging, _positioned;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        // Keep UIKit's backdrop in its own local coordinate space. Only the
        // plain outer layer owns the movement and pressure animation.
        _material = [[UIVisualEffectView alloc] initWithEffect:[CLDTheme glassEffectTint:[UIColor colorWithWhite:1 alpha:.09] clear:YES interactive:NO]];
        _material.frame = self.bounds;
        _material.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_material];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshAccent:)
                                                  name:@"CLDAdaptiveDidChangeNotification" object:nil];
        [self refreshAccent:nil];
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        _material.layer.cornerCurve = kCACornerCurveContinuous;
        CLDGlassCorners(_material, -1);
        self.hidden = YES;
    }
    return self;
}

- (void)refreshAccent:(NSNotification *)note {
    UIColor *accent = CLDThemeLiveAccent();
    UIColor *wash = accent ? [accent colorWithAlphaComponent:.29] : [UIColor colorWithWhite:1 alpha:.09];
    UIVisualEffect *glass = [CLDTheme glassEffectTint:wash clear:YES interactive:NO];
    [UIView animateWithDuration:note && self.window && !CLDTheme.shared.reduceMotion ? .32 : 0
                          delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{ self->_material.effect = glass; } completion:nil];
}

- (void)stopClock {
    [_clock invalidate];
    _clock = nil;
    _lastFrame = 0;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self reset];
}

- (void)cancelTravel {
    [self.layer removeAnimationForKey:@"ns.lens.travel"];
}

- (void)reset {
    [self cancelTravel];
    [self stopClock];
    _positioned = _dragging = NO;
    _press = (CLDGlassSpring){0};
    self.hidden = YES;
}

- (void)applyShape {
    double pressure = fmin(1.15, fmax(-.12, _press.x));
    CGFloat width = MAX(1, _target.size.width), height = MAX(1, _target.size.height);
    CGRect bounds = CGRectMake(0, 0, width, height);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    // Keep the glass backing store stable while pressure changes.
    if (!CGRectEqualToRect(self.bounds, bounds)) self.bounds = bounds;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    self.transform = CGAffineTransformMakeScale((_width.x / width) * (1 + .12 * pressure),
                                                (_height.x / height) * (1 + .30 * pressure));
    self.center = CGPointMake(_x.x, _y.x);
    [CATransaction commit];
}

- (void)startClock {
    if (_clock || !self.window) return;
    _clock = [CADisplayLink displayLinkWithTarget:self selector:@selector(advance:)];
    if (@available(iOS 15.0, *)) _clock.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [_clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

// Render the same analytical springs on the compositor. A profile load
// can block UIKit while the tab indicator is already travelling.
- (void)travelTo:(CGRect)rect {
    CALayer *visible = self.layer.presentationLayer ?: self.layer;
    CATransform3D scale = visible.transform;
    CGPoint start = CGPointMake(visible.position.x + scale.m41, visible.position.y + scale.m42);
    CGSize size = visible.bounds.size;
    CGPoint end = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    BOOL release = _dragging;
    CLDGlassSpring x = {start.x, 0}, y = {start.y, 0}, p = release ? _press : (CLDGlassSpring){0};
    CLDGlassSpring w = {size.width * scale.m11 / (1 + .12 * p.x), 0};
    CLDGlassSpring h = {size.height * scale.m22 / (1 + .30 * p.x), 0};
    const int steps = 72;
    NSMutableArray *shapes = [NSMutableArray arrayWithCapacity:steps+1];
    for (int i = 0; i <= steps; i++) {
        if (i) {
            CLDGlassSpringStep(&x, end.x, 14, .75, 1./120);
            CLDGlassSpringStep(&y, end.y, 14, .75, 1./120);
            CLDGlassSpringStep(&w, rect.size.width, 14, .75, 1./120);
            CLDGlassSpringStep(&h, rect.size.height, 14, .75, 1./120);
            BOOL open = hypot(x.x-end.x, y.x-end.y) > rect.size.width * .06;
            CLDGlassSpringStep(&p, open ? 1 : 0, 16, .6, 1./120);
        }
        CATransform3D shape = CATransform3DMakeScale(w.x / rect.size.width * (1 + .12*p.x),
                                                      h.x / rect.size.height * (1 + .30*p.x), 1);
        shape.m41 = x.x - end.x;
        shape.m42 = y.x - end.y;
        [shapes addObject:[NSValue valueWithCATransform3D:i == steps ? CATransform3DIdentity : shape]];
    }
    CAKeyframeAnimation *travel = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
    travel.values = shapes;
    travel.duration = steps / 120.;
    travel.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
    if (@available(iOS 15.0, *)) travel.preferredFrameRateRange = CAFrameRateRangeMake(60,120,120);
    [self stopClock];
    _target = rect;
    _dragging = NO;
    _x = (CLDGlassSpring){end.x, 0};
    _y = (CLDGlassSpring){end.y, 0};
    _width = (CLDGlassSpring){rect.size.width, 0};
    _height = (CLDGlassSpring){rect.size.height, 0};
    _press = (CLDGlassSpring){0};
    [self applyShape];
    [self.layer addAnimation:travel forKey:@"ns.lens.travel"];
}

- (void)selectRect:(CGRect)rect animated:(BOOL)animated {
    if (CGRectIsEmpty(rect)) { [self reset]; return; }
    BOOL changed = !CGRectEqualToRect(rect, _target) || _dragging;
    if (!changed && _positioned && !self.hidden && !CLDTheme.shared.reduceMotion) return;
    if (changed && _positioned && self.window && !CLDTheme.shared.reduceMotion && (animated || _dragging)) {
        [self travelTo:rect];
        return;
    }
    [self cancelTravel];
    _target = rect;
    _dragging = NO;
    self.hidden = NO;
    [self stopClock];
    _x = (CLDGlassSpring){CGRectGetMidX(rect), 0};
    _y = (CLDGlassSpring){CGRectGetMidY(rect), 0};
    _width = (CLDGlassSpring){rect.size.width, 0};
    _height = (CLDGlassSpring){rect.size.height, 0};
    _press = (CLDGlassSpring){0};
    _positioned = YES;
    [self applyShape];
}

- (void)dragToRect:(CGRect)rect {
    if (CGRectIsEmpty(rect) || !_positioned || CLDTheme.shared.reduceMotion) return;
    if (!_dragging && [self.layer animationForKey:@"ns.lens.travel"]) {
        CALayer *visible = self.layer.presentationLayer ?: self.layer;
        _x = (CLDGlassSpring){visible.position.x + visible.transform.m41, 0};
        _y = (CLDGlassSpring){visible.position.y + visible.transform.m42, 0};
        _width = (CLDGlassSpring){visible.bounds.size.width * visible.transform.m11, 0};
        _height = (CLDGlassSpring){visible.bounds.size.height * visible.transform.m22, 0};
        [self cancelTravel];
        [self applyShape];
    }
    _target = rect;
    _dragging = YES;
    [self startClock];
}

- (void)advance:(CADisplayLink *)link {
    if (!self.window || self.hidden) { [self reset]; return; }
    if (CLDTheme.shared.reduceMotion) { [self selectRect:_target animated:NO]; [self stopClock]; return; }
    CFTimeInterval now = link.targetTimestamp;
    double dt = _lastFrame > 0 ? MIN(.064, MAX(.001, now - _lastFrame)) : MAX(.001, now - link.timestamp);
    _lastFrame = now;
    double x = CGRectGetMidX(_target), y = CGRectGetMidY(_target);
    double omega = _dragging ? 40 : 14, zeta = _dragging ? .999 : .75;
    BOOL moving = CLDGlassSpringStep(&_x, x, omega, zeta, dt);
    moving |= CLDGlassSpringStep(&_y, y, omega, zeta, dt);
    moving |= CLDGlassSpringStep(&_width, _target.size.width, omega, zeta, dt);
    moving |= CLDGlassSpringStep(&_height, _target.size.height, omega, zeta, dt);
    BOOL open = _dragging || hypot(_x.x - x, _y.x - y) > _target.size.width * .06;
    moving |= CLDGlassSpringStep(&_press, open ? 1 : 0, 16, .6, dt);
    [self applyShape];
    if (!moving) [self stopClock];
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
