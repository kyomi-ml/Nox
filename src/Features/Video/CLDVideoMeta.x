// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDLoc.h"
#import "CLDRegionHook.h"

double CLDVideoMetadataTimestamp(double timestamp);
NSString *CLDFormatVideoDate(double timestamp, BOOL full, BOOL useUTC);
BOOL CLDVideoMetadataMethod(Class owner, SEL selector, char result, BOOL objectArgument);
NSString *CLDVideoStampNativeText(id owner, UILabel *label);
BOOL CLDVideoStampApply(id owner, UILabel *label, NSRange range, NSString *replacement);
void CLDVideoStampReset(id owner);
NSString *CLDRegionJokeLabel(NSString *key, NSString *realISO);
NSDictionary *CLDSocialMe(NSString *uid);

static const void *kMetaOwnLabel = &kMetaOwnLabel;
static const void *kMetaViewOwner = &kMetaViewOwner;
static NSHashTable *gMetaElements;
static BOOL gMetaInactive;

@interface CLDMetaOwnerBox : NSObject
@property (nonatomic, weak) id owner;
@end

@implementation CLDMetaOwnerBox
@end

static NSString *CLDVideoMetaAge(double created) {
    double offset = MAX(0, NSDate.date.timeIntervalSince1970 - created);
    if (offset < 60) return CLDLocalized(@"just now", @"только что", @"たった今");
    double units[] = {60, 3600, 86400, 604800, 2592000, 31536000};
    NSInteger interval = offset < 3600 ? 0 : offset < 86400 ? 1 : offset < 604800 ? 2 :
                         offset < 2592000 ? 3 : offset < 31536000 ? 4 : 5;
    long count = (long)(offset / units[interval]);
    NSString *language = CLDLang();
    if ([language isEqualToString:@"ja"]) {
        return [NSString stringWithFormat:@"%ld%@前", count, @[@"分", @"時間", @"日", @"週間", @"か月", @"年"][interval]];
    }
    if ([language isEqualToString:@"ru"]) {
        NSArray<NSArray<NSString *> *> *forms = @[@[@"минуту", @"минуты", @"минут"], @[@"час", @"часа", @"часов"],
                                               @[@"день", @"дня", @"дней"], @[@"неделю", @"недели", @"недель"],
                                               @[@"месяц", @"месяца", @"месяцев"], @[@"год", @"года", @"лет"]];
        long ten = count % 10, hundred = count % 100;
        NSInteger form = ten == 1 && hundred != 11 ? 0 : ten >= 2 && ten <= 4 && (hundred < 12 || hundred > 14) ? 1 : 2;
        return [NSString stringWithFormat:@"%ld %@ назад", count, forms[interval][form]];
    }
    NSString *unit = @[@"minute", @"hour", @"day", @"week", @"month", @"year"][interval];
    return [NSString stringWithFormat:@"%ld %@%@ ago", count, unit, count == 1 ? @"" : @"s"];
}

static NSString *CLDVideoMetaCompactDate(double timestamp) {
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp];
    NSTimeZone *zone = NSTimeZone.localTimeZone;
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    calendar.timeZone = zone;
    BOOL today = [calendar isDateInToday:date];
    NSString *key = [NSString stringWithFormat:@"kyotok.date.compact.%@.%d", zone.name, today];
    NSMutableDictionary *cache = NSThread.currentThread.threadDictionary;
    NSDateFormatter *formatter = cache[key];
    if (!formatter) {
        formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.calendar = calendar;
        formatter.timeZone = zone;
        formatter.dateFormat = today ? @"HH:mm" : @"dd.MM.yy";
        cache[key] = formatter;
    }
    return [formatter stringFromDate:date];
}

