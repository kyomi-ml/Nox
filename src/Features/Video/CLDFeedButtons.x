// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDVisualActivity.h"
#import <objc/runtime.h>
#import <math.h>
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDSheet.h"
#import "CLDLoc.h"
#import "CLDLogger.h"
#import "CLDDownloadHUD.h"
#import "CLDRegistry.h"
#import "CLDGlobalChatVC.h"
#import "CLDSafeKV.h"

void CLDOpenTikTokURL(NSURL *url);

extern NSString * const CLDAdaptiveDidChangeNotification;
BOOL CLDAdaptiveIsOn(void);

static const void *kSideKey = &kSideKey;
static NSHashTable<UIView *> *gFeedViews;
static BOOL gAutoOn = NO;

#pragma mark - mood

static UIColor *CLDMoodColor(NSInteger v) {
    switch (v) {
        case 1: return [UIColor colorWithHue:0.50 saturation:0.72 brightness:0.80 alpha:1];
        case 2: return [UIColor colorWithHue:0.02 saturation:0.95 brightness:1.00 alpha:1];
        case 3: return [UIColor colorWithHue:0.78 saturation:0.85 brightness:0.66 alpha:1];
        case 4: {
            UIColor *live = CLDThemeLiveAccent();
            CLDThemeSetLiveAccent(nil);
            UIColor *base = CLDTheme.shared.accentBright;
            CLDThemeSetLiveAccent(live);
            CGFloat r = 0.5, g = 0.5, b = 0.5, a = 1;
            [base getRed:&r green:&g blue:&b alpha:&a];
            const CGFloat k = 0.5, grey = 0.34;
            return [UIColor colorWithRed:r * (1 - k) + grey * k green:g * (1 - k) + grey * k blue:b * (1 - k) + grey * k alpha:1];
        }
        default: return nil;
    }
}
static float CLDMoodSpeed(NSInteger v) { return v == 1 ? 0.6f : v == 2 ? 1.55f : v == 3 ? 0.82f : v == 4 ? 0.85f : 1.0f; }
__attribute__((unused)) static NSString *CLDMoodSymbol(NSInteger v) {
    return v == 1 ? @"leaf.fill" : v == 2 ? @"bolt.fill" : v == 3 ? @"moon.stars.fill" : v == 4 ? @"cloud.rain.fill" : @"theatermasks";
}
static BOOL CLDMoodOn(void) { return NO; }
static NSInteger CLDMoodVibe(void) { return CLDMoodOn() ? [CLDSettings.shared integerForKey:@"mood.vibe"] : 0; }

static void CLDMoodApplySpeed(void) {
    float sp = CLDMoodSpeed(CLDMoodVibe());
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) {
            NSString *n = NSStringFromClass(w.class);
            if ([n hasPrefix:@"CLD"] || [n containsString:@"Keyboard"] || [n containsString:@"TextEffects"]) continue;
            if (w.layer.speed != sp) w.layer.speed = sp;
        }
    }
}

static NSInteger gAppliedVibe = -1;
static void CLDMoodApply(BOOL announce) {
    NSInteger v = CLDMoodVibe();
    if (v == gAppliedVibe) {
        if (v > 0 && !CLDAdaptiveIsOn() && !CLDThemeLiveAccent()) {
            CLDThemeSetLiveAccent(CLDMoodColor(v));
            if (announce) [NSNotificationCenter.defaultCenter postNotificationName:CLDAdaptiveDidChangeNotification object:nil];
        }
        CLDMoodApplySpeed();
        return;
    }
    BOOL had = gAppliedVibe > 0;
    gAppliedVibe = v;
    if (v > 0 || had) {
        if (!CLDAdaptiveIsOn()) CLDThemeSetLiveAccent(CLDMoodColor(v));
        if (announce) {
            [NSNotificationCenter.defaultCenter postNotificationName:CLDAdaptiveDidChangeNotification object:nil];
            [NSNotificationCenter.defaultCenter postNotificationName:CLDSettingsDidChangeNotification object:nil];
        }
    }
    CLDMoodApplySpeed();
}

#pragma mark - auto scroll

static UIView *CLDRestingFeed(void) {
    UIView *best = nil;
    CGFloat greatest = 0;
    for (UIView *view in gFeedViews.allObjects) {
        UIWindow *window = view.window;
        if (!window.isKeyWindow || !CLDVisualWindowReady(window) || view.hidden || view.alpha < 0.1) continue;
        CGRect rect = [view convertRect:view.bounds toView:window];
        CGRect visible = CGRectIntersection(rect, window.bounds);
        if (CGRectIsEmpty(visible) || CGRectGetHeight(rect) < 300) continue;
        CGFloat coverage = CGRectGetHeight(visible) / CGRectGetHeight(rect);
        if (coverage >= 0.85 && coverage > greatest) {
            greatest = coverage;
            best = view;
        }
    }
    return best;
}

static UIScrollView *CLDFeedList(UIView *rest) {
    for (UIView *view = rest.superview; view; view = view.superview) {
        if (![view isKindOfClass:UIScrollView.class]) continue;
        UIScrollView *list = (UIScrollView *)view;
        if (list.bounds.size.height > 300 && list.contentSize.height > list.bounds.size.height) return list;
    }
    return nil;
}

static UIView *CLDFeedCell(UIView *rest) {
    UIView *cell = rest;
    for (NSInteger i = 0; i < 5 && cell.superview && ![cell.superview isKindOfClass:UIScrollView.class]; i++) {
        cell = cell.superview;
    }
    return cell;
}

static UISlider *CLDProgressOf(UIView *rest) {
    UIView *cell = CLDFeedCell(rest);
    UIView *list = cell.superview;
    NSMutableArray<UIView *> *roots = [NSMutableArray arrayWithObject:cell];
    if (list.superview) [roots addObject:list.superview];
    for (UIView *root in roots) {
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
        for (NSUInteger i = 0; i < queue.count && i < 300; i++) {
            UIView *view = queue[i];
            if (view.hidden || view.alpha < 0.1 || (view != root && view == list)) continue;
            if ([view isKindOfClass:UISlider.class] && [NSStringFromClass(view.class) containsString:@"Progress"] &&
                CGRectGetWidth(view.bounds) > 100) return (UISlider *)view;
            [queue addObjectsFromArray:view.subviews];
        }
    }
    return nil;
}

static BOOL CLDFeedCovered(UIView *rest) {
    UIWindow *window = rest.window;
    if (!window.isKeyWindow) return YES;
    for (UIView *up = rest; up && up != window; up = up.superview) {
        if (up.hidden || up.alpha < 0.1) return YES;
    }
    CGRect rect = [rest convertRect:rest.bounds toView:window];
    UIView *cell = CLDFeedCell(rest);
    CGPoint points[] = {
        CGPointMake(CGRectGetMidX(rect), CGRectGetMinY(rect) + CGRectGetHeight(rect) * 0.4),
        CGPointMake(CGRectGetMinX(rect) + CGRectGetWidth(rect) * 0.3, CGRectGetMinY(rect) + CGRectGetHeight(rect) * 0.75),
    };
    for (NSUInteger index = 0; index < sizeof points / sizeof points[0]; index++) {
        UIView *hit = [window hitTest:points[index] withEvent:nil];
        if (!hit || (![hit isDescendantOfView:cell] && ![cell isDescendantOfView:hit])) return YES;
    }
    return NO;
}

static BOOL CLDVideoPaused(UIView *rest) {
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:CLDFeedCell(rest)];
    for (NSUInteger i = 0; i < queue.count && i < 180; i++) {
        UIView *view = queue[i];
        if (view.hidden || view.alpha < 0.1) continue;
        if ([NSStringFromClass(view.class) containsString:@"PauseIcon"]) return YES;
        [queue addObjectsFromArray:view.subviews];
    }
    return NO;
}

