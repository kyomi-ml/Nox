// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <string.h>
#import "CLDLoc.h"
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDTheme.h"

static NSString * const kHideTako = @"hide.tako";
static NSString * const kHideTabs = @"hide.topTabs";
static NSString * const kLegacyTabKeys = @"hide.topTabs.keys";
static NSString * const kTabCatalog = @"hide.topTabs.catalog";
static NSString * const kLiveAction = @"action:live";
static NSString * const kSearchAction = @"action:search";
static NSString * const kTakoAction = @"action:tako";
static NSString * const kTabPrefix = @"tab:";

static NSString *CLDTabString(id value) {
    if ([value isKindOfClass:NSNumber.class]) value = [value stringValue];
    if (![value isKindOfClass:NSString.class]) return nil;
    NSString *text = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return text.length && text.length <= 160 ? text : nil;
}

static NSString *CLDTabNormalized(id value) {
    return CLDTabString(value).precomposedStringWithCompatibilityMapping.lowercaseString;
}

static NSString *CLDTabFamily(id title) {
    NSString *normalized = CLDTabNormalized(title);
    if (!normalized) return nil;
    static NSDictionary *families;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSDictionary *aliases = @{
            @"home": @[@"for you", @"foryou", @"for_you", @"recommend", @"recommendation", @"recommend_feed", @"homepage_hot", @"home_hot", @"feed_recommend",
                       @"рекомендации", @"рекомендованное", @"для вас", @"рэкамендацыі", @"おすすめ", @"あなたにおすすめ", @"オススメ"],
            @"following": @[@"following", @"follow", @"подписки", @"подписан", @"フォロー", @"フォロー中"],
            @"friends": @[@"friends", @"друзья", @"友達", @"友だち"],
            @"shop": @[@"shop", @"tiktok shop", @"магазин", @"покупки", @"ショップ", @"ショッピング"],
            @"nearby": @[@"nearby", @"local", @"рядом", @"поблизости", @"ローカル", @"近く"],
            @"explore": @[@"explore", @"discover", @"интересное", @"обзор", @"открытия", @"発見", @"探索"],
            @"live": @[@"live", @"tiktok live", @"эфиры", @"прямой эфир", @"прямые эфиры", @"ライブ", @"ライブ配信"],
            @"search": @[@"search", @"поиск", @"検索"],
            @"gaming": @[@"gaming", @"games", @"игры", @"ゲーミング", @"ゲーム"]
        };
        NSMutableDictionary *lookup = [NSMutableDictionary dictionary];
        [aliases enumerateKeysAndObjectsUsingBlock:^(NSString *family, NSArray *names, __unused BOOL *stop) {
            for (NSString *name in names) lookup[name] = family;
        }];
        families = [lookup copy];
    });
    return families[normalized];
}

static BOOL CLDTabIsHome(NSString *nativeKey, NSString *title) {
    return [CLDTabFamily(nativeKey) isEqualToString:@"home"] || [CLDTabFamily(title) isEqualToString:@"home"];
}

static NSString *CLDTabID(NSString *nativeKey) {
    return nativeKey.length ? [kTabPrefix stringByAppendingString:nativeKey] : nil;
}

static BOOL CLDTabIDIsStable(NSString *identifier) {
    return [identifier isEqualToString:kLiveAction] || [identifier isEqualToString:kSearchAction] ||
           ([identifier hasPrefix:kTabPrefix] && identifier.length > kTabPrefix.length);
}

static NSDictionary<NSString *, NSString *> *CLDTabDictionary(NSString *key) {
    id value = [CLDSettings.shared objectForKey:key];
    return [value isKindOfClass:NSDictionary.class] ? value : @{};
}

static NSDictionary<NSString *, NSString *> *CLDTabTitles(void) {
    NSMutableDictionary *titles = [NSMutableDictionary dictionary];
    [CLDTabDictionary(kLegacyTabKeys) enumerateKeysAndObjectsUsingBlock:^(id title, id raw, __unused BOOL *stop) {
        NSString *nativeKey = CLDTabString(raw), *name = CLDTabString(title);
        if (nativeKey && name && !CLDTabIsHome(nativeKey, name)) titles[CLDTabID(nativeKey)] = name;
    }];
    [CLDTabDictionary(kTabCatalog) enumerateKeysAndObjectsUsingBlock:^(id raw, id data, __unused BOOL *stop) {
        NSString *nativeKey = CLDTabString(raw), *name = CLDTabString(data);
        if (!nativeKey || !name) return;
        NSString *identifier = CLDTabID(nativeKey);
        if (CLDTabIsHome(nativeKey, name)) [titles removeObjectForKey:identifier];
        else titles[identifier] = name;
    }];
    return titles;
}

static void CLDTabAddAlias(NSMutableDictionary *aliases, NSString *title, NSString *identifier) {
    NSString *match = CLDTabFamily(title) ?: CLDTabNormalized(title);
    if (!match.length || [match isEqualToString:@"home"]) return;
    NSMutableSet *values = aliases[match];
    if (!values) aliases[match] = values = [NSMutableSet set];
    [values addObject:identifier];
}

