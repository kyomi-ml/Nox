// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>

extern NSString * const CLDRegistryNamesChangedNotification;
extern NSString * const CLDRegistrySharedChangedNotification;
FOUNDATION_EXPORT NSString *CLDCurrentTikTokUID(void);

@interface CLDBadgeDef : NSObject
@property (nonatomic, copy) NSString *bid;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *desc;
@property (nonatomic, copy) NSString *symbol;
@property (nonatomic, copy) NSString *group;
@property (nonatomic) uint32_t c1, c2;
@property (nonatomic) BOOL custom;
@property (nonatomic, copy) NSString *grantedBy;
@property (nonatomic, strong) NSDate *grantedAt;
@property (nonatomic, copy) NSString *imageURL;
@end

@interface CLDUserStyle : NSObject
@property (nonatomic, copy) NSArray<CLDBadgeDef *> *badges;
@property (nonatomic, copy) NSArray<NSString *> *badgeIDs;
@property (nonatomic) BOOL hasNickColor;
@property (nonatomic) uint32_t nickHex;
@property (nonatomic) uint32_t nickHex2;
@property (nonatomic) BOOL nickGradient;
@property (nonatomic, copy) NSString *nickPaletteID;
@property (nonatomic, copy) NSString *noxEffect;
@property (nonatomic, copy) NSString *noxDisplayName;
@property (nonatomic) BOOL noxVerified;
@property (nonatomic, copy) NSString *uid;
@end

extern NSString * const CLDBadgesFeedURL;

@interface CLDRegistry : NSObject
+ (instancetype)shared;

- (CLDBadgeDef *)badgeForID:(NSString *)bid;
- (NSArray<NSString *> *)catalogIDs;
- (BOOL)isPrivileged:(NSString *)bid;
- (CLDUserStyle *)styleForUser:(id)userModel;
- (CLDUserStyle *)styleForUID:(NSString *)uid;

- (NSString *)usernameFromUser:(id)user;
- (NSString *)uidFromUser:(id)user;
- (id)currentUserModel;
- (NSString *)currentUsername;
- (NSString *)currentUID;
- (BOOL)isOwnerCurrent;
- (BOOL)isDeveloperCurrent;
- (BOOL)canGrant:(NSString *)bid;
- (BOOL)canCreateCustom;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
- (NSArray<CLDBadgeDef *> *)badgeDefsForUID:(NSString *)uid;
- (NSArray<NSString *> *)badgesForUID:(NSString *)uid;
- (NSDictionary *)noxCosmeticsForUID:(NSString *)uid;
- (NSArray<NSString *> *)frameIDsForUID:(NSString *)uid;
- (NSString *)frameIDForUID:(NSString *)uid;
- (NSDictionary *)frameInfoForUID:(NSString *)uid;
- (BOOL)anyFrames;
- (BOOL)setFrame:(NSString *)frameID forUID:(NSString *)uid name:(NSString *)name;
- (NSString *)nameForUID:(NSString *)uid;
- (NSString *)nickForUID:(NSString *)uid;
- (NSString *)uidForUsername:(NSString *)handle;
- (BOOL)setCustomBadge:(NSString *)cid title:(NSString *)title desc:(NSString *)desc forUID:(NSString *)uid;
- (BOOL)setBadge:(NSString *)bid granted:(BOOL)on forUID:(NSString *)uid name:(NSString *)name nick:(NSString *)nick note:(NSString *)note;
- (NSDate *)lastGrantForUID:(NSString *)uid;
- (NSString *)granterSummaryForUID:(NSString *)uid;

- (NSArray<NSString *> *)allUIDs;
- (BOOL)setBadge:(NSString *)bid granted:(BOOL)on forUID:(NSString *)uid name:(NSString *)name nick:(NSString *)nick;
- (NSString *)createCustomBadgeTitled:(NSString *)title desc:(NSString *)desc forUID:(NSString *)uid
                                 name:(NSString *)name nick:(NSString *)nick;
- (void)removeUID:(NSString *)uid;
- (NSString *)exportJSON;
- (void)refreshShared;
- (void)noteViewedUser:(id)user;
@property (nonatomic, readonly) NSDictionary *lastViewed;

- (NSString *)uidForDisplayName:(NSString *)text;
- (void)learnUser:(id)user;
- (void)indexHandlesFrom:(NSDictionary *)map;
- (BOOL)mayBeStyledUID:(NSString *)uid;

- (BOOL)hasPublishToken;
- (void)setPublishToken:(NSString *)token;
- (NSString *)publishStatus;
- (void)publishNow;
- (void)setImage:(UIImage *)image forCustomBadge:(NSString *)cid uid:(NSString *)uid done:(void (^)(BOOL ok, NSString *msg))done;
- (NSArray<CLDBadgeDef *> *)customDefsForUID:(NSString *)uid;
- (NSString *)serverURL;
- (void)setServerURL:(NSString *)url;

- (BOOL)isBadgeHidden:(NSString *)bid;
- (NSString *)pickedGradient;
- (BOOL)nickGradientOn;
- (void)setNicknamePalette:(NSString *)bid enabled:(BOOL)enabled;
- (NSDictionary *)nicknamePresentationForUID:(NSString *)uid;
- (void)confirmNicknamePresentation:(NSDictionary *)sent forUID:(NSString *)uid;
- (NSArray<CLDBadgeDef *> *)nicknamePalettesForUID:(NSString *)uid;

+ (NSString *)normalizeUsername:(NSString *)raw;
+ (NSString *)normalizeUID:(NSString *)raw;
@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
