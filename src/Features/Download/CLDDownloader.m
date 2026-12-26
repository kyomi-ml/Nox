// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDDownloader.h"
#import "CLDMediaLibrary.h"
#import "CLDExportState.h"
#import <AVFoundation/AVFoundation.h>
#import "CLDLoc.h"
#import "Claudetok.h"
#import "CLDLogger.h"
#import "CLDSettings.h"
#import "CLDDownloadHUD.h"
#import "CLDPickerHost.h"
#import "CLDSafeKV.h"
#include <math.h>
#import <Photos/Photos.h>
#import <objc/runtime.h>

typedef NS_ENUM(NSInteger, CLDExportKind) {
    CLDExportVideo,
    CLDExportAudio,
    CLDExportPhotos,
};

@interface CLDExportJob : NSObject
@property (nonatomic) CLDExportKind kind;
@property (nonatomic, copy) NSArray<NSURL *> *sources;
@property (nonatomic, copy) NSArray<NSArray<NSString *> *> *photos;
@property (nonatomic, copy) NSString *audioName;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *phase;
@property (nonatomic, strong) NSURL *directory;
@property (nonatomic, strong) NSURL *silentVideo;
@property (nonatomic, strong) NSURL *savingVideo;
@property (nonatomic, strong) NSURLSessionDownloadTask *task;
@property (nonatomic, strong) NSURLSessionDataTask *photoTask;
@property (nonatomic, strong) AVAssetExportSession *exporter;
@property (nonatomic, copy) NSString *identifier;
@property (nonatomic, copy) NSString *owner;
@property (nonatomic, copy) NSString *post;
@property (nonatomic, copy) NSString *caption;
@property (nonatomic, copy) NSString *requested;
@property (nonatomic, copy) NSString *actual;
@property (nonatomic, copy) NSString *silentQuality;
@property (nonatomic, copy) NSArray<NSNumber *> *positions;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *savedPositions;
@property (nonatomic, strong) NSMutableArray<NSString *> *assetIDs;
@property (nonatomic) int64_t bytes;
@property (nonatomic) double progress;
@property (nonatomic) NSTimeInterval lastProgressUpdate;
@property (nonatomic) BOOL committing;
@property (nonatomic) BOOL cancelled;
@property (nonatomic, strong) CLDDownloadHUD *hud;
@property (nonatomic) NSUInteger sourceIndex;
@property (nonatomic) NSUInteger musicCount;
@property (nonatomic) BOOL savingSilent;
@property (nonatomic) BOOL finished;
@end

@implementation CLDExportJob
- (instancetype)init {
    if ((self = [super init])) {
        _identifier = NSUUID.UUID.UUIDString;
        _owner = CLDMediaOwner();
        _savedPositions = [NSMutableArray array];
        _assetIDs = [NSMutableArray array];
        _progress = -1;
    }
    return self;
}

- (NSString *)kindName {
    return self.kind == CLDExportPhotos ? @"photos" : self.kind == CLDExportVideo ? @"video" : @"audio";
}

- (BOOL)canCancel {
    return CLDExportCancellation(self.finished,self.cancelled,self.committing,self.kind == CLDExportPhotos) != CLDExportCancelBlocked;
}

- (NSDictionary *)record:(NSString *)status note:(NSString *)note {
    return @{@"id":self.identifier, @"kind":self.kindName, @"status":status,
        @"post":self.post ?: @"", @"caption":self.caption ?: @"", @"date":NSDate.date,
        @"note":note ?: @"", @"progress":@(self.progress), @"canCancel":@(self.canCancel),
        @"bytes":@(self.bytes), @"requested":self.requested ?: @"", @"actual":self.actual ?: @"",
        @"positions":self.savedPositions.copy, @"total":@(self.photos.count), @"assets":self.assetIDs.copy};
}

// Each attempt has distinct task identity, so late HTTP and PhotoKit callbacks are harmless.
- (CLDExportJob *)retryCopy {
    CLDExportJob *job = [CLDExportJob new];
    job.identifier = self.identifier;
    job.owner = self.owner;
    job.kind = self.kind; job.post = self.post; job.caption = self.caption; job.title = self.title;
    job.sources = self.sources; job.photos = self.photos; job.positions = self.positions;
    job.musicCount = self.musicCount; job.audioName = self.audioName; job.requested = self.requested;
    job.assetIDs = self.assetIDs.mutableCopy;
    job.savedPositions = self.savedPositions.mutableCopy;
    if (self.kind == CLDExportPhotos) job.bytes = self.bytes;
    return job;
}
@end

@interface CLDDownloader () <NSURLSessionDownloadDelegate>
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) CLDExportJob *active;
@property (nonatomic, strong) NSMutableArray<CLDExportJob *> *queue;
@property (nonatomic, strong) NSMutableArray<CLDExportJob *> *retries;
@end

