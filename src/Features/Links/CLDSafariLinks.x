// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "CLDSettings.h"
#import "CLDLogger.h"
#import "CLDLoc.h"
#import "CLDSheet.h"

static NSURL *CLDWebURLFrom(NSURL *u) {
    if (![u.scheme.lowercaseString isEqualToString:@"kyotok"]) return nil;
    NSURLComponents *c = [NSURLComponents componentsWithURL:u resolvingAgainstBaseURL:NO];
    NSString *raw = nil;
    for (NSURLQueryItem *q in c.queryItems) if ([q.name isEqualToString:@"url"]) raw = q.value;
    NSURL *web = raw.length ? [NSURL URLWithString:raw] : nil;
    NSString *host = web.host.lowercaseString;
    if (![web.scheme.lowercaseString hasPrefix:@"http"] || !host.length) return nil;
    if (![host isEqualToString:@"tiktok.com"] && ![host hasSuffix:@".tiktok.com"]) return nil;
    return web;
}

static NSString *CLDAwemeRoute(NSURL *web) {
    NSString *p = web.path ?: @"";
    NSRegularExpression *vid = [NSRegularExpression regularExpressionWithPattern:@"^/(?:@[^/]+/)?(?:video|photo|v)/(\\d{6,25})" options:0 error:nil];
    NSTextCheckingResult *m = [vid firstMatchInString:p options:0 range:NSMakeRange(0, p.length)];
    if (m && m.numberOfRanges > 1) return [@"aweme://aweme/detail/" stringByAppendingString:[p substringWithRange:[m rangeAtIndex:1]]];
    NSRegularExpression *tag = [NSRegularExpression regularExpressionWithPattern:@"^/tag/([^/?#]+)" options:0 error:nil];
    m = [tag firstMatchInString:p options:0 range:NSMakeRange(0, p.length)];
    if (m && m.numberOfRanges > 1) {
        NSString *t = [[p substringWithRange:[m rangeAtIndex:1]] stringByRemovingPercentEncoding] ?: @"";
        NSString *q = [t stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet];
        if (q.length) return [@"aweme://challenge/detail/0?hashtag=" stringByAppendingString:q];
    }
    return nil;
}

static BOOL CLDRouteTo(NSString *route) {
    Class r = NSClassFromString(@"AWERouter");
    SEL s = NSSelectorFromString(@"transferToURLString:");
    if (!route || ![r respondsToSelector:s]) return NO;
    @try { ((void (*)(id, SEL, id))objc_msgSend)(r, s, route); } @catch (__unused NSException *e) { return NO; }
    CLDLog(@"safari link: → %@ (TikTok's router)", route);
    return YES;
}

static void CLDOpenWeb(NSURL *web) {
    if (CLDRouteTo(CLDAwemeRoute(web))) return;
    UIApplication *app = UIApplication.sharedApplication;
    NSUserActivity *a = [[NSUserActivity alloc] initWithActivityType:NSUserActivityTypeBrowsingWeb];
    a.webpageURL = web;
    for (UIScene *s in app.connectedScenes) {
        id<UISceneDelegate> d = s.delegate;
        if ([d respondsToSelector:@selector(scene:continueUserActivity:)]) {
            CLDLog(@"safari link: %@ → TikTok (scene)", web.absoluteString);
            [d scene:s continueUserActivity:a];
            return;
        }
    }
    id<UIApplicationDelegate> ad = app.delegate;
    if ([ad respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]) {
        CLDLog(@"safari link: %@ → TikTok (app)", web.absoluteString);
        [ad application:app continueUserActivity:a restorationHandler:^(__unused NSArray *r) {}];
        return;
    }
    CLDLog(@"safari link: nobody takes %@", web.absoluteString);
}

