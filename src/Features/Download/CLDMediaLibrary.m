// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDMediaLibrary.h"
#import "CLDRegistry.h"
#import "CLDTheme.h"
#import "CLDAccentBackdrop.h"
#import "CLDDownloadHUD.h"
#import "CLDLoc.h"
#import <Photos/Photos.h>
#import <AVKit/AVKit.h>

NSString *CLDMediaOwner(void) {
    NSString *uid = CLDRegistry.shared.currentUID;
    return uid.length ? uid : @"guest";
}

void CLDMediaNotify(void) {
    [NSNotificationCenter.defaultCenter postNotificationName:@"CLDControlActivityDidChange" object:CLDDownloader.shared];
}

static NSString *CLDMediaKey(NSString *owner) {
    return [@"nosociety.media.v1." stringByAppendingString:owner];
}

// Guests get a memory-only index. A login never inherits it.
static NSArray *CLDGuestHistory;

NSArray<NSDictionary *> *CLDMediaHistory(NSString *owner) {
    if (!owner.length || [owner isEqual:@"guest"]) return CLDGuestHistory ?: @[];
    return [NSUserDefaults.standardUserDefaults arrayForKey:CLDMediaKey(owner)] ?: @[];
}

static void CLDMediaStore(NSString *owner, NSArray *history) {
    if (!owner.length || [owner isEqual:@"guest"]) CLDGuestHistory = [history copy];
    else [NSUserDefaults.standardUserDefaults setObject:history forKey:CLDMediaKey(owner)];
}

void CLDMediaRemember(NSString *owner, NSDictionary *record) {
    NSMutableArray *history = [CLDMediaHistory(owner) mutableCopy];
    NSUInteger index = [history indexOfObjectPassingTest:^BOOL(NSDictionary *item, __unused NSUInteger i, __unused BOOL *stop) {
        return [item[@"id"] isEqual:record[@"id"]];
    }];
    NSMutableDictionary *entry = record.mutableCopy;
    if (index != NSNotFound) {
        NSDictionary *old = history[index];
        if (old[@"folder"]) entry[@"folder"] = old[@"folder"];
        [history removeObjectAtIndex:index];
    }
    [history insertObject:entry.copy atIndex:0];
    if (history.count > 200) [history removeObjectsInRange:NSMakeRange(200, history.count - 200)];
    CLDMediaStore(owner, history);
}

static NSString *CLDMediaKind(NSDictionary *row) {
    if ([row[@"kind"] isEqual:@"video"]) return CLDLocalized(@"Video", @"Видео", @"動画");
    if ([row[@"kind"] isEqual:@"audio"]) return CLDLocalized(@"Audio", @"Аудио", @"音声");
    return CLDLocalized(@"Photos", @"Фото", @"写真");
}

static NSString *CLDMediaStatus(NSString *status) {
    if ([status isEqual:@"active"]) return CLDLocalized(@"In progress", @"В процессе", @"進行中");
    if ([status isEqual:@"queued"]) return CLDLocalized(@"Queued", @"В очереди", @"待機中");
    if ([status isEqual:@"partial"]) return CLDLocalized(@"Partially saved", @"Сохранено частично", @"一部の写真を保存しました");
    if ([status isEqual:@"complete"]) return CLDLocalized(@"Completed", @"Готово", @"完了");
    if ([status isEqual:@"cancelled"]) return CLDLocalized(@"Cancelled", @"Отменено", @"キャンセル済み");
    return CLDLocalized(@"Failed", @"Не удалось", @"失敗");
}