static UIScrollView *CLDPhotoPager(UIView *rest) {
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:CLDFeedCell(rest)];
    for (NSUInteger i = 0; i < queue.count && i < 300; i++) {
        UIView *view = queue[i];
        if (view.hidden || view.alpha < 0.01) continue;
        if ([view isKindOfClass:UIScrollView.class]) {
            UIScrollView *pager = (UIScrollView *)view;
            if (pager.isPagingEnabled && pager.bounds.size.width > 200 &&
                pager.contentSize.width > pager.bounds.size.width * 1.45 &&
                pager.contentSize.height <= pager.bounds.size.height + 2) return pager;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    return nil;
}

static BOOL CLDScrollInMotion(UIScrollView *scroll) {
    return scroll.isTracking || scroll.isDragging || scroll.isDecelerating;
}

static BOOL CLDStepScroll(UIScrollView *scroll, BOOL horizontal) {
    if (!scroll || CLDScrollInMotion(scroll)) return NO;
    UIEdgeInsets insets = scroll.adjustedContentInset;
    CGFloat size = horizontal ? scroll.bounds.size.width : scroll.bounds.size.height;
    CGFloat content = horizontal ? scroll.contentSize.width : scroll.contentSize.height;
    CGFloat before = horizontal ? insets.left : insets.top;
    CGFloat after = horizontal ? insets.right : insets.bottom;
    CGPoint offset = scroll.contentOffset;
    CGFloat from = horizontal ? offset.x : offset.y;
    if (size <= 1) return NO;
    CGFloat bound = MAX(-before, content - size + after);
    CGFloat nextPage = (round((from + before) / size) + 1) * size;
    if (content - nextPage < size * 0.5) return NO;
    CGFloat destination = MIN(bound, nextPage - before);
    if (destination <= from + 2) return NO;
    if (horizontal) offset.x = destination;
    else offset.y = destination;
    [scroll setContentOffset:offset animated:YES];

    id<UIScrollViewDelegate> delegate = scroll.delegate;
    if (![delegate respondsToSelector:@selector(scrollViewDidEndScrollingAnimation:)] &&
        [delegate respondsToSelector:@selector(scrollViewDidEndDecelerating:)]) {
        __weak UIScrollView *weakScroll = scroll;
        __weak id<UIScrollViewDelegate> weakDelegate = delegate;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.44 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIScrollView *settled = weakScroll;
            id<UIScrollViewDelegate> current = weakDelegate;
            if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive || !settled.window.isKeyWindow ||
                !current || current != settled.delegate || CLDScrollInMotion(settled)) return;
            CGPoint actual = settled.contentOffset;
            if (fabs(actual.x - offset.x) <= 2 && fabs(actual.y - offset.y) <= 2) {
                [current scrollViewDidEndDecelerating:settled];
            }
        });
    }
    return YES;
}

static BOOL CLDNextVideo(UIView *rest) { return CLDStepScroll(CLDFeedList(rest), NO); }

static id CLDAwemeOf(UIView *rest);
static BOOL CLDInHomeFeed(UIView *rest);
static void CLDRefreshAllSide(void);
double CLDFeedItemDuration(id item);
id CLDPlayingEngine(void);
static __weak UIView *gWatching;
static __weak UIScrollView *gWatchingList;
static __weak UIView *gAutoEditor;
static NSString *gWatchID;
static CFTimeInterval gLastTick, gResyncAt, gMovedUntil;
static double gElapsed, gLastFrac = -1, gAutoProgress, gDuration;
static NSInteger gItemIndex, gPhotoIndex, gRemaining = -1, gPreviousMode = -1;
static BOOL gAutoSuspended, gAutoKeyboard, gAutoPaused;
static void CLDAutoPublish(double fraction, NSInteger remaining, BOOL paused) {
    fraction = MAX(0, MIN(1, fraction));
    if (fabs(fraction - gAutoProgress) < 0.001 && remaining == gRemaining && paused == gAutoPaused) return;
    gAutoProgress = fraction;
    gRemaining = remaining;
    gAutoPaused = paused;
    CLDRefreshAllSide();
}

static double CLDAutoDelay(NSString *key, double fallback, double min, double max) {
    id raw = [CLDSettings.shared objectForKey:key];
    double seconds = [raw respondsToSelector:@selector(doubleValue)] ? [raw doubleValue] : fallback;
    return !isfinite(seconds) || seconds <= 0 ? fallback : MAX(min, MIN(max, seconds));
}

static NSInteger CLDScrollIndex(UIScrollView *scroll, BOOL horizontal) {
    CGFloat length = horizontal ? scroll.bounds.size.width : scroll.bounds.size.height;
    if (length <= 1) return 0;
    CGFloat origin = horizontal ? scroll.contentOffset.x + scroll.adjustedContentInset.left :
                                   scroll.contentOffset.y + scroll.adjustedContentInset.top;
    return MAX(0, (NSInteger)llround(origin / length));
}

static void CLDAutoResetTimer(void) {
    gElapsed = 0;
    gLastFrac = -1;
    gMovedUntil = 0;
    CLDAutoPublish(0, -1, NO);
}

static void CLDAutoForgetItem(void) {
    gWatching = nil;
    gWatchingList = nil;
    gWatchID = nil;
    gResyncAt = 0;
    gDuration = 0;
    gPhotoIndex = -1;
    gPreviousMode = -1;
    CLDAutoResetTimer();
}

static BOOL CLDAutoClocking(void) {
    return gAutoOn && !gAutoSuspended && !gAutoKeyboard && !gAutoEditor.isFirstResponder && CLDVisualAppReady();
}

static double CLDPlaybackFraction(UIView *rest, UISlider *slider) {
    if (slider && slider.maximumValue > slider.minimumValue) {
        return MAX(0.0, MIN(1.0, (slider.value - slider.minimumValue) / (slider.maximumValue - slider.minimumValue)));
    }
    if (gDuration <= 0) return -1;
    id engine = CLDPlayingEngine();
    UIView *player = CLDSafeKV(engine, @"playerView");
    if (![player isKindOfClass:UIView.class] || player.window != rest.window) return -1;
    CGRect box = [rest convertRect:rest.bounds toView:rest.window];
    CGRect media = [player convertRect:player.bounds toView:rest.window];
    if (!CGRectContainsPoint(box, CGPointMake(CGRectGetMidX(media), CGRectGetMidY(media)))) return -1;
    id time = CLDSafeKV(engine, @"currentPlaybackTime");
    if (![time respondsToSelector:@selector(doubleValue)]) return -1;
    double seconds = [time doubleValue];
    return isfinite(seconds) && seconds >= 0 ? MAX(0, MIN(1, seconds / gDuration)) : -1;
}

