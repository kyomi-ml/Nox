// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "Claudetok.h"
#import "CLDLoc.h"
#import "CLDLogger.h"
#import "CLDSettings.h"
#import "CLDDownloader.h"
#import "CLDDownloadHUD.h"
#import "CLDRegistry.h"
#import "CLDServerConfig.h"
#import "CLDGlobalChatVC.h"
#import "CLDSheet.h"
#import <objc/runtime.h>
#import "CLDSafeKV.h"
#import <objc/message.h>
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>

NSString *CLDVerifyToken(NSString *uid);
void CLDVerifyForget(NSString *uid);
void CLDVerifyPresent(UIViewController *from, void (^done)(BOOL verified));

static BOOL CLDDownloadsOn(void) { return [CLDSettings.shared boolForKey:@"feature.downloads"]; }

static NSString *CLDDownloadTitle(void) { return CLDLocalized(@"Download", @"Скачать", @"ダウンロード"); }

static NSURL *CLDRemoteMediaURL(id value) {
    if (![value isKindOfClass:NSString.class] || ![value length]) return nil;
    NSURL *url = [NSURL URLWithString:value];
    NSString *scheme = url.scheme.lowercaseString;
    return url.host.length && ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"]) ? url : nil;
}

static UIViewController *CLDDownloadPresenter(UIWindow *window) {
    if (!window || window.hidden || (window.windowScene && window.windowScene.activationState != UISceneActivationStateForegroundActive)) return nil;
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    if (top.viewIfLoaded.window != window || top.isBeingPresented || top.isBeingDismissed ||
        top.presentedViewController.isBeingDismissed || ([top isKindOfClass:CLDSheet.class] && ((CLDSheet *)top).isClosing)) return nil;
    return top;
}

static AWEAwemeModel *CLDSharedAweme(id ch) {
    Class awemeCls = objc_getClass("AWEAwemeModel");
    if (!awemeCls) return nil;
    @try {
        id t = CLDSafeKV(CLDSafeKV(ch, @"context"), @"target");
        if ([t isKindOfClass:awemeCls]) return t;
    } @catch (__unused NSException *e) {}
    @try {
        id a = CLDSafeKV(CLDSafeKV(ch, @"downloadOptions"), @"awemeModel");
        if ([a isKindOfClass:awemeCls]) return a;
    } @catch (__unused NSException *e) {}
    return nil;
}

@interface CLDDownloadTarget : NSObject
@property (nonatomic, strong) AWEAwemeModel *aweme;
@property (nonatomic, copy) NSArray<NSArray<NSString *> *> *photos;
@property (nonatomic, copy) NSString *videoURL;
@property (nonatomic, copy) NSString *caption;
@property (nonatomic, copy) NSString *awemeID;
@property (nonatomic) BOOL audio;
@end
@implementation CLDDownloadTarget @end

static NSString *CLDDownloadAwemeID(AWEAwemeModel *aweme) {
    id value = CLDSafeKV(aweme, @"awemeId") ?: CLDSafeKV(aweme, @"awemeID");
    return [value isKindOfClass:NSString.class] && [value length] ? value : nil;
}

static CLDDownloadTarget *CLDDownloadTargetForAweme(AWEAwemeModel *aweme, BOOL photoOnly) {
    if (!aweme) return nil;
    CLDDownloadTarget *target = [CLDDownloadTarget new];
    target.aweme = aweme;
    target.awemeID = CLDDownloadAwemeID(aweme);
    target.caption = aweme.descriptionString ?: @"";
    NSMutableArray *photos = [NSMutableArray array];
    for (NSArray<NSString *> *candidates in [CLDDownloader photoURLsForAweme:aweme]) {
        NSMutableArray *valid = [NSMutableArray array];
        for (NSString *candidate in candidates) {
            if (CLDRemoteMediaURL(candidate)) [valid addObject:[candidate copy]];
        }
        if (valid.count) [photos addObject:[valid copy]];
    }
    target.photos = photos;
    id album = CLDSafeKV(CLDSafeKV(aweme, @"photoAlbum"), @"photos");
    if (!photoOnly && !target.photos.count && !([album isKindOfClass:NSArray.class] && [album count])) {
        NSURL *video = CLDRemoteMediaURL([CLDDownloader noWatermarkURLForAweme:aweme]);
        target.videoURL = video.absoluteString;
    }
    id links = CLDSafeKV(CLDSafeKV(CLDSafeKV(aweme, @"music"), @"playURL"), @"URLList");
    if ([links isKindOfClass:NSArray.class]) {
        for (id link in links) if (CLDRemoteMediaURL(link)) { target.audio = YES; break; }
    }
    return target.photos.count || target.videoURL.length || target.audio ? target : nil;
}