static NSString *CLDMediaPost(id post) {
    if (![post isKindOfClass:NSString.class] || [post length] > 30 ||
        [post rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location != NSNotFound) return nil;
    return post;
}

static NSString *CLDMediaCaption(id value) {
    if (![value isKindOfClass:NSString.class]) return nil;
    NSString *s = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (s.length > 120) s = [s substringWithRange:[s rangeOfComposedCharacterSequencesForRange:NSMakeRange(0,120)]];
    return s;
}

static void CLDMediaIdentity(CLDExportJob *job, id aweme) {
    job.post = CLDMediaPost(CLDSafeKV(aweme, @"awemeId") ?: CLDSafeKV(aweme, @"awemeID"));
    job.caption = CLDMediaCaption(CLDSafeKV(aweme, @"descriptionString"));
}

static NSString *CLDRequestedVideoQuality(void) {
    NSInteger res = [CLDSettings.shared integerForKey:@"download.res"];
    NSInteger fps = [CLDSettings.shared integerForKey:@"download.fps"];
    NSString *name = res == 1 ? @"1080p" : res == 2 ? @"720p" : res == 3 ? @"540p" : @"Max";
    return fps == 1 || fps == 2 ? [NSString stringWithFormat:@"%@ · %@ fps", name, fps == 1 ? @"60" : @"30"] : name;
}

static NSURL *CLDExportURL(id value) {
    if (![value isKindOfClass:NSString.class]) return nil;
    NSURL *url = [NSURL URLWithString:value];
    NSString *scheme = url.scheme.lowercaseString;
    if (!url.host.length || url.user.length || url.password.length ||
        (![@"https" isEqualToString:scheme] && ![@"http" isEqualToString:scheme])) return nil;
    return url;
}

static NSArray<NSURL *> *CLDExportSources(NSArray<NSString *> *candidates, NSUInteger limit) {
    NSMutableOrderedSet<NSURL *> *urls = [NSMutableOrderedSet orderedSet];
    for (NSString *candidate in candidates) {
        NSURL *url = CLDExportURL(candidate);
        if (url) [urls addObject:url];
        if (urls.count == limit) break;
    }
    return urls.array;
}

static const NSUInteger CLDVideoMirrorLimit = 6;
static const NSUInteger CLDVideoSourceLimit = 24;

@interface CLDVideoRendition : NSObject
@property (nonatomic) NSInteger shortEdge;
@property (nonatomic) double fps;
@property (nonatomic) double bitrate;
@property (nonatomic, copy) NSArray<NSString *> *mirrors;
@end

@implementation CLDVideoRendition
@end

static double CLDVideoNumber(id value, double maximum) {
    double number = 0;
    if ([value isKindOfClass:NSNumber.class]) {
        number = [value doubleValue];
    } else if ([value isKindOfClass:NSString.class] && [value length] <= 24) {
        NSScanner *scanner = [NSScanner scannerWithString:value];
        scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        if (![scanner scanDouble:&number] || !scanner.isAtEnd) return 0;
    }
    return isfinite(number) && number > 0 && number <= maximum ? number : 0;
}

static NSInteger CLDVideoShortEdge(id model) {
    double width = CLDVideoNumber(CLDSafeKV(model, @"width"), 16384);
    double height = CLDVideoNumber(CLDSafeKV(model, @"height"), 16384);
    if (!width || !height) {
        width = CLDVideoNumber(CLDSafeKV(model, @"videoWidth"), 16384);
        height = CLDVideoNumber(CLDSafeKV(model, @"videoHeight"), 16384);
    }
    double shortEdge = MIN(width, height);
    return shortEdge >= 16 ? (NSInteger)shortEdge : 0;
}

static double CLDVideoFPS(id model) {
    return CLDVideoNumber(CLDSafeKV(model, @"fps"), 240) ?: CLDVideoNumber(CLDSafeKV(model, @"frameRate"), 240);
}

static double CLDGearNumber(NSString *gear, NSTextCheckingResult *match, NSUInteger group, double maximum) {
    if (!match) return 0;
    NSRange range = [match rangeAtIndex:group];
    return range.location == NSNotFound ? 0 : CLDVideoNumber([gear substringWithRange:range], maximum);
}

static void CLDFillVideoGear(CLDVideoRendition *rendition, id gear) {
    if ((rendition.shortEdge && rendition.fps) || ![gear isKindOfClass:NSString.class] || [gear length] > 128) return;
    static NSRegularExpression *resolution, *dimensions, *frameRate;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        resolution = [NSRegularExpression regularExpressionWithPattern:@"(?<![A-Z0-9])([1-9][0-9]{2,3})p(?:([1-9][0-9]{0,2}(?:\\.[0-9]+)?)(?:fps)?)?(?![A-Z0-9])"
                                                                    options:NSRegularExpressionCaseInsensitive error:nil];
        dimensions = [NSRegularExpression regularExpressionWithPattern:@"(?<![A-Z0-9])([1-9][0-9]{1,4})x([1-9][0-9]{1,4})(?![A-Z0-9])"
                                                                    options:NSRegularExpressionCaseInsensitive error:nil];
        frameRate = [NSRegularExpression regularExpressionWithPattern:@"(?<![A-Z0-9])([1-9][0-9]{0,2}(?:\\.[0-9]+)?)fps(?![A-Z0-9])"
                                                                   options:NSRegularExpressionCaseInsensitive error:nil];
    });
    NSRange range = NSMakeRange(0, [gear length]);
    NSTextCheckingResult *p = [resolution firstMatchInString:gear options:0 range:range];
    if (!rendition.shortEdge) {
        NSInteger height = (NSInteger)CLDGearNumber(gear, p, 1, 8640);
        if (!height) {
            NSTextCheckingResult *size = [dimensions firstMatchInString:gear options:0 range:range];
            height = (NSInteger)MIN(CLDGearNumber(gear, size, 1, 16384), CLDGearNumber(gear, size, 2, 16384));
        }
        rendition.shortEdge = height;
    }
    if (!rendition.fps) {
        NSTextCheckingResult *f = [frameRate firstMatchInString:gear options:0 range:range];
        rendition.fps = CLDGearNumber(gear, f, 1, 240) ?: CLDGearNumber(gear, p, 2, 240);
    }
}

static NSArray<NSString *> *CLDVideoMirrors(id address) {
    NSMutableOrderedSet<NSString *> *mirrors = [NSMutableOrderedSet orderedSet];
    for (NSString *key in @[@"URLList", @"originURLList"]) {
        id list = CLDSafeKV(address, key);
        if (![list isKindOfClass:NSArray.class]) continue;
        for (id value in list) {
            if (CLDExportURL(value)) [mirrors addObject:value];
            if (mirrors.count == CLDVideoMirrorLimit) return mirrors.array;
        }
    }
    return mirrors.array;
}

static NSInteger CLDResolutionRank(NSInteger edge, NSInteger cap) {
    if (!edge) return 1;
    return cap && edge > cap ? 2 : 0;
}

static NSInteger CLDFrameRateRank(double fps, NSInteger preference) {
    if (!preference) return 0;
    if (!fps) return 3;
    double target = preference == 1 ? 60 : 30;
    if (fabs(fps - target) <= 1) return 0;
    return fps >= (preference == 1 ? 49 : 23) && fps <= target + 1 ? 1 : 2;
}