static NSString *CLDMediaSummary(NSDictionary *row) {
    NSMutableArray *lines = [NSMutableArray array];
    NSMutableArray *info = [NSMutableArray arrayWithObjects:CLDMediaKind(row), CLDMediaStatus(row[@"status"]), nil];
    if ([row[@"total"] integerValue]) [info addObject:[NSString stringWithFormat:@"%lu/%@",(unsigned long)[row[@"positions"] count],row[@"total"]]];
    if ([row[@"bytes"] longLongValue] > 0) [info addObject:[NSByteCountFormatter stringFromByteCount:[row[@"bytes"] longLongValue] countStyle:NSByteCountFormatterCountStyleFile]];
    BOOL active = [row[@"status"] isEqual:@"active"];
    if (active && [row[@"progress"] doubleValue] >= 0)
        [info addObject:[NSString stringWithFormat:@"%.0f%%", [row[@"progress"] doubleValue] * 100]];
    [lines addObject:[info componentsJoinedByString:@"  ·  "]];
    if ([row[@"note"] length]) [lines addObject:row[@"note"]];
    if ([row[@"requested"] length]) [lines addObject:[NSString stringWithFormat:@"%@  %@", CLDLocalized(@"Requested", @"Выбрано", @"指定"), row[@"requested"]]];
    if ([row[@"actual"] length]) [lines addObject:[NSString stringWithFormat:@"%@  %@", CLDLocalized(@"File", @"В файле", @"実際の動画"), row[@"actual"]]];
    if (!active && ![row[@"status"] isEqual:@"queued"]) {
        NSString *stamp = [NSDateFormatter localizedStringFromDate:row[@"date"] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];
        [lines addObject:[row[@"folder"] length] ? [NSString stringWithFormat:@"%@  ·  %@", row[@"folder"], stamp] : stamp];
    }
    return [lines componentsJoinedByString:@"\n"];
}

static void CLDMediaUnavailable(void) {
    [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Unavailable in Photos", @"Файл недоступен в «Фото»", @"写真でこの項目を開けません")
        subtitle:CLDLocalized(@"Check local copies and read access.", @"Проверьте наличие файла и доступ для чтения.", @"端末のファイルとアクセス許可を確認してください。")];
}

@interface CLDPhotoBrowser : UIViewController
@property (nonatomic, copy) NSArray<NSString *> *identifiers;
@property (nonatomic, copy) NSString *owner;
@property (nonatomic) NSInteger index;
@property (nonatomic, strong) UIImageView *image;
@property (nonatomic) PHImageRequestID activeRequest;
@property (nonatomic, strong) UIButton *back;
@property (nonatomic, strong) UIButton *forward;
@end

@implementation CLDPhotoBrowser
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    self.image = [UIImageView new];
    self.image.contentMode = UIViewContentModeScaleAspectFit;
    self.image.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.image];
    self.back = [UIButton buttonWithType:UIButtonTypeSystem];
    self.forward = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.back setImage:[UIImage systemImageNamed:@"chevron.left"] forState:UIControlStateNormal];
    [self.forward setImage:[UIImage systemImageNamed:@"chevron.right"] forState:UIControlStateNormal];
    self.back.accessibilityLabel = CLDLocalized(@"Previous photo", @"Предыдущее фото", @"前の写真");
    self.forward.accessibilityLabel = CLDLocalized(@"Next photo", @"Следующее фото", @"次の写真");
    [self.back addTarget:self action:@selector(move:) forControlEvents:UIControlEventTouchUpInside];
    [self.forward addTarget:self action:@selector(move:) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *controls = [[UIStackView alloc] initWithArrangedSubviews:@[self.back,self.forward]];
    controls.distribution = UIStackViewDistributionFillEqually;
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    controls.tintColor = UIColor.whiteColor;
    [self.view addSubview:controls];
    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.image.leadingAnchor constraintEqualToAnchor:g.leadingAnchor],
        [self.image.trailingAnchor constraintEqualToAnchor:g.trailingAnchor],
        [self.image.topAnchor constraintEqualToAnchor:g.topAnchor],
        [self.image.bottomAnchor constraintEqualToAnchor:controls.topAnchor],
        [controls.bottomAnchor constraintEqualToAnchor:g.bottomAnchor],
        [controls.widthAnchor constraintEqualToConstant:168],
        [controls.heightAnchor constraintEqualToConstant:52],
        [controls.centerXAnchor constraintEqualToAnchor:g.centerXAnchor]
    ]];
    [self displayPhoto];
}
- (void)move:(UIButton *)sender {
    NSInteger index = self.index + (sender == self.back ? -1 : 1);
    if (index < 0 || index >= (NSInteger)self.identifiers.count) return;
    self.index = index;
    [self displayPhoto];
}
- (void)displayPhoto {
    PHImageManager *manager = PHImageManager.defaultManager;
    if (self.activeRequest) [manager cancelImageRequest:self.activeRequest];
    self.image.image = nil;
    self.back.enabled = self.index > 0;
    self.forward.enabled = self.index+1 < (NSInteger)self.identifiers.count;
    self.title = [NSString stringWithFormat:@"%ld / %lu", (long)self.index+1, (unsigned long)self.identifiers.count];
    if (![self.owner isEqual:CLDMediaOwner()]) return;
    PHAsset *asset = [PHAsset fetchAssetsWithLocalIdentifiers:@[self.identifiers[self.index]] options:nil].firstObject;
    if (!asset) { CLDMediaUnavailable(); return; }
    PHImageRequestOptions *options = [PHImageRequestOptions new];
    options.networkAccessAllowed = NO;
    options.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    __weak typeof(self) weakSelf = self;
    NSInteger index = self.index;
    self.activeRequest = [manager requestImageForAsset:asset targetSize:CGSizeMake(2048,2048) contentMode:PHImageContentModeAspectFit options:options resultHandler:^(UIImage *image, NSDictionary *info) {
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDPhotoBrowser *viewer = weakSelf;
            if (!viewer || index != viewer.index || ![viewer.owner isEqual:CLDMediaOwner()] || [info[PHImageCancelledKey] boolValue]) return;
            if (image) viewer.image.image = image;
            else CLDMediaUnavailable();
        });
    }];
}
- (void)dealloc {
    if (_activeRequest) [PHImageManager.defaultManager cancelImageRequest:_activeRequest];
}
@end