static NSSet<NSString *> *CLDResolvedHiddenTabs(void) {
    id storage = [CLDSettings.shared objectForKey:kHideTabs];
    if (![storage isKindOfClass:NSArray.class] || ![storage count]) return [NSSet set];
    NSDictionary *titles = CLDTabTitles();
    NSMutableDictionary *aliases = [NSMutableDictionary dictionary];
    CLDTabAddAlias(aliases, @"live", kLiveAction);
    CLDTabAddAlias(aliases, @"search", kSearchAction);
    [titles enumerateKeysAndObjectsUsingBlock:^(NSString *identifier, NSString *title, __unused BOOL *stop) {
        CLDTabAddAlias(aliases, title, identifier);
    }];
    [CLDTabDictionary(kLegacyTabKeys) enumerateKeysAndObjectsUsingBlock:^(id title, id raw, __unused BOOL *stop) {
        NSString *identifier = CLDTabID(CLDTabString(raw));
        if (identifier && titles[identifier]) CLDTabAddAlias(aliases, title, identifier);
    }];
    NSMutableSet *hidden = [NSMutableSet set];
    for (id value in storage) {
        NSString *token = CLDTabString(value);
        if (!token.length) continue;
        if (CLDTabIDIsStable(token)) {
            [hidden addObject:token];
            continue;
        }
        NSSet *matches = aliases[CLDTabFamily(token) ?: CLDTabNormalized(token)];
        if (matches.count) [hidden unionSet:matches];
        else if (![CLDTabFamily(token) isEqualToString:@"home"]) [hidden addObject:token];
    }
    return hidden;
}

static void CLDMigrateHiddenTabs(void) {
    id saved = [CLDSettings.shared objectForKey:kHideTabs];
    if (![saved isKindOfClass:NSArray.class] || ![saved count]) return;
    if (!CLDTabDictionary(kTabCatalog).count && !CLDTabDictionary(kLegacyTabKeys).count) return;
    NSSet *hidden = CLDResolvedHiddenTabs();
    if (![hidden isEqualToSet:[NSSet setWithArray:saved]]) {
        [CLDSettings.shared setObject:[hidden.allObjects sortedArrayUsingSelector:@selector(compare:)] forKey:kHideTabs];
    }
}

static NSString *CLDTitleForTabID(NSString *identifier, NSDictionary *titles) {
    if ([identifier isEqualToString:kLiveAction]) return CLDLocalized(@"LIVE button", @"Кнопка эфиров", @"LIVEボタン");
    if ([identifier isEqualToString:kSearchAction]) return CLDLocalized(@"Search button", @"Кнопка поиска", @"検索ボタン");
    NSString *title = identifier ? titles[identifier] : nil;
    NSString *family = CLDTabFamily(title);
    if ([family isEqualToString:@"following"]) return CLDLocalized(@"Following", @"Подписки", @"フォロー中");
    if ([family isEqualToString:@"friends"]) return CLDLocalized(@"Friends", @"Друзья", @"友達");
    if ([family isEqualToString:@"shop"]) return CLDLocalized(@"Shop", @"Магазин", @"ショップ");
    if ([family isEqualToString:@"nearby"]) return CLDLocalized(@"Nearby", @"Рядом", @"近く");
    if ([family isEqualToString:@"explore"]) return CLDLocalized(@"Explore", @"Обзор", @"発見");
    if ([family isEqualToString:@"live"]) return CLDLocalized(@"LIVE feed", @"Лента эфиров", @"LIVEフィード");
    if ([family isEqualToString:@"search"]) return CLDLocalized(@"Search feed", @"Лента поиска", @"検索フィード");
    if ([family isEqualToString:@"gaming"]) return CLDLocalized(@"Gaming", @"Игры", @"ゲーム");
    return title ?: CLDLocalized(@"Feed category", @"Категория ленты", @"フィードカテゴリ");
}

NSString *CLDTopTabTitle(NSString *identifier) {
    return CLDTitleForTabID(identifier, CLDTabTitles());
}

NSArray<NSString *> *CLDTopTabsKnown(void) {
    NSDictionary *titles = CLDTabTitles();
    NSArray *tabs = [titles.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        NSComparisonResult order = [CLDTitleForTabID(a, titles) localizedStandardCompare:CLDTitleForTabID(b, titles)];
        return order == NSOrderedSame ? [a compare:b] : order;
    }];
    return [tabs arrayByAddingObjectsFromArray:@[kLiveAction, kSearchAction]];
}

BOOL CLDTopTabHidden(NSString *identifier) {
    return identifier.length && [CLDResolvedHiddenTabs() containsObject:identifier];
}

void CLDSetTopTabHidden(NSString *identifier, BOOL hidden) {
    if (!CLDTabIDIsStable(identifier)) return;
    NSMutableSet *stored = [CLDResolvedHiddenTabs() mutableCopy];
    if (hidden) [stored addObject:identifier];
    else [stored removeObject:identifier];
    [CLDSettings.shared setObject:[stored.allObjects sortedArrayUsingSelector:@selector(compare:)] forKey:kHideTabs];
}

@interface CLDFeedVisibility : NSObject
@property(nonatomic) BOOL nativeHidden;
@property(nonatomic) BOOL applying;
@property(nonatomic, strong) CALayer *shield;
@property(nonatomic) BOOL wasInteractive;
@end

@implementation CLDFeedVisibility
@end

@interface TikTokFeedTabControl : UIView
- (void)forceUpdateLayout;
@end

static const void *kVisibility = &kVisibility;
static const void *kActionRole = &kActionRole;
static const void *kPendingSelection = &kPendingSelection;
static NSHashTable<TikTokFeedTabControl *> *gTabControls;
static NSHashTable<UIView *> *gActionViews;
static NSSet<NSString *> *gFeedHidden;
static NSMutableDictionary<NSString *, NSString *> *gPendingCatalog;
static BOOL gTakoHidden;
static NSHashTable<UIView *> *gFeedActionHosts;
static BOOL gHasHiddenCategories;

static BOOL CLDNativeHiddenValue(UIView *view, BOOL hidden) {
    CLDFeedVisibility *state = objc_getAssociatedObject(view, kVisibility);
    if (!state || state.applying) return hidden;
    state.nativeHidden = hidden;
    return YES;
}