BOOL CLDPatcherLoginURL(NSURL *url, double delay);
static NSURL *gPending;
static void CLDOpenLater(NSURL *web, double delay) {
    gPending = web;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NSURL *u = gPending;
        gPending = nil;
        if (u) CLDOpenWeb(u);
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

%group SceneLinks
%hook CLDSceneDelegate
- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
    NSMutableSet *rest = [NSMutableSet set];
    for (UIOpenURLContext *c in contexts) {
        if (CLDPatcherLoginURL(c.URL, 0.3)) continue;
        NSURL *web = CLDWebURLFrom(c.URL);
        if ([c.URL.scheme.lowercaseString isEqualToString:@"kyotok"]) { if (web) CLDOpenLater(web, 0.05); continue; }
        [rest addObject:c];
    }
    if (rest.count) %orig(scene, rest);
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    %orig;
    @try {
        for (UIOpenURLContext *c in options.URLContexts) {
            if (CLDPatcherLoginURL(c.URL, 2.0)) break;
            NSURL *web = CLDWebURLFrom(c.URL);
            if (web) { CLDOpenLater(web, 1.5); break; }
        }
    } @catch (__unused NSException *e) {}
}
%end
%end

#pragma mark - the one-time guide

BOOL CLDSafariExtensionInstalled(void) {
    NSString *p = [NSBundle.mainBundle.builtInPlugInsPath stringByAppendingPathComponent:@"KyoTokSafari.appex"];
    return [NSFileManager.defaultManager fileExistsAtPath:p];
}

void CLDShowSafariGuide(UIViewController *from) {
    if (!from) return;
    NSString *text = CLDSafariExtensionInstalled()
        ? CLDL(@"Один раз включи расширение KyoTok: Настройки → Приложения → Safari → Расширения → KyoTok → включить, и для tiktok.com выбери «Разрешить». После этого ссылки TikTok, открытые в Safari, сразу переходят в KyoTok. Из Telegram и других приложений со своим браузером открывай ссылку в Safari: в их браузерах расширения Safari не работают. Включить расширение iOS позволяет только тебе самому.")
        : CLDLocalized(@"This IPA does not include the Safari extension.",
                       @"В этом IPA нет расширения для Safari.",
                       @"このIPAにはSafari拡張機能が含まれていません。");
    [CLDSheet showActionsFrom:from title:CLDL(@"Ссылки из Safari") subtitle:text actions:@[CLDL(@"Понятно")] symbols:@[@"safari"]
                  destructive:-1 onPick:^(__unused NSInteger i) {}];
}

static void CLDMaybeShowGuide(void) {
    if (!CLDSafariExtensionInstalled() || [CLDSettings.shared boolForKey:@"safari.guideShown2"]) return;
    UIWindow *w = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class]) for (UIWindow *x in ((UIWindowScene *)s).windows) if (x.isKeyWindow) w = x;
    UIViewController *top = w.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!top || top.isBeingPresented || top.isBeingDismissed) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDMaybeShowGuide(); });
        return;
    }
    [CLDSettings.shared setBool:YES forKey:@"safari.guideShown2"];
    CLDShowSafariGuide(top);
}

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    NSDictionary *m = NSBundle.mainBundle.infoDictionary[@"UIApplicationSceneManifest"];
    NSArray *roles = [m[@"UISceneConfigurations"] isKindOfClass:NSDictionary.class] ? m[@"UISceneConfigurations"][@"UIWindowSceneSessionRoleApplication"] : nil;
    NSString *name = [roles isKindOfClass:NSArray.class] && [roles.firstObject isKindOfClass:NSDictionary.class] ? roles.firstObject[@"UISceneDelegateClassName"] : nil;
    Class sd = name.length ? NSClassFromString(name) : nil;
    if (sd && class_getInstanceMethod(sd, @selector(scene:openURLContexts:)) && class_getInstanceMethod(sd, @selector(scene:willConnectToSession:options:))) {
        %init(SceneLinks, CLDSceneDelegate = sd);
        CLDLog(@"safari link: kyotok:// on %@", name);
    } else CLDLog(@"safari link: no scene delegate to take kyotok:// (%@)", name ?: @"-");
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(__unused NSNotification *n) {
        static BOOL once;
        if (once) return;
        once = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ CLDMaybeShowGuide(); });
    }];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