static void CLDSendVideoToTelegram(CLDDownloadTarget *target, UIViewController *host) {
    NSString *uid = CLDRegistry.shared.currentUID;
    if (!uid.length) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Sign in to TikTok", @"Войди в TikTok", @"TikTokにログインしてください")];
        return;
    }
    CLDVerifyPresent(host, ^(BOOL verified) {
        if (!verified || !CLDDownloadsOn() || ![CLDRegistry.shared.currentUID isEqualToString:uid]) return;
        NSString *proof = CLDVerifyToken(uid);
        NSURL *server = CLDRemoteMediaURL(CLDServerURL(@"/account/tg/send-video"));
        if (!proof.length || !server || !target.videoURL.length) return;
        CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
        [hud setTitle:CLDLocalized(@"Sending to Telegram…", @"Отправляю в Telegram…", @"Telegramに送信中…") subtitle:nil];
        NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:server];
        req.HTTPMethod = @"POST";
        req.timeoutInterval = 25;
        [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [req setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
        req.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"uid":uid, @"video_url":target.videoURL, @"caption":target.caption} options:0 error:nil];
        [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, __unused NSError *error) {
            NSInteger code = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            id parsed = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSDictionary *result = [parsed isKindOfClass:NSDictionary.class] ? parsed : @{};
            id success = result[@"ok"], fallback = result[@"fallback"];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (code == 200 && [success isEqual:@YES]) {
                    BOOL link = [fallback isEqual:@YES];
                    NSString *title = link ? CLDLocalized(@"Video link sent to Telegram", @"Ссылка на видео отправлена в Telegram", @"動画リンクをTelegramに送信しました")
                        : CLDLocalized(@"Video sent to Telegram", @"Видео отправлено в Telegram", @"動画をTelegramに送信しました");
                    [hud finishWithTitle:title subtitle:nil];
                } else if (code == 401) {
                    if ([CLDVerifyToken(uid) isEqualToString:proof]) CLDVerifyForget(uid);
                    [hud failWithTitle:CLDLocalized(@"Verify your TikTok account", @"Подтверди аккаунт TikTok", @"TikTokアカウントを認証してください")];
                } else if (code == 400 && [result[@"error"] isEqual:@"tg_not_linked"])
                    [hud failWithTitle:CLDLocalized(@"Link Telegram in KyoTok settings", @"Привяжи Telegram в настройках KyoTok", @"KyoTokの設定でTelegramを連携してください")];
                else [hud failWithTitle:CLDLocalized(@"Could not send to Telegram", @"Не удалось отправить в Telegram", @"Telegramに送信できませんでした")];
            });
        }] resume];
    });
}

static void CLDPickDownloadPhotos(CLDDownloadTarget *target, UIViewController *host) {
    NSArray<NSArray<NSString *> *> *photos = target.photos;
    if (photos.count == 1) {
        [CLDDownloader.shared downloadPhotos:photos post:target.awemeID positions:@[@0] caption:target.caption];
        return;
    }
    if (!host) return;
    NSMutableArray<NSString *> *thumbs = [NSMutableArray arrayWithCapacity:photos.count];
    for (NSArray<NSString *> *urls in photos) [thumbs addObject:urls.lastObject];
    NSString *format = CLDLocalized(@"Photos in this post: %lu", @"Фото в публикации: %lu", @"投稿内の写真：%lu枚");
    [CLDSheet showPhotoPickerFrom:host title:CLDLocalized(@"Choose photos", @"Выбери фото", @"写真を選択")
                        subtitle:[NSString stringWithFormat:format, (unsigned long)photos.count]
                       thumbURLs:thumbs doneTitle:CLDDownloadTitle() onDone:^(NSIndexSet *picked) {
        if (!CLDDownloadsOn()) return;
        NSMutableArray *selected = [NSMutableArray array];
        NSMutableArray *positions = [NSMutableArray array];
        [picked enumerateIndexesUsingBlock:^(NSUInteger i, __unused BOOL *stop) {
            if (i < photos.count) { [selected addObject:photos[i]]; [positions addObject:@(i)]; }
        }];
        if (selected.count) [CLDDownloader.shared downloadPhotos:selected post:target.awemeID positions:positions caption:target.caption];
    }];
}

static BOOL CLDShowDownloadMenu(CLDDownloadTarget *target, UIWindow *window, dispatch_block_t native) {
    UIViewController *host = CLDDownloadPresenter(window);
    if (!host || !target || !CLDDownloadsOn()) return NO;
    NSMutableArray<NSString *> *actions = [NSMutableArray array], *symbols = [NSMutableArray array];
    NSMutableArray<dispatch_block_t> *handlers = [NSMutableArray array];
    void (^add)(NSString *, NSString *, dispatch_block_t) = ^(NSString *title, NSString *symbol, dispatch_block_t action) {
        [actions addObject:title]; [symbols addObject:symbol]; [handlers addObject:[action copy]];
    };
    __weak UIWindow *origin = window;
    if (target.photos.count) add(CLDLocalized(@"Photos", @"Фото", @"写真"), @"photo.on.rectangle", ^{
        CLDPickDownloadPhotos(target, CLDDownloadPresenter(origin));
    });
    if (target.videoURL.length) add(CLDLocalized(@"Video", @"Видео", @"動画"), @"film", ^{
        [CLDDownloader.shared downloadVideoFromAweme:target.aweme];
    });
    if (target.audio || target.videoURL.length) add(CLDLocalized(@"Audio", @"Аудио", @"音声"), @"music.note", ^{
        [CLDDownloader.shared downloadAudioFromAweme:target.aweme];
    });
    if (target.videoURL.length) add(CLDLocalized(@"Send video to Telegram", @"Отправить видео в Telegram", @"動画をTelegramに送信"), @"paperplane.fill", ^{
        UIViewController *presenter = CLDDownloadPresenter(origin);
        if (presenter) CLDSendVideoToTelegram(target, presenter);
    });
    if (target.videoURL.length && target.awemeID.length) add(CLDLocalized(@"Watch Party", @"Совместный просмотр", @"同時視聴"), @"person.2.fill", ^{
        [CLDWatchPartyHelper presentFrom:CLDDownloadPresenter(origin) awemeID:target.awemeID];
    });
    add(CLDLocalized(@"Downloads and library", @"Загрузки и медиатека", @"ダウンロードとライブラリ"), @"tray.full", ^{
        [CLDDownloader.shared presentLibraryFrom:CLDDownloadPresenter(origin)];
    });
    if (native) add(CLDLocalized(@"Download with TikTok", @"Скачать через TikTok", @"TikTokでダウンロード"), @"arrow.down.circle", native);
    __block BOOL picked = NO;
    [CLDSheet showActionsFrom:host title:CLDDownloadTitle() subtitle:nil actions:actions symbols:symbols destructive:-1 onPick:^(NSInteger i) {
        if (picked || i < 0 || i >= (NSInteger)handlers.count || !CLDDownloadPresenter(origin)) return;
        picked = YES;
        if (native && i == (NSInteger)handlers.count - 1) { handlers[(NSUInteger)i](); return; }
        if (!CLDDownloadsOn()) return;
        if (target.awemeID.length && ![CLDDownloadAwemeID(target.aweme) isEqualToString:target.awemeID]) return;
        handlers[(NSUInteger)i]();
    }];
    return [host.presentedViewController isKindOfClass:CLDSheet.class];
}

