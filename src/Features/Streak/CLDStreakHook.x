// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

#import <UIKit/UIKit.h>
#import "CLDStreak.h"

%hook AWEIMStreaksNoticeView
- (id)initWithCurrentUser:(id)currentUser peerUser:(id)peerUser streakViewInfo:(id)info {
    id r = %orig;
    @try {
        [CLDStreak.shared noticeSeenForPeer:peerUser info:info source:@"notice"];
    } @catch (__unused NSException *e) {}
    return r;
}
%end

%hook AWEIMInboxDataManager
- (void)setHasFetchedChatList:(BOOL)fetched {
    %orig;
    if (fetched) {
        @try {
            [CLDStreak.shared handleInboxDidFetchChatList];
        } @catch (__unused NSException *e) {}
    }
}
%end

%hook AWEIMEmoticonModel
- (void)setIdentifier:(id)identifier {
    %orig;
    @try {
        [CLDStreak.shared captureStickerCandidateFromObject:self];
    } @catch (__unused NSException *e) {}
}
%end

static void CLDOwnSticker(id model) {
    if (!model) return;
    dispatch_async(dispatch_get_main_queue(), ^{ @try { [CLDStreak.shared captureOwnStickerFromObject:model]; } @catch (__unused NSException *e) {} });
}
%hook AWEIMShareMessageCreater
+ (id)createSendStickerMessageModel:(id)model scene:(id)scene awemeModel:(id)aweme attachmentType:(int)type referenceVideoAuthorId:(id)author {
    CLDOwnSticker(model); return %orig;
}
+ (id)createSendStickerMessageModel:(id)model scene:(id)scene referenceVideo:(id)video attachmentType:(int)type {
    CLDOwnSticker(model); return %orig;
}
+ (id)sendMessageTemplateWithStickerModel:(id)model { CLDOwnSticker(model); return %orig; }
+ (id)sendMessageTemplateWithStickerModel:(id)model sourceSetID:(long long)set { CLDOwnSticker(model); return %orig; }
+ (id)sendMessageTemplateWithStickerItem:(id)item { CLDOwnSticker(item); return %orig; }
+ (id)sendMessageTemplateWithStickerItem:(id)item awemeModel:(id)aweme attachmentType:(int)type { CLDOwnSticker(item); return %orig; }
+ (id)sendMessageTemplateWithStickerItem:(id)item awemeModel:(id)aweme attachmentType:(int)type referenceVideoAuthorId:(id)author {
    CLDOwnSticker(item); return %orig;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
%end

extern __weak id gCLDFavPresenter;
%hook AWEIMEmoticonFavoriteListPresenter
- (void)setFavoriteStickerItems:(NSMutableArray *)items {
    %orig;
    gCLDFavPresenter = self;
    @try { [CLDStreak.shared captureFavoriteItems:[items copy]]; } @catch (__unused NSException *e) {}
}
- (void)p_endRefreshingWithStickerItems:(id)items error:(id)error {
    %orig;
    gCLDFavPresenter = self;
    @try {
        id all = [(id)self valueForKey:@"favoriteStickerItems"];
        [CLDStreak.shared captureFavoriteItems:[all isKindOfClass:NSArray.class] ? [all copy] : items];
    } @catch (__unused NSException *e) {}
}
%end

void CLDKeychainTraceRearm(void);
%hook AWEUserService
- (void)updateCurrentUser:(id)user {
    %orig;
    CLDKeychainTraceRearm();
    @try {
        [CLDStreak.shared handleAccountSwitchIfNeeded];
    } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMInAppPushStreakRemindObserver
- (void)inAppPushViewWillShow:(id)task view:(id)view {
    %orig;
    @try {
        [CLDStreak.shared probe:[NSString stringWithFormat:@"remind push: %@ / %@",
                                 NSStringFromClass([task class]), NSStringFromClass([view class])]];
    } @catch (__unused NSException *e) {}
}
%end

%hook AWEIMChatModel
- (void)setSessionId:(id)sessionId {
    %orig;
    @try { if ([sessionId isKindOfClass:NSString.class]) [CLDStreak.shared noteConversationID:sessionId model:self]; } @catch (__unused NSException *e) {}
}
%end

BOOL CLDModDisabled(void);
%ctor {
    if (CLDModDisabled()) return;
    %init;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