@interface CLDMediaLibraryController : UITableViewController <UISearchResultsUpdating>
@property (nonatomic, strong) UISegmentedControl *segments;
@property (nonatomic, strong) UISearchController *search;
@property (nonatomic, strong) UILabel *empty;
@property (nonatomic, copy) NSArray<NSDictionary *> *rows;
@property (nonatomic, copy) NSString *folder;
@property (nonatomic, copy) NSString *owner;
@property (nonatomic) PHImageRequestID videoRequest;
@end

void CLDMediaPresent(UIViewController *host) {
    if (!host.viewIfLoaded.window || host.presentedViewController) return;
    CLDMediaLibraryController *vc = [[CLDMediaLibraryController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    nav.navigationBar.tintColor = CLDTheme.shared.accentBright;
    [host presentViewController:nav animated:YES completion:nil];
}

@implementation CLDMediaLibraryController
- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *theme = CLDTheme.shared;
    self.title = CLDLocalized(@"Downloads", @"Загрузки", @"ダウンロード");
    self.tableView.backgroundColor = theme.bg;
    self.tableView.separatorColor = theme.hairline;
    self.tableView.estimatedRowHeight = 112;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeLibrary)];
    self.definesPresentationContext = YES;
    self.search = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.search.obscuresBackgroundDuringPresentation = NO;
    self.search.searchResultsUpdater = self;
    self.search.searchBar.placeholder = CLDLocalized(@"Title or folder", @"Название или папка", @"タイトルまたはフォルダ");
    self.navigationItem.searchController = self.search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,60)];
    self.segments = [[UISegmentedControl alloc] initWithItems:@[
        CLDLocalized(@"Queue", @"Очередь", @"待機中"),
        CLDLocalized(@"Library", @"Медиатека", @"ライブラリ"),
        CLDLocalized(@"History", @"История", @"履歴")]];
    self.segments.translatesAutoresizingMaskIntoConstraints = NO;
    [self.segments setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [self.segments addTarget:self action:@selector(changedSegment) forControlEvents:UIControlEventValueChanged];
    self.segments.backgroundColor = theme.surface;
    self.segments.selectedSegmentTintColor = theme.controlOn;
    [self.segments setTitleTextAttributes:@{NSForegroundColorAttributeName:theme.controlOnFg} forState:UIControlStateSelected];
    [self.segments setTitleTextAttributes:@{NSForegroundColorAttributeName:theme.textPrimary} forState:UIControlStateNormal];
    self.segments.selectedSegmentIndex = CLDDownloader.shared.queueRows.count ? 0 : 1;
    [header addSubview:self.segments];
    [NSLayoutConstraint activateConstraints:@[
        [self.segments.leadingAnchor constraintEqualToAnchor:header.safeAreaLayoutGuide.leadingAnchor constant:16],
        [self.segments.trailingAnchor constraintEqualToAnchor:header.safeAreaLayoutGuide.trailingAnchor constant:-16],
        [self.segments.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [self.segments.heightAnchor constraintEqualToConstant:44]
    ]];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    self.tableView.tableHeaderView = header;
    self.empty = [UILabel new];
    self.empty.textColor = theme.textMuted;
    self.empty.textAlignment = NSTextAlignmentCenter;
    self.empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.empty.adjustsFontForContentSizeCategory = YES;
    self.empty.numberOfLines = 0;
    self.tableView.backgroundView = self.empty;
    self.owner = CLDMediaOwner();
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changedActivity:) name:@"CLDControlActivityDidChange" object:CLDDownloader.shared];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changedActivity:) name:UIApplicationDidBecomeActiveNotification object:nil];
}
- (void)dealloc {
    if (_videoRequest) [PHImageManager.defaultManager cancelImageRequest:_videoRequest];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadRows];
}
- (void)closeLibrary { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }
- (void)changedSegment {
    self.folder = nil;
    [self reloadRows];
    [self.tableView setContentOffset:CGPointMake(0, -self.tableView.adjustedContentInset.top) animated:NO];
}
- (void)changedActivity:(NSNotification *)note {
    if (self.viewIfLoaded.window) [self reloadRows];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)controller {
    if (self.segments) [self reloadRows];
}
- (void)reloadRows {
    if (![self.owner isEqual:CLDMediaOwner()]) { [self closeLibrary]; return; }
    NSInteger tab = self.segments.selectedSegmentIndex;
    NSArray *jobs = CLDDownloader.shared.queueRows;
    NSSet *running = [NSSet setWithArray:[jobs valueForKey:@"id"]];
    NSArray *history = tab == 0 ? jobs : CLDMediaHistory(self.owner);
    NSMutableOrderedSet *folders = [NSMutableOrderedSet orderedSet];
    NSMutableArray *rows = [NSMutableArray array];
    NSString *needle = [self.search.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for (NSDictionary *item in history) {
        if (tab && [running containsObject:item[@"id"]]) continue;
        if (tab == 1 && (![item[@"status"] isEqual:@"complete"] && ![item[@"positions"] count])) continue;
        if (tab == 1 && [item[@"kind"] isEqual:@"audio"]) continue;
        if ([item[@"folder"] length]) [folders addObject:item[@"folder"]];
        if (self.folder.length && ![item[@"folder"] isEqual:self.folder]) continue;
        NSString *haystack = [NSString stringWithFormat:@"%@ %@ %@ %@",item[@"caption"],item[@"folder"] ?: @"",CLDMediaKind(item),item[@"post"]];
        if (needle.length && ![haystack localizedStandardContainsString:needle]) continue;
        [rows addObject:item];
    }
    if (self.folder.length && ![folders containsObject:self.folder]) { self.folder = nil; [self reloadRows]; return; }
    self.rows = rows;
    self.empty.hidden = rows.count > 0;
    self.empty.text = needle.length ? CLDLocalized(@"No matches", @"Ничего не найдено", @"一致する項目がありません") :
        tab == 0 ? CLDLocalized(@"No active downloads", @"Нет активных загрузок", @"ダウンロード中の項目はありません") :
        tab == 1 ? CLDLocalized(@"Videos and photos you save here\nwill appear in your library.", @"Здесь появятся сохранённые\nвидео и фотографии.", @"保存した動画と写真が\nここに表示されます。") :
                   CLDLocalized(@"No exports yet", @"История пока пуста", @"履歴はまだありません");
    self.navigationItem.leftBarButtonItem = nil;
    if (tab && folders.count) {
        __weak typeof(self) weakSelf = self;
        NSMutableArray *choices = [NSMutableArray array];
        for (NSString *folder in [@[@""] arrayByAddingObjectsFromArray:folders.array]) {
            UIAction *choice = [UIAction actionWithTitle:folder.length ? folder : CLDLocalized(@"All folders", @"Все папки", @"すべてのフォルダ")
                image:nil identifier:nil handler:^(__unused UIAction *action) {
                    weakSelf.folder = folder;
                    [weakSelf reloadRows];
                }];
            choice.state = [folder isEqual:(self.folder ?: @"")] ? UIMenuElementStateOn : UIMenuElementStateOff;
            [choices addObject:choice];
        }
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"folder"] menu:[UIMenu menuWithTitle:@"" children:choices]];
        self.navigationItem.leftBarButtonItem.accessibilityLabel = CLDLocalized(@"Folders", @"Папки", @"フォルダ");
    }
    self.title = self.folder.length ? self.folder : CLDLocalized(@"Downloads", @"Загрузки", @"ダウンロード");
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.rows.count; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (!self.rows.count || self.segments.selectedSegmentIndex == 0) return nil;
    return CLDLocalized(@"Up to 200 exports on this device. Removing an entry keeps the original in Photos. Retry is available for recent tasks while the app stays open.",
        @"До 200 записей на этом устройстве. Удаление записи оставляет файл в «Фото». Повтор недавних задач доступен до закрытия приложения.",
        @"この端末に最大200件を記録します。項目を削除しても写真のファイルは残ります。最近の処理はアプリ終了まで再試行できます。");
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"media"] ?:
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"media"];
    NSDictionary *row = self.rows[indexPath.row];
    CLDTheme *theme = CLDTheme.shared;
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.image = [UIImage systemImageNamed:[row[@"kind"] isEqual:@"photos"] ? @"photo.on.rectangle" : [row[@"kind"] isEqual:@"audio"] ? @"waveform" : @"film"];
    content.imageProperties.tintColor = theme.accentBright;
    content.text = [row[@"caption"] length] ? row[@"caption"] : CLDMediaKind(row);
    content.textProperties.color = theme.textPrimary;
    content.textProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    content.textProperties.numberOfLines = 2;
    content.secondaryText = CLDMediaSummary(row);
    content.secondaryTextProperties.numberOfLines = 0;
    content.secondaryTextProperties.color = theme.textMuted;
    content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    content.textToSecondaryTextVerticalPadding = 6;
    cell.contentConfiguration = content;
    cell.backgroundColor = theme.surface;
    cell.accessoryType = self.segments.selectedSegmentIndex || [row[@"canCancel"] boolValue] ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    return cell;
}
- (void)presentOptions:(UIAlertController *)alert {
    UIViewController *host = self.search.isActive ? self.search : self;
    if (host.viewIfLoaded.window && !host.presentedViewController) [host presentViewController:alert animated:YES completion:nil];
}
- (void)editFolder:(NSDictionary *)row {
    UIAlertController *dialog = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Move to folder", @"Переместить в папку", @"フォルダに移動")
        message:CLDLocalized(@"Enter a name or leave blank to remove the folder.", @"Введите название или оставьте поле пустым, чтобы убрать из папки.", @"フォルダを解除するには空欄にします。") preferredStyle:UIAlertControllerStyleAlert];
    [dialog addTextFieldWithConfigurationHandler:^(UITextField *field) { field.text = row[@"folder"]; }];
    __weak UIAlertController *weakDialog = dialog;
    [dialog addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    [dialog addAction:[UIAlertAction actionWithTitle:CLDL(@"Сохранить") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        if (![self.owner isEqual:CLDMediaOwner()]) return;
        NSString *folder = [weakDialog.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (folder.length > 40) folder = [folder substringWithRange:[folder rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,40)]];
        NSMutableArray *history = CLDMediaHistory(self.owner).mutableCopy;
        for (NSUInteger i=0; i<history.count; i++) {
            if (![history[i][@"id"] isEqual:row[@"id"]]) continue;
            NSMutableDictionary *item = [history[i] mutableCopy];
            item[@"folder"] = folder ?: @"";
            history[i] = item.copy;
            CLDMediaStore(self.owner, history);
            break;
        }
        [self reloadRows];
    }]];
    [self presentOptions:dialog];
}
- (void)openAsset:(NSDictionary *)row {
    if (![self.owner isEqual:CLDMediaOwner()] || ![NSBundle.mainBundle objectForInfoDictionaryKey:@"NSPhotoLibraryUsageDescription"]) {
        CLDMediaUnavailable();
        return;
    }
    // Reading is optional and requested only after the user picks a local preview.
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (![self.owner isEqual:CLDMediaOwner()] || !self.viewIfLoaded.window) return;
            if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) { CLDMediaUnavailable(); return; }
            self.search.active = NO;
            if ([row[@"kind"] isEqual:@"photos"]) {
                CLDPhotoBrowser *browser = [CLDPhotoBrowser new];
                browser.identifiers = row[@"assets"];
                browser.owner = self.owner;
                [self.navigationController pushViewController:browser animated:YES];
                return;
            }
            PHAsset *asset = [PHAsset fetchAssetsWithLocalIdentifiers:row[@"assets"] options:nil].firstObject;
            if (!asset || asset.mediaType != PHAssetMediaTypeVideo) { CLDMediaUnavailable(); return; }
            PHImageManager *manager = PHImageManager.defaultManager;
            if (self.videoRequest) [manager cancelImageRequest:self.videoRequest];
            PHVideoRequestOptions *options = [PHVideoRequestOptions new];
            options.networkAccessAllowed = NO;
            __weak typeof(self) weakSelf = self;
            self.videoRequest = [manager requestPlayerItemForVideo:asset options:options resultHandler:^(AVPlayerItem *item, NSDictionary *info) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    CLDMediaLibraryController *vc = weakSelf;
                    if (!vc.viewIfLoaded.window || vc.navigationController.topViewController != vc || [info[PHImageCancelledKey] boolValue] ||
                        ![vc.owner isEqual:CLDMediaOwner()]) return;
                    if (!item) { CLDMediaUnavailable(); return; }
                    AVPlayerViewController *viewer = [AVPlayerViewController new];
                    viewer.player = [AVPlayer playerWithPlayerItem:item];
                    [vc.navigationController pushViewController:viewer animated:YES];
                    [viewer.player play];
                });
            }];
        });
    }];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ((NSUInteger)indexPath.row >= self.rows.count || ![self.owner isEqual:CLDMediaOwner()]) return;
    NSDictionary *row = self.rows[indexPath.row];
    NSString *identifier = row[@"id"];
    BOOL running = self.segments.selectedSegmentIndex == 0;
    if (running && ![row[@"canCancel"] boolValue]) return;
    UIAlertController *actions = [UIAlertController alertControllerWithTitle:CLDMediaKind(row) message:CLDMediaSummary(row) preferredStyle:UIAlertControllerStyleActionSheet];
    actions.popoverPresentationController.sourceView = tableView;
    actions.popoverPresentationController.sourceRect = [tableView rectForRowAtIndexPath:indexPath];
    void (^offer)(NSString *, UIAlertActionStyle, dispatch_block_t) = ^(NSString *label, UIAlertActionStyle style, dispatch_block_t action) {
        [actions addAction:[UIAlertAction actionWithTitle:label style:style handler:^(__unused UIAlertAction *selected) {
            if ([self.owner isEqual:CLDMediaOwner()]) action();
        }]];
    };
    if (running) {
        offer(CLDLocalized(@"Cancel download", @"Отменить загрузку", @"ダウンロードをキャンセル"), UIAlertActionStyleDestructive, ^{
            [CLDDownloader.shared cancelJob:identifier];
        });
    } else {
        if ([row[@"assets"] count]) offer(CLDLocalized(@"View local copy", @"Открыть на устройстве", @"端末のファイルを開く"), UIAlertActionStyleDefault, ^{
            [self openAsset:row];
        });
        if ([row[@"post"] length]) offer(CLDLocalized(@"Open post", @"Открыть публикацию", @"投稿を開く"), UIAlertActionStyleDefault, ^{
            NSString *post = row[@"post"];
            if ([post rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound) return;
            NSURL *url = [NSURL URLWithString:[@"tiktok://aweme/detail?id=" stringByAppendingString:post]];
            [self.navigationController dismissViewControllerAnimated:YES completion:^{
                [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
            }];
        });
        if ([CLDDownloader.shared canRetryJob:identifier]) {
            NSString *title = [row[@"positions"] count] ? CLDLocalized(@"Retry missing photos", @"Повторить пропущенные фото", @"未保存の写真を再試行") :
                                                        CLDLocalized(@"Retry export", @"Повторить экспорт", @"書き出しを再試行");
            offer(title, UIAlertActionStyleDefault, ^{ [CLDDownloader.shared retryJob:identifier]; });
        }
        offer(CLDLocalized(@"Move to folder", @"Переместить в папку", @"フォルダに移動"), UIAlertActionStyleDefault, ^{ [self editFolder:row]; });
        offer(CLDLocalized(@"Remove record only", @"Удалить только запись", @"記録のみを削除"), UIAlertActionStyleDestructive, ^{
            NSMutableArray *data = CLDMediaHistory(self.owner).mutableCopy;
            [data filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *item, __unused NSDictionary *bindings) {
                return ![item[@"id"] isEqual:identifier];
            }]];
            CLDMediaStore(self.owner, data);
            [CLDDownloader.shared forgetJob:identifier];
            [self reloadRows];
        });
    }
    [actions addAction:[UIAlertAction actionWithTitle:CLDL(@"Закрыть") style:UIAlertActionStyleCancel handler:nil]];
    [self presentOptions:actions];
}
@end

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