static void CLDManageVisibility(UIView *view, BOOL hide) {
    CLDFeedVisibility *state = objc_getAssociatedObject(view, kVisibility);
    if (!state && !hide) return;
    if (!state) {
        state = [CLDFeedVisibility new];
        state.nativeHidden = view.hidden;
        objc_setAssociatedObject(view, kVisibility, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    // A feed refresh may restore isHidden on a generic button after its
    // target was assigned. Keep our mask separate from the native value.
    if ([objc_getAssociatedObject(view, kActionRole) isEqual:kTakoAction] && hide &&
        !view.layer.mask && !state.shield) {
        state.shield = [CALayer layer];
        state.shield.frame = view.bounds;
        state.shield.backgroundColor = UIColor.clearColor.CGColor;
        state.wasInteractive = view.userInteractionEnabled;
        view.userInteractionEnabled = NO;
        view.layer.mask = state.shield;
    }
    if (!hide && state.shield) {
        if (view.layer.mask == state.shield) view.layer.mask = nil;
        view.userInteractionEnabled = state.wasInteractive;
    }
    BOOL target = hide || state.nativeHidden;
    if (view.hidden != target) {
        state.applying = YES;
        view.hidden = target;
        state.applying = NO;
    }
    if (!hide) objc_setAssociatedObject(view, kVisibility, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static NSArray *CLDHomeTabItems(TikTokFeedTabControl *control) {
    if (![CLDSafeKV(control, @"isInHomePage") boolValue]) return @[];
    id items = CLDSafeKV(control, @"itemList");
    return [items isKindOfClass:NSArray.class] ? items : @[];
}

static void CLDLearnTabTitles(NSArray *items) {
    if (!items.count) return;
    NSDictionary *stored = CLDTabDictionary(kTabCatalog);
    for (UIView *item in items) {
        NSString *key = CLDTabString(CLDSafeKV(item, @"tabKey"));
        NSString *title = CLDTabString(CLDSafeKV(item, @"title"));
        if (!key || !title || [(gPendingCatalog[key] ?: stored[key]) isEqual:title]) continue;
        if (!gPendingCatalog) {
            gPendingCatalog = [NSMutableDictionary dictionary];
            dispatch_async(dispatch_get_main_queue(), ^{
                NSMutableDictionary *catalog = [CLDTabDictionary(kTabCatalog) mutableCopy];
                [catalog addEntriesFromDictionary:gPendingCatalog];
                gPendingCatalog = nil;
                [CLDSettings.shared setObject:catalog forKey:kTabCatalog];
                CLDMigrateHiddenTabs();
            });
        }
        gPendingCatalog[key] = title;
    }
}

static NSUInteger CLDCurrentTabIndex(TikTokFeedTabControl *control, NSArray *items) {
    id pending = objc_getAssociatedObject(control, kPendingSelection);
    id selected = pending ?: CLDSafeKV(control, @"selectedIndex");
    if (![selected isKindOfClass:NSNumber.class]) return NSNotFound;
    NSUInteger index = [selected unsignedIntegerValue];
    return index < items.count ? index : NSNotFound;
}

static BOOL CLDShouldHideTab(id item, NSArray *items, NSUInteger selected) {
    if (!gHasHiddenCategories || items.count < 2 || selected == NSNotFound || item == items[selected]) return NO;
    if ([items indexOfObjectIdenticalTo:item] == NSNotFound) return NO;
    UIView *active = items[selected];
    if (![active isKindOfClass:UIView.class]) return NO;
    CLDFeedVisibility *state = objc_getAssociatedObject(active, kVisibility);
    if (state ? state.nativeHidden : active.hidden) return NO;
    NSString *key = CLDTabString(CLDSafeKV(item, @"tabKey"));
    NSString *title = CLDTabString(CLDSafeKV(item, @"title"));
    return key && !CLDTabIsHome(key, title) && [gFeedHidden containsObject:CLDTabID(key)];
}

static void CLDApplyTabVisibility(NSArray *items, NSUInteger selected) {
    Class itemClass = objc_getClass("TikTokFeedTabItemControl");
    if (!itemClass) return;
    for (UIView *item in items) {
        if ([item isKindOfClass:itemClass]) CLDManageVisibility(item, CLDShouldHideTab(item, items, selected));
    }
}

%group FeedCategories
%hook TikTokFeedTabControl
- (CGSize)p_tabItemSizeWithTabItem:(id)item fontSize:(NSUInteger)size contentEdgeInsets:(UIEdgeInsets)insets widthPercent:(double)percent {
    CGSize nativeSize = %orig;
    if (!gHasHiddenCategories) return nativeSize;
    NSArray *items = CLDHomeTabItems((id)self);
    if (CLDShouldHideTab(item, items, CLDCurrentTabIndex((id)self, items))) nativeSize.width = 0;
    return nativeSize;
}

- (void)layoutSubviews {
    %orig;
    NSArray *items = CLDHomeTabItems((id)self);
    if (!items.count || !((UIView *)self).window) return;
    if (!gTabControls) gTabControls = [NSHashTable weakObjectsHashTable];
    [gTabControls addObject:(id)self];
    CLDLearnTabTitles(items);
    CLDApplyTabVisibility(items, CLDCurrentTabIndex((id)self, items));
}

- (void)selectedItemAtIndex:(NSInteger)index transitionType:(NSInteger)type completion:(id)completion {
    NSArray *items = gHasHiddenCategories ? CLDHomeTabItems((id)self) : @[];
    if (index < 0 || (NSUInteger)index >= items.count) {
        %orig;
        return;
    }
    id previous = objc_getAssociatedObject(self, kPendingSelection);
    objc_setAssociatedObject(self, kPendingSelection, @(index), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CLDApplyTabVisibility(items, (NSUInteger)index);
    @try {
        %orig;
    } @finally {
        objc_setAssociatedObject(self, kPendingSelection, previous, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [(UIView *)self setNeedsLayout];
    }
}
%end

%hook TikTokFeedTabItemControl
- (void)didMoveToSuperview {
    %orig;
    CLDManageVisibility((id)self, NO);
}

- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

static BOOL CLDIsActionClass(id object, const char *name) {
    Class cls = objc_getClass(name);
    return cls && [object isKindOfClass:cls];
}

static NSString *CLDCornerRole(id item, UIView *corner) {
    if (CLDIsActionClass(item, "FeedTabCornerTakoItem")) return kTakoAction;
    if (CLDIsActionClass(item, "TTKFeedTabCornerLiveItem")) return kLiveAction;
    if (CLDIsActionClass(item, "_TtC14TikTokFeedImpl26TTKFeedTabCornerSearchItem") ||
        CLDIsActionClass(item, "_TtC14TikTokFeedImpl29TTKFeedTabCornerSearchBarItem")) return kSearchAction;
    if (CLDIsActionClass(CLDSafeKV(corner, @"contentView"), "TTKFeedTakoEntranceButton")) return kTakoAction;
    return nil;
}

static void CLDApplyAction(UIView *view) {
    NSString *role = objc_getAssociatedObject(view, kActionRole);
    BOOL hide = [role isEqualToString:kTakoAction] ? gTakoHidden : (role && [gFeedHidden containsObject:role]);
    CLDManageVisibility(view, hide);
}

static void CLDTrackAction(UIView *view, NSString *role) {
    if (role) {
        if (!gActionViews) gActionViews = [NSHashTable weakObjectsHashTable];
        [gActionViews addObject:view];
    }
    objc_setAssociatedObject(view, kActionRole, role, OBJC_ASSOCIATION_COPY_NONATOMIC);
    CLDApplyAction(view);
}

%group FeedCorners
%hook TTKFeedTabCornerIndexManager
- (void)registerItem:(id)item withCornerView:(id)view {
    %orig;
    if (CLDIsActionClass(view, "TTKFeedTabCornerItemView")) CLDTrackAction(view, CLDCornerRole(item, view));
}
%end

%hook TTKFeedTabCornerItemView
- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

// The right rail also uses the shared entrance class, independent of the tab corner.
%group SharedTakoButton
%hook TTKTakoEntranceButton
- (void)didMoveToWindow {
    %orig;
    CLDTrackAction((id)self, ((UIView *)self).window ? kTakoAction : nil);
}
- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

%group FeedTakoButton
%hook TTKFeedTakoEntranceButton
- (void)didMoveToWindow {
    %orig;
    CLDTrackAction((id)self, ((UIView *)self).window ? kTakoAction : nil);
}

- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

%group FeedTakoDetailButton
%hook TTKFeedDetailTakoButton
- (void)didMoveToWindow {
    %orig;
    CLDTrackAction((id)self, ((UIView *)self).window ? kTakoAction : nil);
}

- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

// The feed's Swift rail builds a generic button with this component as its
// target. Scope the fallback to that exact owner, never to screen coordinates.
static void CLDTrackTakoRail(id component) {
    if (!NSThread.isMainThread) return;
    UIView *root = CLDSafeKV(component, @"getView") ?: CLDSafeKV(component, @"componentView");
    if (![root isKindOfClass:UIView.class]) return;
    NSMutableArray *queue = [NSMutableArray arrayWithObject:root];
    for (NSUInteger i = 0; i < queue.count && i < 32; ++i) {
        UIView *child = queue[i];
        if ([child isKindOfClass:UIControl.class] && [((UIControl *)child).allTargets containsObject:component]) {
            CLDTrackAction(child, kTakoAction);
            return;
        }
        [queue addObjectsFromArray:child.subviews];
    }
    // Only the dedicated Tako element's own root can be a fallback here.
    if (root.bounds.size.width > 0 && root.bounds.size.width <= 96 && root.bounds.size.height <= 96)
        CLDTrackAction(root, kTakoAction);
}

// New feed variants use a generic control, with the destination only
// exposed by its action owner or by the glyph's accessibility identifier.
static BOOL CLDGlassForTako(UIView *v) {
    return [v respondsToSelector:@selector(tako_tapForwarder)] &&
           (CLDSafeKV(v, @"tako_tapForwarder") || CLDSafeKV(v, @"tako_clusterTapForwarder"));
}

// Some builds wrap the right-rail button in an anonymous gesture host.
// Match only the small transparent glyph (two eyes, open lower-right ring).
// This code never reads the screen, a video frame or a message.
static BOOL CLDIsTakoGlyph(UIImage *image) {
    CGImageRef glyph = image.CGImage;
    if (!glyph || CGImageGetWidth(glyph) != CGImageGetHeight(glyph) || CGImageGetWidth(glyph) > 168) return NO;
    static char checked;
    NSNumber *cached = objc_getAssociatedObject(image, &checked);
    if (cached) return cached.boolValue;
    uint8_t a[36][36] = {};
    CGContextRef ctx = CGBitmapContextCreate(a, 36, 36, 8, 36, NULL, kCGImageAlphaOnly);
    if (!ctx) return NO;
    CGContextDrawImage(ctx, CGRectMake(0,0,36,36), glyph);
    CGContextRelease(ctx);
    int l=36, r=0, t=36, b=0;
    for (int y=0;y<36;y++) for (int x=0;x<36;x++) if (a[y][x]>120) {
        l=MIN(l,x); r=MAX(r,x); t=MIN(t,y); b=MAX(b,y);
    }
    BOOL match = NO;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (r-l>=16 && abs(r-l-(b-t))<=2) {
        const int probes[][3] = {
            {50,7,1},{7,50,1},{93,50,1},{50,93,1},{18,21,1},{82,21,1},{18,79,1},
            {34,46,1},{66,46,1},{50,46,0},{50,28,0},{50,70,0},{82,82,0},
            {27,68,0},{73,68,0},{5,5,0},{95,5,0}
        };
        match = YES;
        for (size_t i=0;i<sizeof(probes)/sizeof(probes[0]);i++) {
            int x=l+((r-l)*probes[i][0]+50)/100, y=t+((b-t)*probes[i][1]+50)/100;
            if ((a[y][x]>112) != probes[i][2]) { match=NO; break; }
        }
    }
    objc_setAssociatedObject(image, &checked, @(match), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return match;
}

static BOOL CLDTakoOwner(UIView *v) {
    if (CLDGlassForTako(v)) return YES;
    if ([NSStringFromClass(v.class) containsString:@"Tako"]) return YES;
    NSString *identifier = v.accessibilityIdentifier.lowercaseString;
    if ([identifier containsString:@"tako"]) return YES;
    if ([v isKindOfClass:UIImageView.class]) {
        UIImage *im = ((UIImageView *)v).image;
        if ([im.accessibilityIdentifier.lowercaseString containsString:@"tako"]) return YES;
    }
    if (![v isKindOfClass:UIControl.class]) return NO;
    UIControl *control = (UIControl *)v;
    for (id owner in control.allTargets) {
        if ([NSStringFromClass([owner class]) containsString:@"Tako"]) return YES;
        for (NSString *action in [control actionsForTarget:owner forControlEvent:UIControlEventTouchUpInside])
            if ([action localizedCaseInsensitiveContainsString:@"tako"]) return YES;
    }
    return NO;
}

static void CLDInspectFeedActions(UIView *root) {
    if (!root.window || !gTakoHidden) return;
    NSMutableArray *nodes = [NSMutableArray arrayWithObject:root];
    for (NSUInteger i = 0; i < nodes.count && i < 420; i++) {
        UIView *v = nodes[i];
        if (v.hidden || v.alpha < .01) {
            if ([objc_getAssociatedObject(v, kActionRole) isEqual:kTakoAction]) CLDApplyAction(v);
            continue;
        }
        CGSize s = v.bounds.size;
        if (s.width > 0 && s.height > 0 && s.width <= 96 && s.height <= 96) {
            BOOL glyph = [v isKindOfClass:UIImageView.class] && s.width <= 40 &&
                         CLDIsActionClass(root, "TTKFeedRightInteractionStackView") &&
                         CLDIsTakoGlyph(((UIImageView *)v).image);
            if (glyph || CLDTakoOwner(v)) {
                UIView *candidate = v;
                for (UIView *p = [v isKindOfClass:UIControl.class] ? nil : v.superview; p && p != root && p.bounds.size.width <= 72 && p.bounds.size.height <= 72; p = p.superview) {
                    if ([p isKindOfClass:UIControl.class] || p.gestureRecognizers.count || CLDIsActionClass(p, "TUXLiquidGlassView")) { candidate = p; break; }
                }
                CLDTrackAction(candidate, kTakoAction);
                continue;
            }
        }
        if (nodes.count < 420) [nodes addObjectsFromArray:v.subviews];
    }
}

static void CLDTrackGlassOwner(UIView *glass) {
    if (!NSThread.isMainThread || !glass.window) return;
    if (!CLDGlassForTako(glass)) {
        if ([objc_getAssociatedObject(glass, kActionRole) isEqual:kTakoAction]) CLDTrackAction(glass, nil);
        return;
    }
    for (UIView *p = glass; p; p = p.superview) {
        if ([gFeedActionHosts containsObject:p] || CLDIsActionClass(p, "TTKFeedRightInteractionStackView")) {
            CLDTrackAction(glass, kTakoAction);
            return;
        }
    }
}

%group GlassTakoAction
%hook TUXLiquidGlassView
- (void)setTako_tapForwarder:(id)owner {
    %orig;
    CLDTrackGlassOwner((UIView *)self);
}
- (void)setTako_clusterTapForwarder:(id)owner {
    %orig;
    CLDTrackGlassOwner((UIView *)self);
}
- (void)didMoveToWindow {
    %orig;
    CLDTrackGlassOwner((UIView *)self);
}
%end
%end

%group FeedRightStack
%hook TTKFeedRightInteractionStackView
- (void)layoutSubviews {
    %orig;
    UIView *stack = (UIView *)self;
    if (!stack.window || !gTakoHidden) return;
    static char queued;
    if (objc_getAssociatedObject(stack, &queued)) return;
    objc_setAssociatedObject(stack, &queued, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weak = stack;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *host = weak;
        if (!host) return;
        CLDInspectFeedActions(host);
        objc_setAssociatedObject(host, &queued, nil, OBJC_ASSOCIATION_ASSIGN);
    });
}
%end
%end

%group FeedActionHost
%hook TTKFeedInteractionMainView
- (void)didMoveToWindow {
    %orig;
    UIView *v = (UIView *)self;
    if (!v.window) { [gFeedActionHosts removeObject:v]; return; }
    if (!gFeedActionHosts) gFeedActionHosts = [NSHashTable weakObjectsHashTable];
    [gFeedActionHosts addObject:v];
    if (!gTakoHidden) return;
    __weak UIView *weak = v;
    for (NSNumber *delay in @[@.06, @1.2]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ CLDInspectFeedActions(weak); });
    }
}
%end
%end

%group TakoRailTarget
%hook UIControl
- (void)addTarget:(id)target action:(SEL)action forControlEvents:(UIControlEvents)events {
    %orig;
    if ((action != @selector(onTapButtonClicked:) && action != @selector(onTapButtonTouchDown:)) || !NSThread.isMainThread) return;
    if (!CLDIsActionClass(target, "TTKFeedRightTakoElement") &&
        !CLDIsActionClass(target, "TTKFeedFYPBottomRightTakoEntranceComponent")) return;
    __weak UIControl *weakButton = (UIControl *)self;
    __weak id weakTarget = target;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIControl *button = weakButton;
        id owner = weakTarget;
        if (button && owner && [button.allTargets containsObject:owner]) CLDTrackAction(button, kTakoAction);
    });
}
%end
%end

%group TakoRailLifecycle
%hook TTKFeedRightTakoElement
- (void)componentViewDidLoad {
    %orig;
    CLDTrackTakoRail(self);
}
- (void)containerDidFullyDisplayWithReason:(NSInteger)reason {
    %orig;
    CLDTrackTakoRail(self);
}
- (void)mountStateDidUpdate {
    %orig;
    CLDTrackTakoRail(self);
}
- (void)updateWithModel:(id)model {
    %orig;
    CLDTrackTakoRail(self);
}
%end
%end

%group TakoFeedPlugin
%hook CLDTakoFeedProvider
- (BOOL)shouldShowFYPTabOrSearchInflowTakoEntrance {
    return gTakoHidden ? NO : %orig;
}
- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    return gTakoHidden ? NO : %orig;
}
%end
%end

%group TakoInteractionPlugin
%hook CLDTakoInteractionProvider
- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    return gTakoHidden ? NO : %orig;
}
- (BOOL)shouldShowTakoPromptBubble {
    return gTakoHidden ? NO : %orig;
}
%end
%end