static NSArray<NSString *> *CLDRankedVideoSources(id video, NSInteger cap, NSInteger fpsPick, NSInteger rate) {
    if (!video) return @[];
    NSMutableArray<CLDVideoRendition *> *renditions = [NSMutableArray array];
    NSMutableDictionary<NSNumber *, NSMutableArray<NSNumber *> *> *rates = [NSMutableDictionary dictionary];
    id models = CLDSafeKV(video, @"bitrateModels");
    for (id model in [models isKindOfClass:NSArray.class] ? models : @[]) {
        id address = CLDSafeKV(model, @"playAddr");
        NSArray<NSString *> *mirrors = CLDVideoMirrors(address);
        if (!mirrors.count) continue;

        CLDVideoRendition *rendition = [CLDVideoRendition new];
        rendition.mirrors = mirrors;
        rendition.shortEdge = CLDVideoShortEdge(model) ?: CLDVideoShortEdge(address);
        rendition.fps = CLDVideoFPS(model) ?: CLDVideoFPS(address);
        rendition.bitrate = CLDVideoNumber(CLDSafeKV(model, @"bitrate"), 1000000000);
        CLDFillVideoGear(rendition, CLDSafeKV(model, @"gearName"));
        [renditions addObject:rendition];

        if (rate == 1 && rendition.bitrate) {
            NSNumber *edge = @(rendition.shortEdge);
            if (!rates[edge]) rates[edge] = [NSMutableArray array];
            [rates[edge] addObject:@(rendition.bitrate)];
        }
    }
    for (NSMutableArray<NSNumber *> *values in rates.allValues) [values sortUsingSelector:@selector(compare:)];

    [renditions sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(CLDVideoRendition *a, CLDVideoRendition *b) {
        NSInteger resolutionA = CLDResolutionRank(a.shortEdge, cap), resolutionB = CLDResolutionRank(b.shortEdge, cap);
        if (resolutionA != resolutionB) return resolutionA < resolutionB ? NSOrderedAscending : NSOrderedDescending;
        if (resolutionA == 2 && a.shortEdge != b.shortEdge) return a.shortEdge < b.shortEdge ? NSOrderedAscending : NSOrderedDescending;

        NSInteger fpsA = CLDFrameRateRank(a.fps, fpsPick), fpsB = CLDFrameRateRank(b.fps, fpsPick);
        if (fpsA != fpsB) return fpsA < fpsB ? NSOrderedAscending : NSOrderedDescending;
        if (a.shortEdge != b.shortEdge) return a.shortEdge > b.shortEdge ? NSOrderedAscending : NSOrderedDescending;
        if (fpsPick && fpsA <= 1 && a.fps != b.fps) {
            double target = fpsPick == 1 ? 60 : 30;
            double distanceA = fabs(a.fps - target), distanceB = fabs(b.fps - target);
            if (distanceA != distanceB) return distanceA < distanceB ? NSOrderedAscending : NSOrderedDescending;
        }
        if (!a.bitrate || !b.bitrate) {
            if (a.bitrate == b.bitrate) return NSOrderedSame;
            return a.bitrate ? NSOrderedAscending : NSOrderedDescending;
        }
        if (rate == 1) {
            NSArray<NSNumber *> *values = rates[@(a.shortEdge)];
            double median = values[values.count / 2].doubleValue;
            return [@(fabs(a.bitrate - median)) compare:@(fabs(b.bitrate - median))];
        }
        return rate == 2 ? [@(a.bitrate) compare:@(b.bitrate)] : [@(b.bitrate) compare:@(a.bitrate)];
    }];

    NSMutableOrderedSet<NSString *> *urls = [NSMutableOrderedSet orderedSet];
    for (CLDVideoRendition *rendition in renditions) [urls addObjectsFromArray:rendition.mirrors];
    for (NSString *key in @[@"downloadNoWatermarkURL", @"h264URL", @"playURL"])
        [urls addObjectsFromArray:CLDVideoMirrors(CLDSafeKV(video, key))];

    CLDVideoRendition *selected = renditions.firstObject;
    if (selected) {
        CLDLog(@"download: ordered %ldp %.2f fps %.0f kbps across %lu renditions", (long)selected.shortEdge,
               selected.fps, selected.bitrate / 1000, (unsigned long)renditions.count);
    }
    return urls.array;
}

static BOOL CLDExportResponseOK(NSURLResponse *response) {
    if (![response isKindOfClass:NSHTTPURLResponse.class]) return NO;
    NSInteger code = ((NSHTTPURLResponse *)response).statusCode;
    if (code < 200 || code >= 300) return NO;
    NSString *type = response.MIMEType.lowercaseString;
    return ![type hasPrefix:@"text/"] && ![type isEqualToString:@"application/json"];
}

static NSString *CLDExportAudioExtension(NSURLResponse *response, NSURL *url) {
    NSString *type = response.MIMEType.lowercaseString;
    if ([type isEqualToString:@"audio/mpeg"] || [type isEqualToString:@"audio/mp3"]) return @"mp3";
    if ([type isEqualToString:@"audio/aac"]) return @"aac";
    if ([type isEqualToString:@"audio/wav"] || [type isEqualToString:@"audio/x-wav"]) return @"wav";
    if ([type isEqualToString:@"audio/flac"] || [type isEqualToString:@"audio/x-flac"]) return @"flac";
    NSString *ext = url.pathExtension.lowercaseString;
    return [@[@"mp3", @"m4a", @"aac", @"wav", @"flac"] containsObject:ext] ? ext : @"m4a";
}

static NSString *CLDExportAudioName(NSString *value) {
    NSCharacterSet *invalid = [NSCharacterSet characterSetWithCharactersInString:@"/\\:?%*|\"<>\n\r"];
    NSString *name = [[(value ?: @"") componentsSeparatedByCharactersInSet:invalid] componentsJoinedByString:@" "];
    name = [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    while ([name hasPrefix:@"."]) name = [name substringFromIndex:1];
    if (name.length > 55) name = [name substringWithRange:[name rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, 55)]];
    return name.length && [name lengthOfBytesUsingEncoding:NSUTF8StringEncoding] < 200 ? name : @"TikTok audio";
}

static BOOL CLDExportPhotosAllowed(PHAuthorizationStatus status) {
    return status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited;
}

@implementation CLDDownloader

- (instancetype)init {
    if ((self = [super init])) {
        _queue = [NSMutableArray array];
        _retries = [NSMutableArray array];
        // A crash can leave complete but uncommitted intermediates in this app's
        // private temp directory. Only touch our UUID-named, non-symlink folders.
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            NSURL *root = [NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES].URLByResolvingSymlinksInPath;
            NSFileManager *fm = NSFileManager.defaultManager;
            NSString *prefix = @"kyotok-export-";
            NSArray *keys = @[NSURLIsDirectoryKey, NSURLIsSymbolicLinkKey, NSURLCreationDateKey];
            for (NSURL *url in [fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:keys options:0 error:nil]) {
                NSString *name = url.lastPathComponent;
                if (![name hasPrefix:prefix] || ![[NSUUID alloc] initWithUUIDString:[name substringFromIndex:prefix.length]]) continue;
                NSDictionary *attr = [url resourceValuesForKeys:keys error:nil];
                if (![attr[NSURLIsDirectoryKey] boolValue] || ![attr[NSURLIsSymbolicLinkKey] isEqual:@NO] ||
                    [attr[NSURLCreationDateKey] timeIntervalSinceNow] > -86400) continue;
                [fm removeItemAtURL:url error:nil];
            }
        });
    }
    return self;
}

+ (instancetype)shared {
    static CLDDownloader *s; static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CLDDownloader new]; });
    return s;
}

#pragma mark - URL resolution