static NSString *CLDVideoMetaRegion(id aweme) {
    if (![CLDSettings.shared boolForKey:@"videoMeta.region"]) return nil;
    id raw = CLDRegionRealAwemeRegion(aweme);
    NSString *country = [raw isKindOfClass:NSString.class] ? [raw uppercaseString] : nil;
    unichar first = country.length == 2 ? [country characterAtIndex:0] : 0;
    unichar last = country.length == 2 ? [country characterAtIndex:1] : 0;
    BOOL valid = first >= 'A' && first <= 'Z' && last >= 'A' && last <= 'Z';
    NSInteger style = [CLDSettings.shared integerForKey:@"videoMeta.regionStyle"];
    if (style == 1) return valid ? country : nil;
    if (style == 2) {
        if (!valid) return nil;
        NSLocale *locale = [NSLocale localeWithLocaleIdentifier:CLDLang()];
        return [locale displayNameForKey:NSLocaleCountryCode value:country] ?: country;
    }
    id author = CLDSafeKV(aweme, @"author");
    id rawID = CLDSafeKV(author, @"uid") ?: CLDSafeKV(author, @"userID");
    NSString *uid = [rawID isKindOfClass:NSString.class] || [rawID isKindOfClass:NSNumber.class] ? [rawID description] : nil;
    id jokeID = uid.length ? CLDSocialMe(uid)[@"jc"] : nil;
    NSString *joke = [jokeID isKindOfClass:NSString.class] ? CLDRegionJokeLabel(jokeID, country) : nil;
    if (joke.length) return joke;
    if (!valid) return nil;
    unichar flag[] = {0xD83C, (unichar)(0xDDE6 + first - 'A'), 0xD83C, (unichar)(0xDDE6 + last - 'A')};
    return [NSString stringWithCharacters:flag length:4];
}

static NSString *CLDVideoMetaDisplay(id aweme) {
    id raw = CLDSafeKV(aweme, @"createTime");
    double timestamp = [raw respondsToSelector:@selector(doubleValue)] ? CLDVideoMetadataTimestamp([raw doubleValue]) : 0;
    if (!timestamp) return nil;
    NSInteger format = [CLDSettings.shared integerForKey:@"videoMeta.format"];
    NSString *date = nil;
    switch (format) {
        case 1: date = CLDVideoMetaCompactDate(timestamp); break;
        case 2:
        case 3: date = CLDFormatVideoDate(timestamp, YES, format == 3); break;
        default: date = CLDVideoMetaAge(timestamp); break;
    }
    if (!date.length) return nil;
    NSString *region = CLDVideoMetaRegion(aweme);
    return region.length ? [NSString stringWithFormat:@"%@ · %@", date, region] : date;
}