static void CLDAutoTick(void) {
    CFTimeInterval now = CACurrentMediaTime();
    CFTimeInterval elapsed = gLastTick > 0 ? MAX(0, MIN(0.5, now - gLastTick)) : 0;
    gLastTick = now;
    if (!gAutoOn || ![CLDSettings.shared boolForKey:@"feature.autoScroll"]) return;
    if (!CLDAutoClocking()) { CLDAutoPublish(gAutoProgress, gRemaining, YES); return; }
    UIView *rest = CLDRestingFeed();
    UIScrollView *list = CLDFeedList(rest);
    if (!rest || !list || !CLDInHomeFeed(rest) || CLDScrollInMotion(list) || CLDFeedCovered(rest)) {
        CLDAutoPublish(gAutoProgress, gRemaining, YES);
        return;
    }
    if (gAutoPaused) elapsed = 0;
    if (now < gMovedUntil) return;
    NSInteger listIndex = CLDScrollIndex(list, NO);
    BOOL newItem = rest != gWatching || list != gWatchingList || listIndex != gItemIndex;
    if (newItem || now >= gResyncAt) {
        id model = CLDAwemeOf(rest);
        id raw = CLDSafeKV(model, @"awemeId") ?: CLDSafeKV(model, @"awemeID");
        NSString *identifier = [raw isKindOfClass:NSString.class] || [raw isKindOfClass:NSNumber.class] ? [raw description] : nil;
        newItem = newItem || (identifier.length && gWatchID.length && ![identifier isEqualToString:gWatchID]);
        if (newItem || identifier.length) gWatchID = identifier;
        gDuration = CLDFeedItemDuration(model);
        gResyncAt = now + 0.8;
    }
    if (newItem) {
        gWatching = rest;
        gWatchingList = list;
        gItemIndex = listIndex;
        gPhotoIndex = -1;
        gPreviousMode = -1;
        CLDAutoResetTimer();
        elapsed = 0;
    }

    UIScrollView *pager = CLDPhotoPager(rest);
    if (pager && (![CLDSettings.shared boolForKey:@"autoScroll.photos"] || CLDScrollInMotion(pager))) {
        CLDAutoPublish(gAutoProgress, gRemaining, YES);
        return;
    }
    if (pager && CLDScrollIndex(pager, YES) != gPhotoIndex) {
        gPhotoIndex = CLDScrollIndex(pager, YES);
        CLDAutoResetTimer();
        elapsed = 0;
    }
    NSInteger mode = pager ? 2 : ([CLDSettings.shared integerForKey:@"autoScroll.mode"] == 1 ? 1 : 0);
    if (mode != gPreviousMode) {
        gPreviousMode = mode;
        CLDAutoResetTimer();
        elapsed = 0;
    }
    UISlider *bar = mode == 1 ? CLDProgressOf(rest) : nil;
    if (bar.isTracking) {
        gLastFrac = -1;
        CLDAutoPublish(gAutoProgress, gRemaining, YES);
        return;
    }
    double fraction = mode == 1 ? CLDPlaybackFraction(rest, bar) : 0;
    BOOL nearEnd = gDuration > 0 ? (1 - fraction) * gDuration <= 0.40 : fraction >= 0.998;
    BOOL ended = mode == 1 && fraction >= 0 && (nearEnd || (gLastFrac > 0.78 && fraction < 0.16));
    if (!pager && CLDVideoPaused(rest) && !ended) {
        CLDAutoPublish(gAutoProgress, gRemaining, YES);
        return;
    }
    if (mode == 1) {
        if (fraction < 0) { CLDAutoPublish(gAutoProgress, -1, YES); return; }
        gLastFrac = fraction;
        NSInteger seconds = gDuration > 0 ? (NSInteger)ceil((1 - fraction) * MIN(3600, gDuration)) : -1;
        CLDAutoPublish(fraction, seconds, NO);
        if (!ended) return;
    } else {
        double seconds = pager ? CLDAutoDelay(@"autoScroll.photoSeconds", 3, 1.5, 30) :
                                 CLDAutoDelay(@"autoScroll.seconds", 15, 3, 120);
        gElapsed += elapsed;
        CLDAutoPublish(gElapsed / seconds, (NSInteger)ceil(MAX(0, seconds - gElapsed)), NO);
        if (gElapsed < seconds) return;
    }

    if ((pager && CLDStepScroll(pager, YES)) || CLDNextVideo(rest)) {
        gMovedUntil = now + 0.52;
        gElapsed = 0;
        gLastFrac = -1;
        CLDAutoPublish(0, -1, NO);
    } else {
        CLDAutoPublish(1, 0, YES);
    }
}

#pragma mark - mood: videos by hashtag, the look of the video

static UIViewController *CLDTopVC(UIView *v);
static void CLDRefreshSide(UIView *feed);

static NSArray<NSNumber *> *CLDMoodOrder(void) { return @[@0, @4, @1, @2, @3]; }
NSString *CLDMoodName(NSInteger v) {
    switch (v) {
        case 1: return CLDL(@"Спокойный");
        case 2: return CLDL(@"Энергичный");
        case 3: return CLDL(@"Загадочный");
        case 4: return CLDL(@"Грустный");
        default: return CLDL(@"Обычный");
    }
}

static NSArray<NSArray<NSString *> *> *CLDMoodWords(NSInteger v) {
    switch (v) {
        case 4: return @[
            @[@"грус", @"печал", @"тоск", @"слез", @"плач", @"плак", @"одиноч", @"одинок", @"разбитоесерд", @"разбитое",
              @"депрес", @"уныл", @"тлен", @"расставан", @"скучаю", @"больнодуше", @"сердцеразб", @"меланхол", @"безнадеж",
              @"сумн", @"смут", @"журб", @"сльоз", @"самотн", @"сумую", @"тужу",
              @"sad", @"sadness", @"crying", @"lonely", @"loneliness", @"heartbreak", @"heartbroken", @"brokenheart",
              @"depress", @"melanchol", @"tears", @"missyou", @"grust", @"toska", @"pechal", @"odinoch"],
            @[@"боль", @"больно", @"болит", @"сум", @"cry", @"alone", @"broken", @"pain", @"hurt"]];
        case 2: return @[
            @[@"энерг", @"драйв", @"мотивац", @"спорт", @"трениров", @"качалк", @"танц", @"хайп", @"тусов", @"вечеринк",
              @"движ", @"зарядк", @"бодр", @"адреналин", @"скорост", @"дрифт", @"фонк",
              @"енерг", @"тренуван", @"танц", @"мотивац",
              @"energy", @"energetic", @"hype", @"workout", @"fitness", @"dance", @"dancing", @"party", @"motivation",
              @"adrenaline", @"phonk", @"drift", @"rave", @"gymtok", @"gymmotivation", @"sport", @"running", @"edm",
              @"energiya", @"drayv"],
            @[@"gym", @"run", @"pump", @"бег", @"огонь", @"fire", @"lit"]];
        case 1: return @[
            @[@"спокой", @"уют", @"релакс", @"медитац", @"тишин", @"природ", @"дожд", @"закат", @"рассвет", @"умиротвор",
              @"нежн", @"атмосферн", @"эстетик",
              @"спокiй", @"спокій", @"затиш", @"природ", @"дощ",
              @"calm", @"chill", @"relax", @"cozy", @"cosy", @"asmr", @"lofi", @"aesthetic", @"nature", @"rain",
              @"sunset", @"sunrise", @"peaceful", @"slowliving", @"slowlife", @"meditation", @"ambient", @"healing",
              @"spokoy", @"uyut"],
            @[@"peace", @"уют", @"тихо"]];
        case 3: return @[
            @[@"мистик", @"мистич", @"загад", @"тайн", @"крип", @"хоррор", @"ужас", @"страш", @"паранорм", @"призрак",
              @"аномал", @"неразгад", @"жутк", @"ночн",
              @"містик", @"таємн", @"загадк", @"моторош", @"жахл",
              @"mystery", @"mysterious", @"creepy", @"horror", @"scary", @"paranormal", @"ghost", @"unsolved",
              @"conspiracy", @"eerie", @"liminal", @"backrooms", @"creepypasta", @"truecrime", @"mistika"],
            @[@"жах", @"dark", @"night"]];
        default: return @[@[], @[]];
    }
}
static NSArray<NSString *> *CLDMoodSearchTags(NSInteger v) {
    NSArray *ru, *en;
    switch (v) {
        case 4: ru = @[@"грусть", @"грустное", @"грустныевидео", @"тоска", @"одиночество", @"печаль", @"слезы", @"грустно", @"разбитоесердце", @"меланхолия"];
                en = @[@"sad", @"sadtok", @"sadedit", @"sadvibes", @"heartbreak", @"crying", @"lonely", @"sadsong"]; break;
        case 2: ru = @[@"энергия", @"мотивация", @"танцы", @"спорт", @"фонк", @"тренировка", @"драйв", @"вечеринка"];
                en = @[@"workout", @"dance", @"hype", @"phonk", @"energy", @"gymtok", @"party", @"motivation"]; break;
        case 1: ru = @[@"спокойствие", @"уют", @"природа", @"дождь", @"релакс", @"атмосфера", @"закат", @"тишина"];
                en = @[@"relax", @"asmr", @"lofi", @"aesthetic", @"cozy", @"calm", @"nature", @"rainsounds"]; break;
        case 3: ru = @[@"мистика", @"тайна", @"страшно", @"хоррор", @"паранормальное", @"крипи", @"жуть"];
                en = @[@"mystery", @"creepy", @"horror", @"paranormal", @"scary", @"unsolved", @"liminal"]; break;
        default: return @[];
    }
    NSString *lang = NSLocale.preferredLanguages.firstObject.lowercaseString ?: @"en";
    BOOL cyr = [lang hasPrefix:@"ru"] || [lang hasPrefix:@"uk"] || [lang hasPrefix:@"be"] || [lang hasPrefix:@"kk"];
    return cyr ? [ru arrayByAddingObjectsFromArray:en] : [en arrayByAddingObjectsFromArray:ru];
}

