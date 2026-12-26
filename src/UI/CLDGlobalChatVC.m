// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDAPITransport.h"
#import "CLDGlobalChatVC.h"
#import "CLDControlSheets.h"
#import "CLDTheme.h"
#import "CLDAccentBackdrop.h"
#import "CLDRegistry.h"
#import "CLDServerConfig.h"
#import "CLDUISounds.h"
#import "CLDSheet.h"
#import "CLDDownloadHUD.h"
#import "CLDLoc.h"
#import "CLDProfileExtras.h"
#import <math.h>

NSString *CLDVerifyToken(NSString *uid);
void CLDVerifyPresent(UIViewController *from, void (^done)(BOOL verified));

// Never persist personal messages. Keep failed sends separate from the editor,
// including while a user dismisses and reopens the chat in this process.
static NSMutableArray<NSMutableDictionary *> *CLDChatOutbox(void) {
    static NSMutableArray *outbox;
    if (!outbox) outbox = [NSMutableArray array];
    return outbox;
}

@interface CLDGlobalChatVC () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UITextField *input;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *messages;
@property (nonatomic, assign) NSInteger lastSeq;
@property (nonatomic, assign) BOOL fetchingMessages;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic, strong) UIButton *unreadButton;
@property (nonatomic, strong) UIButton *outbox;
@property (nonatomic, strong) UILabel *empty;
@property (nonatomic) NSUInteger unread;
@property (nonatomic) NSUInteger failures;
@property (nonatomic) BOOL visible;
@property (nonatomic, copy) NSString *composerUID;
@end

@implementation CLDGlobalChatVC

