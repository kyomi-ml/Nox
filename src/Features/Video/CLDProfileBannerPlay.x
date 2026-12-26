// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDSafeKV.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <AVFoundation/AVFoundation.h>
#import <stdatomic.h>
#include <stdio.h>
#import "CLDLogger.h"
#import "CLDDownloader.h"
#import "CLDSettings.h"

static BOOL gBannerSuspended;
static atomic_uint_fast64_t gBannerMediaEpoch;

static BOOL CLDBannerEpochIsCurrent(uint_fast64_t epoch) {
    return atomic_load_explicit(&gBannerMediaEpoch, memory_order_acquire) == epoch;
}

static id CLDIvarObject(id obj, const char *name) {
    if (!obj) return nil;
    id accessor = CLDSafeKV(obj, [NSString stringWithUTF8String:name]);
    if (accessor) return accessor;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
    const char *type = iv ? ivar_getTypeEncoding(iv) : NULL;
    return type && type[0] == '@' ? object_getIvar(obj, iv) : nil;
}

static BOOL CLDBannerMayAnimate(void) {
    UIApplication *app = UIApplication.sharedApplication;
    if (gBannerSuspended || app.applicationState != UIApplicationStateActive || !app.protectedDataAvailable ||
        UIAccessibilityIsReduceMotionEnabled() || [CLDSettings.shared storedBoolForKey:@"cld.reduceMotion"]) return NO;
    NSInteger mode = [CLDSettings.shared integerForKey:@"video.profileBanner.motion"];
    return mode == 1 || (mode != 2 && !NSProcessInfo.processInfo.isLowPowerModeEnabled);
}

static BOOL CLDBannerWindowReady(UIWindow *window) {
    return window && window.isKeyWindow && (!window.windowScene ||
        window.windowScene.activationState == UISceneActivationStateForegroundActive);
}

static BOOL CLDBannerVisible(UIView *view) {
    UIWindow *window = view.window;
    if (!CLDBannerWindowReady(window)) return NO;
    CGRect visible = CGRectIntersection([view convertRect:view.bounds toView:window], window.bounds);
    for (UIView *parent = view; parent && parent != window; parent = parent.superview) {
        if (parent.hidden || parent.alpha < 0.05) return NO;
        if (parent.clipsToBounds)
            visible = CGRectIntersection(visible, [parent convertRect:parent.bounds toView:window]);
    }
    return !CGRectIsEmpty(visible) && CGRectGetWidth(visible) >= 40 && CGRectGetHeight(visible) >= 20;
}

static NSURL *CLDBannerWebURL(NSString *value) {
    if (![value isKindOfClass:NSString.class] || !value.length) return nil;
    NSURL *url = [NSURL URLWithString:value];
    NSString *scheme = url.scheme.lowercaseString;
    return url.host.length && ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"]) ? url : nil;
}

static NSString *CLDBannerFile(NSString *aid);

