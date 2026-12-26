// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDFiles.h"
#import "CLDLogger.h"
#import "CLDTheme.h"


static NSString *const kCommentFile = @"comments.bg";
static NSString *const kCommentShade = @"comments.bgShade";
static NSString *const kCommentMotion = @"comments.bgMotion";
static BOOL gCommentActive;

static NSURL *CLDCommentBGURL(void) {
    id name = [CLDSettings.shared objectForKey:kCommentFile];
    if (![name isKindOfClass:NSString.class] || ![name hasPrefix:@"comments-"] || ![name isEqualToString:[name lastPathComponent]]) return nil;
    NSURL *url = [CLDFilesDir(@"background") URLByAppendingPathComponent:name];
    NSNumber *regular = nil, *symbolic = nil, *size = nil;
    [url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil];
    [url getResourceValue:&symbolic forKey:NSURLIsSymbolicLinkKey error:nil];
    [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
    return regular.boolValue && !symbolic.boolValue && size.unsignedLongLongValue > 0 ? url : nil;
}

static BOOL CLDVideoBackground(NSURL *url) {
    return [@[@"mp4", @"mov", @"m4v"] containsObject:url.pathExtension.lowercaseString];
}

static BOOL CLDShouldAnimateBackground(void) {
    NSInteger mode = [CLDSettings.shared integerForKey:kCommentMotion];
    if (mode == 1) return NO;
    if (mode == 2) return YES;
    return !UIAccessibilityIsReduceMotionEnabled() && !NSProcessInfo.processInfo.lowPowerModeEnabled;
}

static UIImage *CLDCommentThumbnail(CGImageSourceRef source, size_t index, size_t limit) {
    NSDictionary *options = @{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
        (id)kCGImageSourceThumbnailMaxPixelSize:@(limit),
        (id)kCGImageSourceCreateThumbnailWithTransform:@YES};
    CGImageRef frame = CGImageSourceCreateThumbnailAtIndex(source, index, (__bridge CFDictionaryRef)options);
    if (!frame) return nil;
    UIImage *image = [UIImage imageWithCGImage:frame];
    CGImageRelease(frame);
    return image;
}

static UIImage *CLDCommentFrames(CGImageSourceRef source) {
    size_t count = CGImageSourceGetCount(source);
    if (count < 2) return nil;
    NSMutableArray<UIImage *> *frames = [NSMutableArray array];
    double duration = 0;
    size_t step = MAX((size_t)1, (count + 23) / 24);
    for (size_t index = 0; index < count; index += step) {
        UIImage *image = CLDCommentThumbnail(source, index, 640);
        if (!image) continue;
        [frames addObject:image];
        NSDictionary *properties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, index, NULL));
        NSDictionary *timing = properties[(id)kCGImagePropertyGIFDictionary] ?: properties[(id)kCGImagePropertyPNGDictionary] ?: properties[@"{WebP}"];
        double delay = [timing[@"UnclampedDelayTime"] doubleValue] ?: [timing[@"DelayTime"] doubleValue];
        duration += (delay > 0.01 ? MIN(delay, 30) : 0.1) * MIN(step, count - index);
    }
    return frames.count > 1 ? [UIImage animatedImageWithImages:frames duration:MAX(duration, 0.1)] : nil;
}

@class CLDCommentBGView;

@interface CLDCommentPaint : NSObject
@property(nonatomic, weak) CLDCommentBGView *owner;
@property(nonatomic, strong) UIColor *color;
@end

@implementation CLDCommentPaint
@end

@interface CLDCommentBGView : UIView
@property(nonatomic, strong) NSURL *loadedURL;
@property(nonatomic) NSUInteger loadGeneration;
@property(nonatomic) BOOL requestedFrames;
@property(nonatomic, strong) UIImageView *image;
@property(nonatomic, strong) UIImage *poster;
@property(nonatomic, strong) UIImage *frames;
@property(nonatomic, strong) AVQueuePlayer *player;
@property(nonatomic, strong) AVPlayerLooper *looper;
@property(nonatomic, strong) AVPlayerLayer *playerLayer;
@property(nonatomic, strong) UIView *veil;
@property(nonatomic, strong) NSHashTable<UIView *> *painted;
- (void)loadURL:(NSURL *)url;
- (void)refreshAppearance;
- (void)discardMedia;
@end

static NSHashTable<CLDCommentBGView *> *gBackgrounds;
static const void *kCommentPaint = &kCommentPaint;
static const void *kArchiveBackdrop = &kArchiveBackdrop;
static const void *kPanelBackdrop = &kPanelBackdrop;

BOOL CLDCommentWallpaperAttached(UIViewController *controller) {
    CLDCommentBGView *backdrop = objc_getAssociatedObject(controller, kPanelBackdrop);
    UIView *root = controller.viewIfLoaded;
    return root.window && backdrop.superview && [backdrop isDescendantOfView:root];
}