static void CLDVideoMetaRemoveExtra(id element) {
    UILabel *label = objc_getAssociatedObject(element, kMetaOwnLabel);
    [label removeFromSuperview];
    if (label) objc_setAssociatedObject(element, kMetaOwnLabel, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDVideoMetaClear(id element) {
    CLDVideoMetaRemoveExtra(element);
    CLDVideoStampReset(element);
}

static BOOL CLDVideoMetaVisible(UIView *view) {
    UIWindow *window = view.window;
    UIWindowScene *scene = window.windowScene;
    if (!window.isKeyWindow || !scene || scene.activationState != UISceneActivationStateForegroundActive) return NO;
    for (UIView *parent = view; parent && parent != window; parent = parent.superview) {
        if (parent.hidden || parent.alpha < 0.06) return NO;
    }
    return YES;
}

static NSRange CLDVideoMetaRange(NSString *text) {
    if (!text.length || text.length > 96) return NSMakeRange(NSNotFound, 0);
    NSCharacterSet *separators = [NSCharacterSet characterSetWithCharactersInString:@" \t·•・"];
    NSCharacterSet *content = separators.invertedSet;
    NSRange first = [text rangeOfCharacterFromSet:content], last = [text rangeOfCharacterFromSet:content options:NSBackwardsSearch];
    if (first.location == NSNotFound || last.location == NSNotFound) return NSMakeRange(NSNotFound, 0);
    return NSMakeRange(first.location, NSMaxRange(last) - first.location);
}

static BOOL CLDVideoMetaPlaceExtra(id element, UIView *button, UIView *authorView, NSString *text) {
    if (!button.superview || ![button isDescendantOfView:authorView] || !CLDVideoMetaVisible(button)) return NO;
    UIView *host = button.superview;
    UILabel *extra = objc_getAssociatedObject(element, kMetaOwnLabel);
    CGRect anchor = [button convertRect:button.bounds toView:host];
    if (CGRectIsEmpty(anchor)) return NO;
    BOOL rtl = host.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat start = rtl ? CGRectGetMinX(anchor) - 6 : CGRectGetMaxX(anchor) + 6;
    CGFloat limit = rtl ? CGRectGetMinX(host.bounds) : CGRectGetMaxX(host.bounds);
    for (UIView *sibling in host.subviews) {
        if (sibling == button || sibling == extra || sibling.hidden || sibling.alpha < 0.06) continue;
        CGRect box = [sibling convertRect:sibling.bounds toView:host];
        if (CGRectGetMaxY(anchor) <= CGRectGetMinY(box) || CGRectGetMinY(anchor) >= CGRectGetMaxY(box)) continue;
        if (rtl && CGRectGetMinX(box) < start) limit = MAX(limit, CGRectGetMaxX(box) + 4);
        if (!rtl && CGRectGetMaxX(box) > start) limit = MIN(limit, CGRectGetMinX(box) - 4);
    }
    CGFloat freeWidth = rtl ? start - limit : limit - start;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (!isfinite(freeWidth) || freeWidth < 36) return NO;

    if (!extra) {
        extra = [UILabel new];
        extra.userInteractionEnabled = NO;
        extra.isAccessibilityElement = YES;
        extra.accessibilityTraits = UIAccessibilityTraitStaticText;
        extra.lineBreakMode = NSLineBreakByTruncatingTail;
        extra.numberOfLines = 1;
        extra.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        extra.textColor = [UIColor.whiteColor colorWithAlphaComponent:0.73];
        extra.shadowColor = [UIColor.blackColor colorWithAlphaComponent:0.45];
        extra.shadowOffset = CGSizeMake(0, 1);
        objc_setAssociatedObject(element, kMetaOwnLabel, extra, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (![extra.text isEqualToString:text]) extra.text = text;
    CGSize ideal = [extra sizeThatFits:CGSizeMake(CGFLOAT_MAX, MAX(1, CGRectGetHeight(anchor)))];
    CGFloat width = MIN(freeWidth, ceil(ideal.width));
    CGFloat height = MIN(CGRectGetHeight(anchor), ceil(ideal.height));
    if (width <= 0 || height <= 0) return NO;
    extra.frame = CGRectMake(rtl ? start - width : start, CGRectGetMidY(anchor) - height / 2, width, height);
    if (extra.superview != host) [host addSubview:extra];
    return YES;
}

static void CLDVideoMetaUpdate(id element) {
    if (!NSThread.isMainThread || !element) return;
    if (gMetaInactive || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        ![CLDSettings.shared boolForKey:@"feature.videoMeta"]) { CLDVideoMetaClear(element); return; }
    UIView *root = CLDSafeKV(element, @"authorView");
    if (![root isKindOfClass:UIView.class] || !CLDVideoMetaVisible(root)) { CLDVideoMetaClear(element); return; }
    CLDMetaOwnerBox *box = objc_getAssociatedObject(root, kMetaViewOwner);
    if (box.owner != element) {
        if (box.owner) CLDVideoMetaClear(box.owner);
        box = [CLDMetaOwnerBox new];
        box.owner = element;
        objc_setAssociatedObject(root, kMetaViewOwner, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    id aweme = CLDSafeKV(CLDSafeKV(element, @"viewModel"), @"model");
    Class model = objc_getClass("AWEAwemeModel");
    NSString *text = model && [aweme isKindOfClass:model] ? CLDVideoMetaDisplay(aweme) : nil;
    if (!text.length) { CLDVideoMetaClear(element); return; }
    UILabel *nativeLabel = CLDSafeKV(element, @"timeStampLabel");
    if ([nativeLabel isKindOfClass:UILabel.class] && [nativeLabel isDescendantOfView:root] && CLDVideoMetaVisible(nativeLabel)) {
        NSRange range = CLDVideoMetaRange(CLDVideoStampNativeText(element, nativeLabel));
        if (range.location != NSNotFound && CLDVideoStampApply(element, nativeLabel, range, text)) {
            CLDVideoMetaRemoveExtra(element);
            return;
        }
    }
    CLDVideoStampReset(element);
    UIView *button = CLDSafeKV(element, @"authorButton");
    if (![button isKindOfClass:UIView.class] || !CLDVideoMetaPlaceExtra(element, button, root, text)) CLDVideoMetaRemoveExtra(element);
}

static void CLDVideoMetaRegister(id element) {
    if (!NSThread.isMainThread) return;
    [gMetaElements addObject:element];
    CLDVideoMetaUpdate(element);
}

%group VideoMetaModel
%hook AWEPlayInteractionAuthorElement
- (void)updateWithModel:(id)model {
    if (NSThread.isMainThread) CLDVideoMetaClear(self);
    %orig;
    CLDVideoMetaRegister(self);
}
%end
%end

%group VideoMetaTimestamp
%hook AWEPlayInteractionAuthorElement
- (void)updateTimeStampLabel {
    if (NSThread.isMainThread) CLDVideoStampReset(self);
    %orig;
    CLDVideoMetaRegister(self);
}
%end
%end

%group VideoMetaShown
%hook AWEPlayInteractionAuthorElement
- (void)containerWillDisplay {
    %orig;
    CLDVideoMetaRegister(self);
}
%end
%end

%group VideoMetaReuse
%hook AWEPlayInteractionAuthorElement
- (void)containerPrepareForReuse {
    if (NSThread.isMainThread) {
        [gMetaElements removeObject:self];
        CLDVideoMetaClear(self);
    }
    %orig;
}
%end
%end

%group VideoMetaDispose
%hook AWEPlayInteractionAuthorElement
- (void)componentViewDidDisposed {
    if (NSThread.isMainThread) {
        [gMetaElements removeObject:self];
        CLDVideoMetaClear(self);
    }
    %orig;
}
%end
%end

%group VideoMetaAuthorLayout
%hook AWEPlayInteractionAuthorView
- (void)layoutSubviews {
    %orig;
    if (!NSThread.isMainThread) return;
    id element = ((CLDMetaOwnerBox *)objc_getAssociatedObject(self, kMetaViewOwner)).owner;
    if (element && [gMetaElements containsObject:element]) CLDVideoMetaUpdate(element);
}
- (void)didMoveToWindow {
    %orig;
    if (!NSThread.isMainThread) return;
    id element = ((CLDMetaOwnerBox *)objc_getAssociatedObject(self, kMetaViewOwner)).owner;
    if (element && [gMetaElements containsObject:element]) CLDVideoMetaUpdate(element);
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class author = objc_getClass("AWEPlayInteractionAuthorElement");
    if (!author) return;
    gMetaElements = [NSHashTable weakObjectsHashTable];
    if (CLDVideoMetadataMethod(author, @selector(updateWithModel:), 'v', YES)) %init(VideoMetaModel);
    if (CLDVideoMetadataMethod(author, @selector(updateTimeStampLabel), 'v', NO)) %init(VideoMetaTimestamp);
    if (CLDVideoMetadataMethod(author, @selector(containerWillDisplay), 'v', NO)) %init(VideoMetaShown);
    if (CLDVideoMetadataMethod(author, @selector(containerPrepareForReuse), 'v', NO)) %init(VideoMetaReuse);
    if (CLDVideoMetadataMethod(author, @selector(componentViewDidDisposed), 'v', NO)) %init(VideoMetaDispose);
    Class view = objc_getClass("AWEPlayInteractionAuthorView");
    if (view && [view isSubclassOfClass:UIView.class]) %init(VideoMetaAuthorLayout);

    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[CLDSettingsDidChangeNotification, NSSystemTimeZoneDidChangeNotification, CLDLanguageDidChangeNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            for (id element in gMetaElements.allObjects) CLDVideoMetaUpdate(element);
        }];
    }
    [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) {
        gMetaInactive = YES;
        for (id element in gMetaElements.allObjects) CLDVideoMetaClear(element);
    }];
    [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                       usingBlock:^(__unused NSNotification *note) {
        gMetaInactive = NO;
        for (id element in gMetaElements.allObjects) CLDVideoMetaUpdate(element);
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