%group FeedTakoBottomRight
%hook TTKFeedFYPBottomRightTakoEntranceComponent
- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    return gTakoHidden ? NO : %orig;
}
%end
%end

%group FeedTakoRightRail
%hook TTKFeedRightTakoElement
- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    return gTakoHidden ? NO : %orig;
}
%end
%end

%group FeedTakoBottomBar
%hook TTKFeedBottomBarTakoManager
- (BOOL)shouldShowWithData:(id)data {
    return gTakoHidden ? NO : %orig;
}
%end
%end

%group FeedTakoBanner
%hook TTKFeedBannerTakoAppearHandler
- (BOOL)canDisplayBanner {
    return gTakoHidden ? NO : %orig;
}
%end
%end

%group TakoGuidePopup
%hook CLDOwnedTakoPopup
- (void)didMoveToWindow {
    %orig;
    CLDTrackAction((id)self, ((UIView *)self).window ? kTakoAction : nil);
}

- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

%group TakoGuideTips
%hook CLDOwnedTakoTips
- (void)didMoveToWindow {
    %orig;
    CLDTrackAction((id)self, ((UIView *)self).window ? kTakoAction : nil);
}

- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

%group TakoShortcutGuide
%hook CLDOwnedTakoShortcut
- (void)didMoveToWindow {
    %orig;
    CLDTrackAction((id)self, ((UIView *)self).window ? kTakoAction : nil);
}