+ (void)presentFrom:(UIViewController *)host {
    if (!host) return;
    CLDGlobalChatVC *vc = [CLDGlobalChatVC new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [host presentViewController:nav animated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *t = CLDTheme.shared;
    self.title = CLDLocalized(@"Community chat", @"Общий чат", @"コミュニティチャット");
    self.view.backgroundColor = t.bg;
    CLDInstallAccentBackdrop(self.view);
    self.navigationController.navigationBar.tintColor = t.accentBright;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeSelf)];

    _messages = [NSMutableArray array];
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.translatesAutoresizingMaskIntoConstraints = NO;
    _table.backgroundColor = UIColor.clearColor;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.rowHeight = UITableViewAutomaticDimension;
    _table.estimatedRowHeight = 75;
    _table.contentInset = UIEdgeInsetsMake(6, 0, 6, 0);
    _table.dataSource = self;
    _table.delegate = self;
    _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    _empty = [UILabel new];
    _empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _empty.adjustsFontForContentSizeCategory = YES;
    _empty.numberOfLines = 0;
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.textColor = t.textMuted;
    _empty.text = CLDLocalized(@"Loading messages…", @"Загрузка сообщений…", @"メッセージを取得中…");
    _table.backgroundView = _empty;

    UIView *bar = [[UIView alloc] init];
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    bar.backgroundColor = t.surface;

    _input = [[UITextField alloc] init];
    _input.translatesAutoresizingMaskIntoConstraints = NO;
    _input.backgroundColor = t.surface2;
    _input.textColor = t.textPrimary;
    _input.placeholder = CLDL(@"Написать в общий чат…");
    _input.layer.cornerRadius = 12;
    _input.layer.cornerCurve = kCACornerCurveContinuous;
    _input.layer.borderWidth = 1;
    _input.layer.borderColor = t.hairline.CGColor;
    _input.tintColor = t.accentBright;
    _input.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 14, 1)];
    _input.leftViewMode = UITextFieldViewModeAlways;
    _input.delegate = self;
    _input.returnKeyType = UIReturnKeySend;
    _input.enablesReturnKeyAutomatically = YES;
    _composerUID = CLDRegistry.shared.currentUID;

    UIButton *sendBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    sendBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [sendBtn setImage:[UIImage systemImageNamed:@"paperplane.fill"] forState:UIControlStateNormal];
    sendBtn.backgroundColor = t.controlOn;
    sendBtn.tintColor = t.controlOnFg;
    sendBtn.layer.cornerRadius = 13;
    sendBtn.layer.cornerCurve = kCACornerCurveContinuous;
    sendBtn.accessibilityLabel = CLDLocalized(@"Send message", @"Отправить сообщение", @"メッセージを送信");
    [sendBtn addTarget:self action:@selector(sendTapped) forControlEvents:UIControlEventTouchUpInside];

    [bar addSubview:_input];
    [bar addSubview:sendBtn];
    [self.view addSubview:_table];
    [self.view addSubview:bar];
    _outbox = [UIButton buttonWithType:UIButtonTypeSystem];
    _outbox.translatesAutoresizingMaskIntoConstraints = NO;
    _outbox.backgroundColor = t.surface2;
    [_outbox setTitleColor:t.textPrimary forState:UIControlStateNormal];
    _outbox.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _outbox.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    _outbox.titleLabel.adjustsFontForContentSizeCategory = YES;
    _outbox.hidden = YES;
    [_outbox addTarget:self action:@selector(outboxTapped) forControlEvents:UIControlEventTouchUpInside];
    UIView *slot = [UIView new];
    slot.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:slot];
    UIStackView *pending = [[UIStackView alloc] initWithArrangedSubviews:@[_outbox]];
    pending.translatesAutoresizingMaskIntoConstraints = NO;
    pending.axis = UILayoutConstraintAxisVertical;
    [slot addSubview:pending];
    NSLayoutConstraint *retryHeight = [_outbox.heightAnchor constraintGreaterThanOrEqualToConstant:44];
    retryHeight.priority = UILayoutPriorityDefaultHigh;
    _unreadButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _unreadButton.translatesAutoresizingMaskIntoConstraints = NO;
    _unreadButton.backgroundColor = t.controlOn;
    [_unreadButton setTitleColor:t.controlOnFg forState:UIControlStateNormal];
    _unreadButton.contentEdgeInsets = UIEdgeInsetsMake(9,18,9,18);
    _unreadButton.layer.cornerRadius = 22;
    _unreadButton.hidden = YES;
    _unreadButton.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    [_unreadButton addTarget:self action:@selector(showLatest) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_unreadButton];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:g.topAnchor],
        [_table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_table.bottomAnchor constraintEqualToAnchor:slot.topAnchor],
        [slot.leadingAnchor constraintEqualToAnchor:g.leadingAnchor],
        [slot.trailingAnchor constraintEqualToAnchor:g.trailingAnchor],
        [slot.bottomAnchor constraintEqualToAnchor:bar.topAnchor],
        [pending.topAnchor constraintEqualToAnchor:slot.topAnchor],
        [pending.leadingAnchor constraintEqualToAnchor:slot.leadingAnchor],
        [pending.trailingAnchor constraintEqualToAnchor:slot.trailingAnchor],
        [pending.bottomAnchor constraintEqualToAnchor:slot.bottomAnchor],
        retryHeight,
        [_unreadButton.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [_unreadButton.bottomAnchor constraintEqualToAnchor:slot.topAnchor constant:-12],
        [_unreadButton.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [_unreadButton.widthAnchor constraintLessThanOrEqualToAnchor:g.widthAnchor constant:-32],
        [bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [bar.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        [bar.heightAnchor constraintEqualToConstant:58],
        [_input.leadingAnchor constraintEqualToAnchor:bar.leadingAnchor constant:12],
        [_input.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor],
        [_input.heightAnchor constraintEqualToConstant:44],
        [sendBtn.leadingAnchor constraintEqualToAnchor:_input.trailingAnchor constant:8],
        [sendBtn.trailingAnchor constraintEqualToAnchor:bar.trailingAnchor constant:-12],
        [sendBtn.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor],
        [sendBtn.widthAnchor constraintEqualToConstant:44],
        [sendBtn.heightAnchor constraintEqualToConstant:44],
    ]];
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(resumeChat:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [nc addObserver:self selector:@selector(pauseChat:) name:UIApplicationWillResignActiveNotification object:nil];
    [nc addObserver:self selector:@selector(updateOutbox:) name:@"CLDChatOutboxDidChange" object:nil];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.visible = YES;
    [self resumeChat:nil];
}
- (void)pauseChat:(NSNotification *)note {
    [self.pollTimer invalidate];
    self.pollTimer = nil;
}
- (void)resumeChat:(NSNotification *)note {
    if (!self.visible) return;
    [self updateOutbox:nil];
    [self fetchMessages];
}
- (void)schedulePoll {
    [self pauseChat:nil];
    if (!self.visible || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    NSTimeInterval delay = self.failures ? MIN(45.0, 3.5 * (1 << MIN(self.failures, 4UL))) + arc4random_uniform(1000)/1000.0 : 3.5;
    __weak typeof(self) ws = self;
    self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:delay repeats:NO block:^(__unused NSTimer *t) {
        [ws fetchMessages];
    }];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.visible = NO;
    [self pauseChat:nil];
}

- (void)dealloc {
    [_pollTimer invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)closeSelf { [self dismissViewControllerAnimated:YES completion:nil]; }

- (BOOL)atBottom {
    return self.table.contentSize.height - (self.table.contentOffset.y + self.table.bounds.size.height - self.table.adjustedContentInset.bottom) < 52;
}
- (void)showLatest {
    self.unread = 0;
    self.unreadButton.hidden = YES;
    if (self.messages.count) [self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:self.messages.count-1 inSection:0]
        atScrollPosition:UITableViewScrollPositionBottom animated:!CLDTheme.shared.reduceMotion];
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (scrollView == self.table && [self atBottom]) { self.unread = 0; self.unreadButton.hidden = YES; }
}

- (void)fetchMessages {
    if (self.fetchingMessages || !self.visible || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    [self pauseChat:nil];
    self.fetchingMessages = YES;
    NSInteger after = self.lastSeq;
    NSString *u = CLDServerURL([NSString stringWithFormat:@"/chat/messages?after=%ld", (long)after]);
    NSURLRequest *request = [NSURLRequest requestWithURL:[NSURL URLWithString:u]
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:8];
    CLDAPITransportRequest(request, ^(NSData *d, NSURLResponse *r, __unused NSError *e) {
        NSInteger code = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
        id json = (d && code == 200) ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
        NSArray *items = [json isKindOfClass:NSDictionary.class] && [json[@"messages"] isKindOfClass:NSArray.class] ? json[@"messages"] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            self.fetchingMessages = NO;
            if (!self.visible) return;
            self.failures = items ? 0 : MIN(5UL, self.failures+1);
            [self schedulePoll];
            self.title = items ? CLDLocalized(@"Community chat", @"Общий чат", @"コミュニティチャット") :
                CLDLocalized(@"Reconnecting…", @"Переподключение…", @"再接続中…");
            if (!items) {
                self.empty.text = CLDLocalized(@"Connection lost. Retrying…", @"Нет связи. Повторяем попытку…", @"通信が切れました。再試行中…");
                return;
            }
            id sequence = json[@"seq"];
            if ([sequence isKindOfClass:NSNumber.class] && [sequence integerValue] >= 0 && [sequence integerValue] < after) {
                self.lastSeq = 0;
                self.unread = 0;
                self.unreadButton.hidden = YES;
                [self.messages removeAllObjects];
                [self.table reloadData];
                [self fetchMessages];
                return;
            }
            BOOL following = !self.messages.count || ([self atBottom] && !self.table.dragging && !self.table.decelerating);
            NSIndexPath *first = self.table.indexPathsForVisibleRows.firstObject;
            CGFloat offset = first ? self.table.contentOffset.y - [self.table rectForRowAtIndexPath:first].origin.y : 0;
            NSUInteger previous = self.messages.count;
            for (NSDictionary *m in items) {
                if (![m isKindOfClass:NSDictionary.class] || ![m[@"id"] isKindOfClass:NSNumber.class]) continue;
                NSInteger mid = [m[@"id"] integerValue];
                if (mid <= self.lastSeq) continue;
                self.lastSeq = mid;
                [self.messages addObject:m];
            }
            self.empty.text = CLDLocalized(@"No messages yet", @"Сообщений пока нет", @"まだメッセージがありません");
            self.empty.hidden = self.messages.count > 0;
            if (self.lastSeq == after) return;
            NSUInteger inserted = self.messages.count - previous;
            NSUInteger removed = self.messages.count > 200 ? self.messages.count - 200 : 0;
            if (removed) [self.messages removeObjectsInRange:NSMakeRange(0,removed)];
            if (!removed && previous) {
                NSMutableArray *paths = [NSMutableArray array];
                for (NSUInteger i=previous; i<self.messages.count; i++) [paths addObject:[NSIndexPath indexPathForRow:i inSection:0]];
                [self.table insertRowsAtIndexPaths:paths withRowAnimation:UITableViewRowAnimationNone];
            } else {
                [self.table reloadData];
            }
            if (following) {
                [self showLatest];
            } else {
                if (removed && first) {
                    [self.table layoutIfNeeded];
                    NSInteger index = MAX(0,first.row - (NSInteger)removed);
                    NSIndexPath *anchor = [NSIndexPath indexPathForRow:index inSection:0];
                    CGFloat y = [self.table rectForRowAtIndexPath:anchor].origin.y + (first.row >= (NSInteger)removed ? offset : 0);
                    [self.table setContentOffset:CGPointMake(0,y) animated:NO];
                }
                self.unread = MIN(self.messages.count, self.unread + inserted);
                NSString *format = CLDLocalized(@"↓ New messages · %lu", @"↓ Новые сообщения · %lu", @"↓ 新着 · %lu");
                [self.unreadButton setTitle:[NSString stringWithFormat:format, (unsigned long)self.unread] forState:UIControlStateNormal];
                self.unreadButton.hidden = NO;
            }
        });
    });
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self sendTapped];
    return YES;
}