@interface CLDBannerPlayerView : UIView
@property (nonatomic, strong) AVQueuePlayer *player;
@property (nonatomic, strong) AVPlayerLooper *looper;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *aid;
@property (nonatomic) NSUInteger playbackGeneration;
@property (nonatomic) BOOL waitingForDisplay;
@property (nonatomic, strong) id pendingLoad;
- (void)resetPlayback;
@end
@implementation CLDBannerPlayerView
+ (Class)layerClass { return AVPlayerLayer.class; }
static NSString *CLDBannerUA(void) {
    return [NSString stringWithFormat:@"com.zhiliaoapp.musically/%@ (iPhone; iOS %@; Scale/3.00)",
            NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"] ?: @"47.9.0", UIDevice.currentDevice.systemVersion];
}
- (void)playURL:(NSString *)u {
    if (!CLDBannerWindowReady(self.window) || !CLDBannerMayAnimate()) return;
    if ([u isEqualToString:self.url] && self.player) { [self resume]; return; }
    BOOL local = [u hasPrefix:@"/"];
    NSURL *addr = local ? [NSURL fileURLWithPath:u] : CLDBannerWebURL(u);
    if (!addr) return;
    [self resetPlayback];
    self.url = u;
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:addr options:local ? nil : @{ @"AVURLAssetHTTPHeaderFieldsKey": @{ @"User-Agent": CLDBannerUA() } }];
    AVPlayerItem *item = [AVPlayerItem playerItemWithAsset:asset];
    self.player = [AVQueuePlayer queuePlayerWithItems:@[]];
    self.player.muted = YES;
    self.player.preventsDisplaySleepDuringVideoPlayback = NO;
    self.looper = [AVPlayerLooper playerLooperWithPlayer:self.player templateItem:item];
    AVPlayerLayer *pl = (AVPlayerLayer *)self.layer;
    pl.videoGravity = AVLayerVideoGravityResizeAspectFill;
    pl.player = self.player;
    self.alpha = 0;
    [self resume];
}
- (void)revealWhenReady:(int)n generation:(NSUInteger)generation {
    if (generation != self.playbackGeneration) return;
    if (!self.player || !CLDBannerWindowReady(self.window) || !CLDBannerMayAnimate()) {
        self.waitingForDisplay = NO;
        return;
    }
    AVPlayerLayer *pl = (AVPlayerLayer *)self.layer;
    if (pl.isReadyForDisplay) {
        self.waitingForDisplay = NO;
        [UIView animateWithDuration:0.2 animations:^{ self.alpha = 1; }];
        static int ok; if (ok++ < 3) CLDLog(@"profile banner: preview playing");
        return;
    }
    AVPlayerItem *it = self.player.currentItem;
    if (it.status == AVPlayerItemStatusFailed || n > 100) {
        static int bad; if (bad++ < 4) CLDLog(@"profile banner: preview failed (%@)", it.error.localizedDescription ?: @"timeout");
        NSString *failedCache = it.status == AVPlayerItemStatusFailed ? CLDBannerFile(self.aid) : nil;
        if (failedCache && [self.url isEqualToString:failedCache])
            [NSFileManager.defaultManager removeItemAtPath:failedCache error:nil];
        [self resetPlayback];
        return;
    }
    __weak typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [ws revealWhenReady:n + 1 generation:generation];
    });
}
- (void)resume {
    if (!CLDBannerWindowReady(self.window) || !self.player || !CLDBannerMayAnimate()) return;
    if (self.player.timeControlStatus == AVPlayerTimeControlStatusPaused) [self.player play];
    if (self.alpha < 1 && !self.waitingForDisplay) {
        self.waitingForDisplay = YES;
        [self revealWhenReady:0 generation:self.playbackGeneration];
    }
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window) [self resume]; else [self resetPlayback];
}
- (void)resetPlayback {
    self.playbackGeneration++;
    self.waitingForDisplay = NO;
    self.pendingLoad = nil;
    ((AVPlayerLayer *)self.layer).player = nil;
    [self.player pause];
    [self.looper disableLooping];
    self.looper = nil;
    [self.player removeAllItems];
    self.player = nil;
    self.url = nil;
    [self.layer removeAllAnimations];
    self.alpha = 0;
}
- (void)stop {
    [self resetPlayback];
    [self removeFromSuperview];
}
@end

static const void *kBannerPlayerKey = &kBannerPlayerKey;
static const void *kBannerCompKey = &kBannerCompKey;
static const void *kBannerMountKey = &kBannerMountKey;
static const void *kBannerQueuedKey = &kBannerQueuedKey;
@interface CLDBannerCompBox : NSObject
@property (nonatomic, weak) id comp;
+ (instancetype)boxWith:(id)comp;
@end
@implementation CLDBannerCompBox
+ (instancetype)boxWith:(id)comp { CLDBannerCompBox *b = [self new]; b.comp = comp; return b; }
@end

@interface CLDBannerMountState : NSObject
@property (nonatomic, weak) UIView *background;
@end
@implementation CLDBannerMountState
@end