+ (NSString *)noWatermarkURLForAweme:(AWEAwemeModel *)aweme {
    return CLDRankedVideoSources(CLDSafeKV(aweme, @"video"), 0, 0, 0).firstObject;
}

+ (NSArray<NSString *> *)videoURLCandidatesForAweme:(AWEAwemeModel *)aweme {
    NSInteger res = [CLDSettings.shared integerForKey:@"download.res"];
    NSInteger fpsPick = [CLDSettings.shared integerForKey:@"download.fps"];
    NSInteger rate = [CLDSettings.shared integerForKey:@"download.bitrate"];
    NSInteger cap = res == 1 ? 1080 : res == 2 ? 720 : res == 3 ? 540 : 0;
    return CLDRankedVideoSources(CLDSafeKV(aweme, @"video"), cap,
                                 fpsPick >= 1 && fpsPick <= 2 ? fpsPick : 0,
                                 rate >= 1 && rate <= 2 ? rate : 0);
}

- (void)downloadVideoFromAweme:(AWEAwemeModel *)aweme {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self downloadVideoFromAweme:aweme]; });
        return;
    }
    CLDExportJob *job = [CLDExportJob new];
    job.kind = CLDExportVideo;
    CLDMediaIdentity(job, aweme);
    job.requested = CLDRequestedVideoQuality();
    job.title = CLDLocalized(@"Video export", @"Экспорт видео", @"動画を書き出す");
    job.sources = CLDExportSources([CLDDownloader videoURLCandidatesForAweme:aweme], CLDVideoSourceLimit);
    [self enqueueExport:job];
}

- (void)downloadAudioFromAweme:(AWEAwemeModel *)aweme {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self downloadAudioFromAweme:aweme]; });
        return;
    }
    CLDExportJob *job = [CLDExportJob new];
    job.kind = CLDExportAudio;
    CLDMediaIdentity(job, aweme);
    job.title = CLDLocalized(@"Audio export", @"Экспорт аудио", @"音声を書き出す");
    id music = CLDSafeKV(aweme, @"music");
    id name = CLDSafeKV(music, @"musicName");
    job.audioName = CLDExportAudioName([name isKindOfClass:NSString.class] ? name : nil);
    NSMutableOrderedSet *sources = [NSMutableOrderedSet orderedSetWithArray:
        CLDExportSources(CLDVideoMirrors(CLDSafeKV(music, @"playURL")), 6)];
    job.musicCount = sources.count;
    // Some posts expose audio only in the video. Prefer a small rendition for extraction.
    [sources addObjectsFromArray:CLDExportSources(CLDRankedVideoSources(CLDSafeKV(aweme, @"video"), 540, 0, 2), 5)];
    job.sources = sources.array;
    [self enqueueExport:job];
}

- (void)downloadPhotos:(NSArray<NSArray<NSString *> *> *)photos {
    [self downloadPhotos:photos post:nil positions:nil caption:nil];
}

- (void)downloadPhotos:(NSArray<NSArray<NSString *> *> *)photos post:(NSString *)post positions:(NSArray<NSNumber *> *)positions caption:(NSString *)caption {
    if (!photos.count) return;
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self downloadPhotos:photos post:post positions:positions caption:caption]; });
        return;
    }
    CLDExportJob *job = [CLDExportJob new];
    job.kind = CLDExportPhotos;
    job.title = CLDLocalized(@"Photo export", @"Экспорт фото", @"写真を書き出す");
    job.photos = [[NSArray alloc] initWithArray:photos copyItems:YES];
    job.post = CLDMediaPost(post);
    job.caption = CLDMediaCaption(caption);
    if (positions.count != photos.count) {
        NSMutableArray *indices = [NSMutableArray array];
        for (NSUInteger i = 0; i < photos.count; i++) [indices addObject:@(i)];
        positions = indices;
    }
    job.positions = positions;
    [self enqueueExport:job];
}

- (void)presentLibraryFrom:(UIViewController *)host { CLDMediaPresent(host); }

- (NSDictionary *)activity {
    CLDExportJob *job = self.active;
    if (!job || job.finished || ![job.owner isEqual:CLDMediaOwner()]) return nil;
    NSString *status = job.phase ?: @"";
    NSUInteger count = 0;
    for (CLDExportJob *queued in self.queue) if ([queued.owner isEqual:job.owner]) count++;
    if (count) status = [status stringByAppendingFormat:@" · +%lu", (unsigned long)count];
    return @{@"title":job.title, @"subtitle":status, @"progress":@(job.progress), @"canCancel":@(job.canCancel)};
}

- (NSArray<NSDictionary *> *)queueRows {
    NSString *owner = CLDMediaOwner();
    NSMutableArray *rows = [NSMutableArray array];
    if ([self.active.owner isEqual:owner] && !self.active.finished)
        [rows addObject:[self.active record:@"active" note:self.active.phase]];
    for (CLDExportJob *job in self.queue)
        if ([job.owner isEqual:owner]) [rows addObject:[job record:@"queued" note:nil]];
    return rows;
}

- (void)cancelActive { [self cancelJob:self.active.identifier]; }

- (void)cancelJob:(NSString *)identifier {
    CLDExportJob *job = self.active;
    NSString *owner = CLDMediaOwner();
    if ([job.identifier isEqual:identifier] && !job.finished && [job.owner isEqual:owner]) {
        CLDExportCancelMode mode = CLDExportCancellation(job.finished,job.cancelled,job.committing,job.kind == CLDExportPhotos);
        if (mode == CLDExportCancelBlocked) return;
        job.cancelled = YES;
        // A Photos transaction cannot be rolled back. Wait for its result before
        // making a retry available, or the same image could be imported twice.
        if (mode == CLDExportCancelAfterCommit) {
            [self showPhase:job phase:CLDLocalized(@"Stopping after this photo", @"Остановка после этого фото", @"この写真の後で停止") progress:nil];
            return;
        }
        [self finishExport:job title:CLDLocalized(@"Export cancelled", @"Экспорт отменён", @"書き出しをキャンセルしました") subtitle:nil success:NO];
        return;
    }
    for (CLDExportJob *queued in self.queue.copy) {
        if (![queued.identifier isEqual:identifier] || ![queued.owner isEqual:owner]) continue;
        [self.queue removeObject:queued];
        [self saveJob:queued status:@"cancelled" note:nil retry:YES];
        [self showPhase:self.active phase:nil progress:nil];
        break;
    }
}

- (CLDExportJob *)retryForID:(NSString *)identifier {
    NSString *owner = CLDMediaOwner();
    for (CLDExportJob *job in self.retries)
        if ([job.identifier isEqual:identifier] && [job.owner isEqual:owner]) return job;
    return nil;
}