static BOOL CLDInterceptShare(id channel, dispatch_block_t native) {
    if (!NSThread.isMainThread || !CLDDownloadsOn()) return NO;
    AWEAwemeModel *aweme = CLDSharedAweme(channel);
    BOOL photoOnly = [channel isKindOfClass:objc_getClass("AWEDownloadPhotoAlbumShareChannel")];
    CLDDownloadTarget *target = CLDDownloadTargetForAweme(aweme, photoOnly);
    UIWindow *window = [CLDDownloader topViewController].viewIfLoaded.window;
    if (!target || !CLDDownloadPresenter(window)) return NO;
    __weak UIWindow *origin = window;
    __block BOOL usedNative = NO, showed = NO;
    dispatch_block_t fallback = ^{
        if (usedNative) return;
        usedNative = YES;
        AWEAwemeModel *current = CLDSharedAweme(channel);
        if (!current || (target.awemeID.length ? ![CLDDownloadAwemeID(current) isEqualToString:target.awemeID] : current != aweme)) return;
        @try { native(); } @catch (__unused NSException *e) { CLDLog(@"native download interrupted"); }
    };
    dispatch_block_t show = ^{
        if (showed) return;
        showed = YES;
        @try { if (CLDShowDownloadMenu(target, origin, fallback)) return; } @catch (__unused NSException *e) {}
        fallback();
    };
    id panel = CLDSafeKV(channel, @"shareView");
    SEL dismiss = NSSelectorFromString(@"dismissAnimated:completion:");
    @try {
        if ([panel respondsToSelector:dismiss]) ((void (*)(id, SEL, BOOL, dispatch_block_t))objc_msgSend)(panel, dismiss, YES, show);
        else show();
    } @catch (__unused NSException *e) { show(); }
    return YES;
}

%hook AWEDownloadShareChannel
- (void)shareWithCompletion:(id)completion {
    BOOL handled = NO;
    @try {
        // The native callback may still be a stack block. Copy it before the menu outlives this call.
        id callback = [completion copy];
        handled = CLDInterceptShare(self, ^{ %orig(callback); });
    } @catch (__unused NSException *e) {}
    if (!handled) %orig;
}
%end

%hook AWEDownloadPhotoAlbumShareChannel
- (void)shareWithCompletion:(id)completion {
    BOOL handled = NO;
    @try {
        id callback = [completion copy];
        handled = CLDInterceptShare(self, ^{ %orig(callback); });
    } @catch (__unused NSException *e) {}
    if (!handled) %orig;
}
%end

%hook TTKDownloadNowShareChannel
- (void)shareWithCompletion:(id)completion {
    BOOL handled = NO;
    @try {
        id callback = [completion copy];
        handled = CLDInterceptShare(self, ^{ %orig(callback); });
    } @catch (__unused NSException *e) {}
    if (!handled) %orig;
}
%end

static const void *kStoryTileKey = &kStoryTileKey;
static void CLDRemoveStoryTile(UIViewController *controller);