- (NSArray<NSMutableDictionary *> *)pendingForAccount {
    NSString *uid = CLDRegistry.shared.currentUID;
    NSMutableArray *out = [NSMutableArray array];
    for (NSMutableDictionary *entry in CLDChatOutbox()) if ([entry[@"owner"] isEqual:uid]) [out addObject:entry];
    return out;
}

- (void)updateOutbox:(NSNotification *)note {
    NSString *uid = CLDRegistry.shared.currentUID;
    if (![(self.composerUID ?: @"") isEqual:(uid ?: @"")]) {
        self.input.text = @"";
        self.composerUID = uid;
    }
    NSArray *pending = [self pendingForAccount];
    self.outbox.hidden = pending.count == 0;
    NSDictionary *first = pending.firstObject;
    if (!first) return;
    BOOL failed = ![first[@"sending"] boolValue];
    self.outbox.enabled = failed;
    NSString *state = failed ? CLDLocalized(@"Retry", @"Повторить", @"再送") : CLDLocalized(@"Sending…", @"Отправка…", @"送信中…");
    NSString *title = [NSString stringWithFormat:@"  %@ (%lu)  ·  %@  ",state,(unsigned long)pending.count,first[@"text"]];
    [self.outbox setTitle:title forState:UIControlStateNormal];
}

- (void)submit:(NSMutableDictionary *)entry {
    NSString *uid = CLDRegistry.shared.currentUID;
    if (!uid.length || ![uid isEqual:entry[@"owner"]] || [entry[@"sending"] boolValue]) return;
    if (!CLDVerifyToken(uid).length) {
        CLDVerifyPresent(self, ^(__unused BOOL verified) {});
        return;
    }
    NSString *handle = CLDRegistry.shared.currentUsername ?: uid;
    entry[@"sending"] = @YES;
    [self updateOutbox:nil];
    __weak typeof(self) weakSelf = self;
    NSDictionary *payload = @{@"handle": handle, @"nick":handle, @"text":entry[@"text"], @"clientMessageId":entry[@"id"]};
    CLDProfileRequest(@"/chat/messages", payload, ^(NSInteger status, NSDictionary *json) {
        BOOL success = status == 200 && [json[@"ok"] isEqual:@YES];
        if (success) [CLDChatOutbox() removeObjectIdenticalTo:entry];
        else entry[@"sending"] = @NO;
        [NSNotificationCenter.defaultCenter postNotificationName:@"CLDChatOutboxDidChange" object:nil];
        if (!weakSelf.visible || ![uid isEqual:CLDRegistry.shared.currentUID]) return;
        if (success) {
            CLDPlayUISound(CLDSoundSend);
            [weakSelf fetchMessages];
        } else {
            NSString *title = status == 429 ? CLDLocalized(@"Please wait before retrying", @"Повторите чуть позже", @"少し待ってから再送してください") :
                CLDLocalized(@"Message not confirmed", @"Отправка не подтверждена", @"送信を確認できませんでした");
            [[CLDDownloadHUD showInKeyWindow] failWithTitle:title subtitle:CLDLocalized(@"Your draft is still available.", @"Черновик сохранён в этом чате.", @"下書きはこのチャットに残っています。")];
        }
    });
}

- (void)outboxTapped {
    NSMutableDictionary *entry = [self pendingForAccount].firstObject;
    if (!entry || [entry[@"sending"] boolValue]) return;
    UIAlertController *actions = [UIAlertController alertControllerWithTitle:CLDLocalized(@"Not confirmed", @"Отправка не подтверждена", @"未確認")
        message:entry[@"text"] preferredStyle:UIAlertControllerStyleActionSheet];
    actions.popoverPresentationController.sourceView = self.outbox;
    actions.popoverPresentationController.sourceRect = self.outbox.bounds;
    [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Retry", @"Повторить", @"再送") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
        [self submit:entry];
    }]];
    if (!self.input.text.length) {
        [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Edit as new", @"Изменить как новое", @"新規として編集") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
            if (![entry[@"owner"] isEqual:CLDRegistry.shared.currentUID] || self.input.text.length) return;
            self.input.text = entry[@"text"];
            [CLDChatOutbox() removeObjectIdenticalTo:entry];
            [self updateOutbox:nil];
            [self.input becomeFirstResponder];
        }]];
    }
    [actions addAction:[UIAlertAction actionWithTitle:CLDLocalized(@"Discard draft", @"Удалить черновик", @"下書きを破棄") style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a) {
        [CLDChatOutbox() removeObjectIdenticalTo:entry];
        [self updateOutbox:nil];
    }]];
    [actions addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:actions animated:YES completion:nil];
}