- (BOOL)canRetryJob:(NSString *)identifier { return [self retryForID:identifier] != nil; }
- (void)forgetJob:(NSString *)identifier {
    CLDExportJob *job = [self retryForID:identifier];
    if (job) [self.retries removeObject:job];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (void)retryJob:(NSString *)identifier {
    CLDExportJob *job = [self retryForID:identifier];
    if (!job) return;
    [self enqueueExport:[job retryCopy]];
}

- (void)saveJob:(CLDExportJob *)job status:(NSString *)status note:(NSString *)note retry:(BOOL)retry {
    if (retry && (job.sources.count || job.photos.count > job.savedPositions.count)) {
        [self.retries insertObject:job atIndex:0];
        if (self.retries.count > 16) [self.retries removeLastObject];
    }
    CLDMediaRemember(job.owner, [job record:status note:note]);
    CLDMediaNotify();
}

- (void)enqueueExport:(CLDExportJob *)job {
    if (self.queue.count >= 24) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Queue full", @"Очередь заполнена", @"待ち行列がいっぱいです")];
        return;
    }
    if (job.post.length) {
        NSMutableSet *reserved = [NSMutableSet set];
        NSArray *busy = self.active && !self.active.finished ? [self.queue arrayByAddingObject:self.active] : self.queue;
        for (CLDExportJob *pending in busy) {
            if (pending.kind != job.kind || ![pending.owner isEqual:job.owner] || ![pending.post isEqual:job.post]) continue;
            if (job.kind != CLDExportPhotos) {
                [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Already queued", @"Уже в очереди", @"すでに待機中です")];
                return;
            }
            [reserved addObjectsFromArray:pending.positions];
        }
        BOOL savedVideo = NO;
        for (NSDictionary *row in CLDMediaHistory(job.owner)) {
            if (![row[@"post"] isEqual:job.post] || ![row[@"kind"] isEqual:job.kindName] || [row[@"id"] isEqual:job.identifier]) continue;
            if (job.kind == CLDExportPhotos) [reserved addObjectsFromArray:row[@"positions"]];
            if (job.kind == CLDExportVideo && [row[@"status"] isEqual:@"complete"]) savedVideo = YES;
        }
        if (job.kind == CLDExportPhotos && reserved.count) {
            NSMutableIndexSet *keep = [NSMutableIndexSet indexSet];
            for (NSUInteger i=0; i<job.positions.count; i++)
                if (CLDPhotoPlan([job.savedPositions containsObject:job.positions[i]], [reserved containsObject:job.positions[i]]) != CLDPhotoReserved) [keep addIndex:i];
            if (keep.count <= job.savedPositions.count) {
                [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Already saved or queued", @"Уже сохранено или в очереди", @"保存済みまたは待機中です")];
                return;
            }
            job.positions = [job.positions objectsAtIndexes:keep];
            job.photos = [job.photos objectsAtIndexes:keep];
        }
        if (savedVideo) {
            UIViewController *host = [CLDDownloader topViewController];
            if (!host.viewIfLoaded.window || host.presentedViewController) return;
            UIAlertController *confirm = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Video already exported", @"Видео уже выгружено", @"動画は書き出し済みです")
                message:CLDLocalized(@"Save another copy to Photos?", @"Сохранить ещё одну копию в «Фото»?", @"写真にもう一度保存しますか？") preferredStyle:UIAlertControllerStyleAlert];
            [confirm addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
            [confirm addAction:[UIAlertAction actionWithTitle:CLDL(@"Сохранить") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                if ([job.owner isEqual:CLDMediaOwner()] && self.queue.count < 24) [self appendJob:job];
            }]];
            [host presentViewController:confirm animated:YES completion:nil];
            return;
        }
    }
    [self appendJob:job];
}

- (void)appendJob:(CLDExportJob *)job {
    [self forgetJob:job.identifier];
    [self.queue addObject:job];
    if (self.active && !self.active.finished) [self showPhase:self.active phase:nil progress:nil];
    else if (self.active) CLDMediaNotify();
    else [self startNextExport];
}

- (void)showPhase:(CLDExportJob *)job phase:(NSString *)phase progress:(NSNumber *)progress {
    if (!job || self.active != job || job.finished) return;
    if (phase) job.phase = phase;
    if (progress) job.progress = progress.doubleValue;
    NSString *status = job.phase ?: @"";
    if (self.queue.count) {
        NSString *waiting = [NSString stringWithFormat:CLDLocalized(@"Queue: %lu", @"В очереди: %lu", @"待機中：%lu件"),
                             (unsigned long)self.queue.count];
        status = status.length ? [NSString stringWithFormat:@"%@  ·  %@", status, waiting] : waiting;
    }
    [job.hud setTitle:job.title subtitle:status];
    if (progress) [job.hud setProgress:progress.doubleValue];
    CLDMediaNotify();
}

- (void)startNextExport {
    if (self.active || !self.queue.count) return;
    CLDExportJob *job = self.queue.firstObject;
    [self.queue removeObjectAtIndex:0];
    self.active = job;
    job.hud = [CLDDownloadHUD showInKeyWindow];
    [self showPhase:job phase:CLDLocalized(@"Preparing", @"Подготовка", @"準備中") progress:@(-1)];
    if (job.kind != CLDExportPhotos && !job.sources.count) {
        NSString *missing = job.kind == CLDExportAudio ?
            CLDLocalized(@"No audio source found", @"Источник аудио не найден", @"音声の取得先が見つかりません") :
            CLDLocalized(@"No video source found", @"Источник видео не найден", @"動画の取得先が見つかりません");
        [self finishExport:job title:missing subtitle:nil success:NO];
        return;
    }
    if (job.kind == CLDExportPhotos) {
        [self allowPhotosForJob:job then:^{ [self savePhotosForJob:job index:0]; }];
        return;
    }

    NSString *identifier = [@"kyotok-export-" stringByAppendingString:NSUUID.UUID.UUIDString];
    NSURL *directory = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:identifier] isDirectory:YES];
    if (![NSFileManager.defaultManager createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:nil error:nil]) {
        [self finishExport:job title:CLDLocalized(@"Could not prepare an export file", @"Не удалось подготовить файл", @"書き出し用のファイルを準備できません") subtitle:nil success:NO];
        return;
    }
    job.directory = directory;
    [self tryNextSource:job];
}