- (void)setHidden:(BOOL)hidden {
    %orig(CLDNativeHiddenValue((id)self, hidden));
}
%end
%end

static BOOL CLDChatFlag(id model, NSString *key) {
    id value = CLDSafeKV(model, key);
    return [value isKindOfClass:NSNumber.class] && [value boolValue];
}

static BOOL CLDInboxIsTako(id chat) {
    id peer = CLDSafeKV(chat, @"peerUser");
    if (CLDChatFlag(peer, @"isVerifiedTako") || CLDChatFlag(CLDSafeKV(peer, @"user"), @"isVerifiedTako") ||
        CLDChatFlag(CLDSafeKV(chat, @"conversation"), @"isTakoConversation")) return YES;
    for (NSString *key in @[@"baseUser", @"getAwemeUser", @"injectUser"]) {
        if (CLDChatFlag(CLDSafeKV(peer, key), @"isVerifiedTako")) return YES;
    }
    if (!CLDChatFlag(chat, @"isBotChat") && !CLDChatFlag(peer, @"isBot") && !CLDSafeKV(peer, @"chatBotInfo")) return NO;
    for (id candidate in @[CLDSafeKV(chat, @"name") ?: @"", CLDSafeKV(peer, @"nickname") ?: @""]) {
        NSString *name = CLDTabNormalized(candidate);
        if ([name isEqualToString:@"tako"] || [name isEqualToString:@"тако"] ||
            [name isEqualToString:@"タコ"] || [name isEqualToString:@"tiktok tako"]) return YES;
    }
    return NO;
}