static NSString *CLDBannerCacheDir(void) {
    static NSString *dir;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"kyotok-banners"];
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    });
    return dir;
}
static NSString *CLDBannerFile(NSString *aid) {
    if (![aid isKindOfClass:NSString.class] || !aid.length || aid.length > 30) return nil;
    if ([aid rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location != NSNotFound) return nil;
    return [CLDBannerCacheDir() stringByAppendingPathComponent:[aid stringByAppendingPathExtension:@"mp4"]];
}
static NSString *CLDBannerCached(NSString *aid) {
    NSString *f = CLDBannerFile(aid);
    NSDictionary *at = f ? [NSFileManager.defaultManager attributesOfItemAtPath:f error:nil] : nil;
    return at && [at fileSize] > 4096 ? f : nil;
}
static void CLDBannerTrimCache(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *dir = CLDBannerCacheDir();
    NSMutableArray<NSArray *> *files = [NSMutableArray array];
    for (NSString *n in [fm contentsOfDirectoryAtPath:dir error:nil] ?: @[]) {
        if (![n.pathExtension isEqualToString:@"mp4"]) continue;
        NSString *p = [dir stringByAppendingPathComponent:n];
        NSDate *d = [[fm attributesOfItemAtPath:p error:nil] fileModificationDate] ?: NSDate.distantPast;
        [files addObject:@[d, p]];
    }
    if (files.count <= 16) return;
    [files sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [b[0] compare:a[0]]; }];
    for (NSUInteger i = 16; i < files.count; i++) [fm removeItemAtPath:files[i][1] error:nil];
}
@interface CLDBannerTransfer : NSObject
@property (nonatomic, strong) NSURLSessionDownloadTask *task;
@property (nonatomic, strong) NSMutableArray *callbacks;
@end

@implementation CLDBannerTransfer
@end

static NSMutableDictionary<NSString *, CLDBannerTransfer *> *gBannerLoads;

static void CLDBannerFetch(NSString *aid, NSString *url, void (^done)(NSString *path)) {
    NSString *dest = CLDBannerFile(aid);
    NSURL *source = CLDBannerWebURL(url);
    if (!dest || !source || !CLDBannerMayAnimate()) { done(nil); return; }
    if (!gBannerLoads) gBannerLoads = [NSMutableDictionary dictionary];
    CLDBannerTransfer *existing = gBannerLoads[aid];
    if (existing) { [existing.callbacks addObject:[done copy]]; return; }
    CLDBannerTransfer *transfer = [CLDBannerTransfer new];
    transfer.callbacks = [NSMutableArray arrayWithObject:[done copy]];
    gBannerLoads[aid] = transfer;
    uint_fast64_t epoch = atomic_load_explicit(&gBannerMediaEpoch, memory_order_acquire);
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *c = NSURLSessionConfiguration.defaultSessionConfiguration;
        c.HTTPAdditionalHeaders = @{ @"User-Agent": CLDBannerUA() };
        c.timeoutIntervalForRequest = 20;
        c.HTTPMaximumConnectionsPerHost = 4;
        session = [NSURLSession sessionWithConfiguration:c];
    });
    __weak CLDBannerTransfer *weakTransfer = transfer;
    transfer.task = [session downloadTaskWithURL:source completionHandler:^(NSURL *tmp, NSURLResponse *r, NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        NSString *staged = nil;
        if (tmp && !e && code >= 200 && code < 300 &&
            CLDBannerEpochIsCurrent(epoch)) {
            NSString *part = [dest stringByAppendingFormat:@".%@.part", NSUUID.UUID.UUIDString];
            if ([NSFileManager.defaultManager moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:part] error:nil]) staged = part;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            CLDBannerTransfer *finished = weakTransfer;
            BOOL current = finished && gBannerLoads[aid] == finished && CLDBannerEpochIsCurrent(epoch);
            NSString *ready = nil;
            if (current) {
                [gBannerLoads removeObjectForKey:aid];
                finished.task = nil;
                if (staged && CLDBannerMayAnimate()) {
                    NSDictionary *metadata = [NSFileManager.defaultManager attributesOfItemAtPath:staged error:nil];
                    if ([metadata fileSize] > 4096 && rename(staged.fileSystemRepresentation, dest.fileSystemRepresentation) == 0) {
                        ready = dest;
                        CLDBannerTrimCache();
                    }
                }
            }
            if (staged && !ready) [NSFileManager.defaultManager removeItemAtPath:staged error:nil];
            if (!current) return;
            for (void (^callback)(NSString *) in finished.callbacks) callback(ready);
        });
    }];
    transfer.task.priority = NSURLSessionTaskPriorityHigh;
    [transfer.task resume];
}

