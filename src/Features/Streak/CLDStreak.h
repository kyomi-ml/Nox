// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CLDStreakDialogStatus) {
    CLDStreakDialogStatusNeedsMyMessage = 0,
    CLDStreakDialogStatusSentToday,
    CLDStreakDialogStatusConfirmedExtended,
    CLDStreakDialogStatusAlreadyWroteToday,
    CLDStreakDialogStatusWaitingForReply,
    CLDStreakDialogStatusActiveToday,
    CLDStreakDialogStatusExcluded,
    CLDStreakDialogStatusNotSelected,
    CLDStreakDialogStatusExpired,
    CLDStreakDialogStatusInFlight,
    CLDStreakDialogStatusUncertainTimeout,
    CLDStreakDialogStatusUnknownState,
    CLDStreakDialogStatusError
};

typedef NS_ENUM(NSInteger, CLDStreakRecipientMode) {
    CLDStreakRecipientModeAllExceptExcluded = 0,
    CLDStreakRecipientModeSelectedOnly = 1
};

typedef NS_ENUM(NSInteger, CLDStreakContentType) {
    CLDStreakContentTypeSticker = 0,
    CLDStreakContentTypeText = 1
};

typedef NS_ENUM(NSInteger, CLDStreakExecutionMode) {
    CLDStreakExecutionModeInAppAndCatchUp = 0,
    CLDStreakExecutionModeIOSBGAppRefresh = 1,
    CLDStreakExecutionModeServerCoordinator = 2
};

typedef NS_ENUM(NSInteger, CLDStreakServerSyncState) {
    CLDStreakServerSyncStateDisabled = 0,
    CLDStreakServerSyncStateSynced = 1,
    CLDStreakServerSyncStatePendingOffline = 2,
    CLDStreakServerSyncStateAuthExpired = 3,
    CLDStreakServerSyncStateError = 4
};

@interface CLDStreakContactEntry : NSObject
@property (nonatomic, copy) NSString *uid;
@property (nonatomic, copy, nullable) NSString *secUID;
@property (nonatomic, copy) NSString *conversationID;
@property (nonatomic, copy) NSString *nickname;
@property (nonatomic, copy, nullable) NSString *username;
@property (nonatomic, copy, nullable) NSString *avatarURL;
@property (nonatomic, assign) NSInteger days;
@property (nonatomic, assign) BOOL isActiveToday;
@property (nonatomic, assign) BOOL isGrey;
@property (nonatomic, assign) NSTimeInterval activeStartTime;
@property (nonatomic, assign) NSTimeInterval endAtTime;
@property (nonatomic, assign) NSTimeInterval remindAtTime;
@property (nonatomic, assign) NSTimeInterval selfTimestamp;
@property (nonatomic, assign) NSTimeInterval peerTimestamp;
@property (nonatomic, assign) NSTimeInterval lastRefreshTime;
@property (nonatomic, copy) NSString *streakWindowKey;
@property (nonatomic, assign) BOOL selfWroteInCurrentWindow;
@property (nonatomic, assign) BOOL peerWroteInCurrentWindow;
@property (nonatomic, assign) BOOL isExcluded;
@property (nonatomic, assign) BOOL isExplicitlySelected;
@property (nonatomic, assign) CLDStreakDialogStatus status;
@property (nonatomic, copy) NSString *statusTitle;
@property (nonatomic, copy) NSString *statusDetail;
@end

@interface CLDStreakStickerCandidate : NSObject
@property (nonatomic, copy) NSString *stickerID;
@property (nonatomic, copy, nullable) NSString *packageID;
@property (nonatomic, copy, nullable) NSString *resourceID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy, nullable) NSString *animateURL;
@property (nonatomic, copy, nullable) NSString *staticURL;
@property (nonatomic, assign) NSInteger stickerType;
@property (nonatomic, assign) CGFloat width;
@property (nonatomic, assign) CGFloat height;
@property (nonatomic, assign) BOOL isFireDefault;
@property (nonatomic, strong, nullable) id rawEmoticonModel;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
@property (nonatomic, assign) BOOL isOwn;
@end

@interface CLDStreak : NSObject

+ (instancetype)shared;