static BOOL CLDInboxIsGroup(id chat) {
    id conversation = CLDSafeKV(chat, @"conversation");
    if (CLDChatFlag(chat, @"isGroupChat") || CLDChatFlag(chat, @"isGroup") ||
        CLDChatFlag(conversation, @"isGroupChat") || CLDChatFlag(conversation, @"isGroupConversation") ||
        CLDChatFlag(conversation, @"isGroup")) return YES;
    id type = CLDSafeKV(conversation, @"conversationType");
    return [type isKindOfClass:NSNumber.class] && [type integerValue] == 2;
}

static id CLDFilterInboxDisplay(id source) {
    BOOL hideTako = [CLDSettings.shared boolForKey:kHideTako];
    BOOL hideGroups = [CLDSettings.shared boolForKey:@"inbox.hideGroups"];
    if ((!hideTako && !hideGroups) || ![source isKindOfClass:NSArray.class]) return source;
    NSIndexSet *excluded = [source indexesOfObjectsPassingTest:^BOOL(id chat, __unused NSUInteger index, __unused BOOL *stop) {
        return CLDIsActionClass(chat, "AWEIMChatModel") &&
               ((hideTako && CLDInboxIsTako(chat)) || (hideGroups && CLDInboxIsGroup(chat)));
    }];
    if (!excluded.count) return source;
    NSMutableArray *visible = [source mutableCopy];
    [visible removeObjectsAtIndexes:excluded];
    return visible;
}

