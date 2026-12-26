// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDLoc.h"

static const void *kDateStampOwner = &kDateStampOwner;
static const void *kDateStampToken = &kDateStampToken;
static const void *kExactDateRequest = &kExactDateRequest;
static const void *kRepostTimestamp = &kRepostTimestamp;
static NSHashTable *gExactElements;
static BOOL gExactInactive;

double CLDVideoMetadataTimestamp(double timestamp) {
    if (!isfinite(timestamp) || timestamp <= 0) return 0;
    if (timestamp > 100000000000.0) timestamp /= 1000.0;
    return timestamp >= 1000000000.0 && timestamp <= 4102444800.0 ? timestamp : 0;
}

NSString *CLDFormatVideoDate(double timestamp, BOOL full, BOOL useUTC) {
    timestamp = CLDVideoMetadataTimestamp(timestamp);
    if (!timestamp) return nil;
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp];
    NSTimeZone *zone = useUTC ? [NSTimeZone timeZoneForSecondsFromGMT:0] : NSTimeZone.localTimeZone;
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = zone;
    BOOL year = full || [calendar component:NSCalendarUnitYear fromDate:date] !=
                        [calendar component:NSCalendarUnitYear fromDate:NSDate.date];
    NSString *language = CLDLang();
    NSString *key = [NSString stringWithFormat:@"kyotok.date.%@.%@.%d", language, zone.name, year];
    NSMutableDictionary *cache = NSThread.currentThread.threadDictionary;
    NSDateFormatter *formatter = cache[key];
    if (!formatter) {
        formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:language];
        formatter.calendar = calendar;
        formatter.timeZone = zone;
        [formatter setLocalizedDateFormatFromTemplate:year ? @"yMMMdjm" : @"MMMdjm"];
        cache[key] = formatter;
    }
    NSString *value = [formatter stringFromDate:date];
    return useUTC ? [value stringByAppendingString:@" UTC"] : value;
}

static BOOL CLDStampMatches(UILabel *label, NSString *text, NSAttributedString *attributed) {
    NSString *currentText = label.text;
    NSAttributedString *currentAttributed = label.attributedText;
    return (currentText == text || [currentText isEqualToString:text]) &&
           (currentAttributed == attributed || [currentAttributed isEqualToAttributedString:attributed]);
}

static void CLDStampRestore(UILabel *label, id token, NSString *original, NSAttributedString *prior,
                           NSString *written, NSAttributedString *writtenAttributes) {
    if (!label || objc_getAssociatedObject(label, kDateStampToken) != token) return;
    objc_setAssociatedObject(label, kDateStampToken, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!CLDStampMatches(label, written, writtenAttributes)) return;
    if (prior) label.attributedText = prior;
    else label.text = original;
}

@interface CLDScopedVideoStamp : NSObject
@property (nonatomic, weak) UILabel *label;
@property (nonatomic, strong) NSObject *token;
@property (nonatomic, copy) NSString *original;
@property (nonatomic, copy) NSAttributedString *originalAttributes;
@property (nonatomic, copy) NSString *written;
@property (nonatomic, copy) NSAttributedString *writtenAttributes;
@end

@implementation CLDScopedVideoStamp
- (void)dealloc {
    UILabel *label = _label;
    if (!label) return;
    NSObject *token = _token;
    NSString *original = _original, *written = _written;
    NSAttributedString *originalAttributes = _originalAttributes, *writtenAttributes = _writtenAttributes;
    void (^restore)(void) = ^{ CLDStampRestore(label, token, original, originalAttributes, written, writtenAttributes); };
    if (NSThread.isMainThread) restore();
    else dispatch_async(dispatch_get_main_queue(), restore);
}
@end