@property (nonatomic, assign, getter=isEnabled) BOOL enabled;
@property (nonatomic, assign) NSInteger scheduledHour;
@property (nonatomic, assign) NSInteger scheduledMinute;
@property (nonatomic, assign) CLDStreakRecipientMode recipientMode;
@property (nonatomic, assign) CLDStreakContentType contentType;
@property (nonatomic, copy) NSString *customText;
@property (nonatomic, copy, nullable) NSString *selectedStickerID;
@property (nonatomic, assign) BOOL dryRunTestMode;
@property (nonatomic, copy, nullable) NSString *testTargetUID;
@property (nonatomic, assign, readonly) BOOL isNetworkReachable;
@property (nonatomic, assign, readonly) CLDStreakExecutionMode activeExecutionMode;
@property (nonatomic, assign, readonly) CLDStreakServerSyncState serverSyncState;
@property (nonatomic, copy, readonly) NSString *serverTechnicalStatusExplanation;

- (NSString *)currentAccountUID;
- (NSDate * _Nullable)nextScheduledFireDate;
- (NSString *)formattedNextScheduledRun;
- (NSString *)formattedTimeZoneInfo;
- (void)setScheduledHour:(NSInteger)hour minute:(NSInteger)minute;

- (void)reloadAllStreaksWithPagination:(BOOL)paginate completion:(void (^ _Nullable)(NSArray<CLDStreakContactEntry *> *entries, BOOL success))completion;
- (NSArray<CLDStreakContactEntry *> *)currentEntries;

- (BOOL)isExcludedUID:(NSString *)uid;
- (void)setExcluded:(BOOL)excluded forUID:(NSString *)uid;
- (BOOL)isExplicitlySelectedUID:(NSString *)uid;
- (void)setExplicitlySelected:(BOOL)selected forUID:(NSString *)uid;
- (BOOL)shouldSendToUID:(NSString *)uid;

- (NSArray<CLDStreakStickerCandidate *> *)availableStickers;
- (CLDStreakStickerCandidate * _Nullable)resolvedActiveStickerCandidate;
- (BOOL)isSelectedStickerAvailable;
- (void)captureStickerCandidateFromObject:(id _Nullable)obj;
- (void)captureOwnStickerFromObject:(id _Nullable)obj;
- (NSArray<CLDStreakStickerCandidate *> *)ownStickers;
- (void)captureFavoriteItems:(NSArray * _Nullable)items;
- (void)loadFavoritesWithCompletion:(void (^ _Nullable)(void))done;

- (void)startAutoRenew;
- (void)runAutoRenewNow;
- (void)runScheduledPassIsManual:(BOOL)manual dryRun:(BOOL)dryRun completion:(void (^ _Nullable)(NSDictionary *summary))completion;
- (void)settingsChanged;
- (void)handleInboxDidFetchChatList;
- (void)handleAccountSwitchIfNeeded;
- (void)noteConversationID:(NSString *)cid model:(id _Nullable)model;
- (void)noticeSeenForPeer:(id _Nullable)peer info:(id _Nullable)info source:(NSString *)source;
- (void)probe:(NSString *)note;

- (void)configureServerEndpoint:(NSString * _Nullable)urlString authToken:(NSString * _Nullable)token;
- (void)syncSettingsWithServerIfPossible;
- (NSArray<NSDictionary<NSString *, NSString *> *> *)runSelfTestVerificationScenarios;

- (UIViewController *)settingsViewController;
- (void)presentSettingsFromViewController:(UIViewController *)presenter;
+ (void)presentSettings;

- (NSArray<NSString *> *)knownUIDs;
- (NSString *)nameForUID:(NSString *)uid;
- (BOOL)isConsented:(NSString *)uid;
- (void)setConsented:(BOOL)on forUID:(NSString *)uid;
@property (nonatomic) BOOL anyTime;
- (NSUInteger)consentCount;
- (NSArray<NSString *> *)liveUIDs;
- (BOOL)senderAPIPresent;
- (NSArray<NSString *> *)journalLines;
- (void)clearJournal;
- (NSString *)diagnosticReport;
- (void)sendTestMessageFrom:(UIViewController *)presenter;

@end

@interface CLDStreakSettingsViewController : UIViewController
@end

extern bool OBJC_autoStreakEnabled;
void runAutoStreakProcess(void);

NS_ASSUME_NONNULL_END
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