- (void)sendTapped {
    [self updateOutbox:nil];
    NSString *txt = [_input.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!txt.length) return;
    if (txt.length > 500) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"500 characters maximum", @"Не больше 500 символов", @"500文字以内で入力してください")];
        return;
    }
    NSString *uid = CLDRegistry.shared.currentUID;
    if (!uid.length) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Войдите в аккаунт TikTok")];
        return;
    }
    if (!CLDVerifyToken(uid).length) {
        CLDVerifyPresent(self, ^(__unused BOOL verified) {});
        return;
    }
    if (self.pendingForAccount.count >= 8) {
        [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Check pending messages first", @"Проверьте ожидающие сообщения", @"保留中のメッセージを確認してください")];
        return;
    }
    NSMutableDictionary *entry = [@{@"owner":uid, @"text":txt, @"id":NSUUID.UUID.UUIDString} mutableCopy];
    [CLDChatOutbox() addObject:entry];
    self.input.text = @"";
    [self submit:entry];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return _messages.count; }

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"c"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"];
    CLDTheme *t = CLDTheme.shared;
    NSDictionary *m = _messages[(NSUInteger)ip.row];
    cell.backgroundColor = UIColor.clearColor;
    UIBackgroundConfiguration *bubble = [UIBackgroundConfiguration clearConfiguration];
    bubble.backgroundColor = [t.surface colorWithAlphaComponent:0.94];
    bubble.backgroundInsets = NSDirectionalEdgeInsetsMake(3, 12, 3, 12);
    bubble.cornerRadius = 14;
    bubble.strokeColor = t.hairline;
    bubble.strokeWidth = 0.5;
    cell.backgroundConfiguration = bubble;
    cell.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(13, 26, 13, 26);
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = [NSString stringWithFormat:@"@%@", m[@"handle"] ?: @"user"];
    cell.textLabel.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline] scaledFontForFont:[t bodyFontOfSize:14 weight:UIFontWeightSemibold]];
    cell.textLabel.adjustsFontForContentSizeCategory = YES;
    cell.textLabel.textColor = t.accentBright;
    cell.detailTextLabel.text = [m[@"text"] description] ?: @"";
    cell.detailTextLabel.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody] scaledFontForFont:[t bodyFontOfSize:16 weight:UIFontWeightRegular]];
    cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
    cell.detailTextLabel.textColor = t.textPrimary;
    cell.detailTextLabel.numberOfLines = 0;
    return cell;
}
@end

static NSString *gPartyCode, *gPartyHostToken;
static NSTimer *gPartyTimer;
static NSInteger gPartyRevision;
static BOOL gPartyLoading, gPartyWriting, gPartyOpenPending;
static NSUInteger gPartyEpoch, gPartyFailures;
static NSTimeInterval gPartyRetryAt, gPartyLastPositionAt;
static double gPartyLastPosition = -1;
static NSDictionary *gPartyState;
static UIView *gPartyBanner;
static NSString *const CLDPartyInvitePrefix = @"KyoTok · Watch Party — ";
double CLDPartyPlaybackPosition(NSString *video);
BOOL CLDPartySeek(NSString *video, double position);

static BOOL CLDValidRoom(NSString *room) {
    return [room isKindOfClass:NSString.class] && room.length == 6 &&
        [room rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"].invertedSet].location == NSNotFound;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

static BOOL CLDValidVideo(NSString *video) {
    return [video isKindOfClass:NSString.class] && video.length && video.length <= 30 &&
        [video rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location == NSNotFound;
}

static BOOL CLDValidSnapshot(NSDictionary *state, NSString *code) {
    if (!CLDValidRoom(state[@"code"]) || (code && ![state[@"code"] isEqual:code])) return NO;
    if (![state[@"awemeId"] isEqual:@""] && !CLDValidVideo(state[@"awemeId"])) return NO;
    if (![state[@"queue"] isKindOfClass:NSArray.class] || [state[@"queue"] count] > 20) return NO;
    for (id video in state[@"queue"]) if (!CLDValidVideo(video)) return NO;
    for (NSString *key in @[@"revision", @"queueRevision", @"playbackRevision", @"hostRevision", @"playing",
                             @"positionAt", @"positionMs", @"supportsPosition", @"startedAt", @"updatedAt"])
        if (state[key] && ![state[key] isKindOfClass:NSNumber.class]) return NO;
    return [state[@"revision"] integerValue] > 0;
}

static void CLDPartyChanged(void) {
    [NSNotificationCenter.defaultCenter postNotificationName:@"CLDControlActivityDidChange" object:CLDWatchPartyHelper.class];
}

static void CLDPartyRequest(NSString *path, NSDictionary *body, void (^done)(NSInteger, NSDictionary *)) {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:CLDServerURL(path)]];
    req.timeoutInterval = 8;
    req.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    if (body) {
        req.HTTPMethod = @"POST";
        [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        req.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    }
    CLDAPITransportRequest(req, ^(NSData *data, NSURLResponse *response, __unused NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        id value = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ done(status, [value isKindOfClass:NSDictionary.class] ? value : nil); });
    });
}

static void CLDPartyHideBanner(void) {
    [gPartyBanner removeFromSuperview];
    gPartyBanner = nil;
}

static void CLDPartyLeave(void) {
    [gPartyTimer invalidate];
    gPartyTimer = nil;
    gPartyEpoch++;
    gPartyCode = nil;
    gPartyHostToken = nil;
    gPartyRevision = 0;
    gPartyState = nil;
    gPartyLoading = gPartyWriting = gPartyOpenPending = NO;
    gPartyFailures = 0;
    gPartyRetryAt = gPartyLastPositionAt = 0;
    gPartyLastPosition = -1;
    CLDPartyHideBanner();
    CLDPartyChanged();
}