static NSArray<UIView *> *CLDShareRows(UIView *root) {
    Class rowCls = objc_getClass("AWENShareRowView");
    NSMutableArray *out = [NSMutableArray array], *level = [NSMutableArray arrayWithObject:root];
    for (int d = 0; d < 12 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) {
            if (rowCls && [v isKindOfClass:rowCls]) { [out addObject:v]; continue; }
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
    return out;
}

static AWEAwemeModel *CLDPanelAweme(NSArray<UIView *> *rows) {
    for (UIView *row in rows) {
        NSArray *items = nil;
        @try { items = CLDSafeKV(row, @"items"); } @catch (__unused NSException *e) {}
        for (id item in [items isKindOfClass:NSArray.class] ? items : @[]) {
            id ch = nil;
            @try { ch = CLDSafeKV(item, @"delegate"); } @catch (__unused NSException *e) {}
            AWEAwemeModel *a = ch ? CLDSharedAweme(ch) : nil;
            if (a) return a;
        }
    }
    return nil;
}

static BOOL CLDIsDownloadTitle(NSString *t) {
    NSString *s = [[t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] lowercaseString];
    return [@[@"скачать", @"сохранить видео", @"сохранить фото", @"download", @"save video", @"save photo",
              @"ダウンロード", @"動画を保存", @"写真を保存", @"завантажити", @"зберегти відео", @"спампаваць", @"захаваць відэа"] containsObject:s ?: @""];
}
static BOOL CLDPanelHasDownload(NSArray<UIView *> *rows) {
    for (UIView *row in rows) {
        NSArray *items = nil;
        @try { items = CLDSafeKV(row, @"items"); } @catch (__unused NSException *e) {}
        for (id item in [items isKindOfClass:NSArray.class] ? items : @[]) {
            id ch = nil;
            @try { ch = CLDSafeKV(item, @"delegate"); } @catch (__unused NSException *e) {}
            NSString *cn = ch ? NSStringFromClass([ch class]) : @"";
            if ([cn containsString:@"Download"] || [cn containsString:@"SaveVideo"] || [cn containsString:@"SaveAlbum"] || [cn containsString:@"SaveLocal"]) return YES;
            for (NSString *k in @[@"title", @"name", @"text"]) {
                id tt = nil;
                @try { tt = CLDSafeKV(item, k); } @catch (__unused NSException *e) {}
                if ([tt isKindOfClass:NSString.class] && CLDIsDownloadTitle(tt)) return YES;
            }
        }
        for (UIView *c in row.subviews) {
            UILabel *l = nil;
            @try { l = CLDSafeKV(c, @"titleLabel"); } @catch (__unused NSException *e) {}
            if ([l isKindOfClass:UILabel.class] && CLDIsDownloadTitle(l.text) && ![c isKindOfClass:objc_getClass("CLDStoryTile")]) return YES;
        }
    }
    return NO;
}

@interface CLDStoryTile : UIControl
@property (nonatomic, strong) AWEAwemeModel *aweme;
@property (nonatomic, weak) UIViewController *panel;
@property (nonatomic, weak) UIScrollView *adjustedRow;
@property (nonatomic) CGFloat originalSpace;
@property (nonatomic) CGFloat appliedSpace;
@property (nonatomic) BOOL adjustsInset;
- (void)restoreRoom;
- (void)reserveRoom:(CGFloat)room inRow:(UIScrollView *)row inset:(BOOL)inset;
@end
@implementation CLDStoryTile
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingsChanged:)
                                                    name:CLDSettingsDidChangeNotification object:nil];
    }
    return self;
}
- (void)settingsChanged:(__unused NSNotification *)note {
    if (CLDDownloadsOn()) return;
    __weak CLDStoryTile *weakTile = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        CLDStoryTile *tile = weakTile;
        UIViewController *panel = tile.panel;
        if (panel && !CLDDownloadsOn() && objc_getAssociatedObject(panel, kStoryTileKey) == tile) CLDRemoveStoryTile(panel);
    });
}
- (void)restoreRoom {
    UIScrollView *row = self.adjustedRow;
    self.adjustedRow = nil;
    if (!row) return;
    if (self.adjustsInset) {
        UIEdgeInsets existing = row.contentInset;
        if (fabs(existing.left - self.appliedSpace) > 0.5) return;
        BOOL leading = row.contentOffset.x <= -row.adjustedContentInset.left + 1;
        existing.left = self.originalSpace;
        row.contentInset = existing;
        if (leading) row.contentOffset = CGPointMake(-row.adjustedContentInset.left, row.contentOffset.y);
    } else if (fabs(row.contentSize.width - self.appliedSpace) <= 0.5) {
        row.contentSize = CGSizeMake(self.originalSpace, row.contentSize.height);
    }
}
- (void)reserveRoom:(CGFloat)room inRow:(UIScrollView *)row inset:(BOOL)inset {
    CGFloat current = inset ? row.contentInset.left : row.contentSize.width;
    if (self.adjustedRow == row && self.adjustsInset == inset && fabs(current - self.appliedSpace) <= 0.5 &&
        fabs((inset ? self.originalSpace + room : room) - self.appliedSpace) <= 0.5) return;
    [self restoreRoom];
    CGFloat baseline = inset ? row.contentInset.left : row.contentSize.width;
    if (room <= 0 || (!inset && room <= baseline)) return;
    self.adjustedRow = row;
    self.adjustsInset = inset;
    self.originalSpace = baseline;
    self.appliedSpace = inset ? baseline + room : room;
    if (inset) {
        BOOL leading = row.contentOffset.x <= -row.adjustedContentInset.left + 1;
        UIEdgeInsets margins = row.contentInset;
        margins.left = self.appliedSpace;
        row.contentInset = margins;
        if (leading) row.contentOffset = CGPointMake(-row.adjustedContentInset.left, row.contentOffset.y);
    } else row.contentSize = CGSizeMake(self.appliedSpace, row.contentSize.height);
}
- (void)tapped {
    UIViewController *panel = self.panel;
    UIWindow *window = panel.viewIfLoaded.window;
    if (!window || !CLDDownloadsOn() || !self.aweme) return;
    AWEAwemeModel *current = CLDPanelAweme(CLDShareRows(panel.view));
    if (current != self.aweme) return;
    CLDDownloadTarget *target = CLDDownloadTargetForAweme(current, NO);
    if (!target) return;
    self.enabled = NO;
    __weak UIWindow *origin = window;
    dispatch_block_t present = ^{ CLDShowDownloadMenu(target, origin, nil); };
    if (panel.presentingViewController) [panel dismissViewControllerAnimated:YES completion:present];
    else { present(); self.enabled = YES; }
}
@end