static NSString *CLDMoodNorm(NSString *s) {
    if (!s.length) return @"";
    NSString *t = [s.lowercaseString stringByReplacingOccurrencesOfString:@"ё" withString:@"е"];
    return [t stringByReplacingOccurrencesOfString:@"ї" withString:@"і"];
}

static void CLDMoodCollect(id aweme, NSMutableArray<NSString *> *tags, NSMutableArray<NSString *> *words) {
    for (id c in [CLDSafeKV(aweme, @"challengeList") isKindOfClass:NSArray.class] ? CLDSafeKV(aweme, @"challengeList") : @[]) {
        id n = CLDSafeKV(c, @"challengeName");
        if ([n isKindOfClass:NSString.class] && [n length]) [tags addObject:CLDMoodNorm(n)];
    }
    for (id x in [CLDSafeKV(aweme, @"textExtras") isKindOfClass:NSArray.class] ? CLDSafeKV(aweme, @"textExtras") : @[]) {
        id n = CLDSafeKV(x, @"hashtagName");
        if ([n isKindOfClass:NSString.class] && [n length]) [tags addObject:CLDMoodNorm(n)];
    }
    id desc = CLDSafeKV(aweme, @"descriptionString");
    if (![desc isKindOfClass:NSString.class]) return;
    NSString *d = CLDMoodNorm(desc);
    NSScanner *sc = [NSScanner scannerWithString:d];
    NSCharacterSet *stop = NSCharacterSet.alphanumericCharacterSet.invertedSet;
    while (!sc.isAtEnd) {
        [sc scanUpToString:@"#" intoString:NULL];
        if (![sc scanString:@"#" intoString:NULL]) break;
        NSString *tag = nil;
        if ([sc scanUpToCharactersFromSet:stop intoString:&tag] && tag.length) [tags addObject:tag];
    }
    for (NSString *w in [d componentsSeparatedByCharactersInSet:stop]) if (w.length >= 3) [words addObject:w];
}

static BOOL CLDMoodHit(NSString *w, NSArray<NSArray<NSString *> *> *dict) {
    for (NSString *e in dict[1]) if ([w isEqualToString:e]) return YES;
    for (NSString *st in dict[0]) if ([w hasPrefix:st]) return YES;
    return NO;
}
static BOOL CLDMoodTagHit(NSString *tag, NSArray<NSArray<NSString *> *> *dict) {
    if (CLDMoodHit(tag, dict)) return YES;
    for (NSString *st in dict[0]) if (st.length >= 4 && [tag containsString:st]) return YES;
    return NO;
}

static BOOL CLDMoodMatches(id aweme, NSInteger v) {
    NSArray<NSArray<NSString *> *> *dict = CLDMoodWords(v);
    if (!dict[0].count) return YES;
    NSMutableArray *tags = [NSMutableArray array], *words = [NSMutableArray array];
    CLDMoodCollect(aweme, tags, words);
    for (NSString *t in tags) if (CLDMoodTagHit(t, dict)) return YES;
    for (NSString *w in words) if (CLDMoodHit(w, dict)) return YES;
    return NO;
}

static id CLDAwemeOf(UIView *rest) {
    static Class awemeCls;
    if (!awemeCls) awemeCls = NSClassFromString(@"AWEAwemeModel");
    if (!awemeCls) return nil;
    {
        static Class descCls, avCls;
        if (!descCls) descCls = NSClassFromString(@"AWEPlayInteractionDescriptionLabel");
        if (!avCls) avCls = NSClassFromString(@"AWEPlayInteractionUserAvatarView");
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:rest];
        for (int k = 0; q.count && k < 500; k++) {
            UIView *x = q.firstObject; [q removeObjectAtIndex:0];
            if ((descCls && [x isKindOfClass:descCls]) || (avCls && [x isKindOfClass:avCls])) {
                id a = CLDSafeKV(x, @"model");
                if ([a isKindOfClass:awemeCls]) return a;
            }
            [q addObjectsFromArray:x.subviews];
        }
    }
    int n = 0;
    for (UIResponder *r = rest; r && n < 14; r = r.nextResponder, n++) {
        NSMutableArray *objs = [NSMutableArray arrayWithObject:r];
        id dl = CLDSafeKV(r, @"delegate"); if (dl) [objs addObject:dl];
        id vm = CLDSafeKV(r, @"viewModel"); if (vm) [objs addObject:vm];
        for (id o in objs)
            for (NSString *k in @[@"model", @"aweme", @"awemeModel", @"currentAweme", @"currentModel", @"feedModel"]) {
                id a = CLDSafeKV(o, k);
                if ([a isKindOfClass:awemeCls]) return a;
                id inner = a ? CLDSafeKV(a, @"aweme") ?: CLDSafeKV(a, @"model") : nil;
                if ([inner isKindOfClass:awemeCls]) return inner;
            }
    }
    return nil;
}

static BOOL CLDInHomeFeed(UIView *rest) {
    int n = 0;
    for (UIResponder *r = rest; r && n < 40; r = r.nextResponder, n++) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        NSString *c = NSStringFromClass(r.class);
        for (NSString *bad in @[@"Profile", @"Detail", @"Challenge", @"Search", @"Music", @"Collection", @"Favorite", @"Hashtag", @"Playlist", @"Mix"])
            if ([c containsString:bad]) return NO;
    }
    return YES;
}

static __weak UIView *gMoodLooked;
static CFTimeInterval gMoodRestSince;
static NSInteger gMoodSkips, gMoodSkipVibe = -1;
static BOOL gMoodHinted;
void CLDMoodSearch(UIViewController *from);

static void CLDMoodFeedTick(void) {
    NSInteger v = CLDMoodVibe();
    if (v != gMoodSkipVibe) { gMoodSkipVibe = v; gMoodSkips = 0; gMoodHinted = NO; gMoodLooked = nil; }
    if (v <= 0 || ![CLDSettings.shared boolForKey:@"mood.feed"]) return;
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    UIView *rest = CLDRestingFeed();
    CFTimeInterval now = CACurrentMediaTime();
    if (!rest) { gMoodLooked = nil; return; }
    if (rest != gMoodLooked) { gMoodLooked = rest; gMoodRestSince = now; return; }
    if (gMoodRestSince < 0) return;
    if (now - gMoodRestSince < 0.35) return;
    gMoodRestSince = -1;
    UIScrollView *list = CLDFeedList(rest);
    if (!list || list.isTracking || list.isDragging || list.isDecelerating || !CLDInHomeFeed(rest)) return;
    id aweme = CLDAwemeOf(rest);
    if (!aweme) return;
    if (CLDMoodMatches(aweme, v)) {
        if (gMoodSkips) CLDLog(@"mood: a %@ video after %ld skipped", CLDMoodName(v), (long)gMoodSkips);
        gMoodSkips = 0;
        return;
    }
    if (gMoodSkips >= 15) {
        if (!gMoodHinted) {
            gMoodHinted = YES;
            CLDLog(@"mood: 15 videos in a row without %@ tags — skipping paused", CLDMoodName(v));
            UIViewController *top = CLDTopVC(rest);
            if (top) [CLDSheet showActionsFrom:top title:CLDL(@"Мало видео под настроение")
                                      subtitle:CLDL(@"В ленте почти нет роликов с такими хэштегами. Открыть видео по хэштегам настроения?")
                                       actions:@[CLDL(@"Найти видео"), CLDL(@"Не сейчас")] symbols:@[@"magnifyingglass", @"xmark"]
                                   destructive:-1 onPick:^(NSInteger i) { if (i == 0) CLDMoodSearch(CLDTopVC(rest)); }];
        }
        return;
    }
    gMoodSkips++;
    CLDNextVideo(rest);
}