void CLDVideoStampReset(id owner) {
    if (!NSThread.isMainThread || !owner) return;
    CLDScopedVideoStamp *state = objc_getAssociatedObject(owner, kDateStampOwner);
    if (!state) return;
    objc_setAssociatedObject(owner, kDateStampOwner, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDStampRestore(state.label, state.token, state.original, state.originalAttributes, state.written, state.writtenAttributes);
}

NSString *CLDVideoStampNativeText(id owner, UILabel *label) {
    if (!label) return nil;
    CLDScopedVideoStamp *state = owner ? objc_getAssociatedObject(owner, kDateStampOwner) : nil;
    if (state.label == label && objc_getAssociatedObject(label, kDateStampToken) == state.token &&
        CLDStampMatches(label, state.written, state.writtenAttributes)) return state.original ?: state.originalAttributes.string;
    return label.text ?: label.attributedText.string;
}

BOOL CLDVideoStampApply(id owner, UILabel *label, NSRange range, NSString *replacement) {
    if (!owner || !label || !replacement.length || !NSThread.isMainThread) return NO;
    CLDScopedVideoStamp *state = objc_getAssociatedObject(owner, kDateStampOwner);
    if (state && state.label != label) { CLDVideoStampReset(owner); state = nil; }
    id token = objc_getAssociatedObject(label, kDateStampToken);
    if (token && token != state.token) return NO;
    BOOL ours = state && CLDStampMatches(label, state.written, state.writtenAttributes);
    NSString *original = ours ? state.original : label.text;
    NSAttributedString *attributes = ours ? state.originalAttributes : label.attributedText;
    NSString *text = original ?: attributes.string;
    if (range.location > text.length || range.length > text.length - range.location) return NO;
    NSString *next = [text stringByReplacingCharactersInRange:range withString:replacement];
    if (!next.length || (ours && [state.written isEqualToString:next])) return next.length > 0;
    if (!state) {
        state = [CLDScopedVideoStamp new];
        state.token = [NSObject new];
        state.label = label;
        objc_setAssociatedObject(owner, kDateStampOwner, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(label, kDateStampToken, state.token, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    state.original = original;
    state.originalAttributes = attributes;
    if (attributes.length && [attributes.string isEqualToString:text]) {
        NSMutableAttributedString *edited = [attributes mutableCopy];
        NSUInteger position = MIN(range.location, attributes.length - 1);
        NSDictionary *style = [attributes attributesAtIndex:position effectiveRange:NULL];
        [edited replaceCharactersInRange:range withAttributedString:[[NSAttributedString alloc] initWithString:replacement attributes:style]];
        label.attributedText = edited;
    } else {
        label.text = next;
    }
    state.written = label.text;
    state.writtenAttributes = label.attributedText;
    return YES;
}

BOOL CLDVideoMetadataMethod(Class owner, SEL selector, char result, BOOL objectArgument) {
    Method method = owner ? class_getInstanceMethod(owner, selector) : NULL;
    if (!method || method_getNumberOfArguments(method) != (objectArgument ? 3 : 2)) return NO;
    char actual[16] = {0}, argument[16] = {0};
    method_getReturnType(method, actual, sizeof actual);
    if (actual[0] != result) return NO;
    if (!objectArgument) return YES;
    method_getArgumentType(method, 2, argument, sizeof argument);
    return argument[0] == '@' && argument[1] != '?';
}

typedef NS_ENUM(NSInteger, CLDExactKind) {
    CLDExactStory,
    CLDExactReshare,
    CLDExactRepost,
};

@interface CLDExactRequest : NSObject
@property (nonatomic, weak) id aweme;
@property (nonatomic) CLDExactKind kind;
@property (nonatomic) double timestamp;
@end

@implementation CLDExactRequest
@end

static double CLDExactNumber(id value) {
    return [value respondsToSelector:@selector(doubleValue)] ? CLDVideoMetadataTimestamp([value doubleValue]) : 0;
}

static id CLDExactAweme(id element, id model) {
    Class aweme = objc_getClass("AWEAwemeModel");
    if (!aweme) return nil;
    id vm = CLDSafeKV(element, @"viewModel");
    for (id object in @[model ?: NSNull.null, CLDSafeKV(element, @"model") ?: NSNull.null, vm ?: NSNull.null]) {
        if ([object isKindOfClass:aweme]) return object;
        for (NSString *key in @[@"aweme", @"awemeModel", @"model"]) {
            id nested = CLDSafeKV(object, key);
            if ([nested isKindOfClass:aweme]) return nested;
        }
    }
    return nil;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

static UIView *CLDExactRoot(id element) {
    for (NSString *key in @[@"viewIfLoaded", @"componentView", @"view"]) {
        UIView *view = CLDSafeKV(element, key);
        if ([view isKindOfClass:UIView.class] && view.window) return view;
    }
    return nil;
}

static NSRange CLDExactRelativeRange(NSString *text, BOOL wholeOnly) {
    if (!text.length || text.length > 96) return NSMakeRange(NSNotFound, 0);
    static NSRegularExpression *regex;
    static NSCharacterSet *separators;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *units = @"(?:сек(?:унда|унды|унд)?|с|мин(?:ута|уты|ут)?|м|ч|час(?:а|ов)?|дн(?:я|ей)?|д|день|нед(?:ели|ель|еля)?|н|мес(?:яц(?:а|ев)?)?|г|год(?:а)?|лет|s|sec|m|min|mins|h|hr|hrs|d|w|wk|wks|mo|y|yr|yrs|seconds?|minutes?|hours?|days?|weeks?|months?|years?)";
        NSString *pattern = [NSString stringWithFormat:@"(?<![\\p{L}\\p{N}_])(?:(?:\\d+|an?)\\s*%@\\.?(?:\\s*(?:назад|ago))?(?![\\p{L}\\p{N}_])|только что|just now|вчера|yesterday)|\\d+\\s*(?:秒|分|時間|日|週間|か月|ヶ月|年)前|たった今|昨日", units];
        regex = [NSRegularExpression regularExpressionWithPattern:pattern options:NSRegularExpressionCaseInsensitive error:nil];
        separators = [NSCharacterSet characterSetWithCharactersInString:@" \t\r\n·•・"];
    });
    NSArray<NSTextCheckingResult *> *matches = [regex matchesInString:text options:0 range:NSMakeRange(0, text.length)];
    if (matches.count != 1) return NSMakeRange(NSNotFound, 0);
    NSRange range = matches.firstObject.range;
    NSString *prefix = [[text substringToIndex:range.location] stringByTrimmingCharactersInSet:separators];
    NSString *suffix = [[text substringFromIndex:NSMaxRange(range)] stringByTrimmingCharactersInSet:separators];
    if (suffix.length || (wholeOnly && prefix.length)) return NSMakeRange(NSNotFound, 0);
    return range;
}

static BOOL CLDExactLabelUsable(UILabel *label, UIView *root) {
    UIWindowScene *scene = root.window.windowScene;
    if (![label isKindOfClass:UILabel.class] || label.window != root.window ||
        !root.window.isKeyWindow || !scene || scene.activationState != UISceneActivationStateForegroundActive ||
        ![label isDescendantOfView:root]) return NO;
    for (UIView *view = label; view; view = view.superview) {
        if (view.hidden || view.alpha < 0.06) return NO;
        if (view == root) return YES;
    }
    return NO;
}

static UILabel *CLDExactLabel(id owner, UIView *root, CLDExactKind kind, NSRange *replacement) {
    NSArray<NSString *> *keys = kind == CLDExactStory ? @[@"timestampLabel", @"timeStampLabel", @"timeLabel"] :
                                kind == CLDExactReshare ? @[@"suffixLabel", @"timestampLabel", @"timeLabel"] : @[@"timeLabel", @"timestampLabel"];
    for (NSString *key in keys) {
        UILabel *label = CLDSafeKV(owner, key);
        if (!CLDExactLabelUsable(label, root)) continue;
        NSString *text = CLDVideoStampNativeText(owner, label);
        NSRange range = CLDExactRelativeRange(text, kind == CLDExactStory);
        if (range.location != NSNotFound) { *replacement = range; return label; }
    }

    NSUInteger cursor = 0;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    UILabel *candidate = nil;
    while (cursor < queue.count && cursor < 32) {
        UIView *view = queue[cursor++];
        if (view.hidden || view.alpha < 0.06) continue;
        if ([view isKindOfClass:UILabel.class]) {
            UILabel *label = (UILabel *)view;
            NSRange range = CLDExactRelativeRange(CLDVideoStampNativeText(owner, label), YES);
            if (range.location == NSNotFound || !CLDExactLabelUsable(label, root)) continue;
            if (candidate) return nil;
            candidate = label;
            *replacement = range;
        } else {
            [queue addObjectsFromArray:view.subviews];
        }
    }
    return candidate;
}

static void CLDExactRefresh(id owner, CLDExactRequest *request) {
    if (!owner || !request || request != objc_getAssociatedObject(owner, kExactDateRequest)) return;
    if (gExactInactive || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        ![CLDSettings.shared boolForKey:@"feature.exactDates"]) { CLDVideoStampReset(owner); return; }
    id aweme = request.aweme;
    double timestamp = request.kind == CLDExactRepost ?
        (aweme ? CLDExactNumber(objc_getAssociatedObject(aweme, kRepostTimestamp)) : 0) : request.timestamp;
    UIView *root = CLDExactRoot(owner);
    if (!timestamp || !root) { CLDVideoStampReset(owner); return; }
    NSRange replacement = NSMakeRange(NSNotFound, 0);
    UILabel *label = CLDExactLabel(owner, root, request.kind, &replacement);
    if (!label) { CLDVideoStampReset(owner); return; }
    NSString *date = CLDFormatVideoDate(timestamp, NO, [CLDSettings.shared integerForKey:@"videoMeta.exactZone"] == 1);
    if (!CLDVideoStampApply(owner, label, replacement, date)) CLDVideoStampReset(owner);
}

static void CLDExactCapture(id owner, id model, CLDExactKind kind) {
    if (!NSThread.isMainThread) {
        __weak id weakOwner = owner;
        dispatch_async(dispatch_get_main_queue(), ^{ if (weakOwner) CLDExactCapture(weakOwner, model, kind); });
        return;
    }
    CLDExactRequest *request = [CLDExactRequest new];
    request.aweme = CLDExactAweme(owner, model);
    request.kind = kind;
    request.timestamp = CLDExactNumber(CLDSafeKV(request.aweme, @"createTime"));
    objc_setAssociatedObject(owner, kExactDateRequest, request, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gExactElements addObject:owner];
    CLDExactRefresh(owner, request);
    __weak id weakOwner = owner;
    dispatch_async(dispatch_get_main_queue(), ^{ CLDExactRefresh(weakOwner, request); });
}

static void CLDExactRefreshAll(void) {
    for (id element in gExactElements.allObjects) CLDExactRefresh(element, objc_getAssociatedObject(element, kExactDateRequest));
}

%group ExactStoryTimestamp
%hook TTKStoryImmersiveTopTimestampElement
- (void)updateWithModel:(id)model {
    CLDVideoStampReset(self);
    %orig;
    CLDExactCapture(self, model, CLDExactStory);
}
%end
%end

%group ExactStoryReshare
%hook TTKStoryImmersiveTopReshareSubtitleElement
- (void)updateWithModel:(id)model {
    CLDVideoStampReset(self);
    %orig;
    CLDExactCapture(self, model, CLDExactReshare);
}
%end
%end

%group ExactRepostBar
%hook TTKFWTFRepostBarElement
- (void)updateWithModel:(id)model {
    CLDVideoStampReset(self);
    %orig;
    CLDExactCapture(self, model, CLDExactRepost);
}
%end
%end

%group ExactRepostSource
%hook TTKFWTFAwemeExt
- (id)repostData {
    id post = %orig;
    id aweme = CLDSafeKV(self, @"aweme");
    if (aweme) {
        double seconds = CLDExactNumber(CLDSafeKV(post, @"repostTime"));
        objc_setAssociatedObject(aweme, kRepostTimestamp, seconds > 0 ? @(seconds) : nil, OBJC_ASSOCIATION_RETAIN);
    }
    return post;
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    gExactElements = [NSHashTable weakObjectsHashTable];
    SEL update = @selector(updateWithModel:);
    if (CLDVideoMetadataMethod(objc_getClass("TTKStoryImmersiveTopTimestampElement"), update, 'v', YES)) %init(ExactStoryTimestamp);
    if (CLDVideoMetadataMethod(objc_getClass("TTKStoryImmersiveTopReshareSubtitleElement"), update, 'v', YES)) %init(ExactStoryReshare);
    if (CLDVideoMetadataMethod(objc_getClass("TTKFWTFRepostBarElement"), update, 'v', YES)) %init(ExactRepostBar);
    if (CLDVideoMetadataMethod(objc_getClass("TTKFWTFAwemeExt"), @selector(repostData), '@', NO)) %init(ExactRepostSource);
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, NSSystemTimeZoneDidChangeNotification, UISceneDidActivateNotification,
                                      CLDLanguageDidChangeNotification]) {
        [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                                                     usingBlock:^(__unused NSNotification *note) { CLDExactRefreshAll(); }];
    }
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                 usingBlock:^(__unused NSNotification *note) {
        gExactInactive = YES;
        for (id element in gExactElements.allObjects) CLDVideoStampReset(element);
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                 usingBlock:^(__unused NSNotification *note) {
        gExactInactive = NO;
        CLDExactRefreshAll();
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
