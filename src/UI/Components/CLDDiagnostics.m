// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDVersion.h"
#import "CLDAPITransport.h"
#import "CLDServerConfig.h"
#import "CLDPickerHost.h"
#import "CLDDownloader.h"
#import "CLDGlobalChatVC.h"

@interface CLDDiagnostics : UITableViewController
@end

@implementation CLDDiagnostics {
    NSArray<NSArray<NSString *> *> *_rows;
    NSString *_connection;
    NSUInteger _generation;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.title = CLDLocalized(@"Diagnostics", @"Диагностика", @"診断");
    self.tableView.backgroundColor = CLDTheme.shared.bg;
    self.tableView.layer.name = @"cld.diagnostics";
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closePanel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
    [self refresh];
}
- (void)closePanel { _generation++; [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)reload {
    NSString *yes = CLDLocalized(@"Available", @"Доступно", @"利用可能");
    NSString *no = CLDLocalized(@"Unavailable", @"Недоступно", @"利用不可");
    NSString *none = CLDLocalized(@"Idle", @"Нет активных задач", @"待機中");
    NSString *off = CLDL(@"Выключено"), *on = CLDL(@"Включено");
    // Resolve only the public names compiled into this build. No feed data leaves the device.
    NSArray<NSString *> *targets = @[
#include "CLDHookTargets.inc"
    ];
    NSUInteger loaded = 0;
    for (NSString *name in targets) if (NSClassFromString(name)) loaded++;
    NSString *summary = [NSString stringWithFormat:@"%lu / %lu", (unsigned long)loaded, (unsigned long)targets.count];
    _rows = @[
        @[@"Nox",CLDCurrentReleaseLabel()], @[@"TikTok",CLDActualTikTokVersion()],
        @[@"iOS",UIDevice.currentDevice.systemVersion], @[@"API",_connection ?: @"…"],
        @[CLDLocalized(@"TikTok classes found", @"Найдено классов TikTok", @"検出した TikTok クラス"), summary],
        @[@"Liquid Glass",NSClassFromString(@"UIGlassEffect") && !UIAccessibilityIsReduceTransparencyEnabled() ? yes : no],
        @[CLDLocalized(@"Top tabs · component", @"Верхние вкладки · компонент", @"上部タブ・部品"), NSClassFromString(@"TikTokFeedTabControl") && NSClassFromString(@"TikTokFeedTabItemControl") ? yes:no],
        @[CLDLocalized(@"Bottom bar · component", @"Нижняя панель · компонент", @"下部バー・部品"), NSClassFromString(@"TTKTabBar") ? yes:no],
        @[CLDLocalized(@"Feed · component", @"Лента · компонент", @"フィード・部品"), NSClassFromString(@"TTKFeedInteractionMainView") ? yes:no],
        @[CLDLocalized(@"Reduce motion", @"Уменьшение движения", @"視差効果を減らす"), CLDTheme.shared.reduceMotion ? on:off],
        @[CLDLocalized(@"Performance mode", @"Режим производительности", @"パフォーマンスモード"), CLDPerfMode() ? on:off],
        @[CLDLocalized(@"Downloads", @"Загрузки", @"ダウンロード"), CLDDownloader.shared.activity[@"title"] ?: none],
        @[@"Watch Party",CLDWatchPartyHelper.activity ? on:off]
    ];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    [self.tableView reloadData];
}
- (void)refresh {
    NSUInteger generation = ++_generation;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    _connection = CLDLocalized(@"Checking…", @"Проверка…", @"確認中…");
    [self reload];
    NSURL *url = [NSURL URLWithString:[CLDServerBaseURL() stringByAppendingString:@"/release"]];
    NSURLRequest *request = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:8];
    CFTimeInterval start = CACurrentMediaTime();
    __weak typeof(self) weakSelf = self;
    CLDAPITransportRequest(request, ^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        id json = !error && status == 200 && data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        BOOL ok = [json isKindOfClass:NSDictionary.class] && [json[@"releases"] isKindOfClass:NSArray.class];
        double elapsed = (CACurrentMediaTime() - start) * 1000;
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) owner = weakSelf;
            if (!owner || owner->_generation != generation) return;
            NSString *result = ok ? @"HTTP 200" : error ?
                [NSString stringWithFormat:@"%@ %ld", error.domain, (long)error.code] :
                [NSString stringWithFormat:@"HTTP %ld · %@", (long)status, CLDLocalized(@"Invalid response", @"Ошибка ответа", @"応答エラー")];
            NSString *port = (response.URL.port ?: url.port).stringValue ?: @"443";
            owner->_connection = [NSString stringWithFormat:@"%@ · %@:%@ · %.0f ms", result, [response.URL.host isEqual:@"edge.yukihoshi.online"] ? @"edge" : @"api", port, elapsed];
            owner.navigationItem.rightBarButtonItem.enabled = YES;
            [owner reload];
        });
    });
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return CLDLocalized(@"Some classes load when you open a feature. A match does not guarantee that the feature works.",
        @"Часть классов загружается при открытии функции. Даже если класс найден, работу функции нужно проверить.",
        @"機能を開くと読み込まれるクラスがあります。検出だけでは動作を保証できません。");
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return _rows.count; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"metric"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"metric"];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = CLDTheme.shared.surface;
    cell.textLabel.text = _rows[indexPath.row][0];
    cell.detailTextLabel.text = _rows[indexPath.row][1];
    cell.textLabel.textColor = CLDTheme.shared.textPrimary;
    cell.detailTextLabel.textColor = CLDTheme.shared.textMuted;
    cell.textLabel.numberOfLines = cell.detailTextLabel.numberOfLines = 0;
    return cell;
}
@end

void CLDShowDiagnostics(UIViewController *host) {
    CLDDiagnostics *page = [[CLDDiagnostics alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:page];
    nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    nav.view.tintColor = CLDTheme.shared.accentBright;
    [CLDPickerHost present:nav from:host];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