static NSMutableDictionary<NSString *, id> *gBannerPosts;
static NSMutableDictionary<NSString *, NSObject *> *gBannerLookups;
static NSHashTable *gBannerComponents;
static void CLDBannerInline(id comp);
static CLDBannerMountState *CLDBannerMount(id component) {
    return component ? objc_getAssociatedObject(component, kBannerMountKey) : nil;
}
static void CLDBannerClear(id component) {
    if (!component) return;
    CLDBannerPlayerView *player = objc_getAssociatedObject(component, kBannerPlayerKey);
    [player stop];
    if (player) objc_setAssociatedObject(component, kBannerPlayerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDBannerStopAll(void) {
    atomic_fetch_add_explicit(&gBannerMediaEpoch, 1, memory_order_acq_rel);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    NSArray<CLDBannerTransfer *> *transfers = gBannerLoads.allValues;
    [gBannerLoads removeAllObjects];
    for (CLDBannerTransfer *transfer in transfers) [transfer.task cancel];
    [gBannerLookups removeAllObjects];
    [gBannerPosts removeAllObjects];
    for (id component in gBannerComponents.allObjects) {
        objc_setAssociatedObject(component, kBannerQueuedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDBannerClear(component);
    }
}

static void CLDBannerQueueInline(id component, NSTimeInterval delay) {
    id mount = CLDBannerMount(component);
    if (!mount || !CLDBannerMayAnimate() || objc_getAssociatedObject(component, kBannerQueuedKey) == mount) return;
    objc_setAssociatedObject(component, kBannerQueuedKey, mount, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    uint_fast64_t epoch = atomic_load_explicit(&gBannerMediaEpoch, memory_order_acquire);
    __weak id weakComponent = component;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id c = weakComponent;
        if (!c || CLDBannerMount(c) != mount || objc_getAssociatedObject(c, kBannerQueuedKey) != mount ||
            !CLDBannerEpochIsCurrent(epoch)) return;
        objc_setAssociatedObject(c, kBannerQueuedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDBannerInline(c);
    });
}
static void CLDBannerPlacePlayer(CLDBannerPlayerView *player, UIView *banner) {
    UIView *poster = CLDIvarObject(banner, "$__lazy_storage_$_imageView");
    if (![poster isKindOfClass:UIView.class] || ![poster isDescendantOfView:banner] ||
        poster.bounds.size.width < 40 || poster.bounds.size.height < 20) {
        poster = nil;
        for (UIView *view in banner.subviews) {
            if ([view isKindOfClass:UIImageView.class] && ((UIImageView *)view).image &&
                view.bounds.size.width >= banner.bounds.size.width * 0.8) { poster = view; break; }
        }
    }
    CGRect area = banner.bounds;
    CGFloat stripHeight = MIN(area.size.height, round(area.size.width * 0.62));
    BOOL followsPoster = poster && poster.bounds.size.height <= stripHeight * 1.15;
    UIView *host = followsPoster ? poster.superview : banner;
    UIView *above = poster.superview == host ? poster : nil;
    if (above && (player.superview != host || [host.subviews indexOfObject:player] != [host.subviews indexOfObject:above] + 1))
        [host insertSubview:player aboveSubview:above];
    else if (!above && player.superview != host) [host insertSubview:player atIndex:0];
    if (!CGAffineTransformIsIdentity(player.transform)) player.transform = CGAffineTransformIdentity;
    if (followsPoster) {
        player.bounds = poster.bounds;
        player.center = poster.center;
        player.layer.cornerRadius = poster.layer.cornerRadius;
        player.autoresizingMask = poster.autoresizingMask;
    } else {
        area.size.height = stripHeight;
        player.frame = area;
        player.layer.cornerRadius = 0;
        player.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleBottomMargin;
    }
    player.clipsToBounds = YES;
}
static id CLDBannerPostFor(NSString *aid) {
    if (!aid.length) return nil;
    id have = gBannerPosts[aid];
    if (have) return have;
    if (!gBannerLookups) gBannerLookups = [NSMutableDictionary dictionary];
    if (gBannerLookups[aid]) return nil;
    Class mgr = NSClassFromString(@"AWEAwemeManager");
    SEL req = NSSelectorFromString(@"requestAwemeItemWithID:completion:");
    if (![mgr respondsToSelector:req]) return nil;
    NSObject *lookup = [NSObject new];
    gBannerLookups[aid] = lookup;
    void (^done)(id, id) = ^(id a, __unused id b) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (gBannerLookups[aid] != lookup) return;
            [gBannerLookups removeObjectForKey:aid];
            Class am = NSClassFromString(@"AWEAwemeModel");
            if (![a isKindOfClass:am]) return;
            if (!gBannerPosts) gBannerPosts = [NSMutableDictionary dictionary];
            if (gBannerPosts.count >= 32) [gBannerPosts removeObjectForKey:gBannerPosts.allKeys.firstObject];
            gBannerPosts[aid] = a;
            for (id component in gBannerComponents.allObjects) CLDBannerQueueInline(component, 0);
        });
    };
    @try {
        ((void (*)(id, SEL, id, id))objc_msgSend)(mgr, req, aid, done);
    } @catch (__unused NSException *e) {
        if (gBannerLookups[aid] == lookup) [gBannerLookups removeObjectForKey:aid];
    }
    return nil;
}