static void CLDRemoveStoryTile(UIViewController *controller) {
    CLDStoryTile *tile = objc_getAssociatedObject(controller, kStoryTileKey);
    objc_setAssociatedObject(controller, kStoryTileKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [tile restoreRoom];
    [tile removeFromSuperview];
}

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static void CLDAddStoryTile(UIViewController *vc) {
    if (!CLDDownloadsOn() || !vc.view.window) { CLDRemoveStoryTile(vc); return; }
    NSArray<UIView *> *rows = CLDShareRows(vc.view);
    if (CLDPanelHasDownload(rows)) {
        CLDRemoveStoryTile(vc);
        return;
    }
    UIView *row = nil;
    for (UIView *r in rows) {
        if (!r.window || r.hidden) continue;
        if (!row || [r convertRect:r.bounds toView:nil].origin.y > [row convertRect:row.bounds toView:nil].origin.y) row = r;
    }
    if (!row) { CLDRemoveStoryTile(vc); return; }
    UICollectionViewCell *last = nil;
    for (UIView *c in row.subviews)
        if ([c isKindOfClass:UICollectionViewCell.class] && !c.hidden && (!last || CGRectGetMaxX(c.frame) > CGRectGetMaxX(last.frame))) last = (UICollectionViewCell *)c;
    if (!last) { CLDRemoveStoryTile(vc); return; }
    AWEAwemeModel *aweme = CLDPanelAweme(rows);
    CLDStoryTile *tile = objc_getAssociatedObject(vc, kStoryTileKey);
    if (tile && (tile.aweme != aweme || tile.superview != row)) {
        CLDRemoveStoryTile(vc);
        tile = nil;
    }
    if (!tile) {
        if (!CLDDownloadTargetForAweme(aweme, NO)) return;
        tile = [[CLDStoryTile alloc] initWithFrame:CGRectZero];
        tile.aweme = aweme;
        tile.panel = vc;
        [tile addTarget:tile action:@selector(tapped) forControlEvents:UIControlEventTouchUpInside];
        UIImageView *ownIcon = nil;
        UILabel *ownTitle = nil;
        @try { ownIcon = CLDSafeKV(last, @"imageView"); ownTitle = CLDSafeKV(last, @"titleLabel"); } @catch (__unused NSException *e) {}
        CGRect iconF = [ownIcon isKindOfClass:UIView.class] ? [ownIcon convertRect:ownIcon.bounds toView:last] : CGRectMake(6, 6, 52, 52);
        UIView *circle = [[UIView alloc] initWithFrame:iconF];
        circle.layer.cornerRadius = iconF.size.width / 2;
        circle.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.22];
        circle.userInteractionEnabled = NO;
        UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.down.to.line"
                                                                          withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:iconF.size.width * 0.42 weight:UIImageSymbolWeightSemibold]]];
        glyph.tintColor = [ownTitle isKindOfClass:UILabel.class] && ownTitle.textColor ? ownTitle.textColor : UIColor.labelColor;
        glyph.center = CGPointMake(iconF.size.width / 2, iconF.size.height / 2);
        [circle addSubview:glyph];
        [tile addSubview:circle];
        UILabel *title = [UILabel new];
        title.text = CLDDownloadTitle();
        title.textAlignment = NSTextAlignmentCenter;
        if ([ownTitle isKindOfClass:UILabel.class]) { title.font = ownTitle.font; title.textColor = ownTitle.textColor; }
        CGRect tf = [ownTitle isKindOfClass:UIView.class] ? [ownTitle convertRect:ownTitle.bounds toView:last] : CGRectMake(0, CGRectGetMaxY(iconF) + 4, last.bounds.size.width, 17);
        title.frame = CGRectMake(0, tf.origin.y, last.bounds.size.width, MAX(17, title.font.lineHeight + 2));
        title.userInteractionEnabled = NO;
        [tile addSubview:title];
        tile.isAccessibilityElement = YES;
        tile.accessibilityLabel = title.text;
        tile.accessibilityTraits = UIAccessibilityTraitButton;
        objc_setAssociatedObject(vc, kStoryTileKey, tile, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDLog(@"story download: tile added");
    }
    CGFloat gap = 4;
    for (UIView *c in row.subviews) if ([c isKindOfClass:UICollectionViewCell.class] && c != last && fabs(CGRectGetMaxX(c.frame) + 4 - last.frame.origin.x) < 12) gap = last.frame.origin.x - CGRectGetMaxX(c.frame);
    CGRect end = last.frame;
    if ([row isKindOfClass:UICollectionView.class]) {
        UICollectionView *cv = (UICollectionView *)row;
        NSInteger sec = cv.numberOfSections - 1;
        NSInteger n = sec >= 0 ? [cv numberOfItemsInSection:sec] : 0;
        UICollectionViewLayoutAttributes *la = n > 0 ? [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:n - 1 inSection:sec]] : nil;
        if (la) end = la.frame;
    }
    if (tile.superview != row) [row addSubview:tile];
    if ([row isKindOfClass:UICollectionView.class]) {
        UICollectionView *cv = (UICollectionView *)row;
        CGRect first = end;
        NSInteger sec0 = cv.numberOfSections > 0 && [cv numberOfItemsInSection:0] > 0 ? 0 : -1;
        UICollectionViewLayoutAttributes *fa = sec0 == 0 ? [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:0 inSection:0]] : nil;
        if (fa) first = fa.frame;
        CGFloat w = last.bounds.size.width, room = w + MAX(0, gap);
        [tile reserveRoom:room inRow:cv inset:YES];
        tile.frame = CGRectMake(CGRectGetMinX(first) - room, first.origin.y, w, last.bounds.size.height);
        return;
    }
    tile.frame = CGRectMake(CGRectGetMaxX(end) + gap, end.origin.y, last.bounds.size.width, last.bounds.size.height);
    if ([row isKindOfClass:UIScrollView.class]) {
        CGFloat need = CGRectGetMaxX(tile.frame) + gap;
        [tile reserveRoom:need inRow:(UIScrollView *)row inset:NO];
    }
}