@interface CLDMoodVeil : UIView
@end
@implementation CLDMoodVeil
@end
static const void *kVeilKey = &kVeilKey;
static void CLDMoodStyleVideo(UIView *feed) {
    NSInteger v = CLDMoodVibe();
    CLDMoodVeil *veil = objc_getAssociatedObject(feed, kVeilKey);
    BOOL want = v == 4 || v == 2 || v == 3;
    if (!want) { [veil removeFromSuperview]; return; }
    if (!veil) {
        veil = [[CLDMoodVeil alloc] initWithFrame:feed.bounds];
        veil.userInteractionEnabled = NO;
        veil.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(feed, kVeilKey, veil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (veil.superview != feed || feed.subviews.firstObject != veil) [feed insertSubview:veil atIndex:0];
    if (!CGRectEqualToRect(veil.frame, feed.bounds)) veil.frame = feed.bounds;
    NSString *filter; UIColor *c; CGFloat a;
    if (v == 4) { filter = @"saturationBlendMode"; c = [UIColor colorWithWhite:0.5 alpha:1]; a = 0.9; }
    else if (v == 2) { filter = @"softLightBlendMode"; c = UIColor.whiteColor; a = 0.5; }
    else { filter = @"multiplyBlendMode"; c = [UIColor colorWithRed:0.62 green:0.55 blue:0.78 alpha:1]; a = 0.45; }
    if (![veil.layer.compositingFilter isEqual:filter]) veil.layer.compositingFilter = filter;
    if (![veil.backgroundColor isEqual:c]) veil.backgroundColor = c;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (veil.alpha != a) veil.alpha = a;
}

void CLDMoodPick(UIViewController *from) {
    if (!from) return;
    NSArray<NSNumber *> *order = CLDMoodOrder();
    NSMutableArray *names = [NSMutableArray array], *sw = [NSMutableArray array];
    for (NSNumber *n in order) {
        [names addObject:CLDMoodName(n.integerValue)];
        [sw addObject:n.integerValue ? CLDMoodColor(n.integerValue) : CLDTheme.shared.accentBright];
    }
    [names addObject:CLDL(@"Найти видео по хэштегам…")];
    [sw addObject:[UIColor colorWithWhite:0.6 alpha:1]];
    NSInteger cur = [order indexOfObject:@([CLDSettings.shared integerForKey:@"mood.vibe"])];
    __weak UIViewController *wf = from;
    [CLDSheet showOptionsFrom:from title:CLDL(@"Настроение") options:names swatches:sw
                     selected:cur == NSNotFound ? 0 : cur onPick:^(NSInteger i) {
        if (i >= (NSInteger)order.count) { CLDMoodSearch(wf); return; }
        [CLDSettings.shared setInteger:order[i].integerValue forKey:@"mood.vibe"];
        if (order[i].integerValue && ![CLDSettings.shared boolForKey:@"feature.mood"]) [CLDSettings.shared setBool:YES forKey:@"feature.mood"];
        CLDMoodApply(YES);
        for (UIView *v in gFeedViews.allObjects) CLDRefreshSide(v);
    }];
}

void CLDMoodSearch(UIViewController *from) {
    if (!from) return;
    NSInteger v = [CLDSettings.shared integerForKey:@"mood.vibe"];
    if (v <= 0) v = 4;
    NSArray<NSString *> *tags = CLDMoodSearchTags(v);
    NSMutableArray *labels = [NSMutableArray array], *syms = [NSMutableArray array];
    for (NSString *t in tags) { [labels addObject:[@"#" stringByAppendingString:t]]; [syms addObject:@"number"]; }
    [labels insertObject:CLDL(@"Подборка по всем хэштегам") atIndex:0];
    [syms insertObject:@"sparkle.magnifyingglass" atIndex:0];
    [CLDSheet showActionsFrom:from title:[NSString stringWithFormat:CLDL(@"Видео: %@"), CLDMoodName(v).lowercaseString]
                     subtitle:CLDL(@"«Подборка» ищет в TikTok ролики сразу по нескольким хэштегам настроения; хэштег ниже — его страница со всеми роликами.")
                      actions:labels symbols:syms destructive:-1 onPick:^(NSInteger i) {
        if (i == 0) {
            static NSInteger round;
            NSUInteger k = tags.count, start = (NSUInteger)(round++ * 3) % MAX((NSUInteger)1, k);
            NSMutableArray *q = [NSMutableArray array];
            for (NSUInteger j = 0; j < MIN((NSUInteger)4, k); j++) [q addObject:[@"#" stringByAppendingString:tags[(start + j) % k]]];
            NSString *query = [q componentsJoinedByString:@" "];
            NSURLComponents *c = [NSURLComponents componentsWithString:@"https://www.tiktok.com/search"];
            c.queryItems = @[[NSURLQueryItem queryItemWithName:@"q" value:query]];
            CLDLog(@"mood: search %@", query);
            if (c.URL) CLDOpenTikTokURL(c.URL);
            return;
        }
        i--;
        if (i < 0 || i >= (NSInteger)tags.count) return;
        NSString *enc = [tags[i] stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
        NSURL *u = [NSURL URLWithString:[@"https://www.tiktok.com/tag/" stringByAppendingString:enc ?: @""]];
        CLDLog(@"mood: open #%@", tags[i]);
        if (u) CLDOpenTikTokURL(u);
    }];
}

#pragma mark - the button

@interface CLDSideButton : UIButton
@property (nonatomic, strong) UIVisualEffectView *frost;
@property (nonatomic, strong) CAShapeLayer *track, *ring;
@property (nonatomic, strong) UIImageView *glyph;
@property (nonatomic, strong) UILabel *countdown;
@end
@implementation CLDSideButton
- (BOOL)pointInside:(CGPoint)point withEvent:(__unused UIEvent *)event {
    return CGRectContainsPoint(CGRectInset(self.bounds, -3, -3), point);
}
@end

static UIImage *CLDSideIcon(NSString *sym) {
    UIImageSymbolConfiguration *c = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    return [UIImage systemImageNamed:sym withConfiguration:c] ?: [UIImage systemImageNamed:@"circle" withConfiguration:c];
}

static UIViewController *CLDTopVC(UIView *v) {
    UIViewController *top = v.window.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top;
}

static void CLDRefreshSide(UIView *feed);
static void CLDRefreshAllSide(void) { for (UIView *v in gFeedViews.allObjects) if (v.window) CLDRefreshSide(v); }

static NSTimer *gAutoTimer;

static void CLDAutoSchedule(void) {
    BOOL running = gAutoOn && !gAutoSuspended && CLDVisualAppReady();
    if (!running) {
        [gAutoTimer invalidate];
        gAutoTimer = nil;
        gLastTick = 0;
        return;
    }
    if (gAutoTimer) return;
    gAutoTimer = [NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(__unused NSTimer *timer) {
        @try {
            CLDAutoTick();
        } @catch (__unused NSException *exception) {
            gLastTick = 0;
            CLDAutoPublish(gAutoProgress, gRemaining, YES);
        }
    }];
    gAutoTimer.tolerance = 0.04;
    [NSRunLoop.mainRunLoop addTimer:gAutoTimer forMode:NSRunLoopCommonModes];
}

void CLDAutoScrollSet(BOOL on) {
    if (on && ![CLDSettings.shared boolForKey:@"feature.autoScroll"]) return;
    if (gAutoOn == on) return;
    gAutoOn = on;
    CLDAutoForgetItem();
    CLDAutoSchedule();
    CLDRefreshAllSide();
}
BOOL CLDAutoScrollIsOn(void) { return gAutoOn; }

@interface CLDSideTarget : NSObject
@end
@implementation CLDSideTarget
+ (void)tap:(CLDSideButton *)b {
    [[UIImpactFeedbackGenerator.alloc initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    [UIView animateWithDuration:0.1 animations:^{ b.transform = CGAffineTransformMakeScale(0.88, 0.88); } completion:^(__unused BOOL f) {
        [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.55 initialSpringVelocity:0.8 options:UIViewAnimationOptionAllowUserInteraction
                         animations:^{ b.transform = CGAffineTransformIdentity; } completion:nil];
    }];
    CLDAutoScrollSet(!gAutoOn);
}
@end

static CLDSideButton *CLDMakeSide(void) {
    CLDSideButton *b = [CLDSideButton buttonWithType:UIButtonTypeCustom];
    b.accessibilityLabel = CLDLocalized(@"Auto-scroll", @"Автопролистывание", @"自動スクロール");
    b.frost = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    b.frost.userInteractionEnabled = NO;
    b.frost.clipsToBounds = YES;
    [b addSubview:b.frost];
    b.track = [CAShapeLayer layer];
    b.ring = [CAShapeLayer layer];
    for (CAShapeLayer *l in @[b.track, b.ring]) {
        l.fillColor = UIColor.clearColor.CGColor;
        l.lineWidth = 2;
        l.lineCap = kCALineCapRound;
        [b.layer addSublayer:l];
    }
    b.track.strokeColor = [UIColor colorWithWhite:1 alpha:0.16].CGColor;
    b.glyph = [UIImageView new];
    b.glyph.contentMode = UIViewContentModeCenter;
    b.glyph.userInteractionEnabled = NO;
    [b addSubview:b.glyph];
    b.countdown = [UILabel new];
    b.countdown.textAlignment = NSTextAlignmentCenter;
    b.countdown.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightSemibold];
    b.countdown.textColor = UIColor.whiteColor;
    b.countdown.accessibilityElementsHidden = YES;
    [b addSubview:b.countdown];
    [b addTarget:CLDSideTarget.class action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    return b;
}

static void CLDRefreshSide(UIView *feed) {
    BOOL autoS = [CLDSettings.shared boolForKey:@"feature.autoScroll"] && CLDInHomeFeed(feed);
    NSMutableArray<CLDSideButton *> *btns = objc_getAssociatedObject(feed, kSideKey);
    if (!autoS) {
        for (UIView *b in btns) [b removeFromSuperview];
        objc_setAssociatedObject(feed, kSideKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!btns) {
        btns = [NSMutableArray arrayWithObject:CLDMakeSide()];
        objc_setAssociatedObject(feed, kSideKey, btns, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CLDSideButton *b = btns.firstObject;
    const CGFloat S = 38;
    CGFloat top = feed.window.safeAreaInsets.top + 112, x = feed.bounds.size.width - 15 - S;
    if (b.superview != feed) [feed addSubview:b];
    [feed bringSubviewToFront:b];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGRect f = CGRectMake(x, top, S, S);
    if (!CGRectEqualToRect(b.frame, f) && CGAffineTransformIsIdentity(b.transform)) b.frame = f;
    b.frost.frame = b.bounds;
    b.frost.layer.cornerRadius = S / 2;
    UIBezierPath *p = [UIBezierPath bezierPathWithArcCenter:CGPointMake(S / 2, S / 2) radius:S / 2 - 1.5
                                                 startAngle:-M_PI_2 endAngle:M_PI * 1.5 clockwise:YES];
    b.track.path = p.CGPath; b.ring.path = p.CGPath;
    b.track.frame = b.bounds; b.ring.frame = b.bounds;
    BOOL current = gAutoOn && feed == gWatching;
    b.track.hidden = !current;
    b.ring.hidden = !current;
    b.ring.strokeColor = [CLDTheme.shared.accentBright colorWithAlphaComponent:gAutoPaused ? 0.5 : 1].CGColor;
    [CATransaction commit];
    CGFloat want = current ? MAX(0.02, gAutoProgress) : 0;
    [CATransaction begin];
    [CATransaction setAnimationDuration:want < b.ring.strokeEnd ? 0 : 0.26];
    [CATransaction setAnimationTimingFunction:[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear]];
    b.ring.strokeEnd = want;
    [CATransaction commit];
    b.glyph.frame = b.bounds;
    b.countdown.frame = b.bounds;
    id setting = [CLDSettings.shared objectForKey:@"autoScroll.countdown"];
    BOOL display = current && gRemaining > 0 && (![setting respondsToSelector:@selector(boolValue)] || [setting boolValue]);
    b.countdown.hidden = !display;
    b.glyph.hidden = display;
    if (display) {
        b.countdown.text = gRemaining < 60 ? [NSString stringWithFormat:@"%ld", (long)gRemaining] :
            [NSString stringWithFormat:@"%ld:%02ld", (long)(gRemaining / 60), (long)(gRemaining % 60)];
        b.countdown.alpha = gAutoPaused ? 0.6 : 1;
    }
    b.glyph.image = CLDSideIcon(gAutoOn ? @"pause.fill" : @"chevron.down");
    b.glyph.tintColor = UIColor.whiteColor;
    b.alpha = gAutoOn ? 1 : 0.85;
    if (current && gAutoPaused) {
        b.accessibilityValue = CLDLocalized(@"Paused", @"Пауза", @"一時停止中");
    } else if (display) {
        b.accessibilityValue = [NSString stringWithFormat:CLDLocalized(@"%ld s remaining", @"Осталось %ld с", @"残り%ld秒"),
                               (long)gRemaining];
    } else {
        b.accessibilityValue = gAutoOn ? CLDLocalized(@"On", @"Включено", @"オン") :
                                        CLDLocalized(@"Off", @"Выключено", @"オフ");
    }
}

#pragma mark - Feed contrast, temporary focus and playback gestures

void CLDFeedApplyContrast(UIView *feed, CGFloat luminance);
double CLDPartyPlaybackPosition(NSString *video);
BOOL CLDPartySeek(NSString *video, double position);
static __weak UIView *gSampledFeed;
static CGFloat gFeedLuminance = .55;
static __weak UIView *gFocusFeed;
static UIControl *gFocusExit;
static NSMapTable<UIView *, NSNumber *> *gFocusAlpha;
static const void *kFeedCommands = &kFeedCommands;
static void CLDConfigureFeedWork(void);

BOOL CLDFeedWantsSample(void) {
    if (gFocusExit || !CLDVisualAppReady()) return NO;
    UIView *feed = CLDRestingFeed();
    return feed && !CLDScrollInMotion(CLDFeedList(feed)) && !CLDFeedCovered(feed);
}

void CLDFeedUpdateSample(UIColor *sample) {
    UIView *feed = CLDRestingFeed();
    if (!feed || gFocusExit) return;
    CGFloat r=0, g=0, b=0;
    CGFloat value = [sample getRed:&r green:&g blue:&b alpha:NULL] ? MIN(1, (.2126*r+.7152*g+.0722*b)/.78) : .55;
    if (feed == gSampledFeed && fabs(value - gFeedLuminance) < .065) return;
    gFeedLuminance = feed == gSampledFeed && !CLDTheme.shared.reduceMotion ? .68*value + .32*gFeedLuminance : value;
    gSampledFeed = feed;
    CLDFeedApplyContrast(feed, gFeedLuminance);
}

static NSString *CLDFeedVideoID(id item) {
    id raw = CLDSafeKV(item, @"awemeId") ?: CLDSafeKV(item, @"awemeID");
    if (![raw isKindOfClass:NSString.class] && ![raw isKindOfClass:NSNumber.class]) return nil;
    NSString *value = [raw description];
    if (!value.length || value.length > 30 ||
        [value rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location != NSNotFound) return nil;
    return value;
}

static void CLDEndFeedFocus(void) {
    if (!gFocusExit) return;
    [gFocusExit removeFromSuperview];
    gFocusExit = nil;
    for (UIView *view in gFocusAlpha.keyEnumerator) {
        if (view.alpha == 0) view.alpha = [gFocusAlpha objectForKey:view].doubleValue;
    }
    gFocusAlpha = nil;
    gFocusFeed = nil;
    CLDConfigureFeedWork();
}

static void CLDFocusHide(UIView *view) {
    if (!view || view.alpha <= 0 || view.hidden || [gFocusAlpha objectForKey:view]) return;
    [gFocusAlpha setObject:@(view.alpha) forKey:view];
    view.alpha = 0;
}

void CLDFeedStartFocus(void) {
    if (gFocusExit) { CLDEndFeedFocus(); return; }
    UIView *feed = CLDRestingFeed();
    UIView *cell = CLDFeedCell(feed);
    UIWindow *window = feed.window;
    if (!feed || !window.isKeyWindow || !cell || feed == cell || !CLDVisualAppReady() ||
        CLDFeedCovered(feed) || CLDScrollInMotion(CLDFeedList(feed))) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Open a video in the feed", @"Откройте видео в ленте", @"フィードで動画を開いてください")];
        return;
    }
    gFocusAlpha = [NSMapTable weakToStrongObjectsMapTable];
    gFocusFeed = feed;
    // Keep TikTok's media and scrolling cell intact. Only dim the interaction
    // chrome, never any parent of a player, and restore its previous opacity.
    CLDFocusHide(feed);
    NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:window];
    for (NSUInteger i = 0; i < views.count && i < 1200; i++) {
        UIView *v = views[i];
        if (v == feed || v.hidden || v.alpha <= .01) continue;
        NSString *name = NSStringFromClass(v.class);
        if ([name isEqual:@"TikTokFeedTabControl"] || [name isEqual:@"TTKFeedTabCornerItemView"] ||
            [name isEqual:@"CLDM3TabBar"] || [name isEqual:@"TTKTabBar"] ||
            [name isEqual:@"AWEFeedPlayerBottomProgressBar"] || [name isEqual:@"CLDSeekWaveView"]) {
            CLDFocusHide(v);
            continue;
        }
        if ([v isKindOfClass:UITableView.class] || [v isKindOfClass:UICollectionView.class]) continue;
        [views addObjectsFromArray:v.subviews];
    }
    UISlider *progress = CLDProgressOf(feed);
    CLDFocusHide(progress);
    gFocusExit = [[UIControl alloc] initWithFrame:cell.bounds];
    gFocusExit.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    gFocusExit.isAccessibilityElement = YES;
    gFocusExit.accessibilityTraits = UIAccessibilityTraitButton;
    gFocusExit.accessibilityLabel = CLDLocalized(@"Show video controls", @"Показать интерфейс видео", @"動画の操作ボタンを表示");
    [gFocusExit addAction:[UIAction actionWithHandler:^(__unused UIAction *a) { CLDEndFeedFocus(); }]
         forControlEvents:UIControlEventTouchUpInside];
    [cell addSubview:gFocusExit];
    if (UIAccessibilityIsVoiceOverRunning()) UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,gFocusExit);
    CLDConfigureFeedWork();
}

static NSInteger CLDFeedSeekStep(void) {
    NSInteger option = [CLDSettings.shared integerForKey:@"feed.swipeSeek"];
    const NSInteger steps[] = {0, 5, 10, 15, 30};
    return option > 0 && option < 5 ? steps[option] : 0;
}

@interface CLDFeedCommands : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *feed;
@property (nonatomic, weak) UIView *cell;
@property (nonatomic, strong) UILongPressGestureRecognizer *focus;
@property (nonatomic, strong) UISwipeGestureRecognizer *left;
@property (nonatomic, strong) UISwipeGestureRecognizer *right;
@end

@implementation CLDFeedCommands
- (void)detach {
    for (UIGestureRecognizer *gesture in @[self.left,self.right,self.focus]) [gesture.view removeGestureRecognizer:gesture];
}
- (instancetype)init {
    if ((self = [super init])) {
        _focus = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
        _focus.numberOfTouchesRequired = 2;
        _focus.minimumPressDuration = .60;
        _focus.allowableMovement = 13;
        _left = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swiped:)];
        _right = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swiped:)];
        _left.direction = UISwipeGestureRecognizerDirectionLeft;
        _right.direction = UISwipeGestureRecognizerDirectionRight;
        _left.numberOfTouchesRequired = _right.numberOfTouchesRequired = 2;
        for (UIGestureRecognizer *gesture in @[_left,_right,_focus]) {
            gesture.delegate = self;
            gesture.cancelsTouchesInView = NO;
            gesture.delaysTouchesBegan = NO;
            gesture.delaysTouchesEnded = NO;
        }
    }
    return self;
}
- (void)installIn:(UIView *)cell {
    if (cell != self.cell) {
        [self detach];
        self.cell = cell;
        [cell addGestureRecognizer:self.focus];
        [cell addGestureRecognizer:self.left];
        [cell addGestureRecognizer:self.right];
    }
    self.focus.enabled = [CLDSettings.shared boolForKey:@"feed.holdToFocus"];
    self.left.enabled = self.right.enabled = CLDFeedSeekStep() > 0;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    if (gFocusExit || !self.feed.window.isKeyWindow || !CLDVisualAppReady() || UIAccessibilityIsVoiceOverRunning()) return NO;
    for (UIView *view = touch.view; view && view != self.cell; view = view.superview)
        if ([view isKindOfClass:UIControl.class] || [view isKindOfClass:UITextView.class]) return NO;
    CGPoint p = [touch locationInView:self.feed];
    return CGRectContainsPoint(UIEdgeInsetsInsetRect(self.feed.bounds, UIEdgeInsetsMake(80, 14, 110, 72)), p);
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    return self.feed && CLDRestingFeed() == self.feed && !CLDFeedCovered(self.feed) &&
        !CLDScrollInMotion(CLDFeedList(self.feed)) && (gesture == self.focus || !CLDPhotoPager(self.feed));
}
- (void)held:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) CLDFeedStartFocus();
}
- (void)swiped:(UISwipeGestureRecognizer *)gesture {
    NSInteger delta = CLDFeedSeekStep() * (gesture == self.left ? -1 : 1);
    NSString *video = CLDFeedVideoID(CLDAwemeOf(self.feed));
    if (!video || !delta || CLDRestingFeed() != self.feed) return;
    double seconds = CLDPartyPlaybackPosition(video);
    if (!isfinite(seconds) || seconds < 0 || !CLDPartySeek(video,seconds+delta)) return;
    if (UIAccessibilityIsVoiceOverRunning()) {
        NSString *message = [NSString stringWithFormat:@"%+ld s", (long)delta];
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,message);
    } else [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];
}
@end

