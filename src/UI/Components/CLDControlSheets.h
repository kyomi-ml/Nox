// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
void CLDShowIconGallery(UIViewController *host, NSArray<NSString *> *names, NSArray<UIImage *> *images,
                        NSInteger selected, void (^apply)(NSInteger));
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
void CLDShowTrackEditor(UIViewController *host, NSArray<NSString *> *styles, dispatch_block_t changed);
void CLDShowPartySheet(UIViewController *host, NSString * _Nullable code, void (^pick)(NSInteger));
NS_ASSUME_NONNULL_END

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