- (void)finishExport:(CLDExportJob *)job title:(NSString *)title subtitle:(NSString *)subtitle success:(BOOL)success {
    if (self.active != job || job.finished) return;
    job.finished = YES;
    [job.task cancel];
    job.task = nil;
    [job.photoTask cancel];
    job.photoTask = nil;
    [job.exporter cancelExport];
    job.exporter = nil;
    if (job.directory) [NSFileManager.defaultManager removeItemAtURL:job.directory error:nil];
    job.directory = nil;
    BOOL partial = job.savedPositions.count && job.savedPositions.count < job.photos.count;
    if (success && !job.cancelled) job.progress = 1;
    NSString *status = partial ? @"partial" : job.cancelled ? @"cancelled" : success ? @"complete" : @"failed";
    [self saveJob:job status:status note:success ? subtitle : title retry:!success || job.cancelled];
    if (success && !job.cancelled) [job.hud finishWithTitle:title subtitle:subtitle];
    else [job.hud failWithTitle:title subtitle:subtitle];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self.active != job) return;
        self.active = nil;
        [self startNextExport];
        CLDMediaNotify();
    });
}

- (void)tryNextSource:(CLDExportJob *)job {
    if (self.active != job || job.finished) return;
    if (job.sourceIndex >= job.sources.count) {
        if (job.silentVideo) {
            [self saveVideo:job.silentVideo forJob:job silent:YES];
            return;
        }
        [self finishExport:job title:CLDLocalized(@"No source could be downloaded", @"Не удалось скачать ни из одного источника", @"どの取得先からもダウンロードできません") subtitle:nil success:NO];
        return;
    }
    if (!self.session) {
        NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.defaultSessionConfiguration;
        configuration.HTTPAdditionalHeaders = @{@"User-Agent": @"com.ss.iphone.ugc.Ame/TikTok",
                                               @"Referer": @"https://www.tiktok.com/"};
        configuration.timeoutIntervalForRequest = 30;
        configuration.timeoutIntervalForResource = 180;
        self.session = [NSURLSession sessionWithConfiguration:configuration delegate:self delegateQueue:NSOperationQueue.mainQueue];
    }
    NSURL *url = job.sources[job.sourceIndex++];
    job.bytes = 0;
    job.lastProgressUpdate = 0;
    NSString *phase = job.sourceIndex == 1 ? CLDLocalized(@"Downloading", @"Загрузка", @"ダウンロード中") :
        [NSString stringWithFormat:CLDLocalized(@"Source %lu of %lu", @"Источник %lu из %lu", @"取得先 %lu／%lu"),
         (unsigned long)job.sourceIndex, (unsigned long)job.sources.count];
    [self showPhase:job phase:phase progress:@(-1)];
    job.task = [self.session downloadTaskWithURL:url];
    [job.task resume];
}

- (void)allowPhotosForJob:(CLDExportJob *)job then:(void (^)(void))action {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.active != job || job.finished) return;
            if (CLDExportPhotosAllowed(status)) action();
            else [self finishExport:job title:CLDLocalized(@"Photos access is disabled", @"Нет доступа к «Фото»", @"写真へのアクセスが許可されていません") subtitle:nil success:NO];
        });
    }];
}

+ (NSArray<NSArray<NSString *> *> *)photoURLsForAweme:(AWEAwemeModel *)aweme {
    NSMutableArray *out = [NSMutableArray array];
    @try {
        NSArray *photos = [[(id)aweme valueForKey:@"photoAlbum"] valueForKey:@"photos"];
        if (![photos isKindOfClass:NSArray.class]) return nil;
        for (id p in photos) {
            NSMutableArray *urls = [NSMutableArray array];
            NSMutableArray *models = [NSMutableArray array];
            for (NSString *key in @[@"originPhotoURL", @"photoRankedURLModels", @"thumbnailPhotoURL"]) {
                id m = nil;
                if (![p respondsToSelector:NSSelectorFromString(key)]) continue;
                @try { m = [p valueForKey:key]; } @catch (__unused NSException *e) {}
                if ([m isKindOfClass:NSArray.class]) [models addObjectsFromArray:[(NSArray *)m subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)4, [(NSArray *)m count]))]];
                else if (m) [models addObject:m];
            }
            for (id m in models) {
                id list = nil;
                @try {
                    if ([m respondsToSelector:NSSelectorFromString(@"originURLList")]) list = [m valueForKey:@"originURLList"];
                    if (![list isKindOfClass:NSArray.class] || ![(NSArray *)list count]) list = [m respondsToSelector:NSSelectorFromString(@"URLList")] ? [m valueForKey:@"URLList"] : nil;
                } @catch (__unused NSException *e) {}
                for (id u in [list isKindOfClass:NSArray.class] ? list : @[])
                    if ([u isKindOfClass:NSString.class] && [u hasPrefix:@"http"] && ![urls containsObject:u]) [urls addObject:u];
            }
            if (urls.count) [out addObject:urls];
        }
    } @catch (NSException *e) { CLDLog(@"photo urls failed: %@", e.reason); }
    return out.count ? out : nil;
}

- (void)savePhotosForJob:(CLDExportJob *)job index:(NSUInteger)index {
    if (self.active != job || job.finished) return;
    while (index < job.photos.count && CLDPhotoPlan([job.savedPositions containsObject:job.positions[index]], NO) == CLDPhotoAlreadySaved) index++;
    NSUInteger saved = job.savedPositions.count;
    CLDPhotoResult outcome = CLDPhotoOutcome(index, saved, job.photos.count, job.cancelled);
    if (outcome != CLDPhotoContinue) {
        NSString *summary = [NSString stringWithFormat:CLDLocalized(@"Photos: %lu of %lu saved", @"В «Фото»: %lu из %lu", @"写真に保存：%lu／%lu件"),
                             (unsigned long)saved, (unsigned long)job.photos.count];
        BOOL complete = outcome == CLDPhotoComplete;
        if (complete) job.cancelled = NO;
        NSString *result = complete ? CLDLocalized(@"Export finished", @"Экспорт завершён", @"書き出し完了") :
            saved ? CLDLocalized(@"Partially saved", @"Сохранено частично", @"一部の写真を保存しました") :
            job.cancelled ? CLDLocalized(@"Export cancelled", @"Экспорт отменён", @"書き出しをキャンセルしました") :
                            CLDLocalized(@"Could not save any photos", @"Не удалось сохранить фотографии", @"写真を保存できませんでした");
        [self finishExport:job title:result subtitle:summary success:complete];
        return;
    }
    NSString *phase = [NSString stringWithFormat:CLDLocalized(@"Photo %lu of %lu", @"Фото %lu из %lu", @"写真 %lu／%lu"),
                       (unsigned long)(index + 1), (unsigned long)job.photos.count];
    [self showPhase:job phase:phase progress:@((double)saved / job.photos.count)];
    [self fetchPhotoSources:CLDExportSources(job.photos[index], 6) index:0 job:job completion:^(NSData *data, UIImage *image) {
        if (self.active != job || job.finished) return;
        if (!image) { [self savePhotosForJob:job index:index+1]; return; }
        job.committing = YES;
        [self importPhoto:job data:data image:image at:index fallback:NO];
    }];
}