static void CLDConfigureFeedCommands(UIView *feed) {
    CLDFeedCommands *commands = objc_getAssociatedObject(feed,kFeedCommands);
    if (!feed.window || (!CLDFeedSeekStep() && ![CLDSettings.shared boolForKey:@"feed.holdToFocus"])) {
        [commands detach];
        if (commands) objc_setAssociatedObject(feed,kFeedCommands,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!commands) {
        commands = [CLDFeedCommands new];
        commands.feed = feed;
        objc_setAssociatedObject(feed,kFeedCommands,commands,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [commands installIn:CLDFeedCell(feed)];
}

#pragma mark - Device-only playback positions

static NSTimer *gFeedWork;
static __weak UIView *gResumeFeed;
static NSString *gResumeVideo, *gResumeKey;
static double gResumeDuration, gResumePosition = -1;
static CFTimeInterval gResumeSavedAt;
static BOOL gResumeProcessed;

static void CLDSaveResumePoint(void) {
    if (!gResumeKey || !gResumeVideo || gResumePosition < 0 || !isfinite(gResumeDuration) || gResumeDuration < 10) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSMutableArray *points = [[defaults arrayForKey:gResumeKey] mutableCopy] ?: [NSMutableArray array];
    NSUInteger previous = [points indexOfObjectPassingTest:^BOOL(NSDictionary *entry, __unused NSUInteger i, __unused BOOL *stop) {
        return [entry[@"id"] isEqual:gResumeVideo];
    }];
    if (previous != NSNotFound) [points removeObjectAtIndex:previous];
    if (gResumePosition > 3 && gResumePosition < gResumeDuration - 2) {
        [points insertObject:@{@"id":gResumeVideo, @"time":@(gResumePosition)} atIndex:0];
        if (points.count > 80) [points removeLastObject];
    } else if (previous == NSNotFound) return;
    [defaults setObject:points forKey:gResumeKey];
}

static void CLDClearResumeSession(BOOL save) {
    if (save && gResumeProcessed) CLDSaveResumePoint();
    gResumeFeed = nil;
    gResumeVideo = nil;
    gResumeKey = nil;
    gResumePosition = -1;
    gResumeDuration = gResumeSavedAt = 0;
    gResumeProcessed = NO;
}

static void CLDResumeTick(void) {
    UIView *feed = CLDRestingFeed();
    if (!feed || gFocusExit || CLDScrollInMotion(CLDFeedList(feed)) || CLDFeedCovered(feed) || CLDWatchPartyHelper.activity) return;
    NSString *uid = CLDCurrentTikTokUID();
    if (!uid.length) { CLDClearResumeSession(YES); return; }
    NSString *key = [@"nosociety.playback.v1." stringByAppendingString:uid];
    double position = gResumeVideo ? CLDPartyPlaybackPosition(gResumeVideo) : -1;
    if (feed != gResumeFeed || ![key isEqual:gResumeKey] || !gResumeVideo || !isfinite(position) || position < 0) {
        id model = CLDAwemeOf(feed);
        NSString *identifier = CLDFeedVideoID(model);
        if (!identifier || [CLDSafeKV(model,@"photoAlbum") isKindOfClass:NSDictionary.class]) return;
        position = CLDPartyPlaybackPosition(identifier);
        if (!isfinite(position) || position < 0) return;
        if (![identifier isEqual:gResumeVideo] || ![key isEqual:gResumeKey]) {
            CLDClearResumeSession(YES);
            gResumeKey = key;
            gResumeVideo = identifier;
            gResumeDuration = CLDFeedItemDuration(model);
        }
        gResumeFeed = feed;
    }
    if (!isfinite(gResumeDuration) || gResumeDuration < 10) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (!gResumeProcessed) {
        // Never override a user seek or a deep link to an existing timestamp.
        if (position < 2.5) {
            for (NSDictionary *entry in [NSUserDefaults.standardUserDefaults arrayForKey:key]) {
                if (![entry[@"id"] isEqual:gResumeVideo]) continue;
                double point = [entry[@"time"] doubleValue];
                if (isfinite(point) && point > 3 && point < gResumeDuration - 2 && CLDPartySeek(gResumeVideo,point))
                    position = point;
                break;
            }
        }
        gResumeProcessed = YES;
        gResumeSavedAt = now;
    }
    if (fabs(position-gResumePosition) < .20) return;
    gResumePosition = position;
    if (now-gResumeSavedAt >= 5 || position >= gResumeDuration-2) {
        CLDSaveResumePoint();
        gResumeSavedAt = now;
    }
}

static void CLDConfigureFeedWork(void) {
    BOOL resume = [CLDSettings.shared boolForKey:@"video.resume"];
    if (!resume && gResumeKey) CLDClearResumeSession(NO);
    BOOL visible = NO;
    for (UIView *view in gFeedViews.allObjects) if (view.window) { visible = YES; break; }
    BOOL active = visible && !gAutoSuspended && CLDVisualAppReady() && (gFocusExit || resume || CLDMoodOn());
    if (!active) {
        [gFeedWork invalidate];
        gFeedWork = nil;
        if (!visible || gAutoSuspended) CLDClearResumeSession(resume);
        return;
    }
    NSTimeInterval step = gFocusExit || CLDMoodOn() ? .25 : .82;
    if (gFeedWork && fabs(gFeedWork.timeInterval - step) < .001) return;
    [gFeedWork invalidate];
    gFeedWork = [NSTimer scheduledTimerWithTimeInterval:step repeats:YES block:^(__unused NSTimer *timer) {
        @try {
            if (!CLDVisualAppReady()) { CLDEndFeedFocus(); CLDConfigureFeedWork(); return; }
            if (gFocusExit) {
                UIScrollView *list = CLDFeedList(gFocusFeed);
                UIWindow *window = gFocusFeed.window;
                CGRect frame = [gFocusFeed convertRect:gFocusFeed.bounds toView:window];
                if (!window.isKeyWindow || gFocusExit.window != window || CLDScrollInMotion(list) ||
                    !CGRectContainsPoint(frame,CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds)))) CLDEndFeedFocus();
                return;
            }
            if (CLDMoodOn()) CLDMoodFeedTick();
            if ([CLDSettings.shared boolForKey:@"video.resume"]) CLDResumeTick();
        } @catch (__unused NSException *exception) {
            CLDEndFeedFocus();
            CLDClearResumeSession(NO);
        }
    }];
    gFeedWork.tolerance = .06;
}

%hook TTKFeedInteractionMainView
- (void)layoutSubviews {
    %orig;
    UIView *v = (UIView *)self;
    if (!gFeedViews) gFeedViews = [NSHashTable weakObjectsHashTable];
    [gFeedViews addObject:v];
    @try {
        CLDRefreshSide(v);
        CLDMoodStyleVideo(v);
        CLDConfigureFeedCommands(v);
        CLDFeedApplyContrast(v, gSampledFeed == v ? gFeedLuminance : .55);
        if (!gFeedWork && v.window && [CLDSettings.shared boolForKey:@"video.resume"]) CLDConfigureFeedWork();
    } @catch (__unused NSException *e) {}
}
- (void)didMoveToWindow {
    %orig;
    UIView *view = (UIView *)self;
    if (!view.window) {
        if (gFocusFeed == view) CLDEndFeedFocus();
        if (gResumeFeed == view) CLDClearResumeSession(YES);
        if (gSampledFeed == view) gSampledFeed = nil;
        [gFeedViews removeObject:view];
        CLDConfigureFeedCommands(view);
        CLDFeedApplyContrast(view,.55);
    } else {
        if (!gFeedViews) gFeedViews = [NSHashTable weakObjectsHashTable];
        [gFeedViews addObject:view];
        [view setNeedsLayout];
    }
    CLDConfigureFeedWork();
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    if (objc_getClass("TTKFeedInteractionMainView")) %init;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        CLDMoodApply(YES);
        [center addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) {
            if (gAutoOn && ![CLDSettings.shared boolForKey:@"feature.autoScroll"]) CLDAutoScrollSet(NO);
            CLDMoodApply(YES);
            for (UIView *v in gFeedViews.allObjects) {
                CLDRefreshSide(v);
                CLDMoodStyleVideo(v);
                CLDConfigureFeedCommands(v);
                CLDFeedApplyContrast(v, gSampledFeed == v ? gFeedLuminance : .55);
            }
            CLDConfigureFeedWork();
        }];
        [center addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:NSOperationQueue.mainQueue
                                                    usingBlock:^(__unused NSNotification *n) { if (gAppliedVibe > 0) CLDMoodApplySpeed(); }];
        for (NSNotificationName name in @[UIApplicationWillResignActiveNotification, UIApplicationDidEnterBackgroundNotification,
                                          UIApplicationProtectedDataWillBecomeUnavailable]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) {
                gAutoSuspended = YES;
                CLDEndFeedFocus();
                CLDConfigureFeedWork();
                gAutoKeyboard = NO;
                gLastFrac = -1;
                CLDAutoSchedule();
                if (gAutoOn) CLDAutoPublish(gAutoProgress, gRemaining, YES);
            }];
        }
        for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UIApplicationProtectedDataDidBecomeAvailable]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *n) {
                if (!CLDVisualAppReady()) return;
                gAutoSuspended = NO;
                CLDConfigureFeedWork();
                CLDAutoSchedule();
            }];
        }
        [center addObserverForName:UIKeyboardWillShowNotification object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *n) { gAutoKeyboard = YES; }];
        [center addObserverForName:UIKeyboardDidHideNotification object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *n) { gAutoKeyboard = NO; }];
        for (NSNotificationName name in @[UITextFieldTextDidBeginEditingNotification, UITextViewTextDidBeginEditingNotification]) {
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
                if ([note.object isKindOfClass:UIView.class]) gAutoEditor = note.object;
            }];
        }
        __block BOOL resumeEnabled = [CLDSettings.shared boolForKey:@"video.resume"];
        [center addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            BOOL enabled = [CLDSettings.shared boolForKey:@"video.resume"];
            if (resumeEnabled && !enabled) {
                NSString *uid = CLDCurrentTikTokUID();
                if (uid.length) [NSUserDefaults.standardUserDefaults removeObjectForKey:[@"nosociety.playback.v1." stringByAppendingString:uid]];
            }
            resumeEnabled = enabled;
        }];
        CLDConfigureFeedWork();
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
