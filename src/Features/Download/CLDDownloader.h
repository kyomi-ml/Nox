// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
@class AWEAwemeModel;

@interface CLDDownloader : NSObject

+ (instancetype)shared;

+ (NSString *)noWatermarkURLForAweme:(AWEAwemeModel *)aweme;

- (void)downloadVideoFromAweme:(AWEAwemeModel *)aweme;

- (void)downloadAudioFromAweme:(AWEAwemeModel *)aweme;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
+ (NSArray<NSArray<NSString *> *> *)photoURLsForAweme:(AWEAwemeModel *)aweme;

- (void)downloadPhotos:(NSArray<NSArray<NSString *> *> *)photos;
- (void)downloadPhotos:(NSArray<NSArray<NSString *> *> *)photos post:(NSString *)post positions:(NSArray<NSNumber *> *)positions caption:(NSString *)caption;

// Main-thread snapshots. Observe CLDControlActivityDidChange on the main queue.
- (NSDictionary *)activity;
- (void)cancelActive;
- (void)presentLibraryFrom:(UIViewController *)host;

+ (AWEAwemeModel *)findAwemeFromView:(UIView *)view;

+ (UIViewController *)topViewController;

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