static UIViewController *CLDPartyTop(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow) continue;
            UIViewController *vc = window.rootViewController;
            while (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) vc = vc.presentedViewController;
            return vc;
        }
    }
    return nil;
}

// The banner occupies only its own hit region. It never presents an alert over a
// clip or steals keyboard focus. The same action remains in the room controls.
static BOOL CLDPartyShowBanner(NSString *title, NSString *symbol, dispatch_block_t action) {
    UIViewController *top = CLDPartyTop();
    UIWindow *window = top.viewIfLoaded.window;
    if (!window || top.isBeingDismissed || [top isKindOfClass:UIAlertController.class]) return NO;
    CLDPartyHideBanner();
    UIView *banner = [UIView new];
    banner.translatesAutoresizingMaskIntoConstraints = NO;
    banner.layer.cornerRadius = 24;
    banner.layer.cornerCurve = kCACornerCurveContinuous;
    banner.clipsToBounds = YES;
    banner.layer.borderWidth = 0.5;
    banner.layer.borderColor = [UIColor colorWithWhite:1 alpha:.29].CGColor;
    [window addSubview:banner];
    gPartyBanner = banner;
    UIVisualEffectView *glass = CLDApplyGlassBackdrop(banner, banner.bounds, 24, [UIColor colorWithWhite:.075 alpha:.89]);
    glass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    banner.backgroundColor = [UIColor colorWithWhite:.072 alpha:glass ? .65 : .98];
    UIButton *open = [UIButton buttonWithType:UIButtonTypeSystem];
    [open setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    [open setTitle:[@"  " stringByAppendingString:title] forState:UIControlStateNormal];
    open.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    open.titleLabel.adjustsFontForContentSizeCategory = YES;
    open.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [open addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        CLDPartyHideBanner();
        action();
    }] forControlEvents:UIControlEventTouchUpInside];
    UIButton *dismiss = [UIButton buttonWithType:UIButtonTypeSystem];
    [dismiss setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
    dismiss.accessibilityLabel = CLDL(@"Закрыть");
    [dismiss addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        CLDPartyHideBanner();
    }] forControlEvents:UIControlEventTouchUpInside];
    for (UIButton *button in @[open,dismiss]) {
        button.translatesAutoresizingMaskIntoConstraints = NO;
        button.tintColor = UIColor.whiteColor;
        [banner addSubview:button];
    }
    UILayoutGuide *g = window.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [banner.topAnchor constraintEqualToAnchor:g.topAnchor constant:8],
        [banner.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [banner.widthAnchor constraintLessThanOrEqualToAnchor:g.widthAnchor constant:-24],
        [open.leadingAnchor constraintEqualToAnchor:banner.leadingAnchor constant:16],
        [open.topAnchor constraintEqualToAnchor:banner.topAnchor],
        [open.bottomAnchor constraintEqualToAnchor:banner.bottomAnchor],
        [open.heightAnchor constraintGreaterThanOrEqualToConstant:48],
        [dismiss.leadingAnchor constraintEqualToAnchor:open.trailingAnchor constant:4],
        [dismiss.trailingAnchor constraintEqualToAnchor:banner.trailingAnchor],
        [dismiss.widthAnchor constraintEqualToConstant:46],
        [dismiss.topAnchor constraintEqualToAnchor:banner.topAnchor],
        [dismiss.bottomAnchor constraintEqualToAnchor:banner.bottomAnchor]
    ]];
    [banner layoutIfNeeded];
    glass.frame = banner.bounds;
    if (UIAccessibilityIsVoiceOverRunning()) UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, title);
    __weak UIView *weakBanner = banner;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gPartyBanner == weakBanner) CLDPartyHideBanner();
    });
    return YES;
}

static double CLDPartyTarget(NSDictionary *state) {
    double seconds = [state[@"positionMs"] doubleValue] / 1000.0;
    if ([state[@"playing"] boolValue] && [state[@"positionAt"] doubleValue] > 0) {
        double elapsed = MAX(0, NSDate.date.timeIntervalSince1970 - [state[@"positionAt"] doubleValue]/1000.0);
        // After a network outage or a suspended host, avoid seeking to the end of the clip.
        seconds += [state[@"supportsPosition"] boolValue] ? MIN(15.0,elapsed) : elapsed;
    }
    return MIN(14400.0, MAX(0.0,seconds));
}

static void CLDPartyCatchUp(NSDictionary *state, NSString *video, NSInteger attempts) {
    if (![gPartyCode isEqualToString:state[@"code"]] || ![gPartyState[@"awemeId"] isEqual:video] ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    if (![state[@"positionMs"] isKindOfClass:NSNumber.class]) return;
    double target = CLDPartyTarget(gPartyState);
    if (CLDPartySeek(video, target)) return;
    if (attempts > 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            CLDPartyCatchUp(state, video, attempts - 1);
        });
    } else {
        NSInteger seconds = (NSInteger)target;
        [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDL(@"Позиция ведущего")
            subtitle:[NSString stringWithFormat:@"%ld:%02ld",(long)(seconds/60),(long)(seconds%60)]];
    }
}

static void CLDPartyOpen(NSDictionary *state) {
    NSString *video = state[@"awemeId"];
    if (![gPartyCode isEqualToString:state[@"code"]] || !CLDValidVideo(video)) return;
    if (CLDPartyPlaybackPosition(video) >= 0) { CLDPartyCatchUp(state, video, 0); return; }
    NSURL *url = [NSURL URLWithString:[@"tiktok://aweme/detail?id=" stringByAppendingString:video]];
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL ok) {
        if (ok) dispatch_async(dispatch_get_main_queue(), ^{ CLDPartyCatchUp(state, video, 6); });
        else [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDLocalized(@"Could not open video", @"Не удалось открыть видео", @"動画を開けませんでした")];
    }];
}

