// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import "CLDProfileExtras.h"
#import "CLDRegistry.h"
#import "CLDSettings.h"
#import "CLDServerConfig.h"
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDDownloadHUD.h"
#import "CLDLogger.h"

NSString *CLDVerifyToken(NSString *uid);

static NSDictionary *gExtrasDB;
static NSCache<NSString *, UIImage *> *gGiftImages;

void CLDProfileExtrasRefresh(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDProfileExtrasRefresh(); });
        return;
    }
    static BOOL fetching = NO;
    static BOOL pending = NO;
    if (fetching) {
        pending = YES;
        return;
    }
    fetching = YES;
    NSString *url = [NSString stringWithFormat:@"%@/profile-extras.json?t=%lld",
                     CLDServerBaseURL(), (long long)(NSDate.date.timeIntervalSince1970 / 15)];
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:url]
                                         cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                     timeoutInterval:12];
    CLDAPITransportRequest(req, ^(NSData *d, NSURLResponse *r, NSError *e) {
        NSInteger status = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        id j = status == 200 && !e && d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            fetching = NO;
            if ([j isKindOfClass:NSDictionary.class] && ![gExtrasDB isEqual:j]) {
                gExtrasDB = j;
                [CLDSettings.shared setObject:j forKey:@"profile.extrasCache.v2"];
                [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
            }
            if (pending) {
                pending = NO;
                CLDProfileExtrasRefresh();
            }
        });
    });
}

static NSDictionary *CLDExtrasEntry(NSString *uid) {
    if (!uid.length) return nil;
    if (!gExtrasDB) {
        id c = [CLDSettings.shared objectForKey:@"profile.extrasCache.v2"];
        if ([c isKindOfClass:NSDictionary.class]) gExtrasDB = c;
        CLDProfileExtrasRefresh();
    }
    id e = gExtrasDB[uid];
    return [e isKindOfClass:NSDictionary.class] ? e : nil;
}

NSArray<NSDictionary *> *CLDProfileLinksForUID(NSString *uid) {
    if (!uid.length) return @[];
    id arr = CLDExtrasEntry(uid)[@"links"];
    if (![arr isKindOfClass:NSArray.class]) return @[];
    return [arr filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id link, __unused NSDictionary *bindings) {
        return [link isKindOfClass:NSDictionary.class] && ![link[@"type"] isEqual:@"tg"];
    }]];
}

NSArray<NSDictionary *> *CLDProfileGiftsForUID(NSString *uid) {
    id arr = CLDExtrasEntry(uid)[@"gifts"];
    return [arr isKindOfClass:NSArray.class] ? arr : @[];
}

void CLDProfileRequest(NSString *path, NSDictionary *body, void (^done)(NSInteger, NSDictionary *)) {
    NSString *uid = CLDRegistry.shared.currentUID;
    NSString *proof = CLDVerifyToken(uid);
    if (!uid.length || !proof.length) {
        if (done) done(401, nil);
        return;
    }
    NSMutableDictionary *payload = [body mutableCopy];
    payload[@"uid"] = uid;
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(path)]];
    req.HTTPMethod = @"POST";
    req.timeoutInterval = 18;
    [req setValue:@"application/json" forHTTPHeaderField:@"content-type"];
    [req setValue:proof forHTTPHeaderField:@"x-kyotok-verify"];
    req.HTTPBody = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    CLDAPITransportRequest(req, ^(NSData *d, NSURLResponse *r, NSError *e) {
        NSInteger status = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        id json = !e && d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (done) done(status, [json isKindOfClass:NSDictionary.class] ? json : nil);
        });
    });
}

void CLDProfileExtrasSaveLinks(NSArray<NSDictionary *> *links, void (^done)(BOOL)) {
    NSString *uid = CLDRegistry.shared.currentUID;
    CLDProfileRequest(@"/profile-extras", @{@"links": links ?: @[]}, ^(NSInteger status, NSDictionary *json) {
        NSDictionary *entry = json[@"entry"];
        BOOL ok = status == 200 && [entry isKindOfClass:NSDictionary.class];
        if (ok && uid.length) {
            NSMutableDictionary *cache = [gExtrasDB mutableCopy] ?: [NSMutableDictionary dictionary];
            cache[uid] = entry;
            gExtrasDB = cache;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            [NSNotificationCenter.defaultCenter postNotificationName:@"CLDSocialChanged" object:nil];
        }
        if (done) done(ok);
    });
}

