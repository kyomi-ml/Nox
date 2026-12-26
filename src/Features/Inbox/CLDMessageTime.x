// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "CLDLoc.h"
#import "CLDSettings.h"
#import "CLDSafeKV.h"
#import "CLDGlobalChatVC.h"
#import "CLDTheme.h"

static const CGFloat kTimeFooter = 24;
static const CGFloat kInvitationFooter = 134;
static const void *kClockState = &kClockState;
static const void *kInvitation = &kInvitation;
static NSHashTable<UIView *> *gClockCells;
static NSArray<NSDateFormatter *> *gClockFormats;
static BOOL gLastEnabled;
static NSInteger gLastFormat;
static BOOL gLastNativeOnly;
static BOOL gLastInvitationMode;

@interface CLDMessageClockState : NSObject
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, weak) UIView *nativeClock;
@property (nonatomic) CGFloat originalAlpha;
@property (nonatomic) BOOL originalAccessibility;
@end

@implementation CLDMessageClockState
@end

static BOOL CLDTimeEnabled(void) { return [CLDSettings.shared boolForKey:@"chat.exactTime"]; }
static BOOL CLDNativeTimeOnly(void) { return [CLDSettings.shared integerForKey:@"chat.exactTimeScope"] == 1; }
static BOOL CLDShowInvitations(void) { return [CLDSettings.shared integerForKey:@"chat.appearance"] == 4; }

// Only a standalone room invitation qualifies. Never use a preview, a quoted
// message, the clipboard, or the host's longer handoff credential.
static NSString *CLDRoomFromMessage(id message) {
    if (!message) return nil;
    id content = CLDSafeKV(message, @"content");
    id raw = [content isKindOfClass:NSString.class] ? content : CLDSafeKV(content, @"text");
    if (!raw) raw = CLDSafeKV(message, @"text");
    NSString *prefix = @"KyoTok · Watch Party — ";
    if (![raw isKindOfClass:NSString.class] || [raw length] != prefix.length + 6 || ![raw hasPrefix:prefix]) return nil;
    NSString *room = [raw substringFromIndex:prefix.length];
    static NSCharacterSet *invalid;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        invalid = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"].invertedSet;
    });
    return [room rangeOfCharacterFromSet:invalid].location == NSNotFound ? room : nil;
}

@interface CLDDirectRoomCard : UIControl
@property (nonatomic, copy) NSString *code;
@end
@implementation CLDDirectRoomCard {
    CAGradientLayer *_back;
    UIImageView *_icon;
    UILabel *_title, *_detail, *_join;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        CLDTheme *theme = CLDTheme.shared;
        UIColor *coral = [CLDTheme colorFromHex:0xD4D4D4];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.cornerRadius = 19;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:.12].CGColor;
        self.layer.borderWidth = 1;
        self.clipsToBounds = YES;
        _back = [CAGradientLayer layer];
        _back.name = @"cld.chat.invitation";
        _back.colors = @[(__bridge id)[CLDTheme colorFromHex:0x303030].CGColor, (__bridge id)[CLDTheme colorFromHex:0x202020].CGColor];
        _back.startPoint = CGPointZero;
        _back.endPoint = CGPointMake(1,1);
        [self.layer insertSublayer:_back atIndex:0];
        _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"person.2"]];
        _icon.tintColor = coral;
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:_icon];
        _title = [UILabel new];
        _title.text = @"Watch Party";
        _title.font = [theme bodyFontOfSize:17 weight:UIFontWeightSemibold];
        _title.textColor = coral;
        _detail = [UILabel new];
        _detail.text = CLDLocalized(@"Room invitation", @"Приглашение в комнату", @"ルームへの招待");
        _detail.font = [theme bodyFontOfSize:13 weight:UIFontWeightRegular];
        _detail.textColor = [CLDTheme colorFromHex:0xD5CDDA];
        _join = [UILabel new];
        _join.text = CLDLocalized(@"Join room", @"Присоединиться", @"参加する");
        _join.textAlignment = NSTextAlignmentCenter;
        _join.font = [theme bodyFontOfSize:15 weight:UIFontWeightSemibold];
        _join.textColor = [CLDTheme colorFromHex:0x190F16];
        _join.backgroundColor = coral;
        _join.layer.cornerRadius = 12;
        _join.clipsToBounds = YES;
        for (UILabel *label in @[_title, _detail, _join]) {
            label.adjustsFontSizeToFitWidth = YES;
            label.minimumScaleFactor = .8;
            [self addSubview:label];
        }
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        self.accessibilityLabel = [NSString stringWithFormat:@"Watch Party · %@", _join.text];
        [self addTarget:self action:@selector(joinRoom) forControlEvents:UIControlEventTouchUpInside];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _back.frame = self.bounds;
    [CATransaction commit];
    _icon.frame = CGRectMake(14,12,21,21);
    _title.frame = CGRectMake(43,11,w-57,23);
    _detail.frame = CGRectMake(14,36,w-28,19);
    _join.frame = CGRectMake(14,66,w-28,43);
}
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    _join.alpha = highlighted ? .72 : 1;
}
- (void)joinRoom {
    if (!self.window || !CLDShowInvitations() || !self.code.length ||
        ![self.code isEqualToString:CLDRoomFromMessage(CLDSafeKV(self.superview, @"message"))]) return;
    for (UIResponder *r = self.nextResponder; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        UIViewController *host = (UIViewController *)r;
        if (host.viewIfLoaded.window == self.window && !host.presentedViewController)
            [CLDWatchPartyHelper presentInviteFrom:host code:self.code];
        return;
    }
}
@end