static BOOL CLDIsDownloadItem(id it) {
    NSMutableArray *names = [NSMutableArray arrayWithObject:NSStringFromClass([it class])];
    for (NSString *k in @[@"channel", @"shareChannel", @"item", @"model"]) {
        @try { id v = CLDSafeKV(it, k); if (v) [names addObject:NSStringFromClass([v class])]; } @catch (__unused NSException *e) {}
    }
    for (NSString *n in names) if ([n containsString:@"Download"] || [n containsString:@"SaveVideo"] || [n containsString:@"SaveLocal"]) return YES;
    return NO;
}

%hook TTKNSharePanelViewController
- (void)applyActionRowItems:(NSArray *)items {
    if (CLDDownloadsOn() && [items isKindOfClass:NSArray.class] && items.count > 1) {
        @try {
            NSUInteger at = [items indexOfObjectPassingTest:^BOOL(id it, __unused NSUInteger i, __unused BOOL *stop) { return CLDIsDownloadItem(it); }];
            if (at != NSNotFound && at > 0) {
                NSMutableArray *m = [items mutableCopy];
                id it = m[at];
                [m removeObjectAtIndex:at];
                [m insertObject:it atIndex:0];
                items = m;
                static int n; if (n++ < 2) CLDLog(@"share panel: download moved to the front (was %lu)", (unsigned long)at);
            }
        } @catch (__unused NSException *e) {}
    }
    %orig(items);
}
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    @try { CLDAddStoryTile((UIViewController *)self); } @catch (__unused NSException *e) {}
}
- (void)viewDidLayoutSubviews {
    %orig;
    @try { if (objc_getAssociatedObject(self, kStoryTileKey)) CLDAddStoryTile((UIViewController *)self); } @catch (__unused NSException *e) {}
}
- (void)viewDidDisappear:(BOOL)animated {
    CLDRemoveStoryTile((UIViewController *)self);
    %orig;
}
%end


%hook AWEAwemeModel
- (BOOL)isGeoBlock {
    return CLDDownloadsOn() ? NO : %orig;
}
- (BOOL)isProhibited {
    return CLDDownloadsOn() ? NO : %orig;
}
- (BOOL)isContentClassified {
    return CLDDownloadsOn() ? NO : %orig;
}
- (NSInteger)preventDownloadType {
    return CLDDownloadsOn() ? 0 : %orig;
}
- (BOOL)disableDownload {
    return CLDDownloadsOn() ? NO : %orig;
}
- (BOOL)preventDownload {
    return CLDDownloadsOn() ? NO : %orig;
}
%end

%hook AWELongVideoControlModel
- (BOOL)allowDownload {
    return CLDDownloadsOn() ? YES : %orig;
}
- (NSInteger)preventDownloadType {
    return CLDDownloadsOn() ? 0 : %orig;
}
%end

%hook AWEUserModel
- (BOOL)preventDownload {
    return CLDDownloadsOn() ? NO : %orig;
}
%end

%hook AWEAwemeStatusModel
- (BOOL)allowShare {
    return CLDDownloadsOn() ? YES : %orig;
}
- (BOOL)allowDownload {
    return CLDDownloadsOn() ? YES : %orig;
}
%end

static BOOL CLDIsCommentImageConfig(id config) {
    Class cls = NSClassFromString(@"AWEMediaDownloadConfigCommentImage");
    return cls && [config isKindOfClass:cls];
}

%hook AWEMediaDownloadConfigCommentImage
- (BOOL)needClientWaterMark {
    return CLDDownloadsOn() ? NO : %orig;
}
- (BOOL)isForbidDownload {
    return CLDDownloadsOn() ? NO : %orig;
}
%end

%hook AWEMediaDownloadConfigCommon
- (id)serverWaterMarkURL {
    return CLDDownloadsOn() && CLDIsCommentImageConfig(self) ? nil : %orig;
}
%end

static const void *kStickerBtnKey = &kStickerBtnKey;

static UIImageView *CLDLargestImageView(UIView *root) {
    UIImageView *best = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:root];
    for (int d = 0; d < 14 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) {
            if (v.hidden || v.alpha < 0.01) continue;
            CGFloat area = v.bounds.size.width * v.bounds.size.height;
            if ([v isKindOfClass:UIImageView.class] && ((UIImageView *)v).image && area > bestArea) { best = (UIImageView *)v; bestArea = area; }
            [next addObjectsFromArray:v.subviews];
        }
        level = next;
    }
    return best;
}