void CLDProfileExtrasOpenLink(NSDictionary *link) {
    NSString *type = [link[@"type"] isKindOfClass:NSString.class] ? link[@"type"] : @"custom";
    NSString *raw = [link[@"url"] isKindOfClass:NSString.class] ? [link[@"url"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : @"";
    if (!raw.length) return;

    if ([type isEqualToString:@"tg"]) {
        NSString *u = raw;
        if ([u hasPrefix:@"@"]) u = [@"https://t.me/" stringByAppendingString:[u substringFromIndex:1]];
        else if (![u containsString:@"://"] && ![u hasPrefix:@"t.me/"]) u = [@"https://t.me/" stringByAppendingString:u];
        else if ([u hasPrefix:@"t.me/"]) u = [@"https://" stringByAppendingString:u];
        NSURL *url = [NSURL URLWithString:u];
        if (url) [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
        return;
    }
    if ([type isEqualToString:@"dc"] && ![raw containsString:@"://"] && ![raw hasPrefix:@"discord."]) {
        UIPasteboard.generalPasteboard.string = raw;
        [[CLDDownloadHUD showInKeyWindow] finishWithTitle:[NSString stringWithFormat:@"Discord: %@", raw] subtitle:CLDL(@"Скопировано")];
        return;
    }
    NSString *u = [raw containsString:@"://"] ? raw : [@"https://" stringByAppendingString:raw];
    NSURL *url = [NSURL URLWithString:u];
    if (url) [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

@interface CLDGiftsSheetVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSArray<NSDictionary *> *gifts;
@end

@implementation CLDGiftsSheetVC {
    UITableView *_tv;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    if (!gGiftImages) { gGiftImages = [NSCache new]; gGiftImages.countLimit = 48; }
    CLDTheme *t = CLDTheme.shared;
    self.view.backgroundColor = t.bg ?: UIColor.blackColor;
    self.title = CLDL(@"Подарки из Telegram");
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeSelf)];

    _tv = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    _tv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tv.backgroundColor = UIColor.clearColor;
    _tv.dataSource = self;
    _tv.delegate = self;
    _tv.rowHeight = 76;
    [self.view addSubview:_tv];
}
- (void)closeSelf { [self dismissViewControllerAnimated:YES completion:nil]; }
- (NSInteger)tableView:(__unused UITableView *)tv numberOfRowsInSection:(__unused NSInteger)s { return _gifts.count; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"g"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"g"];
    NSDictionary *g = _gifts[ip.row];
    CLDTheme *t = CLDTheme.shared;
    c.backgroundColor = t.surface ?: [UIColor colorWithWhite:0.1 alpha:1];
    c.textLabel.text = [g[@"title"] isKindOfClass:NSString.class] ? g[@"title"] : @"Telegram Gift";
    c.textLabel.font = [t displayFontOfSize:15 weight:UIFontWeightSemibold];
    c.textLabel.textColor = t.textPrimary ?: UIColor.whiteColor;
    NSString *sub = [g[@"subtitle"] isKindOfClass:NSString.class] ? [g[@"subtitle"] stringByReplacingOccurrencesOfString:@"\n" withString:@" · "] : @"";
    c.detailTextLabel.text = sub.length ? sub : (g[@"url"] ?: @"");
    c.detailTextLabel.textColor = t.textMuted ?: UIColor.secondaryLabelColor;
    c.detailTextLabel.numberOfLines = 2;
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    c.imageView.layer.cornerRadius = 12;
    c.imageView.layer.masksToBounds = YES;
    NSString *imgURL = [g[@"image"] isKindOfClass:NSString.class] ? g[@"image"] : @"";
    UIImage *cached = imgURL.length ? [gGiftImages objectForKey:imgURL] : nil;
    c.imageView.image = cached ?: [UIImage systemImageNamed:@"gift.fill"];
    c.imageView.tintColor = [UIColor colorWithRed:1.0 green:0.80 blue:0.35 alpha:1.0];
    if (!cached && imgURL.length) {
        NSURL *u = [NSURL URLWithString:imgURL];
        if (u) {
            [[NSURLSession.sharedSession dataTaskWithURL:u completionHandler:^(NSData *d, __unused NSURLResponse *r, __unused NSError *e) {
                UIImage *im = d ? [UIImage imageWithData:d] : nil;
                if (!im) return;
                [gGiftImages setObject:im forKey:imgURL];
                dispatch_async(dispatch_get_main_queue(), ^{
                    UITableViewCell *cell = [tv cellForRowAtIndexPath:ip];
                    if (cell) { cell.imageView.image = im; [cell setNeedsLayout]; }
                });
            }] resume];
        }
    }
    return c;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSString *u = _gifts[ip.row][@"url"];
    if ([u isKindOfClass:NSString.class] && u.length) {
        NSURL *url = [NSURL URLWithString:u];
        if (url) [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
    }
}
@end

void CLDProfileExtrasShowGifts(NSArray<NSDictionary *> *gifts, UIViewController *fromVC) {
    if (!gifts.count || !fromVC) return;
    CLDGiftsSheetVC *vc = [CLDGiftsSheetVC new];
    vc.gifts = gifts;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [fromVC presentViewController:nav animated:YES completion:nil];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
