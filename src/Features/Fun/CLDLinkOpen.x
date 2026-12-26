// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDLogger.h"
#import "CLDSettings.h"
#import "Features/Links/CLDShareLinkCleaner.h"

static BOOL CLDShareCopyEnabled(UIPasteboard *pasteboard) {
    return [pasteboard.name isEqualToString:UIPasteboardNameGeneral] && [CLDSettings.shared boolForKey:@"links.cleanShare"];
}

static BOOL CLDShareWideMode(void) {
    return [CLDSettings.shared boolForKey:@"links.cleanShareWide"];
}

%group CleanShareLinks
%hook UIPasteboard
- (void)setString:(NSString *)string {
    %orig(CLDShareCopyEnabled(self) ? CLDShareCleanValue(string, CLDShareWideMode()) : string);
}
- (void)setURL:(NSURL *)url {
    %orig(CLDShareCopyEnabled(self) ? CLDShareCleanValue(url, NO) : url);
}
- (void)setStrings:(NSArray<NSString *> *)strings {
    %orig(CLDShareCopyEnabled(self) ? CLDShareCleanValues(strings, CLDShareWideMode()) : strings);
}
- (void)setURLs:(NSArray<NSURL *> *)urls {
    %orig(CLDShareCopyEnabled(self) ? CLDShareCleanValues(urls, NO) : urls);
}
- (void)setItems:(NSArray<NSDictionary *> *)items {
    %orig(CLDShareCopyEnabled(self) ? CLDShareCleanPasteboardItems(items, CLDShareWideMode()) : items);
}
- (void)setItems:(NSArray<NSDictionary *> *)items options:(NSDictionary *)options {
    %orig(CLDShareCopyEnabled(self) ? CLDShareCleanPasteboardItems(items, CLDShareWideMode()) : items, options);
}
%end

%hook UIActivityViewController
- (instancetype)initWithActivityItems:(NSArray *)activityItems applicationActivities:(NSArray<UIActivity *> *)applicationActivities {
    BOOL clean = [CLDSettings.shared boolForKey:@"links.cleanShare"] && CLDShareWideMode();
    return %orig(clean ? CLDShareCleanValues(activityItems, YES) : activityItems, applicationActivities);
}
%end
%end

void CLDOpenTikTokURL(NSURL *url) {
    NSUserActivity *ua = [[NSUserActivity alloc] initWithActivityType:NSUserActivityTypeBrowsingWeb];
    ua.webpageURL = url;
    UIApplication *app = UIApplication.sharedApplication;
    for (UIScene *sc in app.connectedScenes) {
        id d = sc.delegate;
        if ([d respondsToSelector:@selector(scene:continueUserActivity:)]) {
            [d scene:sc continueUserActivity:ua];
            CLDLog(@"links: opened %@ via scene", url.host);
            return;
        }
    }
    id ad = app.delegate;
    if ([ad respondsToSelector:@selector(application:continueUserActivity:restorationHandler:)]) {
        [ad application:app continueUserActivity:ua restorationHandler:^(__unused NSArray *r) {}];
        CLDLog(@"links: opened %@ via app delegate", url.host);
    }
}

static NSURL *CLDLinkInside(NSURL *u) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (![u.scheme.lowercaseString isEqualToString:@"tiktok"] || ![u.host.lowercaseString isEqualToString:@"cld"]) return nil;
    NSString *raw = nil;
    NSURLComponents *c = [NSURLComponents componentsWithURL:u resolvingAgainstBaseURL:NO];
    for (NSURLQueryItem *q in c.queryItems) if ([q.name isEqualToString:@"u"] || [q.name isEqualToString:@"url"]) raw = q.value;
    if (!raw.length) {
        NSString *s = u.absoluteString;
        NSRange r = [s rangeOfString:@"cld/" options:NSCaseInsensitiveSearch];
        if (r.location != NSNotFound) raw = [s substringFromIndex:NSMaxRange(r)];
        if ([raw hasPrefix:@"http"] == NO && raw.stringByRemovingPercentEncoding) raw = raw.stringByRemovingPercentEncoding;
    }
    if (!raw.length) return nil;
    if (![raw.lowercaseString hasPrefix:@"http"]) raw = [@"https://" stringByAppendingString:raw];
    NSURL *link = [NSURL URLWithString:raw] ?: [NSURL URLWithString:[raw stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLFragmentAllowedCharacterSet]];
    NSString *host = link.host.lowercaseString;
    if (!link || !([host isEqualToString:@"tiktok.com"] || [host hasSuffix:@".tiktok.com"])) return nil;
    if (![link.scheme.lowercaseString isEqualToString:@"https"]) {
        NSURLComponents *lc = [NSURLComponents componentsWithURL:link resolvingAgainstBaseURL:NO];
        lc.scheme = @"https";
        link = lc.URL ?: link;
    }
    return link;
}

static BOOL CLDHandleLinks(NSSet<UIOpenURLContext *> *contexts, NSTimeInterval delay) {
    BOOL ours = NO;
    for (UIOpenURLContext *ctx in contexts) {
        NSURL *link = CLDLinkInside(ctx.URL);
        if (!link) continue;
        ours = YES;
        CLDLog(@"links: %@ from the tiktok://cld route", link.host);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            CLDOpenTikTokURL(link);
        });
    }
    return ours;
}

%group LinkRoute
%hook SceneDelegate
- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)contexts {
    BOOL ours = NO;
    @try { ours = CLDHandleLinks(contexts, 0.15); } @catch (__unused NSException *e) {}
    if (!ours) %orig;
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    %orig;
    @try { CLDHandleLinks(options.URLContexts, 2.0); } @catch (__unused NSException *e) {}
}
%end
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init(CleanShareLinks);
    Class cls = NSClassFromString(@"SceneDelegate");
    if (cls && [cls instancesRespondToSelector:@selector(scene:openURLContexts:)] &&
        [cls instancesRespondToSelector:@selector(scene:willConnectToSession:options:)]) {
        %init(LinkRoute);
    } else {
        CLDLog(@"links: SceneDelegate route not installed (class %@)", cls);
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