- (void)importPhoto:(CLDExportJob *)job data:(NSData *)data image:(UIImage *)image at:(NSUInteger)index fallback:(BOOL)fallback {
    __block NSString *localID = nil;
    [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
        if (fallback) {
            localID = [PHAssetChangeRequest creationRequestForAssetFromImage:image].placeholderForCreatedAsset.localIdentifier;
        } else {
            PHAssetCreationRequest *request = [PHAssetCreationRequest creationRequestForAsset];
            [request addResourceWithType:PHAssetResourceTypePhoto data:data options:nil];
            localID = request.placeholderForCreatedAsset.localIdentifier;
        }
    } completionHandler:^(BOOL success, __unused NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.active != job || job.finished) return;
            if (!success && !fallback && !job.cancelled) {
                [self importPhoto:job data:data image:image at:index fallback:YES];
                return;
            }
            job.committing = NO;
            if (success) {
                if (localID.length) [job.assetIDs addObject:localID];
                [job.savedPositions addObject:job.positions[index]];
                job.bytes += data.length;
                // Checkpoint committed indices, never the temporary download URLs.
                if (job.savedPositions.count < job.photos.count)
                    CLDMediaRemember(job.owner, [job record:@"partial" note:nil]);
            }
            [self savePhotosForJob:job index:index+1];
        });
    }];
}

- (void)fetchPhotoSources:(NSArray<NSURL *> *)sources index:(NSUInteger)index job:(CLDExportJob *)job
               completion:(void (^)(NSData *data, UIImage *image))completion {
    if (self.active != job || job.finished) return;
    if (index >= sources.count) { completion(nil, nil); return; }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:sources[index] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:25];
    [request setValue:@"com.ss.iphone.ugc.Ame/TikTok" forHTTPHeaderField:@"User-Agent"];
    [request setValue:@"https://www.tiktok.com/" forHTTPHeaderField:@"Referer"];
    job.photoTask = [NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        UIImage *image = !error && data.length && CLDExportResponseOK(response) ? [UIImage imageWithData:data] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            job.photoTask = nil;
            if (self.active != job || job.finished) return;
            if (image) completion(data, image);
            else [self fetchPhotoSources:sources index:index+1 job:job completion:completion];
        });
    }];
    [job.photoTask resume];
}

- (void)URLSession:(__unused NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
      didWriteData:(__unused int64_t)written totalBytesWritten:(int64_t)total
      totalBytesExpectedToWrite:(int64_t)expected {
    CLDExportJob *job = self.active;
    if (!job || job.task != task || job.finished) return;
    job.bytes = total;
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (now - job.lastProgressUpdate < 0.18) return;
    job.lastProgressUpdate = now;
    job.progress = expected > 0 ? MIN(0.99, (double)total / expected) : -1;
    [job.hud setProgress:job.progress];
    CLDMediaNotify();
}

- (void)URLSession:(__unused NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
       didFinishDownloadingToURL:(NSURL *)location {
    CLDExportJob *job = self.active;
    if (!job || job.task != task || job.finished) return;
    job.task = nil;
    if (!CLDExportResponseOK(task.response)) {
        [self tryNextSource:job];
        return;
    }

    NSString *name = nil;
    if (job.kind == CLDExportAudio && job.sourceIndex <= job.musicCount) {
        NSString *extension = CLDExportAudioExtension(task.response, task.originalRequest.URL);
        name = [(job.audioName ?: @"TikTok audio") stringByAppendingPathExtension:extension];
    } else {
        name = [NSString stringWithFormat:@"video-%lu.mp4", (unsigned long)job.sourceIndex];
    }
    NSURL *file = [job.directory URLByAppendingPathComponent:name];
    if (![NSFileManager.defaultManager moveItemAtURL:location toURL:file error:nil]) {
        [self finishExport:job title:CLDLocalized(@"Could not create the export file", @"Не удалось создать файл", @"書き出しファイルを作成できません") subtitle:nil success:NO];
        return;
    }

    [self showPhase:job phase:CLDLocalized(@"Checking the file", @"Проверка файла", @"ファイルを確認中") progress:@(-1)];
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:file options:nil];
    [asset loadValuesAsynchronouslyForKeys:@[@"tracks"] completionHandler:^{
        BOOL loaded = [asset statusOfValueForKey:@"tracks" error:nil] == AVKeyValueStatusLoaded;
        AVAssetTrack *track = loaded ? [asset tracksWithMediaType:AVMediaTypeVideo].firstObject : nil;
        BOOL video = track != nil;
        CGSize size = track ? CGSizeApplyAffineTransform(track.naturalSize, track.preferredTransform) : CGSizeZero;
        NSString *quality = nil;
        if (video && isfinite(size.width) && isfinite(size.height) && size.width && size.height) {
            quality = [NSString stringWithFormat:@"%.0f × %.0f", fabs(size.width), fabs(size.height)];
            if (isfinite(track.nominalFrameRate) && track.nominalFrameRate > 0)
                quality = [quality stringByAppendingFormat:@" · %.1f fps", track.nominalFrameRate];
        }
        BOOL audio = loaded && [asset tracksWithMediaType:AVMediaTypeAudio].count > 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.active != job || job.finished) return;
            if (job.kind == CLDExportAudio && audio) {
                if (video || job.sourceIndex > job.musicCount) [self extractAudio:asset forJob:job];
                else [self shareAudio:file forJob:job];
                return;
            }
            if (job.kind == CLDExportVideo && video && audio) { job.actual = quality; [self saveVideo:file forJob:job silent:NO]; return; }
            if (job.kind == CLDExportVideo && video && !job.silentVideo) { job.silentVideo = file; job.silentQuality = quality; }
            else [NSFileManager.defaultManager removeItemAtURL:file error:nil];
            [self tryNextSource:job];
        });
    }];
}

- (void)URLSession:(__unused NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    CLDExportJob *job = self.active;
    if (!error || !job || job.task != task || job.finished) return;
    job.task = nil;
    [self tryNextSource:job];
}

