// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDPhotoPicker.h"
#import <PhotosUI/PhotosUI.h>
#import <objc/runtime.h>

@interface CLDPhotoPickDelegate : NSObject <PHPickerViewControllerDelegate>
@property (nonatomic, copy) void (^completion)(UIImage *);
@end

@implementation CLDPhotoPickDelegate
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    NSItemProvider *provider = results.firstObject.itemProvider;
    void (^completion)(UIImage *) = self.completion;
    [picker dismissViewControllerAnimated:YES completion:^{
        if (![provider canLoadObjectOfClass:UIImage.class]) return;
        [provider loadObjectOfClass:UIImage.class completionHandler:^(id object, __unused NSError *error) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            if ([object isKindOfClass:UIImage.class]) dispatch_async(dispatch_get_main_queue(), ^{ completion(object); });
        }];
    }];
}
@end

void CLDPickPhoto(UIViewController *host, void (^done)(UIImage *image)) {
    if (!host.viewIfLoaded.window || host.presentedViewController || !done) return;
    PHPickerConfiguration *configuration = [PHPickerConfiguration new];
    configuration.selectionLimit = 1;
    configuration.filter = PHPickerFilter.imagesFilter;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:configuration];
    CLDPhotoPickDelegate *delegate = [CLDPhotoPickDelegate new];
    delegate.completion = done;
    picker.delegate = delegate;
    static const void *delegateKey = &delegateKey;
    objc_setAssociatedObject(picker, delegateKey, delegate, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [host presentViewController:picker animated:YES completion:nil];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