static NSInteger CLDTimeFormat(void) {
    NSInteger value = [CLDSettings.shared integerForKey:@"chat.exactTimeFormat"];
    return value >= 0 && value <= 2 ? value : 0;
}

static double CLDNormalizeMessageEpoch(double value) {
    if (!isfinite(value) || value <= 0) return 0;
    for (unsigned scale = 0; scale < 3 && value >= 1e10; scale++) value /= 1000;
    return value >= 946684800 && value <= 4102444800 ? value : 0;
}

static double CLDTimeValue(id raw) {
    if ([raw isKindOfClass:NSDate.class]) return CLDNormalizeMessageEpoch([(NSDate *)raw timeIntervalSince1970]);
    if ([raw isKindOfClass:NSNumber.class]) return CLDNormalizeMessageEpoch([raw doubleValue]);
    if (![raw isKindOfClass:NSString.class] || [raw length] > 28) return 0;
    NSScanner *number = [NSScanner scannerWithString:raw];
    number.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    double value = 0;
    return [number scanDouble:&value] && number.isAtEnd ? CLDNormalizeMessageEpoch(value) : 0;
}

static double CLDMessageTime(id message) {
    if (!message) return 0;
    for (NSString *key in @[@"createTimeInterval", @"createTime", @"serverCreateTime", @"timestamp"]) {
        double seconds = CLDTimeValue(CLDSafeKV(message, key));
        if (seconds > 0) return seconds;
    }
    return 0;
}

static NSArray<NSDateFormatter *> *CLDTimeFormatters(void) {
    if (gClockFormats) return gClockFormats;
    NSMutableArray<NSDateFormatter *> *formats = [NSMutableArray arrayWithCapacity:4];
    for (NSString *pattern in @[@"HH:mm:ss", @"HH:mm"]) {
        NSDateFormatter *formatter = [NSDateFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.timeZone = NSTimeZone.localTimeZone;
        formatter.dateFormat = pattern;
        [formats addObject:formatter];
    }
    for (NSNumber *style in @[@(NSDateFormatterShortStyle), @(NSDateFormatterMediumStyle)]) {
        NSDateFormatter *formatter = [NSDateFormatter new];
        formatter.locale = NSLocale.autoupdatingCurrentLocale;
        formatter.timeZone = NSTimeZone.localTimeZone;
        formatter.dateStyle = NSDateFormatterNoStyle;
        formatter.timeStyle = style.unsignedIntegerValue;
        [formats addObject:formatter];
    }
    gClockFormats = [formats copy];
    return gClockFormats;
}

static NSString *CLDClockString(NSString *value) {
    if (!value.length) return @"";
    static NSCharacterSet *ignored;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableCharacterSet *characters = [NSCharacterSet.whitespaceAndNewlineCharacterSet mutableCopy];
        [characters addCharactersInString:@"\u200E\u200F\u061C"];
        ignored = [characters copy];
    });
    NSString *cleaned = [[value componentsSeparatedByCharactersInSet:ignored] componentsJoinedByString:@""];
    cleaned = [cleaned precomposedStringWithCanonicalMapping].lowercaseString;
    NSUInteger colon = [cleaned rangeOfString:@":"].location;
    if (colon != NSNotFound && colon >= 2 && [cleaned characterAtIndex:colon - 2] == '0') {
        unichar digit = [cleaned characterAtIndex:colon - 1];
        unichar before = colon >= 3 ? [cleaned characterAtIndex:colon - 3] : 0;
        if (digit >= '0' && digit <= '9' && !(before >= '0' && before <= '9'))
            cleaned = [cleaned stringByReplacingCharactersInRange:NSMakeRange(colon - 2, 1) withString:@""];
    }
    return cleaned;
}