extern void CLDStickerSave(NSURL *url, BOOL asVideo, void (^done)(BOOL ok));
static void CLDCollectURLs(id obj, int depth, NSMutableOrderedSet<NSString *> *out, NSHashTable *seen) {
    if (!obj || depth > 3 || out.count > 40 || [seen containsObject:obj]) return;
    [seen addObject:obj];
    if ([obj isKindOfClass:NSURL.class]) obj = [(NSURL *)obj absoluteString];
    if ([obj isKindOfClass:NSString.class]) { if ([obj hasPrefix:@"http"]) [out addObject:obj]; return; }
    if ([obj isKindOfClass:NSArray.class]) { for (id x in [(NSArray *)obj subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)8, [(NSArray *)obj count]))]) CLDCollectURLs(x, depth + 1, out, seen); return; }
    if ([obj isKindOfClass:UIView.class] || [obj isKindOfClass:NSNumber.class] || [obj isKindOfClass:NSData.class] || [obj isKindOfClass:UIImage.class]) return;
    for (Class c = [obj class]; c && c != NSObject.class && c != UIViewController.class && c != UIResponder.class; c = class_getSuperclass(c)) {
        unsigned n = 0;
        objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned i = 0; i < n && out.count <= 40; i++) {
            const char *attr = property_getAttributes(pl[i]);
            if (!attr || strncmp(attr, "T@", 2) != 0) continue;
            NSString *name = @(property_getName(pl[i]));
            if ([name hasPrefix:@"delegate"] || [name containsString:@"Delegate"] || [name containsString:@"parent"] || [name containsString:@"View"] || [name isEqualToString:@"superclass"]) continue;
            const char *g = strstr(attr, ",G");
            NSString *getter = name;
            if (g) { g += 2; const char *e = strchr(g, ','); getter = e ? [[NSString alloc] initWithBytes:g length:(NSUInteger)(e - g) encoding:NSUTF8StringEncoding] : @(g); }
            id v = getter.length ? CLDSafeKV(obj, getter) : nil;
            CLDCollectURLs(v, depth + 1, out, seen);
        }
        free(pl);
    }
}
static NSURL *CLDStickerFileURL(UIView *panel) {
    NSMutableOrderedSet<NSString *> *urls = [NSMutableOrderedSet orderedSet];
    NSHashTable *seen = [NSHashTable hashTableWithOptions:NSPointerFunctionsOpaqueMemory | NSPointerFunctionsOpaquePersonality];
    for (UIResponder *r = panel; r; r = r.nextResponder) {
        if ([r isKindOfClass:UIViewController.class]) { CLDCollectURLs(r, 0, urls, seen); if (urls.count) break; }
    }
    NSString *video = nil, *any = nil;
    for (NSString *u in urls) {
        NSString *l = u.lowercaseString;
        if ([l containsString:@"avatar"] || [l containsString:@"profile"]) continue;
        if (!video && ([l containsString:@".mp4"] || [l containsString:@"video"] || [l containsString:@"mime_type=video"])) video = u;
        if (!any && ([l containsString:@"sticker"] || [l containsString:@"emoji"] || [l containsString:@"tos-"])) any = u;
    }
    NSString *pick = video ?: any;
    return CLDRemoteMediaURL(pick);
}

static void CLDSaveStickerImage(UIImage *image, CLDDownloadHUD *hud);
extern void CLDStickerSaveFrames(NSArray<UIImage *> *frames, NSArray<NSNumber *> *delays, BOOL asVideo, void (^done)(BOOL ok));
NSArray<UIImage *> *CLDFramesOfImage(id img, NSArray<NSNumber *> **delays);

static NSURL *CLDPanelPlayerURL(CALayer *l, int depth) {
    if ([l isKindOfClass:AVPlayerLayer.class]) {
        AVAsset *a = ((AVPlayerLayer *)l).player.currentItem.asset;
        if ([a isKindOfClass:AVURLAsset.class]) return ((AVURLAsset *)a).URL;
    }
    if (depth <= 0) return nil;
    for (CALayer *s in l.sublayers) { NSURL *u = CLDPanelPlayerURL(s, depth - 1); if (u) return u; }
    return nil;
}
static NSArray<UIImage *> *CLDPanelFrames(UIView *root, NSArray<NSNumber *> **delays, NSString **where) {
    NSArray *best = nil, *bestDelays = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *level = [NSMutableArray arrayWithObject:root];
    for (int d = 0; d < 14 && level.count; d++) {
        NSMutableArray *next = [NSMutableArray array];
        for (UIView *v in level) {
            if (v.hidden || v.alpha < 0.01) continue;
            [next addObjectsFromArray:v.subviews];
            CGFloat area = v.bounds.size.width * v.bounds.size.height;
            if (area < 40 * 40 || area <= bestArea) continue;
            for (NSString *k in @[@"animateImage", @"animatedImage", @"image"]) {
                id img = CLDSafeKV(v, k);
                NSArray *ds = nil;
                NSArray *f = CLDFramesOfImage(img, &ds);
                if (f.count > 1) { best = f; bestDelays = ds; bestArea = area; if (where) *where = NSStringFromClass(v.class); break; }
            }
        }
        level = next;
    }
    if (delays) *delays = bestDelays;
    return best;
}