static void CLDApplyCommentPaint(UIView *view, CLDCommentBGView *owner) {
    CLDCommentPaint *paint = objc_getAssociatedObject(view, kCommentPaint);
    if (paint && (!owner || paint.owner != owner)) {
        if ([view.backgroundColor isEqual:UIColor.clearColor]) view.backgroundColor = paint.color;
        objc_setAssociatedObject(view, kCommentPaint, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        paint = nil;
    }
    if (!owner || !view.backgroundColor || [view.backgroundColor isEqual:UIColor.clearColor]) return;
    if (!paint) {
        paint = [CLDCommentPaint new];
        paint.owner = owner;
        objc_setAssociatedObject(view, kCommentPaint, paint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [owner.painted addObject:view];
    }
    paint.color = view.backgroundColor;
    view.backgroundColor = UIColor.clearColor;
}

@implementation CLDCommentBGView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;
        self.painted = [NSHashTable weakObjectsHashTable];
        self.image = [[UIImageView alloc] initWithFrame:self.bounds];
        self.image.contentMode = UIViewContentModeScaleAspectFill;
        self.image.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:self.image];
        self.veil = [[UIView alloc] initWithFrame:self.bounds];
        self.veil.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:self.veil];
        if (!gBackgrounds) gBackgrounds = [NSHashTable weakObjectsHashTable];
        [gBackgrounds addObject:self];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.playerLayer.frame = self.bounds;
    [self refreshAppearance];
}

- (void)refreshAppearance {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    id raw = [CLDSettings.shared objectForKey:kCommentShade];
    CGFloat shade = [raw isKindOfClass:NSNumber.class] ? MIN(90, MAX(20, [raw doubleValue])) / 100 : (dark ? 0.50 : 0.60);
    self.veil.backgroundColor = dark ? [CLDTheme colorFromHex:0x08100B alpha:shade] : [UIColor colorWithWhite:1 alpha:shade];
    BOOL animate = self.window && gCommentActive && CLDShouldAnimateBackground();
    UIImage *image = animate ? self.frames ?: self.poster : self.poster;
    if (self.image.image != image) self.image.image = image;
    self.playerLayer.hidden = !animate;
    if (animate && self.player && self.player.rate == 0) [self.player play];
    if (!animate && self.player.rate != 0) [self.player pause];
}

- (void)loadURL:(NSURL *)url {
    if (!url) return;
    BOOL moving = CLDShouldAnimateBackground();
    if ([self.loadedURL isEqual:url] && self.requestedFrames == moving) { [self refreshAppearance]; return; }
    BOOL changed = ![self.loadedURL isEqual:url];
    self.loadedURL = url;
    self.requestedFrames = moving;
    NSUInteger generation = ++self.loadGeneration;
    BOOL video = CLDVideoBackground(url);
    [self.player pause];
    [self.playerLayer removeFromSuperlayer];
    self.player = nil;
    self.looper = nil;
    self.playerLayer = nil;
    self.frames = nil;
    if (changed) self.poster = nil;
    if (moving && video) {
        AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
        self.player = [AVQueuePlayer queuePlayerWithItems:@[]];
        self.player.muted = YES;
        self.player.preventsDisplaySleepDuringVideoPlayback = NO;
        self.looper = [AVPlayerLooper playerLooperWithPlayer:self.player templateItem:item];
        self.playerLayer = [AVPlayerLayer playerLayerWithPlayer:self.player];
        self.playerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
        self.playerLayer.frame = self.bounds;
        [self.layer insertSublayer:self.playerLayer above:self.image.layer];
    }
    [self refreshAppearance];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        UIImage *poster = nil, *frames = nil;
        if (video) {
            AVAssetImageGenerator *generator = [AVAssetImageGenerator assetImageGeneratorWithAsset:[AVURLAsset URLAssetWithURL:url options:nil]];
            generator.appliesPreferredTrackTransform = YES;
            generator.maximumSize = CGSizeMake(1400, 1400);
            CGImageRef first = [generator copyCGImageAtTime:kCMTimeZero actualTime:NULL error:nil];
            if (first) { poster = [UIImage imageWithCGImage:first]; CGImageRelease(first); }
        } else {
            CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
            if (source) {
                poster = CLDCommentThumbnail(source, 0, 1400);
                if (moving) frames = CLDCommentFrames(source);
                CFRelease(source);
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) view = weakSelf;
            if (!view || generation != view.loadGeneration) return;
            view.poster = poster;
            view.frames = frames;
            [view refreshAppearance];
        });
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