static BOOL CLDPersonCell(UIView *cell) {
    static Class user, reply;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        user = objc_getClass("AWEIMUserMessageCellView");
        reply = objc_getClass("AWEIMCommonReplyMessageCellView");
    });
    return (user && [cell isKindOfClass:user]) || (reply && [cell isKindOfClass:reply]);
}

static BOOL CLDOwnsTime(UIView *cell) {
    if (!CLDPersonCell(cell)) return NO;
    for (UIView *parent = cell.superview; parent && ![parent isKindOfClass:UIWindow.class]; parent = parent.superview)
        if (CLDPersonCell(parent)) return NO;
    return YES;
}

static BOOL CLDPartVisible(UIView *part, UIView *cell) {
    if (!part || CGRectIsEmpty(part.bounds)) return NO;
    for (UIView *view = part; view; view = view.superview) {
        if (view.hidden || view.alpha < 0.05) return NO;
        if (view == cell) return YES;
    }
    return NO;
}

static UIView *CLDMessageBubble(UIView *cell) {
    id named = CLDSafeKV(cell, @"mainBubbleView");
    if ([named isKindOfClass:UIView.class] && named != cell && CLDPartVisible(named, cell)) return named;
    NSMutableArray<UIView *> *queue = [cell.subviews mutableCopy];
    UIView *found = nil;
    for (NSUInteger i = 0; i < queue.count && i < 80; i++) {
        UIView *view = queue[i];
        if (!CLDPartVisible(view, cell) || CLDPersonCell(view)) continue;
        NSString *name = NSStringFromClass(view.class);
        if ([name hasPrefix:@"AWEIM"] && ([name hasSuffix:@"BubbleView"] || [name hasSuffix:@"BubbleContentView"])) {
            if (found) return nil;
            found = view;
        } else [queue addObjectsFromArray:view.subviews];
    }
    return found;
}

static BOOL CLDClockTextView(UIView *view) {
    static Class richLabel;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ richLabel = objc_getClass("YYLabel"); });
    return [view isKindOfClass:UILabel.class] || (richLabel && [view isKindOfClass:richLabel]);
}

static NSString *CLDNativeClockText(UIView *view) {
    if (!CLDClockTextView(view)) return @"";
    id attributed = CLDSafeKV(view, @"attributedText");
    id text = [attributed isKindOfClass:NSAttributedString.class] ? [attributed string] : CLDSafeKV(view, @"text");
    return [text isKindOfClass:NSString.class] ? CLDClockString(text) : @"";
}

static BOOL CLDLabelIsInteractive(UIView *label, UIView *cell) {
    for (UIView *view = label; view && view != cell; view = view.superview)
        if (view.userInteractionEnabled && ([view isKindOfClass:UIControl.class] || view.gestureRecognizers.count)) return YES;
    return label.userInteractionEnabled;
}

static BOOL CLDBelowBubble(CGRect frame, CGRect bubble) {
    CGFloat gap = CGRectGetMinY(frame) - CGRectGetMaxY(bubble);
    return gap >= -2 && gap <= 36;
}