static NSString *CLDPanelName(UIView *panel) {
    id owner = [panel.nextResponder isKindOfClass:UIViewController.class] ? panel.nextResponder : panel;
    return NSStringFromClass([owner class]);
}
static void CLDSaveSticker(UIView *panel) {
    if (!panel.window || !CLDDownloadsOn()) return;
    NSURL *player = nil, *file = nil;
    NSArray<UIImage *> *frames = nil;
    NSArray<NSNumber *> *delays = nil;
    NSString *where = nil;
    @try { player = CLDPanelPlayerURL(panel.layer, 14); } @catch (__unused NSException *e) {}
    if (!player.isFileURL) player = CLDRemoteMediaURL(player.absoluteString);
    @try { if (!player) frames = CLDPanelFrames(panel, &delays, &where); } @catch (__unused NSException *e) {}
    @try { if (!player && !frames) file = CLDStickerFileURL(panel); } @catch (__unused NSException *e) {}
    UIImageView *iv = CLDLargestImageView(panel);
    UIImage *picture = frames.firstObject ?: iv.image;
    UIImage *still = picture.images.firstObject ?: picture;
    CLDLog(@"sticker panel: %@, player %@, %lu frames (%@), file %@%@, picture %@ %.0fx%.0f",
           CLDPanelName(panel), player.lastPathComponent ?: @"-", (unsigned long)frames.count, where ?: @"-",
           file.host ?: @"-", file ? [@"/…" stringByAppendingString:file.lastPathComponent ?: @""] : @"",
           iv ? NSStringFromClass(iv.class) : @"-", iv.bounds.size.width, iv.bounds.size.height);
    CLDDownloadHUD *hud = [CLDDownloadHUD showInKeyWindow];
    [hud setTitle:CLDLocalized(@"Saving sticker…", @"Сохраняю стикер…", @"ステッカーを保存中…") subtitle:nil];
    [hud setProgress:-1];
    if (!player && !frames.count && !file) { CLDSaveStickerImage(still, hud); return; }
    void (^done)(BOOL) = ^(BOOL ok) {
        if (ok) {
            [hud finishWithTitle:CLDLocalized(@"Sticker saved", @"Стикер сохранён", @"ステッカーを保存しました") subtitle:nil];
        } else {
            [hud setTitle:CLDLocalized(@"Saving sticker image…", @"Сохраняю изображение стикера…", @"ステッカー画像を保存中…") subtitle:nil];
            CLDSaveStickerImage(still, hud);
        }
    };
    if (frames.count) CLDStickerSaveFrames([frames copy], [delays copy], YES, done);
    else CLDStickerSave(player ?: file, YES, done);
}

static void CLDSaveStickerImage(UIImage *image, CLDDownloadHUD *hud) {
    NSString *failed = CLDLocalized(@"Could not save sticker", @"Не удалось сохранить стикер", @"ステッカーを保存できませんでした");
    if (!image) { [hud failWithTitle:failed]; return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *data = UIImagePNGRepresentation(image);
        if (!data.length) { [hud failWithTitle:failed]; return; }
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
            if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
                [hud failWithTitle:CLDLocalized(@"Photos access denied", @"Нет доступа к Фото", @"写真へのアクセスが許可されていません")];
                return;
            }
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                [[PHAssetCreationRequest creationRequestForAsset] addResourceWithType:PHAssetResourceTypePhoto data:data options:nil];
            } completionHandler:^(BOOL ok, __unused NSError *error) {
                if (ok) [hud finishWithTitle:CLDLocalized(@"Sticker image saved", @"Изображение стикера сохранено", @"ステッカー画像を保存しました") subtitle:nil];
                else [hud failWithTitle:failed];
            }];
        }];
    });
}

static void CLDAddStickerButton(UIView *panel) {
    UIButton *existing = objc_getAssociatedObject(panel, kStickerBtnKey);
    if (!CLDDownloadsOn() || !panel.window) {
        [existing removeFromSuperview];
        objc_setAssociatedObject(panel, kStickerBtnKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (existing) return;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *c = [UIButtonConfiguration filledButtonConfiguration];
    c.title = CLDDownloadTitle();
    c.image = [UIImage systemImageNamed:@"arrow.down.circle.fill"];
    c.imagePadding = 6;
    c.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    c.baseBackgroundColor = [UIColor colorWithWhite:0.12 alpha:0.85];
    c.baseForegroundColor = UIColor.whiteColor;
    b.configuration = c;
    __weak UIView *wp = panel;
    [b addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { UIView *p = wp; if (p) CLDSaveSticker(p); }]
        forControlEvents:UIControlEventTouchUpInside];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [panel addSubview:b];
    [NSLayoutConstraint activateConstraints:@[
        [b.centerXAnchor constraintEqualToAnchor:panel.centerXAnchor],
        [b.topAnchor constraintEqualToAnchor:panel.topAnchor constant:14],
    ]];
    objc_setAssociatedObject(panel, kStickerBtnKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDLog(@"sticker panel: «Скачать» added to %@", CLDPanelName(panel));
}

%hook _TtC17TikTokIMImplSwift34IMStickerDetailPanelViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    @try { CLDAddStickerButton(((UIViewController *)self).view); } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMStickerPreviewPanelViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    @try { CLDAddStickerButton(((UIViewController *)self).view); } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMImagineStickerDetailPanelViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    @try { CLDAddStickerButton(((UIViewController *)self).view); } @catch (__unused NSException *e) {}
}
%end

%hook _TtC17TikTokCommentImpl30CommentStickerPreviewPanelView
- (void)didMoveToWindow {
    %orig;
    @try { CLDAddStickerButton((UIView *)self); } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
