// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "CLDSettings.h"
#import "CLDLoc.h"

BOOL CLDModDisabled(void);

static const void *kTranslateTapKey = &kTranslateTapKey;
static char kTranslateRequest;

static NSString *CLDTargetLanguageCode(void) {
    NSInteger selection = [CLDSettings.shared integerForKey:@"comments.translationLanguage"];
    NSArray *languages = @[@"en", @"ru", @"ja"];
    return selection > 0 && (NSUInteger)selection <= languages.count ? languages[(NSUInteger)selection - 1] : CLDLang();
}

static NSString *CLDExtractLongestText(UIView *root) {
    if (!root) return @"";
    NSString *best = @"";
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:root];
    while (q.count) {
        UIView *v = q.firstObject;
        [q removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:UILabel.class]) {
            NSString *t = ((UILabel *)v).text ?: @"";
            if (t.length > best.length && t.length >= 2) best = t;
        }
        [q addObjectsFromArray:v.subviews];
    }
    return [best stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static UIViewController *CLDTranslateTopVC(UIView *anchor) {
    UIResponder *r = anchor;
    while (r) {
        if ([r isKindOfClass:UIViewController.class]) {
            UIViewController *candidate = (UIViewController *)r;
            if (candidate.isViewLoaded && candidate.view.window == anchor.window && !candidate.presentedViewController)
                return candidate;
        }
        r = r.nextResponder;
    }
    UIWindow *w = anchor.window;
    UIViewController *vc = w.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return [vc isKindOfClass:UIAlertController.class] || vc.isBeingDismissed ? nil : vc;
}

static void CLDTranslateText(NSString *text, UIView *anchor);

static void CLDShowTranslation(NSString *out, NSString *original, UIView *anchor) {
    if (!anchor.window || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    UIViewController *host = CLDTranslateTopVC(anchor);
    if (!host) return;
    NSString *message = out.length ? out : CLDLocalized(@"The translation service did not respond.", @"Сервис перевода не ответил.", @"翻訳サービスから応答がありませんでした。");
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:CLDL(@"Перевод комментария") message:message preferredStyle:UIAlertControllerStyleAlert];
    if (out.length) {
        [sheet addAction:[UIAlertAction actionWithTitle:CLDL(@"Копировать") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            UIPasteboard.generalPasteboard.string = out;
        }]];
    } else {
        __weak UIView *weakAnchor = anchor;
        [sheet addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Try again", @"Повторить", @"再試行") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            UIView *view = weakAnchor;
            if ([CLDExtractLongestText(view) isEqualToString:original]) CLDTranslateText(original, view);
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:CLDL(@"Закрыть") style:UIAlertActionStyleCancel handler:nil]];
    [host presentViewController:sheet animated:YES completion:nil];
}

static void CLDTranslateText(NSString *text, UIView *anchor) {
    if (!text.length || !anchor.window) return;
    NSString *tl = CLDTargetLanguageCode();
    static NSCache<NSString *, NSString *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = [NSCache new];
        cache.countLimit = 64;
    });
    NSString *key = [NSString stringWithFormat:@"%@:%@", tl, text];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    NSString *cached = [cache objectForKey:key];
    if (cached) {
        CLDShowTranslation(cached, text, anchor);
        return;
    }
    if ([objc_getAssociatedObject(anchor, &kTranslateRequest) isEqual:key]) return;
    NSURLComponents *url = [NSURLComponents componentsWithString:@"https://translate.googleapis.com/translate_a/single"];
    url.queryItems = @[[NSURLQueryItem queryItemWithName:@"client" value:@"gtx"], [NSURLQueryItem queryItemWithName:@"sl" value:@"auto"],
                       [NSURLQueryItem queryItemWithName:@"tl" value:tl], [NSURLQueryItem queryItemWithName:@"dt" value:@"t"],
                       [NSURLQueryItem queryItemWithName:@"q" value:text]];
    url.percentEncodedQuery = [url.percentEncodedQuery stringByReplacingOccurrencesOfString:@"+" withString:@"%2B"];
    if (!url.URL) return;
    objc_setAssociatedObject(anchor, &kTranslateRequest, key, OBJC_ASSOCIATION_COPY_NONATOMIC);
    __weak UIView *weakAnchor = anchor;
    NSURLRequest *req = [NSURLRequest requestWithURL:url.URL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:10];
    [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, __unused NSError *error) {
        NSInteger statusCode = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        id json = data && statusCode == 200 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        id segments = [json isKindOfClass:NSArray.class] ? ((NSArray *)json).firstObject : nil;
        NSMutableString *out = [NSMutableString string];
        if ([segments isKindOfClass:NSArray.class]) {
            for (id segment in segments) {
                id chunk = [segment isKindOfClass:NSArray.class] ? ((NSArray *)segment).firstObject : nil;
                if ([chunk isKindOfClass:NSString.class]) [out appendString:chunk];
            }
        }
        if (out.length) [cache setObject:out forKey:key];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIView *view = weakAnchor;
            if (![objc_getAssociatedObject(view, &kTranslateRequest) isEqual:key]) return;
            objc_setAssociatedObject(view, &kTranslateRequest, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            if ([CLDTargetLanguageCode() isEqualToString:tl] && [CLDExtractLongestText(view) isEqualToString:text])
                CLDShowTranslation(out, text, view);
        });
    }] resume];
}

@interface CLDTranslateHandler : NSObject
+ (void)onDoubleTap:(UITapGestureRecognizer *)gr;
@end

@implementation CLDTranslateHandler
+ (void)onDoubleTap:(UITapGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateEnded) return;
    if (![CLDSettings.shared boolForKey:@"feature.translateComments"]) return;
    NSString *text = CLDExtractLongestText(gr.view);
    if (text.length) CLDTranslateText(text, gr.view);
}
@end

static void CLDAttachTranslator(UIView *v) {
    if (![CLDSettings.shared boolForKey:@"feature.translateComments"]) return;
    if (objc_getAssociatedObject(v, kTranslateTapKey)) return;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:CLDTranslateHandler.class action:@selector(onDoubleTap:)];
    tap.numberOfTapsRequired = 2;
    tap.cancelsTouchesInView = NO;
    [v addGestureRecognizer:tap];
    objc_setAssociatedObject(v, kTranslateTapKey, tap, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%group CommentTranslateHooks
%hook AWECommentPanelBaseCell
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) CLDAttachTranslator((UIView *)self);
}
%end

%hook _TtC17TikTokCommentImpl18TTKCommentItemView
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window) CLDAttachTranslator((UIView *)self);
}
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    if (objc_getClass("AWECommentPanelBaseCell") || objc_getClass("_TtC17TikTokCommentImpl18TTKCommentItemView")) {
        %init(CommentTranslateHooks);
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
