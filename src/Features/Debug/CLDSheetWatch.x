// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDBurnInGuard.h"

static BOOL CLDIsSystemSheet(UIViewController *vc) {
    if ([vc isKindOfClass:UIDocumentPickerViewController.class] || [vc isKindOfClass:UIActivityViewController.class] ||
        [vc isKindOfClass:UIColorPickerViewController.class] || [vc isKindOfClass:UIImagePickerController.class]) return YES;
    NSString *n = NSStringFromClass(vc.class);
    return [n hasPrefix:@"PH"] || [n containsString:@"Remote"] || [n containsString:@"ShareSheet"] || [n hasPrefix:@"SF"] || [n hasPrefix:@"MF"];
}

%hook UIViewController
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)animated completion:(void (^)(void))completion {
    @try { if (vc && CLDIsSystemSheet(vc)) [CLDBurnInGuard.shared holdForSheet]; } @catch (__unused NSException *e) {}
    %orig;
}
%end

BOOL CLDSystemSheetUp(void) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (!NSThread.isMainThread) return NO;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            if (!w.isKeyWindow) continue;
            for (UIViewController *vc = w.rootViewController.presentedViewController; vc; vc = vc.presentedViewController)
                if (!vc.isBeingDismissed && CLDIsSystemSheet(vc)) return YES;
        }
    }
    return NO;
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
