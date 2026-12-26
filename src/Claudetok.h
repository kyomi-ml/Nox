// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>


@interface AWESettingItemModel : NSObject
- (instancetype)initWithIdentifier:(NSString *)identifier;
@property (nonatomic, copy)   NSString *identifier;
@property (nonatomic, assign) NSInteger type;
@property (nonatomic, assign) NSInteger cellType;
@property (nonatomic, copy)   NSString *title;
@property (nonatomic, copy)   NSString *subTitle;
@property (nonatomic, copy)   NSString *detail;
@property (nonatomic, copy)   NSString *iconImageName;
@property (nonatomic, assign) BOOL isSwitchOn;
@property (nonatomic, assign) BOOL isEnable;
@property (nonatomic, copy)   void (^cellTappedBlock)(void);
@property (nonatomic, copy)   void (^switchChangedBlock)(void);
@end

@interface AWESettingSectionModel : NSObject
@property (nonatomic, assign) NSInteger type;
@property (nonatomic, copy)   NSString *sectionHeaderTitle;
@property (nonatomic, assign) CGFloat   sectionHeaderHeight;
@property (nonatomic, strong) NSArray  *itemArray;
@end

@interface AWESettingBaseViewModel : NSObject
@property (nonatomic, strong) NSArray *sectionDataArray;
- (void)refreshSectionDataArray;
@end

@interface AWESettingBaseViewController : UIViewController
@property (nonatomic, strong, readonly) AWESettingBaseViewModel *viewModel;
@property (nonatomic, strong) UITableView *tableView;
@end


@interface AWEURLModel : NSObject
@property (nonatomic, copy) NSArray<NSString *> *URLList;
@property (nonatomic, copy) NSArray<NSString *> *originURLList;
@property (nonatomic, assign) long long remoteFileSize;
@end

@interface AWEVideoModel : NSObject
@property (nonatomic, strong) AWEURLModel *downloadNoWatermarkURL;
@property (nonatomic, strong, readonly) AWEURLModel *h264URL;
@property (nonatomic, strong) AWEURLModel *playURL;
@property (nonatomic, strong, readonly) AWEURLModel *downloadURL;
@property (nonatomic, strong) NSNumber *width;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@property (nonatomic, strong) NSNumber *height;
@property (nonatomic, strong, readonly) NSNumber *duration;
@end

@interface AWEMusicModel : NSObject
@property (nonatomic, strong) AWEURLModel *playURL;
@property (nonatomic, copy)   NSString *musicName;
@property (nonatomic, copy)   NSString *authorName;
@end

@interface AWEAwemeModel : NSObject
@property (nonatomic, strong) AWEVideoModel *video;
@property (nonatomic, strong) AWEMusicModel *music;
@property (nonatomic, strong) id author;
@property (nonatomic, copy)   NSString *shareURL;
@property (nonatomic, copy)   NSString *descriptionString;
@property (nonatomic, assign) BOOL isAds;
@property (nonatomic, assign) NSInteger awemeType;
@property (nonatomic, strong) id promoteTagInfo;
@property (nonatomic, assign) NSUInteger promoteEntryType;
@property (nonatomic, strong) id commerceModel;
@end


@interface AWEShareContext : NSObject
@property (nonatomic, strong) id target;
@end

@interface AWEShareBaseChannel : NSObject
@property (nonatomic, strong, readonly) AWEShareContext *context;
@property (nonatomic, strong, readonly) id shareView;
- (void)shareWithCompletion:(id)completion;
@end

@interface AWEMediaDownloadOptions : NSObject
@property (nonatomic, strong) AWEAwemeModel *awemeModel;
@property (nonatomic, assign) BOOL allowDownloadWithoutWatermark;
@end

@interface AWEDownloadShareChannel : AWEShareBaseChannel
@end


@interface TTKSettingsBaseViewController : UIViewController
- (UICollectionView *)collectionView;
@end

@interface TTKSettingsViewController : TTKSettingsBaseViewController
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