%group InboxDisplay
%hook AWEIMInboxDataManager
- (id)getChatModelsWithPageID:(id)page {
    return CLDFilterInboxDisplay(%orig);
}

- (id)getGeneralPageChatModels {
    return CLDFilterInboxDisplay(%orig);
}
%end
%end

UIView *CLDTopTabsPreview(void) {
    CLDTheme *theme = CLDTheme.shared;
    UIView *view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 62, 26)];
    view.userInteractionEnabled = NO;
    NSSet *hidden = CLDResolvedHiddenTabs();
    NSInteger shown = 1;
    for (NSString *tab in CLDTopTabsKnown()) {
        if ([tab hasPrefix:kTabPrefix] && ![hidden containsObject:tab]) shown++;
    }
    shown = MIN(shown, 3);
    CGFloat width = 11, gap = 3, start = (62 - shown * width - (shown - 1) * gap) / 2;
    CALayer *active = [CALayer layer];
    active.backgroundColor = [theme.accentBright colorWithAlphaComponent:0.35].CGColor;
    active.cornerRadius = 4;
    active.frame = CGRectMake(start - 2, 9, width + 4, 8);
    [view.layer addSublayer:active];
    for (NSInteger index = 0; index < shown; index++) {
        CALayer *line = [CALayer layer];
        line.backgroundColor = [theme.textMuted colorWithAlphaComponent:0.7].CGColor;
        line.cornerRadius = 1.5;
        line.frame = CGRectMake(start + index * (width + gap), 11.5, width, 3);
        [view.layer addSublayer:line];
    }
    NSArray *roles = @[kLiveAction, kSearchAction];
    for (NSInteger index = 0; index < 2; index++) {
        if ([hidden containsObject:roles[index]]) continue;
        CALayer *dot = [CALayer layer];
        dot.backgroundColor = [theme.textMuted colorWithAlphaComponent:0.5].CGColor;
        dot.cornerRadius = 2.5;
        dot.frame = CGRectMake(index == 0 ? 1 : 56, 10.5, 5, 5);
        [view.layer addSublayer:dot];
    }
    return view;
}

UIView *CLDTakoPreview(void) {
    CLDTheme *theme = CLDTheme.shared;
    UIView *view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 44, 26)];
    view.userInteractionEnabled = NO;
    BOOL hidden = [CLDSettings.shared boolForKey:kHideTako];
    for (NSInteger index = 0; index < (hidden ? 3 : 4); index++) {
        CALayer *dot = [CALayer layer];
        dot.backgroundColor = (index == 3 ? theme.accentBright : [theme.textMuted colorWithAlphaComponent:0.55]).CGColor;
        dot.cornerRadius = 2.5;
        dot.frame = CGRectMake(30, 2 + index * 6.5, 5, 5);
        [view.layer addSublayer:dot];
    }
    return view;
}

static void CLDRefreshFeedVisibility(void) {
    NSSet *hidden = CLDResolvedHiddenTabs();
    BOOL tako = [CLDSettings.shared boolForKey:kHideTako];
    BOOL tabsChanged = ![gFeedHidden isEqualToSet:hidden];
    if (!tabsChanged && tako == gTakoHidden) return;
    gFeedHidden = hidden;
    BOOL justEnabled = tako && !gTakoHidden;
    gTakoHidden = tako;
    if (justEnabled) for (UIView *root in gFeedActionHosts.allObjects) CLDInspectFeedActions(root);
    gHasHiddenCategories = NO;
    for (NSString *identifier in hidden) {
        if (![identifier hasPrefix:kTabPrefix]) continue;
        gHasHiddenCategories = YES;
        break;
    }
    for (UIView *view in gActionViews.allObjects) CLDApplyAction(view);
    if (!tabsChanged) return;
    for (TikTokFeedTabControl *control in gTabControls.allObjects) {
        if (!control.window) continue;
        NSArray *items = CLDHomeTabItems(control);
        CLDApplyTabVisibility(items, CLDCurrentTabIndex(control, items));
        if ([control respondsToSelector:@selector(forceUpdateLayout)]) [control forceUpdateLayout];
        [control setNeedsLayout];
    }
}