static NSString *CLDPartyQueueLabel(void) {
    NSString *role = gPartyFailures ? CLDLocalized(@"Reconnecting…", @"Переподключение…", @"再接続中…") :
        gPartyHostToken.length ? CLDLocalized(@"Hosting", @"Ведущий", @"ホスト") :
        CLDLocalized(@"Connected", @"Подключено", @"接続中");
    return [NSString stringWithFormat:@"%@ · %@ %lu", role, CLDL(@"В очереди:"), (unsigned long)[gPartyState[@"queue"] count]];
}

static void CLDPartyOffer(NSDictionary *state) {
    NSInteger revision = [(state[@"playbackRevision"] ?: state[@"revision"]) integerValue];
    NSString *video = state[@"awemeId"];
    if (revision <= gPartyRevision || !CLDValidVideo(video)) return;
    if (CLDPartyShowBanner(CLDL(@"Новое видео в Watch Party"), @"play.fill", ^{
        if ([video isEqual:gPartyState[@"awemeId"]]) CLDPartyOpen(gPartyState);
    })) gPartyRevision = revision;
}

static void CLDPartyClosed(void) {
    CLDPartyLeave();
    if (!CLDPartyShowBanner(CLDLocalized(@"Room closed · Start again", @"Комната закрыта · Создать новую", @"ルーム終了 · 再開"), @"person.2", ^{
        [CLDWatchPartyHelper presentFrom:CLDPartyTop() awemeID:@""];
    })) [[CLDDownloadHUD showInKeyWindow] failWithTitle:CLDL(@"Комната закрыта")];
}

static void CLDPartyAccept(NSDictionary *room) {
    BOOL reconnecting = gPartyFailures > 0;
    BOOL transferred = gPartyHostToken.length && gPartyState[@"hostRevision"] &&
        [room[@"hostRevision"] integerValue] > [gPartyState[@"hostRevision"] integerValue];
    if (transferred) {
        gPartyHostToken = nil;
        gPartyRevision = [room[@"revision"] integerValue];
        [[CLDDownloadHUD showInKeyWindow] finishWithTitle:CLDLocalized(@"Host changed", @"Управление передано", @"ホストが交代しました") subtitle:nil];
    }
    gPartyFailures = 0;
    gPartyRetryAt = 0;
    gPartyState = room;
    NSString *video = room[@"awemeId"];
    if (gPartyOpenPending && UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        gPartyOpenPending = NO;
        gPartyRevision = [room[@"revision"] integerValue];
        CLDPartyHideBanner();
        CLDPartyOpen(room);
    } else if (!gPartyHostToken.length && video.length) {
        if (reconnecting && CLDPartyPlaybackPosition(video) >= 0) CLDPartyCatchUp(room, video, 0);
        else CLDPartyOffer(room);
    }
    CLDPartyChanged();
}

