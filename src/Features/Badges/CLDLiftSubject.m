// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <Vision/Vision.h>
#import <CoreImage/CoreImage.h>
#import <objc/message.h>
#import "CLDLogger.h"

UIImage *CLDLiftSubject(UIImage *img) {
    Class req = NSClassFromString(@"VNGenerateForegroundInstanceMaskRequest");
    if (!req || !img) return nil;
    @try {
        UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat defaultFormat];
        f.scale = 1;
        f.opaque = NO;
        UIImage *up = [[[UIGraphicsImageRenderer alloc] initWithSize:img.size format:f] imageWithActions:^(__unused UIGraphicsImageRendererContext *c) {
            [img drawInRect:CGRectMake(0, 0, img.size.width, img.size.height)];
        }];
        if (!up.CGImage) return nil;
        VNImageRequestHandler *h = [[VNImageRequestHandler alloc] initWithCGImage:up.CGImage options:@{}];
        VNRequest *r = [req new];
        NSError *e = nil;
        if (![h performRequests:@[r] error:&e]) { CLDLog(@"lift: perform failed — %@", e.localizedDescription); return nil; }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        id obs = r.results.firstObject;
        SEL allSel = NSSelectorFromString(@"allInstances");
        SEL gen = NSSelectorFromString(@"generateMaskedImageOfInstances:fromRequestHandler:croppedToInstancesExtent:error:");
        if (!obs || ![obs respondsToSelector:allSel] || ![obs respondsToSelector:gen]) { CLDLog(@"lift: no subject"); return nil; }
        NSIndexSet *all = ((NSIndexSet *(*)(id, SEL))objc_msgSend)(obs, allSel);
        if (!all.count) return nil;
        CVPixelBufferRef pb = ((CVPixelBufferRef (*)(id, SEL, id, id, BOOL, NSError **))objc_msgSend)(obs, gen, all, h, YES, &e);
        if (!pb) { CLDLog(@"lift: mask failed — %@", e.localizedDescription); return nil; }
        CIImage *ci = [CIImage imageWithCVPixelBuffer:pb];
        CIContext *ctx = [CIContext contextWithOptions:nil];
        CGImageRef cg = [ctx createCGImage:ci fromRect:ci.extent];
        if (!cg) return nil;
        UIImage *out = [UIImage imageWithCGImage:cg];
        CGImageRelease(cg);
        CLDLog(@"lift: subject %.0fx%.0f from %.0fx%.0f", out.size.width, out.size.height, img.size.width, img.size.height);
        return out;
    } @catch (NSException *x) {
        CLDLog(@"lift: %@", x.reason);
        return nil;
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