static BOOL CLDMatchesNativeClock(UIView *view, CGRect frame, CGRect bubble, NSSet<NSString *> *expected) {
    return CLDClockTextView(view) && CLDBelowBubble(frame, bubble) &&
           CGRectGetWidth(frame) <= 144 && CGRectGetHeight(frame) <= 32 &&
           [expected containsObject:CLDNativeClockText(view)];
}

static UIView *CLDProvenNativeClock(UIView *cell, UIView *bubble, CGRect bubbleFrame, UILabel *ours,
                                    NSSet<NSString *> *expected, BOOL *foundNative) {
    UIView *found = nil;
    UIView *metadata = CLDSafeKV(cell, @"underBubbleView");
    if (![metadata isKindOfClass:UIView.class]) metadata = nil;
    NSMutableArray<UIView *> *queue = [cell.subviews mutableCopy];
    for (NSUInteger index = 0; index < queue.count && index < 144; index++) {
        UIView *label = queue[index];
        if (label == ours || label == bubble || CLDPersonCell(label) || !CLDPartVisible(label, cell)) continue;
        if (!CLDClockTextView(label)) {
            [queue addObjectsFromArray:label.subviews];
            continue;
        }
        CGRect frame = [label convertRect:label.bounds toView:cell];
        if (!CLDMatchesNativeClock(label, frame, bubbleFrame, expected)) continue;
        *foundNative = YES;
        if (found) return nil;
        if (CLDLabelIsInteractive(label, cell)) return nil;
        if (metadata && ![label isDescendantOfView:metadata] && CGRectGetWidth(frame) > CGRectGetWidth(cell.bounds) * 0.55) return nil;
        found = label;
    }
    return found;
}

static CLDMessageClockState *CLDClockState(UIView *cell) {
    return objc_getAssociatedObject(cell, kClockState);
}

static void CLDRestoreClock(UIView *cell) {
    CLDMessageClockState *state = CLDClockState(cell);
    UIView *native = state.nativeClock;
    if (native && native.alpha == 0) {
        native.alpha = state.originalAlpha;
    }
    if (native && !native.isAccessibilityElement) native.isAccessibilityElement = state.originalAccessibility;
    state.nativeClock = nil;
}

static void CLDClearClock(UIView *cell) {
    if (!NSThread.isMainThread) return;
    CLDRestoreClock(cell);
    UILabel *label = CLDClockState(cell).label;
    [label removeFromSuperview];
    label.text = nil;
    label.accessibilityLabel = nil;
}