- (void)extractAudio:(AVURLAsset *)asset forJob:(CLDExportJob *)job {
    AVAssetExportSession *exporter = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetAppleM4A];
    NSURL *output = [job.directory URLByAppendingPathComponent:[job.audioName stringByAppendingPathExtension:@"m4a"]];
    if ([asset.URL isEqual:output]) output = [job.directory URLByAppendingPathComponent:@"audio-track.m4a"];
    if (![exporter.supportedFileTypes containsObject:AVFileTypeAppleM4A]) {
        [NSFileManager.defaultManager removeItemAtURL:asset.URL error:nil];
        [self tryNextSource:job];
        return;
    }
    [self showPhase:job phase:CLDLocalized(@"Extracting audio", @"Извлечение звука", @"音声を抽出中") progress:@(-1)];
    exporter.outputURL = output;
    exporter.outputFileType = AVFileTypeAppleM4A;
    job.exporter = exporter;
    [exporter exportAsynchronouslyWithCompletionHandler:^{
        BOOL ok = exporter.status == AVAssetExportSessionStatusCompleted &&
            [NSFileManager.defaultManager attributesOfItemAtPath:output.path error:nil].fileSize > 0;
        [NSFileManager.defaultManager removeItemAtURL:asset.URL error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.active != job || job.finished) return;
            job.exporter = nil;
            if (ok) [self shareAudio:output forJob:job];
            else {
                [NSFileManager.defaultManager removeItemAtURL:output error:nil];
                [self tryNextSource:job];
            }
        });
    }];
}

- (void)shareAudio:(NSURL *)file forJob:(CLDExportJob *)job {
    UIViewController *host = [CLDDownloader topViewController];
    if (!host.viewIfLoaded.window) {
        [self finishExport:job title:CLDLocalized(@"Could not open the share sheet", @"Не удалось открыть меню экспорта", @"共有画面を開けませんでした") subtitle:nil success:NO];
        return;
    }
    job.committing = YES;
    job.bytes = [NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil].fileSize;
    [self showPhase:job phase:CLDLocalized(@"Choose where to save", @"Выберите, куда сохранить", @"保存先を選択") progress:@1];
    UIActivityViewController *activity = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
    activity.completionWithItemsHandler = ^(__unused UIActivityType type, BOOL completed, __unused NSArray *items, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) {
                [self finishExport:job title:CLDLocalized(@"Audio export failed", @"Не удалось экспортировать аудио", @"音声を書き出せませんでした") subtitle:nil success:NO];
            } else {
                NSString *result = completed ? CLDLocalized(@"Audio export finished", @"Аудио экспортировано", @"音声の書き出し完了") :
                                               CLDLocalized(@"Export cancelled", @"Экспорт отменён", @"書き出しをキャンセルしました");
                job.cancelled = !completed;
                [self finishExport:job title:result subtitle:nil success:completed];
            }
        });
    };
    [job.hud hideForShareSheet];
    [CLDPickerHost present:activity from:host];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self.active == job && !job.finished && !activity.presentingViewController && !activity.viewIfLoaded.window) {
            [self finishExport:job title:CLDLocalized(@"Could not open the share sheet", @"Не удалось открыть меню экспорта", @"共有画面を開けませんでした") subtitle:nil success:NO];
        }
    });
}

- (void)saveVideo:(NSURL *)file forJob:(CLDExportJob *)job silent:(BOOL)silent {
    job.bytes = [NSFileManager.defaultManager attributesOfItemAtPath:file.path error:nil].fileSize;
    if (silent) job.actual = job.silentQuality;
    [self showPhase:job phase:CLDLocalized(@"Saving to Photos", @"Сохранение в «Фото»", @"写真に保存中") progress:@(-1)];
    job.savingVideo = file;
    job.savingSilent = silent;
    [self allowPhotosForJob:job then:^{
        job.committing = YES;
        CLDMediaNotify();
        __block NSString *localID = nil;
        [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
            localID = [PHAssetCreationRequest creationRequestForAssetFromVideoAtFileURL:file].placeholderForCreatedAsset.localIdentifier;
        } completionHandler:^(BOOL success, __unused NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (self.active != job || job.finished) return;
                if (success) {
                    if (localID.length) [job.assetIDs addObject:localID];
                    [self completeVideoForJob:job saved:YES];
                } else if (UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(file.path)) {
                    UISaveVideoAtPathToSavedPhotosAlbum(file.path, self, @selector(videoExport:pathError:context:), NULL);
                } else {
                    [self completeVideoForJob:job saved:NO];
                }
            });
        }];
    }];
}

- (void)videoExport:(NSString *)path pathError:(NSError *)error context:(__unused void *)context {
    dispatch_async(dispatch_get_main_queue(), ^{
        CLDExportJob *job = self.active;
        if (!job.finished && [job.savingVideo.path isEqualToString:path]) [self completeVideoForJob:job saved:error == nil];
    });
}

- (void)completeVideoForJob:(CLDExportJob *)job saved:(BOOL)saved {
    if (!saved) {
        [self finishExport:job title:CLDLocalized(@"Photos could not import the video", @"«Фото» не смогли импортировать видео", @"写真に動画を読み込めませんでした")
                   subtitle:nil success:NO];
        return;
    }
    NSString *subtitle = job.savingSilent ? CLDLocalized(@"Saved without audio", @"Сохранено без звука", @"音声なしで保存しました") :
                                           CLDLocalized(@"Saved to Photos", @"Сохранено в «Фото»", @"写真に保存しました");
    [self finishExport:job title:CLDLocalized(@"Video export finished", @"Видео экспортировано", @"動画の書き出し完了")
               subtitle:subtitle success:YES];
}

+ (UIViewController *)topViewController {
    UIWindow *key = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) { if (w.isKeyWindow) { key = w; break; } }
        if (key) break;
    }
    UIViewController *top = key.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top;
}

#pragma mark - Fallback aweme finder (runtime)

+ (AWEAwemeModel *)findAwemeFromView:(UIView *)view {
    Class awemeCls = objc_getClass("AWEAwemeModel");
    if (!awemeCls) return nil;
    UIResponder *r = view;
    int hops = 0;
    while (r && hops++ < 14) {
        AWEAwemeModel *found = [self scanObject:r forClass:awemeCls];
        if (found) return found;
        r = r.nextResponder;
    }
    return nil;
}

+ (id)scanObject:(id)obj forClass:(Class)cls {
    if (!obj) return nil;
    unsigned int n = 0;
    Ivar *ivars = class_copyIvarList(object_getClass(obj), &n);
    id result = nil;
    for (unsigned int i = 0; i < n && !result; i++) {
        const char *enc = ivar_getTypeEncoding(ivars[i]);
        if (!enc || enc[0] != '@') continue;
        @try {
            id val = object_getIvar(obj, ivars[i]);
            if ([val isKindOfClass:cls]) result = val;
        } @catch (__unused NSException *e) {}
    }
    free(ivars);
    return result;
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