static BOOL CLDFeedMethodMatches(Class cls, SEL selector, const char *result, NSArray<NSString *> *arguments) {
    Method m = class_getInstanceMethod(cls, selector);
    if (!m || method_getNumberOfArguments(m) != arguments.count + 2) return NO;
    char encoding[64];
    method_getReturnType(m, encoding, sizeof encoding);
    if (strcmp(encoding, result) != 0) return NO;
    for (NSUInteger index = 0; index < arguments.count; index++) {
        method_getArgumentType(m, (unsigned int)index + 2, encoding, sizeof encoding);
        if (strcmp(encoding, arguments[index].UTF8String) != 0) return NO;
    }
    return YES;
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    CLDRefreshFeedVisibility();
    [NSNotificationCenter.defaultCenter addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *note) { CLDRefreshFeedVisibility(); }];
    Class tabControl = objc_getClass("TikTokFeedTabControl");
    Class tabItem = objc_getClass("TikTokFeedTabItemControl");
    if ([tabControl isSubclassOfClass:UIView.class] && [tabItem isSubclassOfClass:UIView.class] &&
        CLDFeedMethodMatches(tabControl, @selector(p_tabItemSizeWithTabItem:fontSize:contentEdgeInsets:widthPercent:),
                             @encode(CGSize), @[@"@", @(@encode(NSUInteger)), @(@encode(UIEdgeInsets)), @(@encode(double))]) &&
        CLDFeedMethodMatches(tabControl, @selector(selectedItemAtIndex:transitionType:completion:),
                             @encode(void), @[@(@encode(NSInteger)), @(@encode(NSInteger)), @"@?"])) {
        %init(FeedCategories);
    }
    Class cornerIndex = objc_getClass("TTKFeedTabCornerIndexManager");
    Class corner = objc_getClass("TTKFeedTabCornerItemView");
    if ([corner isSubclassOfClass:UIView.class] &&
        CLDFeedMethodMatches(cornerIndex, @selector(registerItem:withCornerView:), @encode(void), @[@"@", @"@"])) {
        %init(FeedCorners);
    }
    Class sharedButton = objc_getClass("TTKTakoEntranceButton");
    if ([sharedButton isSubclassOfClass:UIView.class]) %init(SharedTakoButton);
    Class takoButton = objc_getClass("TTKFeedTakoEntranceButton");
    if ([takoButton isSubclassOfClass:UIView.class]) %init(FeedTakoButton);
    Class detailTakoButton = objc_getClass("TTKFeedDetailTakoButton");
    if ([detailTakoButton isSubclassOfClass:UIView.class]) %init(FeedTakoDetailButton);
    SEL showTako = @selector(shouldShowTakoEntranceWithAwemeModel:referString:playlistPreviousPage:);
    NSArray *entranceArguments = @[@"@", @"@", @"@"];
    Class feed = objc_getClass("_TtC17TikTokFeedImplExt23FeedTakoEntryPluginImpl");
    Class interaction = objc_getClass("_TtC31TikTokFeedInteractionBizImplExt34FeedInteractionTakoEntryPluginImpl");
    if (CLDFeedMethodMatches(feed, showTako, @encode(BOOL), entranceArguments) &&
        CLDFeedMethodMatches(feed, @selector(shouldShowFYPTabOrSearchInflowTakoEntrance), @encode(BOOL), @[]))
        %init(TakoFeedPlugin, CLDTakoFeedProvider=feed);
    if (CLDFeedMethodMatches(interaction, showTako, @encode(BOOL), entranceArguments) &&
        CLDFeedMethodMatches(interaction, @selector(shouldShowTakoPromptBubble), @encode(BOOL), @[]))
        %init(TakoInteractionPlugin, CLDTakoInteractionProvider=interaction);
    if ([objc_getClass("TTKFeedInteractionMainView") isSubclassOfClass:UIView.class]) %init(FeedActionHost);
    Class glass = objc_getClass("TUXLiquidGlassView");
    if ([glass isSubclassOfClass:UIView.class] &&
        CLDFeedMethodMatches(glass, @selector(setTako_tapForwarder:), @encode(void), @[@"@"]) &&
        CLDFeedMethodMatches(glass, @selector(setTako_clusterTapForwarder:), @encode(void), @[@"@"])) %init(GlassTakoAction);
    if ([objc_getClass("TTKFeedRightInteractionStackView") isSubclassOfClass:UIView.class]) %init(FeedRightStack);
    Class rail = objc_getClass("TTKFeedRightTakoElement");
    if (rail || objc_getClass("TTKFeedFYPBottomRightTakoEntranceComponent")) %init(TakoRailTarget);
    if (CLDFeedMethodMatches(rail, @selector(componentViewDidLoad), @encode(void), @[]) &&
        CLDFeedMethodMatches(rail, @selector(containerDidFullyDisplayWithReason:), @encode(void), @[@(@encode(NSInteger))]) &&
        CLDFeedMethodMatches(rail, @selector(mountStateDidUpdate), @encode(void), @[]) &&
        CLDFeedMethodMatches(rail, @selector(updateWithModel:), @encode(void), @[@"@"]))
        %init(TakoRailLifecycle);
    if (CLDFeedMethodMatches(objc_getClass("TTKFeedFYPBottomRightTakoEntranceComponent"), showTako,
                             @encode(BOOL), entranceArguments)) %init(FeedTakoBottomRight);
    if (CLDFeedMethodMatches(objc_getClass("TTKFeedRightTakoElement"), showTako,
                             @encode(BOOL), entranceArguments)) %init(FeedTakoRightRail);
    if (CLDFeedMethodMatches(objc_getClass("TTKFeedBottomBarTakoManager"), @selector(shouldShowWithData:),
                             @encode(BOOL), @[@"@"])) %init(FeedTakoBottomBar);
    if (CLDFeedMethodMatches(objc_getClass("TTKFeedBannerTakoAppearHandler"), @selector(canDisplayBanner),
                             @encode(BOOL), @[])) %init(FeedTakoBanner);
    Class popup = objc_getClass("_TtC14TikTokTakoImpl22TakoEntranceGuidePopup");
    Class tips = objc_getClass("_TtC14TikTokTakoImpl25TakoEntranceGuideTipsView");
    Class shortcut = objc_getClass("_TtC14TikTokTakoImpl21TakoShortcutGuideView");
    if ([popup isSubclassOfClass:UIView.class]) %init(TakoGuidePopup, CLDOwnedTakoPopup=popup);
    if ([tips isSubclassOfClass:UIView.class]) %init(TakoGuideTips, CLDOwnedTakoTips=tips);
    if ([shortcut isSubclassOfClass:UIView.class]) %init(TakoShortcutGuide, CLDOwnedTakoShortcut=shortcut);
    if (objc_getClass("AWEIMInboxDataManager") && objc_getClass("AWEIMChatModel")) %init(InboxDisplay);
    dispatch_async(dispatch_get_main_queue(), ^{ CLDMigrateHiddenTabs(); });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