static void CLDClearConversationFooter(UIView *cell) {
    if (!NSThread.isMainThread) return;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    CLDClearClock(cell);
    CLDDirectRoomCard *card = objc_getAssociatedObject(cell, kInvitation);
    if (!card) return;
    card.code = nil;
    [card removeFromSuperview];
    objc_setAssociatedObject(cell, kInvitation, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDInviteLayout(UIView *cell) {
    if (!NSThread.isMainThread) return;
    id message = cell.window && CLDShowInvitations() && CLDOwnsTime(cell) ? CLDSafeKV(cell, @"message") : nil;
    NSString *code = CLDRoomFromMessage(message);
    CLDDirectRoomCard *card = objc_getAssociatedObject(cell, kInvitation);
    if (!code && !card) return;
    UIView *bubble = code ? CLDMessageBubble(cell) : nil;
    if (!bubble && code) {
        id fallback = CLDSafeKV(cell, @"bubbleView");
        if ([fallback isKindOfClass:UIView.class] && fallback != cell && CLDPartVisible(fallback, cell)) bubble = fallback;
    }
    CGRect frame = [bubble convertRect:bubble.bounds toView:cell];
    CGFloat width = MIN(246, CGRectGetWidth(cell.bounds) - 32);
    CGFloat footer = (CLDTimeEnabled() && !CLDNativeTimeOnly() && CLDMessageTime(message) > 0) ? kTimeFooter : 0;
    CGFloat y = CGRectGetMaxY(cell.bounds) - kInvitationFooter - footer + 5;
    // Unknown cell variants keep their native text instead of covering it.
    if (!bubble || CGRectIsEmpty(frame) || y < CGRectGetMaxY(frame) + 1 || width < 182) {
        if (card) { card.code = nil; [card removeFromSuperview]; }
        return;
    }
    id sender = CLDSafeKV(message, @"sendFromMe");
    BOOL mine = [sender isKindOfClass:NSNumber.class] ? [sender boolValue] : CGRectGetMidX(frame) > CGRectGetMidX(cell.bounds);
    CGFloat x = mine ? CGRectGetMaxX(frame) - width : CGRectGetMinX(frame);
    x = MAX(CGRectGetMinX(cell.bounds) + 12, MIN(x, CGRectGetMaxX(cell.bounds) - width - 12));
    if (!card) {
        card = [[CLDDirectRoomCard alloc] initWithFrame:CGRectZero];
        objc_setAssociatedObject(cell, kInvitation, card, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    card.code = code;
    card.frame = CGRectMake(x, y, width, 122);
    if (card.superview != cell) [cell addSubview:card];
}

static BOOL CLDClockObstacle(UIView *view, CGRect frame, CGRect bounds) {
    if (CLDClockTextView(view) || [view isKindOfClass:UIImageView.class] || [view isKindOfClass:UIControl.class]) return YES;
    if (view.userInteractionEnabled && view.gestureRecognizers.count) return YES;
    return !view.subviews.count && CGRectGetWidth(frame) < CGRectGetWidth(bounds) - 2 &&
           (view.layer.contents != nil || view.layer.sublayers.count > 0);
}

static CGRect CLDBestClockSlot(CGFloat minX, CGFloat maxX, CGFloat y, CGSize size, CGFloat preferred,
                                 const CGRect *obstacles, size_t obstacleCount) {
    CGFloat distance = CGFLOAT_MAX;
    CGRect best = CGRectNull;
    for (size_t index = 0; index < 3 + obstacleCount * 2; index++) {
        CGFloat x;
        if (index == 0) x = preferred;
        else if (index == 1) x = minX;
        else if (index == 2) x = maxX;
        else {
            CGRect occupied = obstacles[(index - 3) / 2];
            x = (index - 3) % 2 ? ceil(CGRectGetMaxX(occupied) + 1) : floor(CGRectGetMinX(occupied) - size.width - 1);
        }
        CGFloat offset = fabs(x - preferred);
        if (x < minX || x > maxX || offset >= distance) continue;
        CGRect frame = CGRectMake(x, y, size.width, size.height);
        BOOL clear = YES;
        for (size_t i = 0; i < obstacleCount; i++) {
            if (CGRectIntersectsRect(frame, obstacles[i])) { clear = NO; break; }
        }
        if (clear) { best = frame; distance = offset; }
    }
    return best;
}

static CGRect CLDClockSlot(UIView *cell, UIView *bubble, CGRect bubbleFrame, UILabel *ours,
                           UIView *native, NSSet<NSString *> *expected, CGSize size, BOOL sent) {
    CGRect bounds = CGRectInset(cell.bounds, 6, 3);
    CGFloat minX = CGRectGetMinX(bounds), maxX = CGRectGetMaxX(bounds) - size.width;
    CGRect original = native ? [native convertRect:native.bounds toView:cell] : CGRectNull;
    CGFloat y = floor(CGRectGetMaxY(bounds) - size.height);
    if (native) y = floor(CGRectGetMidY(original) - size.height / 2);
    if (!isfinite(size.width) || !isfinite(size.height) || size.width <= 0 || size.height <= 0 ||
        maxX < minX || y < CGRectGetMinY(bounds) || y + size.height > CGRectGetMaxY(cell.bounds) ||
        (!native && y < CGRectGetMaxY(bubbleFrame) + 2)) return CGRectNull;
    CGRect alignment = native ? original : bubbleFrame;
    CGFloat preferred = sent ? CGRectGetMaxX(alignment) - size.width : CGRectGetMinX(alignment);
    preferred = MIN(maxX, MAX(minX, preferred));
    CGRect obstacles[144];
    size_t obstacleCount = 0;
    NSMutableArray<UIView *> *queue = [cell.subviews mutableCopy];
    for (NSUInteger i = 0; i < queue.count; i++) {
        if (i >= 144) return CGRectNull;
        UIView *view = queue[i];
        if (view == ours || view == native || !CLDPartVisible(view, cell)) continue;
        CGRect frame = [view convertRect:view.bounds toView:cell];
        BOOL withinBubble = view == bubble || [view isDescendantOfView:bubble];
        if (view == bubble && view.clipsToBounds) continue;
        if (!withinBubble && CLDMatchesNativeClock(view, frame, bubbleFrame, expected)) return CGRectNull;
        if (CLDClockObstacle(view, frame, bounds)) {
            CGRect occupied = CGRectInset(frame, -3, -2);
            if (CGRectGetMaxY(occupied) > y && CGRectGetMinY(occupied) < y + size.height)
                obstacles[obstacleCount++] = occupied;
        }
        [queue addObjectsFromArray:view.subviews];
    }

    CGRect slot = CLDBestClockSlot(minX, maxX, y, size, preferred, obstacles, obstacleCount);
    return CGRectIntersectsRect(slot, bubbleFrame) ? CGRectNull : slot;
}

static void CLDClockLayout(UIView *cell) {
    if (!NSThread.isMainThread) return;
    if (!cell.window || !CLDOwnsTime(cell) || !CLDPartVisible(cell, cell)) { CLDClearClock(cell); return; }
    if (!gClockCells) gClockCells = [NSHashTable weakObjectsHashTable];
    [gClockCells addObject:cell];
    if (!CLDTimeEnabled()) { CLDClearClock(cell); return; }
    id message = CLDSafeKV(cell, @"message");
    double timestamp = CLDMessageTime(message);
    UIView *bubble = timestamp > 0 ? CLDMessageBubble(cell) : nil;
    if (!bubble) { CLDClearClock(cell); return; }
    CGRect bubbleFrame = [bubble convertRect:bubble.bounds toView:cell];
    if (CGRectIsEmpty(bubbleFrame) || CGRectGetWidth(bubbleFrame) > CGRectGetWidth(cell.bounds)) { CLDClearClock(cell); return; }

    NSDate *date = [NSDate dateWithTimeIntervalSince1970:timestamp];
    NSArray<NSDateFormatter *> *formatters = CLDTimeFormatters();
    NSString *wanted = [formatters[(NSUInteger)CLDTimeFormat()] stringFromDate:date];
    if (!wanted.length) { CLDClearClock(cell); return; }
    NSMutableSet<NSString *> *expected = [NSMutableSet set];
    for (NSDateFormatter *formatter in formatters) {
        NSString *text = CLDClockString([formatter stringFromDate:date]);
        if (text.length) [expected addObject:text];
    }
    CLDMessageClockState *state = CLDClockState(cell);
    BOOL foundNative = NO;
    UIView *native = CLDProvenNativeClock(cell, bubble, bubbleFrame, state.label, expected, &foundNative);
    if ((!native && (foundNative || CLDNativeTimeOnly())) ||
        (native && [CLDNativeClockText(native) isEqualToString:CLDClockString(wanted)])) {
        CLDClearClock(cell);
        return;
    }
    if (!state) {
        state = [CLDMessageClockState new];
        state.label = [UILabel new];
        state.label.userInteractionEnabled = NO;
        state.label.isAccessibilityElement = YES;
        state.label.accessibilityTraits = UIAccessibilityTraitStaticText;
        state.label.numberOfLines = 1;
        state.label.textColor = UIColor.secondaryLabelColor;
        objc_setAssociatedObject(cell, kClockState, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UILabel *label = state.label;
    UIFont *font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];
    label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleCaption2] scaledFontForFont:font maximumPointSize:15
                                                                      compatibleWithTraitCollection:cell.traitCollection];
    if (![label.text isEqualToString:wanted]) label.text = wanted;
    CGSize actual = [label sizeThatFits:CGSizeMake(CGFLOAT_MAX, kTimeFooter)];
    CGSize size = CGSizeMake(ceil(actual.width), ceil(actual.height));
    id sender = CLDSafeKV(message, @"sendFromMe");
    BOOL sent = [sender respondsToSelector:@selector(boolValue)] ? [sender boolValue] : CGRectGetMidX(bubbleFrame) > CGRectGetMidX(cell.bounds);
    label.textColor = CLDShowInvitations() && cell.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark
        ? [CLDTheme colorFromHex:sent ? 0xFFC1AB : 0xAAA8B9] : UIColor.secondaryLabelColor;
    CGRect slot = CLDClockSlot(cell, bubble, bubbleFrame, label, native, expected, size, sent);
    if (CGRectIsNull(slot)) { CLDClearClock(cell); return; }

    label.accessibilityLabel = [NSString stringWithFormat:CLDLocalized(@"Message time %@", @"Время сообщения %@", @"メッセージの時刻：%@"), wanted];
    if (label.superview != cell) [cell addSubview:label];
    if (!CGRectEqualToRect(label.frame, slot)) label.frame = slot;
    if (native) {
        state.nativeClock = native;
        state.originalAlpha = native.alpha;
        state.originalAccessibility = native.isAccessibilityElement;
        native.alpha = 0;
        native.isAccessibilityElement = NO;
    }
}

static void CLDRefreshClockCells(BOOL remeasure) {
    NSMutableOrderedSet<UICollectionView *> *collections = [NSMutableOrderedSet orderedSet];
    for (UIView *cell in gClockCells.allObjects) {
        if (remeasure || !CLDTimeEnabled()) CLDClearConversationFooter(cell);
        [cell setNeedsLayout];
        if (!remeasure) continue;
        for (UIView *parent = cell.superview; parent; parent = parent.superview) {
            if ([parent isKindOfClass:UICollectionView.class]) {
                [collections addObject:(UICollectionView *)parent];
                break;
            }
            if ([parent isKindOfClass:UIScrollView.class]) { [parent setNeedsLayout]; break; }
        }
    }
    for (UICollectionView *collection in collections) [collection.collectionViewLayout invalidateLayout];
}

static CGFloat CLDMeasuredClockHeight(UIView *cell, CGFloat height) {
    if (!NSThread.isMainThread || height <= 0 || !isfinite(height) || !CLDOwnsTime(cell)) return height;
    BOOL addClock = CLDTimeEnabled() && !CLDNativeTimeOnly();
    BOOL invitations = CLDShowInvitations();
    if (!addClock && !invitations) return height;
    id message = CLDSafeKV(cell, @"message");
    if (invitations && CLDRoomFromMessage(message)) height += kInvitationFooter;
    if (addClock && CLDMessageTime(message) > 0) height += kTimeFooter;
    return height;
}

%group ClockUserMessages
%hook AWEIMUserMessageCellView
- (CGFloat)calculateCellHeight {
    CGFloat height = %orig;
    return CLDMeasuredClockHeight((UIView *)self, height);
}
- (void)layoutSubviews {
    UIView *cell = (UIView *)self;
    if (NSThread.isMainThread) CLDRestoreClock(cell);
    %orig;
    @try { CLDInviteLayout(cell); CLDClockLayout(cell); } @catch (__unused NSException *e) { CLDClearConversationFooter(cell); }
}
%end
%end

%group ClockReplyMessages
%hook AWEIMCommonReplyMessageCellView
- (CGFloat)calculateCellHeight {
    CGFloat height = %orig;
    return CLDMeasuredClockHeight((UIView *)self, height);
}
- (void)layoutSubviews {
    UIView *cell = (UIView *)self;
    if (NSThread.isMainThread) CLDRestoreClock(cell);
    %orig;
    @try { CLDInviteLayout(cell); CLDClockLayout(cell); } @catch (__unused NSException *e) { CLDClearConversationFooter(cell); }
}
%end
%end

%group ClockPresentation
%hook AWEIMMessageBaseCellView
- (void)didMoveToWindow {
    UIView *cell = (UIView *)self;
    CLDClearConversationFooter(cell);
    %orig;
    if (NSThread.isMainThread && cell.window && CLDPersonCell(cell)) [cell setNeedsLayout];
}
%end
%end

%group ClockReuse
%hook AWEIMMessageBaseCellView
- (void)prepareForReuse {
    CLDClearConversationFooter((UIView *)self);
    %orig;
}
- (void)didEndDisplaying {
    CLDClearConversationFooter((UIView *)self);
    %orig;
}
%end
%end

%group ClockMessageBinding
%hook AWEIMMessageBaseCellView
- (void)configWithCellViewModel:(id)model {
    UIView *cell = (UIView *)self;
    CLDClearConversationFooter(cell);
    %orig;
    if (NSThread.isMainThread && cell.window && CLDPersonCell(cell)) [cell setNeedsLayout];
}
- (void)updateCellViewModel:(id)model {
    UIView *cell = (UIView *)self;
    CLDClearConversationFooter(cell);
    %orig;
    if (NSThread.isMainThread && cell.window && CLDPersonCell(cell)) [cell setNeedsLayout];
}
%end
%end

static BOOL CLDClockMethod(Class type, SEL selector, char expected) {
    Method method = class_getInstanceMethod(type, selector);
    if (!method || method_getNumberOfArguments(method) != 2) return NO;
    char spelling[8] = {0};
    method_getReturnType(method, spelling, sizeof spelling);
    return spelling[0] == expected;
}

static BOOL CLDClockObjectMethod(Class type, SEL selector) {
    Method method = class_getInstanceMethod(type, selector);
    if (!method || method_getNumberOfArguments(method) != 3) return NO;
    char result[8] = {0}, argument[8] = {0};
    method_getReturnType(method, result, sizeof result);
    method_getArgumentType(method, 2, argument, sizeof argument);
    return result[0] == 'v' && argument[0] == '@';
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    Class base = objc_getClass("AWEIMMessageBaseCellView");
    if (![base isSubclassOfClass:UIView.class]) return;
    Class user = objc_getClass("AWEIMUserMessageCellView");
    Class reply = objc_getClass("AWEIMCommonReplyMessageCellView");
    if ([user isSubclassOfClass:base] && CLDClockMethod(user, @selector(calculateCellHeight), 'd')) { %init(ClockUserMessages); }
    if ([reply isSubclassOfClass:base] && ![reply isSubclassOfClass:user] &&
        CLDClockMethod(reply, @selector(calculateCellHeight), 'd')) { %init(ClockReplyMessages); }
    %init(ClockPresentation);
    if (CLDClockMethod(base, @selector(prepareForReuse), 'v') &&
        CLDClockMethod(base, @selector(didEndDisplaying), 'v')) { %init(ClockReuse); }
    if (CLDClockObjectMethod(base, @selector(configWithCellViewModel:)) &&
        CLDClockObjectMethod(base, @selector(updateCellViewModel:))) { %init(ClockMessageBinding); }
    gLastEnabled = CLDTimeEnabled();
    gLastFormat = CLDTimeFormat();
    gLastNativeOnly = CLDNativeTimeOnly();
    gLastInvitationMode = CLDShowInvitations();
    NSNotificationCenter *events = NSNotificationCenter.defaultCenter;
    [events addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                    usingBlock:^(__unused NSNotification *note) {
        BOOL enabled = CLDTimeEnabled();
        NSInteger format = CLDTimeFormat();
        BOOL nativeOnly = CLDNativeTimeOnly();
        BOOL invitations = CLDShowInvitations();
        if (enabled == gLastEnabled && format == gLastFormat && nativeOnly == gLastNativeOnly && invitations == gLastInvitationMode) return;
        BOOL remeasure = enabled != gLastEnabled || (enabled && nativeOnly != gLastNativeOnly) || invitations != gLastInvitationMode;
        gLastInvitationMode = invitations;
        gLastEnabled = enabled;
        gLastFormat = format;
        gLastNativeOnly = nativeOnly;
        CLDRefreshClockCells(remeasure);
    }];
    for (NSString *event in @[NSSystemTimeZoneDidChangeNotification, NSCurrentLocaleDidChangeNotification,
                               UIApplicationSignificantTimeChangeNotification]) {
        [events addObserverForName:event object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) {
            gClockFormats = nil;
            CLDRefreshClockCells(NO);
        }];
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