- (void)discardMedia {
    ++self.loadGeneration;
    self.loadedURL = nil;
    self.requestedFrames = NO;
    [self.player pause];
    [self.playerLayer removeFromSuperlayer];
    self.player = nil;
    self.looper = nil;
    self.playerLayer = nil;
    self.poster = nil;
    self.frames = nil;
    self.image.image = nil;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self refreshAppearance];
}

@end

static UIView *CLDFindCommentArch(UIView *root, NSInteger depth) {
    if ([NSStringFromClass(root.class) containsString:@"CommentArchContainer"]) return root;
    if (depth <= 0) return nil;
    for (UIView *child in root.subviews) {
        UIView *found = CLDFindCommentArch(child, depth - 1);
        if (found) return found;
    }
    return nil;
}

static void CLDDetachBackdrop(CLDCommentBGView *backdrop) {
    if (!backdrop) return;
    UIView *archive = backdrop.superview;
    if (objc_getAssociatedObject(archive, kArchiveBackdrop) == backdrop)
        objc_setAssociatedObject(archive, kArchiveBackdrop, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (UIView *view in backdrop.painted.allObjects) {
        CLDCommentPaint *paint = objc_getAssociatedObject(view, kCommentPaint);
        if (paint.owner == backdrop) CLDApplyCommentPaint(view, nil);
    }
    [backdrop.painted removeAllObjects];
    [backdrop removeFromSuperview];
}

static CLDCommentBGView *CLDBackdropForView(UIView *view) {
    for (UIView *parent = view; parent; parent = parent.superview) {
        CLDCommentBGView *backdrop = objc_getAssociatedObject(parent, kArchiveBackdrop);
        if (backdrop.superview == parent) return backdrop;
    }
    return nil;
}

static void CLDRefreshBackdrops(BOOL reload) {
    NSURL *url = reload ? CLDCommentBGURL() : nil;
    for (CLDCommentBGView *backdrop in gBackgrounds.allObjects) {
        if (reload && !url) { CLDDetachBackdrop(backdrop); [backdrop discardMedia]; }
        else if (reload && backdrop.superview) [backdrop loadURL:url];
        else [backdrop refreshAppearance];
    }
}

// One optical surface behind each visible comment, above the optional wallpaper.
// Leave the scroll view, avatars, buttons and reply hit regions untouched.
static void CLDCommentSurface(UIView *view, CGFloat inset, CGFloat radius) {
    CGRect rect = CGRectInset(view.bounds, inset, inset ? 3 : 0);
    if (!view.window || CGRectGetHeight(rect) < 22 || CGRectGetWidth(rect) < 64 ||
        CLDTheme.shared.design != CLDDesignGlass || UIAccessibilityDarkerSystemColorsEnabled()) {
        CLDRemoveGlassBackdrop(view);
        return;
    }
    BOOL dark = view.traitCollection.userInterfaceStyle != UIUserInterfaceStyleLight;
    UIColor *tint = [UIColor colorWithWhite:dark ? .045 : .97 alpha:inset ? .31 : .20];
    CLDApplyGlassBackdrop(view, rect, MIN(radius, rect.size.height / 2), tint);
}

%group CommentEditorGlass
%hook CLDCommentEditorHost
- (void)layoutSubviews {
    %orig;
    UIView *editor = (UIView *)self;
    if (editor.bounds.size.height <= 170) CLDCommentSurface(editor, 5, 23);
    else CLDRemoveGlassBackdrop(editor);
}
- (void)didMoveToWindow {
    %orig;
    [(UIView *)self setNeedsLayout];
}
%end
%end

%group CommentViews
%hook TTKCommentPanelViewController
- (void)viewDidLayoutSubviews {
    %orig;
    @try {
        UIViewController *controller = (UIViewController *)self;
        CLDCommentBGView *backdrop = objc_getAssociatedObject(self, kPanelBackdrop);
        NSURL *url = CLDCommentBGURL();
        UIView *archive = url ? CLDFindCommentArch(controller.view, 8) : nil;
        if (!archive) { CLDDetachBackdrop(backdrop); if (!url) [backdrop discardMedia]; return; }
        if (!backdrop) {
            backdrop = [[CLDCommentBGView alloc] initWithFrame:archive.bounds];
            backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            objc_setAssociatedObject(self, kPanelBackdrop, backdrop, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (backdrop.superview != archive) {
            CLDDetachBackdrop(backdrop);
            [archive insertSubview:backdrop atIndex:0];
            objc_setAssociatedObject(archive, kArchiveBackdrop, backdrop, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (!CGRectEqualToRect(backdrop.frame, archive.bounds)) backdrop.frame = archive.bounds;
        [backdrop loadURL:url];
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithArray:archive.subviews];
        for (NSUInteger i = 0; i < queue.count && i < 80; i++) {
            UIView *view = queue[i];
            if (view == backdrop) continue;
            if ([view isKindOfClass:UIScrollView.class] || [NSStringFromClass(view.class) containsString:@"Passthrough"]) {
                CLDApplyCommentPaint(view, backdrop);
                if ([view isKindOfClass:UITableView.class] || [view isKindOfClass:UICollectionView.class]) continue;
            }
            [queue addObjectsFromArray:view.subviews];
        }
    } @catch (__unused NSException *error) {}
}
%end

%hook AWECommentPanelBaseCell
- (void)layoutSubviews {
    %orig;
    UITableViewCell *cell = (UITableViewCell *)self;
    CLDCommentBGView *backdrop = CLDBackdropForView(cell);
    CLDApplyCommentPaint(cell, backdrop);
    CLDApplyCommentPaint(cell.contentView, backdrop);
    CLDCommentSurface(cell.contentView, 5, 19);
}
%end

%hook _TtC17TikTokCommentImpl18TTKCommentItemView
- (void)layoutSubviews {
    %orig;
    UIView *view = (UIView *)self;
    CLDCommentBGView *backdrop = CLDBackdropForView(view);
    CLDApplyCommentPaint(view, backdrop);
    for (UIView *parent = view.superview; parent; parent = parent.superview) {
        if ([parent isKindOfClass:UICollectionViewCell.class]) {
            CLDApplyCommentPaint(parent, backdrop);
            CLDApplyCommentPaint(((UICollectionViewCell *)parent).contentView, backdrop);
            CLDCommentSurface(((UICollectionViewCell *)parent).contentView, 5, 19);
            break;
        }
        if ([parent isKindOfClass:UITableViewCell.class]) break;
    }
}
%end
%end

NSString *CLDCommentBGSet(NSURL *source) {
    NSURL *old = CLDCommentBGURL();
    if (!source) {
        [CLDSettings.shared setObject:nil forKey:kCommentFile];
        if (old) [NSFileManager.defaultManager removeItemAtURL:old error:nil];
        return nil;
    }
    if (!source.isFileURL) return nil;
    NSString *extension = source.pathExtension.lowercaseString;
    if (!extension.length || extension.length > 12 || [extension rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet.invertedSet].location != NSNotFound)
        extension = @"jpg";
    NSString *name = [NSString stringWithFormat:@"comments-%@.%@", NSUUID.UUID.UUIDString, extension];
    NSURL *copy = [CLDFilesDir(@"background") URLByAppendingPathComponent:name];
    BOOL scoped = [source startAccessingSecurityScopedResource];
    NSError *error = nil;
    BOOL copied = [NSFileManager.defaultManager copyItemAtURL:source toURL:copy error:&error];
    if (scoped) [source stopAccessingSecurityScopedResource];
    if (!copied) { CLDLog(@"comments background: copy failed %@", error.localizedDescription); return nil; }
    NSNumber *regular = nil, *symbolic = nil;
    [copy getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil];
    [copy getResourceValue:&symbolic forKey:NSURLIsSymbolicLinkKey error:nil];
    BOOL valid = regular.boolValue && !symbolic.boolValue;
    if (valid && CLDVideoBackground(copy)) {
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:copy options:nil];
        valid = [asset tracksWithMediaType:AVMediaTypeVideo].count > 0;
    } else if (valid) {
        CGImageSourceRef image = CGImageSourceCreateWithURL((__bridge CFURLRef)copy, NULL);
        valid = image && CGImageSourceGetCount(image) > 0;
        if (image) CFRelease(image);
    }
    if (!valid) { [NSFileManager.defaultManager removeItemAtURL:copy error:nil]; return nil; }
    [CLDSettings.shared setObject:name forKey:kCommentFile];
    if (old) [NSFileManager.defaultManager removeItemAtURL:old error:nil];
    return name;
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled() || !objc_getClass("TTKCommentPanelViewController")) return;
    %init(CommentViews);
    Class input = objc_getClass("_TtC17TikTokCommentImpl19TTKCommentInputView");
    if (!input) input = objc_getClass("TTKCommentInputView");
    if ([input isSubclassOfClass:UIView.class]) %init(CommentEditorGlass, CLDCommentEditorHost=input);
    dispatch_async(dispatch_get_main_queue(), ^{
        gCommentActive = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
        NSNotificationCenter *notifications = NSNotificationCenter.defaultCenter;
        [notifications addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) { CLDRefreshBackdrops(YES); }];
        [notifications addObserverForName:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) { CLDRefreshBackdrops(YES); }];
        [notifications addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) { CLDRefreshBackdrops(YES); }];
        [notifications addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) { gCommentActive = NO; CLDRefreshBackdrops(NO); }];
        [notifications addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
            usingBlock:^(__unused NSNotification *note) { gCommentActive = YES; CLDRefreshBackdrops(NO); }];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