static void CLDPartyPoll(void) {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if (gPartyLoading || gPartyWriting || !gPartyCode.length || now < gPartyRetryAt ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    NSString *code = gPartyCode;
    NSString *video = gPartyState[@"awemeId"];
    NSUInteger epoch = gPartyEpoch;
    gPartyLoading = YES;
    NSDictionary *body = nil;
    if (gPartyHostToken.length && [gPartyState[@"supportsPosition"] boolValue] && gPartyState[@"playbackRevision"] &&
        CLDValidVideo(video) && now - gPartyLastPositionAt >= 9.5 && !gPartyFailures) {
        double position = CLDPartyPlaybackPosition(video);
        if (isfinite(position) && position >= 0 && position <= 14400) {
            BOOL playing = gPartyLastPosition < 0 || fabs(gPartyLastPosition - position) > .12;
            gPartyLastPositionAt = now;
            gPartyLastPosition = position;
            body = @{@"action":@"position", @"code":code, @"hostToken":gPartyHostToken, @"awemeId":video,
                @"playbackRevision":gPartyState[@"playbackRevision"], @"playing":@(playing),
                @"positionMs":@((NSInteger)(position * 1000))};
        }
    }
    CLDPartyRequest(body ? @"/party/sync" : [@"/party/" stringByAppendingString:code], body, ^(NSInteger status, NSDictionary *room) {
        if (epoch != gPartyEpoch || ![gPartyCode isEqualToString:code]) return;
        gPartyLoading = NO;
        if (status == 404) { CLDPartyClosed(); return; }
        if (status == 403 && body) { gPartyHostToken = nil; CLDPartyPoll(); return; }
        if ((status == 200 || status == 409) && CLDValidSnapshot(room,code)) {
            if (room[@"startedAt"] && gPartyState[@"startedAt"] && ![room[@"startedAt"] isEqual:gPartyState[@"startedAt"]]) {
                CLDPartyClosed();
                return;
            }
            CLDPartyAccept(room);
            return;
        }
        gPartyFailures = MIN(4UL, gPartyFailures+1);
        gPartyOpenPending = NO;
        gPartyRetryAt = NSProcessInfo.processInfo.systemUptime + MIN(45.0,5.0 * (1 << (gPartyFailures-1))) + arc4random_uniform(800)/1000.0;
        CLDPartyChanged();
    });
}

static void CLDPartyStart(NSDictionary *state) {
    CLDPartyLeave();
    gPartyCode = state[@"code"];
    gPartyHostToken = [state[@"hostToken"] isKindOfClass:NSString.class] ? state[@"hostToken"] : nil;
    gPartyTimer = [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(__unused NSTimer *timer) { CLDPartyPoll(); }];
    gPartyTimer.tolerance = 0.6;
    CLDPartyAccept(state);
}
static void CLDJoinParty(NSString *code) {
    CLDDownloadHUD *(^hud)(void) = ^{ return [CLDDownloadHUD showInKeyWindow]; };
    if (gPartyWriting || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    if ([code hasPrefix:CLDPartyInvitePrefix.uppercaseString])
        code = [code substringFromIndex:CLDPartyInvitePrefix.length];
    if ([gPartyCode isEqualToString:code]) {
        [hud() finishWithTitle:CLDL(@"Вы в комнате") subtitle:code];
        return;
    }
    NSArray *parts = [code componentsSeparatedByString:@"-"];
    NSString *room = parts.firstObject;
    BOOL claim = parts.count == 2 && [parts[1] length] == 16;
    NSCharacterSet *invalid = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"].invertedSet;
    if (room.length != 6 || [room rangeOfCharacterFromSet:invalid].location != NSNotFound || (parts.count != 1 && !claim)) {
        [hud() failWithTitle:CLDL(@"Комната не найдена")]; return;
    }
    gPartyWriting = YES;
    gPartyLoading = NO;
    NSUInteger epoch = ++gPartyEpoch;
    CLDPartyRequest(claim ? @"/party/claim" : [@"/party/" stringByAppendingString:room],
        claim ? @{@"code":room, @"handoff":parts[1]} : nil, ^(NSInteger status, NSDictionary *state) {
        if (epoch != gPartyEpoch) return;
        gPartyWriting = NO;
        if (status != 200 || !CLDValidSnapshot(state,room) || (claim && ![state[@"hostToken"] isKindOfClass:NSString.class])) {
            [hud() failWithTitle:status == 404 ? CLDL(@"Комната не найдена") :
                status == 403 ? CLDLocalized(@"Handoff code invalid or expired", @"Код передачи недействителен или истёк", @"引き継ぎコードが無効または期限切れです") :
                CLDLocalized(@"Unable to join. Try again.", @"Не удалось подключиться. Повторите попытку.", @"接続できません。もう一度お試しください。")];
            return;
        }
        CLDPartyStart(state);
        [hud() finishWithTitle:CLDL(@"Вы в комнате") subtitle:room];
    });
}

@implementation CLDWatchPartyHelper
+ (NSDictionary *)activity {
    if (!gPartyCode.length) return nil;
    return @{@"title":CLDLocalized(@"Watch Party", @"Совместный просмотр", @"同時視聴"),
        @"subtitle":CLDPartyQueueLabel(), @"progress":@(-1), @"canCancel":@NO};
}

+ (void)presentInviteFrom:(UIViewController *)host code:(NSString *)code {
    if (!host.viewIfLoaded.window || host.presentedViewController || !CLDValidRoom(code)) return;
    CLDShowPartySheet(host, code, ^(NSInteger index) {
        if (index == 0) CLDJoinParty(code);
    });
}
+ (void)presentFrom:(UIViewController *)host awemeID:(NSString *)awemeID {
    if (!host) return;
    BOOL playing = gPartyCode.length > 0;
    BOOL leading = gPartyHostToken.length > 0;
    NSString *menuRoom = gPartyCode;
    NSMutableArray<NSDictionary *> *items = [NSMutableArray array];
    if (playing && [gPartyState[@"awemeId"] length]) {
        [items addObject:@{@"id":@"return", @"label":CLDLocalized(@"Return to video", @"Вернуться к видео", @"動画に戻る"), @"icon":@"play.circle"}];
    }
    if (leading && awemeID.length) {
        [items addObject:@{@"id":@"show", @"label":CLDL(@"Показать это видео комнате"), @"icon":@"play.rectangle"}];
        [items addObject:@{@"id":@"enqueue", @"label":CLDL(@"Добавить в очередь"), @"icon":@"text.badge.plus"}];
    }
    if (leading) {
        [items addObject:@{@"id":@"next", @"label":CLDL(@"Дальше по очереди"), @"icon":@"forward.end"}];
        [items addObject:@{@"id":@"handoff", @"label":CLDL(@"Скопировать код передачи"), @"icon":@"arrow.left.arrow.right"}];
    }
    if (playing && !leading) {
        [items addObject:@{@"id":@"catchup", @"label":CLDL(@"Догнать ведущего"), @"icon":@"timer"}];
        [items addObject:@{@"id":@"join", @"label":CLDL(@"Принять управление"), @"icon":@"arrow.left.arrow.right"}];
    }
    if (playing) {
        [items addObject:@{@"id":@"queue", @"label":CLDL(@"Очередь видео"), @"icon":@"list.number"}];
        [items addObject:@{@"id":@"invite", @"label":CLDLocalized(@"Share invitation", @"Поделиться приглашением", @"招待を共有"), @"icon":@"square.and.arrow.up"}];
        [items addObject:@{@"id":@"copyInvite", @"label":CLDLocalized(@"Copy invitation for chat", @"Скопировать приглашение для чата", @"チャット用の招待をコピー"), @"icon":@"bubble.left.and.bubble.right"}];
        [items addObject:@{@"id":@"copy", @"label":CLDL(@"Копировать код комнаты"), @"icon":@"doc.on.doc"}];
        [items addObject:@{@"id":@"leave", @"label":CLDL(@"Выйти из комнаты"), @"icon":@"rectangle.portrait.and.arrow.right"}];
    } else {
        [items addObject:@{@"id":@"create", @"label":CLDL(@"Создать комнату"), @"icon":@"plus.circle.fill"}];
        [items addObject:@{@"id":@"join", @"label":CLDL(@"Присоединиться по коду"), @"icon":@"person.2.fill"}];
    }
    void (^choose)(NSInteger) = ^(NSInteger idx) {
        if (idx < 0 || idx >= (NSInteger)items.count || menuRoom != gPartyCode) return;
        NSString *action = items[idx][@"id"];
        CLDDownloadHUD *(^hud)(void) = ^{ return [CLDDownloadHUD showInKeyWindow]; };
        if ([action isEqualToString:@"invite"] || [action isEqualToString:@"copyInvite"]) {
            if (!CLDValidRoom(gPartyCode)) return;
            NSString *text = [CLDPartyInvitePrefix stringByAppendingString:gPartyCode];
            if ([action isEqualToString:@"copyInvite"]) {
                UIPasteboard.generalPasteboard.string = text;
                [hud() finishWithTitle:CLDL(@"Скопировано") subtitle:nil];
                return;
            }
            UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[text] applicationActivities:nil];
            share.popoverPresentationController.sourceView = host.view;
            share.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(host.view.bounds), CGRectGetMidY(host.view.bounds), 1, 1);
            if (!host.presentedViewController && host.viewIfLoaded.window) [host presentViewController:share animated:YES completion:nil];
            return;
        }
        if ([action isEqualToString:@"leave"]) { CLDPartyLeave(); return; }
        if ([action isEqualToString:@"copy"]) { UIPasteboard.generalPasteboard.string = gPartyCode; [hud() finishWithTitle:CLDL(@"Скопировано") subtitle:nil]; return; }
        if ([action isEqualToString:@"catchup"] || [action isEqualToString:@"return"]) {
            if ([action isEqualToString:@"return"]) { CLDPartyOpen(gPartyState); return; }
            gPartyRetryAt = 0;
            gPartyOpenPending = YES;
            CLDPartyPoll();
            return;
        }
        if ([action isEqualToString:@"queue"]) {
            NSArray *queued = [gPartyState[@"queue"] isKindOfClass:NSArray.class] ? gPartyState[@"queue"] : @[];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.32 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIAlertController *list = [UIAlertController alertControllerWithTitle:CLDL(@"Очередь видео")
                    message:queued.count ? [queued componentsJoinedByString:@"\n"] : CLDL(@"Очередь пуста") preferredStyle:UIAlertControllerStyleAlert];
                [list addAction:[UIAlertAction actionWithTitle:CLDL(@"Закрыть") style:UIAlertActionStyleCancel handler:nil]];
                [host presentViewController:list animated:YES completion:nil];
            });
            return;
        }
        if ([action isEqualToString:@"join"]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.32 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                UIAlertController *alert = [UIAlertController alertControllerWithTitle:CLDL(@"Код комнаты")
                    message:CLDL(@"Введите код комнаты или код передачи от ведущего") preferredStyle:UIAlertControllerStyleAlert];
                [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"ABCDEF"; tf.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters; }];
                [alert addAction:[UIAlertAction actionWithTitle:CLDL(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
                __weak UIAlertController *weakAlert = alert;
                [alert addAction:[UIAlertAction actionWithTitle:CLDL(@"Войти") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                    NSString *code = [weakAlert.textFields.firstObject.text.uppercaseString stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                    CLDJoinParty(code);
                }]];
                [host presentViewController:alert animated:YES completion:nil];
            });
            return;
        }
        BOOL creating = [action isEqualToString:@"create"];
        if (gPartyWriting || (!creating && !gPartyHostToken.length) ||
            UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
        NSMutableDictionary *body = [@{@"action":action, @"awemeId":awemeID ?: @""} mutableCopy];
        if (!creating) {
            body[@"code"] = gPartyCode;
            body[@"hostToken"] = gPartyHostToken;
            if (![action isEqual:@"handoff"]) {
                if (gPartyState[@"queueRevision"]) body[@"queueRevision"] = gPartyState[@"queueRevision"];
                if (gPartyState[@"playbackRevision"]) body[@"playbackRevision"] = gPartyState[@"playbackRevision"];
            }
        }
        double position = awemeID.length ? CLDPartyPlaybackPosition(awemeID) : -1;
        if (isfinite(position) && position >= 0 && position <= 14400) { body[@"positionMs"] = @((NSInteger)(position * 1000)); body[@"playing"] = @YES; }
        gPartyWriting = YES;
        gPartyLoading = NO;
        NSUInteger epoch = ++gPartyEpoch;
        CLDPartyRequest(creating ? @"/party/create" : @"/party/sync", body, ^(NSInteger status, NSDictionary *state) {
            if (epoch != gPartyEpoch) return;
            gPartyWriting = NO;
            if (status != 200 || !CLDValidSnapshot(state,creating ? nil : gPartyCode) ||
                (creating && ![state[@"hostToken"] isKindOfClass:NSString.class])) {
                if (status == 404) { CLDPartyClosed(); return; }
                if (status == 409 && CLDValidSnapshot(state,gPartyCode)) {
                    CLDPartyAccept(state);
                    [hud() failWithTitle:CLDLocalized(@"Room changed. Check the queue.", @"Комната изменилась. Проверьте очередь.", @"ルームが変更されました。待ち行列を確認してください。")];
                    return;
                }
                NSString *error = [state[@"error"] isEqual:@"queue_full"] ? CLDLocalized(@"Queue full", @"Очередь заполнена", @"待ち行列がいっぱいです") :
                    [state[@"error"] isEqual:@"queue_empty"] ? CLDL(@"Очередь пуста") : CLDL(@"Не удалось обновить комнату");
                [hud() failWithTitle:error];
                if (status == 403) {
                    gPartyHostToken = nil;
                    CLDPartyChanged();
                    CLDPartyPoll();
                }
                return;
            }
            if (creating) {
                CLDPartyStart(state);
                UIPasteboard.generalPasteboard.string = gPartyCode;
            } else {
                if (![state[@"awemeId"] isEqual:gPartyState[@"awemeId"]]) gPartyLastPosition = -1;
                CLDPartyAccept(state);
            }
            if ([action isEqualToString:@"handoff"]) {
                if (![state[@"handoff"] isKindOfClass:NSString.class] || [state[@"handoff"] length] != 16) {
                    [hud() failWithTitle:CLDL(@"Не удалось обновить комнату")]; return;
                }
                UIPasteboard.generalPasteboard.string = [NSString stringWithFormat:@"%@-%@", gPartyCode, state[@"handoff"]];
                [hud() finishWithTitle:CLDL(@"Код передачи скопирован") subtitle:nil];
            } else {
                [hud() finishWithTitle:creating ? CLDL(@"Код комнаты скопирован") : CLDL(@"Видео обновлено") subtitle:CLDPartyQueueLabel()];
                if ([action isEqualToString:@"next"]) CLDPartyOpen(state);
            }
        });
    };
    if (!playing && CLDHubAccentEnabled()) {
        CLDShowPartySheet(host, nil, choose);
        return;
    }
    [CLDSheet showActionsFrom:host title:@"Watch Party" subtitle:playing ? CLDPartyQueueLabel() : CLDL(@"открыть видео друга по коду")
                  actions:[items valueForKey:@"label"] symbols:[items valueForKey:@"icon"] destructive:-1 onPick:choose];
}
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