static BOOL CLDBannerHasNativePreview(UIView *background) {
    static Class preview;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        preview = NSClassFromString(@"_TtC21TikTokUserProfileImpl43TTKProfileBackgroundVideoPreviewContentView") ?:
                  NSClassFromString(@"TTKProfileBackgroundVideoPreviewContentView");
    });
    if (!preview) return NO;
    UIView *container = CLDIvarObject(background, "$__lazy_storage_$_videoContainerView");
    BOOL nested = [container isKindOfClass:UIView.class] && container != background && [container isDescendantOfView:background];
    for (UIView *parent in (nested ? @[background, container] : @[background]))
        for (UIView *view in parent.subviews)
            if ([view isKindOfClass:preview] && CLDBannerVisible(view)) return YES;
    return NO;
}

static void CLDBannerInline(id comp) {
    if (!NSThread.isMainThread) return;
    CLDBannerMountState *mount = CLDBannerMount(comp);
    if (!mount) return;
    @try {
        UIView *bg = CLDIvarObject(comp, "backgroundView");
        CLDBannerCompBox *owner = objc_getAssociatedObject(bg, kBannerCompKey);
        if (mount.background != bg || owner.comp != comp || !CLDBannerVisible(bg) || !CLDBannerMayAnimate() ||
            CLDBannerHasNativePreview(bg)) {
            CLDBannerClear(comp);
            return;
        }
        CLDBannerPlayerView *mine = objc_getAssociatedObject(comp, kBannerPlayerKey);
        id info = CLDIvarObject(comp, "backgroundInfo");
        id vinfo = info ? CLDIvarObject(info, "videoInfo") : nil;
        id aweme = vinfo ? CLDIvarObject(vinfo, "awemeInfo") : nil;
        id aidObj = vinfo ? CLDSafeKV(vinfo, @"awemeId") : nil;
        NSString *aid = [aidObj isKindOfClass:NSString.class] ? aidObj : nil;
        Class awemeCls = NSClassFromString(@"AWEAwemeModel");
        if (!aid.length && aweme && [aweme isKindOfClass:awemeCls]) {
            id a2 = CLDSafeKV(aweme, @"awemeId");
            if ([a2 isKindOfClass:NSString.class]) aid = a2;
        }
        if (mine && !((mine.aid == nil && aid == nil) || [mine.aid isEqualToString:aid])) {
            CLDBannerClear(comp);
            mine = nil;
        }
        NSString *cached = CLDBannerCached(aid);
        if (!cached && !aweme && aid.length) {
            aweme = CLDBannerPostFor(aid);
            if (!aweme) return;
        }
        if (!cached && (!aweme || !awemeCls || ![aweme isKindOfClass:awemeCls])) {
            CLDBannerClear(comp);
            return;
        }
        NSString *u = cached;
        if (!u) @try {
            id video = [aweme valueForKey:@"video"];
            for (NSString *k in @[@"playURL", @"h264URL", @"playLowBitURL"]) {
                id m = [video respondsToSelector:NSSelectorFromString(k)] ? [video valueForKey:k] : nil;
                for (NSString *lk in @[@"originURLList", @"URLList"]) {
                    id l = [m respondsToSelector:NSSelectorFromString(lk)] ? [m valueForKey:lk] : nil;
                    if ([l isKindOfClass:NSArray.class]) for (id x in l) if (CLDBannerWebURL(x)) { u = x; break; }
                    if (u) break;
                }
                if (u) break;
            }
        } @catch (__unused NSException *e) {}
        if (!u) u = [CLDDownloader noWatermarkURLForAweme:aweme];
        if (![u hasPrefix:@"/"] && !CLDBannerWebURL(u)) { CLDBannerClear(comp); return; }
        if (!mine) {
            mine = [[CLDBannerPlayerView alloc] initWithFrame:bg.bounds];
            mine.userInteractionEnabled = NO;
            objc_setAssociatedObject(comp, kBannerPlayerKey, mine, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        CLDBannerPlacePlayer(mine, bg);
        objc_setAssociatedObject(bg, kBannerCompKey, [CLDBannerCompBox boxWith:comp], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if ([u hasPrefix:@"/"] || !aid.length) { mine.aid = aid; [mine playURL:u]; }
        else if (![mine.aid isEqualToString:aid] || !mine.player) {
            if (mine.pendingLoad == mount) return;
            mine.aid = aid;
            mine.pendingLoad = mount;
            __weak CLDBannerPlayerView *wm = mine;
            __weak id weakComponent = comp;
            NSString *stream = u, *want = aid;
            CLDBannerFetch(aid, u, ^(NSString *path) {
                CLDBannerPlayerView *m = wm;
                id owner = weakComponent;
                if (!m || !owner || m.pendingLoad != mount || CLDBannerMount(owner) != mount ||
                    ![m.aid isEqualToString:want] || objc_getAssociatedObject(owner, kBannerPlayerKey) != m) return;
                m.pendingLoad = nil;
                UIView *host = CLDIvarObject(owner, "backgroundView");
                if (host == mount.background && [m isDescendantOfView:host] && CLDBannerVisible(host) &&
                    !CLDBannerHasNativePreview(host))
                    [m playURL:path ?: stream];
            });
        }
        static int n; if (n++ < 3) CLDLog(@"profile banner: inline muted player");
    } @catch (__unused NSException *e) {}
}

%group Banner
%hook TTKProfileBackGroundComponent
- (void)updateUI {
    %orig;
    if (!NSThread.isMainThread) return;
    UIView *background = CLDIvarObject(self, "backgroundView");
    if (![background isKindOfClass:UIView.class]) {
        objc_setAssociatedObject(self, kBannerMountKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CLDBannerClear(self);
        return;
    }
    CLDBannerMountState *mount = CLDBannerMount(self);
    CLDBannerCompBox *owner = objc_getAssociatedObject(background, kBannerCompKey);
    if (!mount || mount.background != background || owner.comp != self) {
        mount = [CLDBannerMountState new];
        mount.background = background;
        objc_setAssociatedObject(self, kBannerMountKey, mount, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(background, kBannerCompKey, [CLDBannerCompBox boxWith:self], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [gBannerComponents addObject:self];
    CLDBannerQueueInline(self, 0.08);
}
- (void)componentUnmount {
    objc_setAssociatedObject(self, kBannerMountKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    void (^clear)(void) = ^{
        if (CLDBannerMount(self)) return;
        [gBannerComponents removeObject:self];
        CLDBannerClear(self);
    };
    if (NSThread.isMainThread) clear();
    else dispatch_async(dispatch_get_main_queue(), clear);
    %orig;
}
%end

%hook TTKProfileBackgroundView
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    id comp = ((CLDBannerCompBox *)objc_getAssociatedObject(v, kBannerCompKey)).comp;
    if (!comp || CLDIvarObject(comp, "backgroundView") != v) return;
    if (v.window) CLDBannerQueueInline(comp, 0.08);
    else CLDBannerClear(comp);
}
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    id comp = ((CLDBannerCompBox *)objc_getAssociatedObject(v, kBannerCompKey)).comp;
    if (!comp || (CLDIvarObject(comp, "backgroundView") != v)) return;
    if (!CLDBannerVisible(v) || !CLDBannerMayAnimate() || CLDBannerHasNativePreview(v)) { CLDBannerClear(comp); return; }
    CLDBannerPlayerView *mine = objc_getAssociatedObject(comp, kBannerPlayerKey);
    if (mine && [mine isDescendantOfView:v]) CLDBannerPlacePlayer(mine, v);
    else CLDBannerQueueInline(comp, 0.08);
}
%end
%end

BOOL CLDModDisabled(void);
static BOOL CLDBannerCanHook(Class component, SEL name) {
    Method method = class_getInstanceMethod(component, name);
    if (!method || method_getNumberOfArguments(method) != 2) return NO;
    char encoding[8] = {0};
    method_getReturnType(method, encoding, sizeof(encoding));
    return encoding[0] == 'v';
}

%ctor {
    if (CLDModDisabled()) return;
    Class c = objc_getClass("TTKProfileBackGroundComponent") ?: objc_getClass("_TtC25TikTokProfilePlatformImpl29TTKProfileBackGroundComponent");
    Class v = objc_getClass("_TtC25TikTokProfilePlatformImpl24TTKProfileBackgroundView");
    if (!c || ![v isSubclassOfClass:UIView.class] || !CLDBannerCanHook(c, @selector(updateUI)) ||
        !CLDBannerCanHook(c, @selector(componentUnmount))) return;
    gBannerComponents = [NSHashTable weakObjectsHashTable];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, UIAccessibilityReduceMotionStatusDidChangeNotification,
                                      NSProcessInfoPowerStateDidChangeNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if (gBannerSuspended) return;
            if (!CLDBannerMayAnimate()) { CLDBannerStopAll(); return; }
            for (id component in gBannerComponents.allObjects) CLDBannerQueueInline(component, 0.08);
        }];
    }
    for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                      UIApplicationProtectedDataWillBecomeUnavailable]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            if (gBannerSuspended) return;
            gBannerSuspended = YES;
            CLDBannerStopAll();
        }];
    }
    for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIApplicationProtectedDataDidBecomeAvailable]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            UIApplication *app = UIApplication.sharedApplication;
            if (app.applicationState != UIApplicationStateActive || !app.protectedDataAvailable) return;
            gBannerSuspended = NO;
            for (id component in gBannerComponents.allObjects) CLDBannerQueueInline(component, 0.12);
        }];
    }
    %init(Banner, TTKProfileBackGroundComponent = c, TTKProfileBackgroundView = v);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
