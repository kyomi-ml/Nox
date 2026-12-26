// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <stdatomic.h>
#import "CLDSafeKV.h"
#import "CLDSettings.h"
#import "CLDTheme.h"
#import "CLDLoc.h"
#import "CLDSheet.h"
#import "CLDPanel.h"
#import "CLDLogger.h"
#import "CLDRegistry.h"
#import "CLDDownloadHUD.h"

BOOL CLDModDisabled(void);
void CLDBadgeImage(NSString *url, void (^cb)(UIImage *img));

static NSString *const kLegacyFolders = @"chat.folders";
static NSString *const kOwnedFolders = @"KyoTokLocalInboxFoldersV1";
static NSString *gOpenFolder;
static NSMutableDictionary<NSString *, NSDictionary *> *gChats;
static NSMutableArray<NSString *> *gChatOrder;
static NSMutableDictionary<NSString *, NSString *> *gChatAliases;
static NSMutableSet<NSString *> *gOwnedDirectKeys;
static BOOL gInboxBadgeQueued;
static __weak id gDMSection;
static __weak UIView *gBar, *gLastFolderBar;
static __weak UIViewController *gFolderManager;

@interface CLDInboxAccount : NSObject
@property (nonatomic, copy) NSString *uid;
@property (nonatomic) BOOL unreadOnly;
@end
@implementation CLDInboxAccount
@end

@interface CLDFolderMenuContext : NSObject
@property (nonatomic, strong) CLDInboxAccount *account;
@property (nonatomic, weak) id section;
@property (nonatomic, copy) NSString *key;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *handle;
@property (nonatomic) CFTimeInterval createdAt;
@end
@implementation CLDFolderMenuContext
@end

static CLDInboxAccount *gAccount, *gConstructingPicker;
static CLDFolderMenuContext *gFolderMenu;
static NSHashTable<CLDPanel *> *gFolderPanels;
static NSHashTable<CLDSheet *> *gFolderPickers;
static NSHashTable<UIView *> *gOwnedBars, *gCollapsedRows;
static const void *kPickerAccount = &kPickerAccount;
static const void *kSectionUID = &kSectionUID;
static const void *kChatUID = &kChatUID;
static const void *kBarAccount = &kBarAccount;
static const void *kHiddenRow = &kHiddenRow;
static atomic_uint gPendingIdentityUpdates, gIdentitySequence;
static unsigned gLastIdentityUpdate;
static BOOL gInboxSuspended, gHasExpectedUID, gChangingScope;
static NSString *gExpectedUID, *gLastActiveUID;
static BOOL gRequiresOwnershipProof;

static void CLDRemoveFolderBar(UIView *bar);
static BOOL CLDFolderMenuCurrent(CLDFolderMenuContext *context);
void CLDChatFolderManage(UIViewController *host);

static BOOL CLDControlInbox(void) {
    return CLDTheme.shared.hub && [CLDSettings.shared boolForKey:@"feature.accentSurfaces"] &&
           [CLDSettings.shared boolForKey:@"feature.accentTint"];
}

static NSDictionary *CLDFolderDictionary(id value) {
    return [value isKindOfClass:NSDictionary.class] ? value : @{};
}

static NSString *CLDInboxUID(id value) {
    if ([value isKindOfClass:NSNumber.class]) value = [value stringValue];
    if (![value isKindOfClass:NSString.class] || [value length] < 5 || [value length] > 30) return nil;
    NSString *uid = value;
    BOOL nonzero = NO;
    for (NSUInteger i = 0; i < uid.length; i++) {
        unichar c = [uid characterAtIndex:i];
        if (c < '0' || c > '9') return nil;
        nonzero |= c != '0';
    }
    return nonzero ? uid : nil;
}

static NSString *CLDInboxUserUID(id user) {
    for (NSString *key in @[@"userID", @"uid", @"userId"]) {
        NSString *uid = CLDInboxUID(CLDSafeKV(user, key));
        if (uid) return uid;
    }
    return nil;
}

static NSString *CLDConfirmedInboxUID(void) {
    if (!NSThread.isMainThread || gInboxSuspended || atomic_load(&gPendingIdentityUpdates) ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return nil;
    NSString *uid = CLDInboxUserUID(CLDRegistry.shared.currentUserModel);
    Class cls = objc_getClass("AWEUserService");
    SEL current = NSSelectorFromString(@"currentLoginUser");
    if (cls && class_getInstanceMethod(cls, current)) {
        id service = CLDSafeKV(cls, @"sharedService");
        NSString *logged = CLDInboxUserUID(CLDSafeKV(service, @"currentLoginUser"));
        if (!logged || ![uid isEqualToString:logged]) uid = nil;
    }
    if (gHasExpectedUID) {
        if (uid != gExpectedUID && ![uid isEqualToString:gExpectedUID]) return nil;
        gHasExpectedUID = NO;
        gExpectedUID = nil;
    }
    return uid;
}

static void CLDFolderRestoreRow(UIView *cell) {
    NSArray *saved = objc_getAssociatedObject(cell, kHiddenRow);
    if (!saved) return;
    if (cell.alpha == 0) cell.alpha = [saved[0] doubleValue];
    if (!cell.userInteractionEnabled) cell.userInteractionEnabled = [saved[1] boolValue];
    if (cell.accessibilityElementsHidden) cell.accessibilityElementsHidden = [saved[2] boolValue];
    objc_setAssociatedObject(cell, kHiddenRow, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [gCollapsedRows removeObject:cell];
}

static void CLDDiscardFolderPresentation(void) {
    gOpenFolder = nil;
    gChats = nil;
    gChatAliases = nil;
    gChatOrder = nil;
    gOwnedDirectKeys = nil;
    gDMSection = nil;
    if (gBar) gLastFolderBar = gBar;
    gBar = nil;
    gFolderMenu = nil;
    gInboxBadgeQueued = NO;
    UIViewController *manager = gFolderManager;
    gFolderManager = nil;
    manager.viewIfLoaded.hidden = YES;
    if (manager.presentingViewController) [manager dismissViewControllerAnimated:NO completion:nil];
    for (CLDPanel *panel in gFolderPanels.allObjects) {
        UIView *root = CLDSafeKV(panel, @"root");
        root.hidden = YES;
        [panel close];
    }
    [gFolderPanels removeAllObjects];
    for (CLDSheet *sheet in gFolderPickers.allObjects) {
        if (sheet.isViewLoaded) sheet.view.hidden = YES;
        if (sheet.presentingViewController) [sheet dismissViewControllerAnimated:NO completion:nil];
    }
    [gFolderPickers removeAllObjects];
    for (UIView *bar in gOwnedBars.allObjects) CLDRemoveFolderBar(bar);
    [gOwnedBars removeAllObjects];
    for (UIView *cell in gCollapsedRows.allObjects) CLDFolderRestoreRow(cell);
}

static CLDInboxAccount *CLDTrackInboxAccount(void) {
    if (!NSThread.isMainThread || gChangingScope) return nil;
    NSString *uid = CLDConfirmedInboxUID();
    if (uid == gAccount.uid || [uid isEqualToString:gAccount.uid]) return gAccount;
    gChangingScope = YES;
    gAccount = nil;
    @try { CLDDiscardFolderPresentation(); } @finally { gChangingScope = NO; }
    if (uid) {
        if (gLastActiveUID && ![gLastActiveUID isEqualToString:uid]) gRequiresOwnershipProof = YES;
        gLastActiveUID = uid;
        gAccount = [CLDInboxAccount new];
        gAccount.uid = uid;
        [gLastFolderBar setNeedsLayout];
    }
    return gAccount;
}

static BOOL CLDAccountCurrent(CLDInboxAccount *account) {
    return account && account == CLDTrackInboxAccount();
}

static void CLDShowFolderPanel(CLDPanel *panel, CLDInboxAccount *account) {
    if (!CLDAccountCurrent(account)) return;
    if (!gFolderPanels) gFolderPanels = [NSHashTable weakObjectsHashTable];
    [gFolderPanels addObject:panel];
    [panel show];
}

static NSArray<NSDictionary *> *CLDValidFolders(id value) {
    if (![value isKindOfClass:NSArray.class]) return @[];
    NSMutableArray *folders = [NSMutableArray array];
    NSMutableSet *ids = [NSMutableSet set];
    for (id folder in value) {
        if (![folder isKindOfClass:NSDictionary.class]) continue;
        NSString *fid = folder[@"id"], *name = folder[@"name"];
        if (![fid isKindOfClass:NSString.class] || !fid.length || [ids containsObject:fid]) continue;
        if (![name isKindOfClass:NSString.class] || !name.length) continue;
        [ids addObject:fid];
        [folders addObject:folder];
    }
    return folders;
}

static NSArray<NSDictionary *> *CLDFolders(CLDInboxAccount *account) {
    if (!account || account != gAccount) return @[];
    NSDictionary *store = CLDFolderDictionary([CLDSettings.shared objectForKey:kOwnedFolders]);
    return CLDValidFolders(CLDFolderDictionary(store[@"accounts"])[account.uid]);
}

static BOOL CLDSaveFolders(NSArray *folders, CLDInboxAccount *account) {
    if (!CLDAccountCurrent(account)) return NO;
    NSMutableDictionary *store = [CLDFolderDictionary([CLDSettings.shared objectForKey:kOwnedFolders]) mutableCopy];
    NSMutableDictionary *accounts = [CLDFolderDictionary(store[@"accounts"]) mutableCopy];
    accounts[account.uid] = folders;
    store[@"accounts"] = accounts;
    [CLDSettings.shared setObject:store forKey:kOwnedFolders];
    return YES;
}

static NSDictionary *CLDFolder(NSString *fid) {
    for (NSDictionary *folder in CLDFolders(gAccount)) if ([folder[@"id"] isEqual:fid]) return folder;
    return nil;
}

static void CLDUpdateFolder(NSString *fid, CLDInboxAccount *account, NSDictionary *(^change)(NSDictionary *f)) {
    if (!CLDAccountCurrent(account)) return;
    NSMutableArray *all = [CLDFolders(account) mutableCopy];
    for (NSUInteger i = 0; i < all.count; i++) {
        if (![all[i][@"id"] isEqual:fid]) continue;
        NSDictionary *updated = change(all[i]);
        if (updated) all[i] = updated; else [all removeObjectAtIndex:i];
        CLDSaveFolders(all, account);
        return;
    }
}

static NSString *CLDCanonicalChatKey(NSString *key) {
    return key.length ? gChatAliases[key] ?: key : nil;
}

static NSArray<NSString *> *CLDMembers(NSString *fid) {
    id raw = CLDFolder(fid)[@"members"];
    if (![raw isKindOfClass:NSArray.class]) return @[];
    NSMutableOrderedSet *members = [NSMutableOrderedSet orderedSet];
    for (id key in raw) {
        if ([key isKindOfClass:NSString.class] && [key length]) [members addObject:CLDCanonicalChatKey(key)];
    }
    return members.array;
}

static NSString *CLDStoredChatName(NSDictionary *folder, NSString *key) {
    id names = folder[@"names"];
    if (![names isKindOfClass:NSDictionary.class]) return nil;
    for (id candidate in names) {
        if (![candidate isKindOfClass:NSString.class] || ![CLDCanonicalChatKey(candidate) isEqualToString:key]) continue;
        id name = names[candidate];
        if ([name isKindOfClass:NSString.class] && [name length]) return name;
    }
    return nil;
}

static void CLDSetMembership(NSString *fid, NSString *key, NSString *name, BOOL on, CLDInboxAccount *account) {
    if (!CLDAccountCurrent(account)) return;
    NSString *canonical = CLDCanonicalChatKey(key);
    if (!canonical) return;
    CLDUpdateFolder(fid, account, ^NSDictionary *(NSDictionary *old) {
        NSMutableDictionary *folder = [old mutableCopy];
        NSMutableOrderedSet *members = [NSMutableOrderedSet orderedSetWithArray:CLDMembers(fid)];
        NSMutableDictionary *names = [NSMutableDictionary dictionary];
        for (NSString *member in members) {
            NSString *stored = CLDStoredChatName(old, member);
            if (stored) names[member] = stored;
        }
        if (on) {
            [members addObject:canonical];
            if (name.length) names[canonical] = name;
        } else {
            [members removeObject:canonical];
            [names removeObjectForKey:canonical];
        }
        folder[@"members"] = members.array;
        folder[@"names"] = names;
        return folder;
    });
}

static NSString *CLDChatIdentifier(id value) {
    NSString *text = [value isKindOfClass:NSString.class] ? value :
        [value isKindOfClass:NSNumber.class] && [value longLongValue] > 0 ? [value stringValue] : nil;
    return text.length > 0 && text.length <= 512 && ![text isEqualToString:@"0"] ? text : nil;
}

static NSArray<NSString *> *CLDChatKeys(id model) {
    if (!model) return @[];
    NSMutableOrderedSet<NSString *> *keys = [NSMutableOrderedSet orderedSet];
    id conversation = CLDSafeKV(model, @"conversation");
    for (id object in @[conversation ?: model, model]) {
        NSArray<NSString *> *fields = object == conversation ? @[@"conversationID", @"conversationId", @"identifier"] : @[@"conversationID", @"conversationId"];
        for (NSString *field in fields) {
            NSString *value = CLDChatIdentifier(CLDSafeKV(object, field));
            if (value) { [keys addObject:[@"c:" stringByAppendingString:value]]; break; }
        }
    }
    id source = conversation ?: model;
    for (NSString *field in @[@"isGroupChat", @"isGroupConversation"]) {
        id group = CLDSafeKV(source, field);
        if ([group isKindOfClass:NSNumber.class] && [group boolValue]) return keys.array;
    }
    NSString *peer = CLDChatIdentifier(CLDSafeKV(model, @"peerID"));
    if (!peer) {
        id user = CLDSafeKV(model, @"peerUser");
        peer = CLDChatIdentifier(CLDSafeKV(user, @"userID")) ?: CLDChatIdentifier(CLDSafeKV(user, @"uid"));
    }
    if (peer) [keys addObject:peer];
    return keys.array;
}

static NSString *CLDDirectPeer(NSString *conversationKey, NSString *uid) {
    if (![conversationKey hasPrefix:@"c:"]) return nil;
    NSArray<NSString *> *parts = [[conversationKey substringFromIndex:2] componentsSeparatedByString:@":"];
    if (parts.count != 4 || !parts[0].length || !parts[1].length) return nil;
    static NSCharacterSet *nondigits;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ nondigits = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet; });
    if ([parts[0] rangeOfCharacterFromSet:nondigits].location != NSNotFound ||
        [parts[1] rangeOfCharacterFromSet:nondigits].location != NSNotFound) return nil;
    NSString *a = CLDInboxUID(parts[2]), *b = CLDInboxUID(parts[3]);
    if (!a || !b || [a isEqualToString:b]) return nil;
    if ([a isEqualToString:uid]) return b;
    if ([b isEqualToString:uid]) return a;
    return @"";
}

static NSString *CLDNativeInboxUID(id source) {
    for (NSString *key in @[@"accountUID", @"accountUserID", @"currentAccountUID", @"loginUserID", @"loginUID"]) {
        NSString *uid = CLDInboxUID(CLDSafeKV(source, key));
        if (uid) return uid;
    }
    return nil;
}

static BOOL CLDViewActive(UIView *view) {
    if (!view.window) return NO;
    for (UIView *ancestor = view; ancestor; ancestor = ancestor.superview)
        if (ancestor.hidden || ancestor.alpha < 0.02) return NO;
    UIWindowScene *scene = view.window.windowScene;
    return !scene || scene.activationState == UISceneActivationStateForegroundActive;
}

static BOOL CLDSectionActive(id section) {
    if (!section) return NO;
    UIViewController *controller = CLDSafeKV(section, @"viewController");
    if ([controller isKindOfClass:UIViewController.class]) return CLDViewActive(controller.viewIfLoaded);
    return CLDViewActive(gBar);
}

static BOOL CLDAllowsInboxModel(id section, id model, NSArray<NSString *> *keys, CLDInboxAccount *account, BOOL mayBind) {
    if (!account || !model || !keys.count || !CLDSectionActive(section)) return NO;
    NSString *sectionUID = CLDNativeInboxUID(section);
    NSString *modelUID = CLDNativeInboxUID(model) ?: CLDNativeInboxUID(CLDSafeKV(model, @"conversation"));
    if ((sectionUID && ![sectionUID isEqualToString:account.uid]) || (modelUID && ![modelUID isEqualToString:account.uid])) return NO;
    NSString *storedSection = objc_getAssociatedObject(section, kSectionUID);
    NSString *storedModel = objc_getAssociatedObject(model, kChatUID);
    if (storedModel && ![storedModel isEqualToString:account.uid] && !modelUID) return NO;
    NSString *peer = keys.count > 1 ? CLDInboxUID(keys.lastObject) : nil;
    NSString *encodedPeer = peer ? CLDDirectPeer(keys.firstObject, account.uid) : nil;
    BOOL hasDirectProof = encodedPeer.length && [encodedPeer isEqualToString:peer];
    if (encodedPeer && !hasDirectProof) return NO;
    BOOL known = [storedSection isEqualToString:account.uid];
    if (!known && (storedSection || !mayBind || gRequiresOwnershipProof))
        if (!sectionUID && !modelUID && !hasDirectProof) return NO;
    objc_setAssociatedObject(section, kSectionUID, account.uid, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(model, kChatUID, account.uid, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (hasDirectProof) {
        if (!gOwnedDirectKeys) gOwnedDirectKeys = [NSMutableSet set];
        [gOwnedDirectKeys addObject:keys.firstObject];
    }
    return YES;
}

static NSString *CLDChatKey(id model) { return CLDCanonicalChatKey(CLDChatKeys(model).firstObject); }

static NSNumber *CLDUnreadState(id model) {
    id conversation = CLDSafeKV(model, @"conversation");
    for (id source in @[model, conversation ?: model]) {
        id count = CLDSafeKV(source, @"unreadCount");
        if ([count isKindOfClass:NSNumber.class] && [count longLongValue] >= 0) return @([count longLongValue] > 0);
    }
    return nil;
}

// Some TikTok versions populate the DM section after the normal bot filter.
// Check identity flags on the bound model. A matching display name on its own
// must never hide an ordinary person's conversation.
static BOOL CLDInboxIsTako(id model) {
    if (!model || ![CLDSettings.shared boolForKey:@"hide.tako"]) return NO;
    id peer = CLDSafeKV(model, @"peerUser"), conversation = CLDSafeKV(model, @"conversation");
    for (id object in @[model, peer ?: NSNull.null, conversation ?: NSNull.null, CLDSafeKV(peer, @"baseUser") ?: NSNull.null,
                        CLDSafeKV(peer, @"getAwemeUser") ?: NSNull.null, CLDSafeKV(peer, @"user") ?: NSNull.null]) {
        if (object == NSNull.null) continue;
        if ([CLDSafeKV(object, @"isTakoUser") isEqual:@YES] ||
            [CLDSafeKV(object, @"isVerifiedTako") isEqual:@YES] ||
            [CLDSafeKV(object, @"isTako") isEqual:@YES]) return YES;
    }
    if (![CLDSafeKV(model, @"isBotChat") isEqual:@YES] && ![CLDSafeKV(peer, @"isBot") isEqual:@YES] && !CLDSafeKV(peer, @"chatBotInfo")) return NO;
    for (id title in @[CLDSafeKV(peer, @"nickname") ?: @"", CLDSafeKV(conversation, @"name") ?: @"",
                       CLDSafeKV(model, @"name") ?: @""]) {
        if (![title isKindOfClass:NSString.class]) continue;
        NSString *name = [[title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] lowercaseString];
        if ([name isEqualToString:@"tiktok tako"] || [name isEqualToString:@"tako"]) return YES;
    }
    return NO;
}

static NSUInteger CLDFolderUnread(NSString *fid) {
    NSUInteger count = 0;
    for (NSString *key in CLDMembers(fid)) if ([gChats[key][@"unread"] boolValue]) count++;
    return count;
}

static BOOL CLDFolderOnlyUnread(NSDictionary *folder) {
    id value = folder[@"unreadOnly"];
    return [value isKindOfClass:NSNumber.class] && [value boolValue];
}

static void CLDNoteChat(id model, NSArray<NSString *> *keys, CLDInboxAccount *account) {
    NSString *key = keys.firstObject;
    if (!key) return;
    if (!gChats) {
        gChats = [NSMutableDictionary dictionary];
        gChatOrder = [NSMutableArray array];
        gChatAliases = [NSMutableDictionary dictionary];
    }
    NSString *canonical = CLDCanonicalChatKey(key);
    BOOL aliasesChanged = NO;
    if ([key hasPrefix:@"c:"]) {
        for (NSString *alias in keys) {
            if ([alias isEqualToString:canonical] || [alias hasPrefix:@"c:"] || gChatAliases[alias]) continue;
            gChatAliases[alias] = canonical;
            NSDictionary *earlier = gChats[alias];
            if (earlier && !gChats[canonical]) gChats[canonical] = earlier;
            [gChatOrder removeObject:alias];
            [gChats removeObjectForKey:alias];
            aliasesChanged = YES;
        }
    }
    NSNumber *unread = CLDUnreadState(model);
    NSDictionary *existing = gChats[canonical];
    NSMutableDictionary *next = [existing mutableCopy] ?: [NSMutableDictionary dictionary];
    if (!existing || aliasesChanged) {
        id user = CLDSafeKV(model, @"peerUser");
        NSString *name = nil;
        for (NSString *field in @[@"customName", @"imDisplayName", @"nickname", @"contactName"]) {
            id value = CLDSafeKV(user, field);
            if ([value isKindOfClass:NSString.class] && [value length]) { name = value; break; }
        }
        if (!name) {
            id conversation = CLDSafeKV(model, @"conversation");
            for (NSString *field in @[@"name", @"title", @"displayName"]) {
                id value = CLDSafeKV(conversation, field);
                if ([value isKindOfClass:NSString.class] && [value length]) { name = value; break; }
            }
        }
        id list = CLDSafeKV(user, @"avatarURLList");
        if ([list isKindOfClass:NSArray.class] && [[list firstObject] isKindOfClass:NSString.class])
            next[@"avatar"] = [list firstObject];
        if (name) next[@"name"] = name;
        if (![gChatOrder containsObject:canonical]) [gChatOrder addObject:canonical];
    }
    if (unread) next[@"unread"] = unread;
    if (!existing || ![existing isEqualToDictionary:next]) gChats[canonical] = next;
    BOOL unreadChanged = unread && ![unread isEqual:existing[@"unread"]];
    if ((unreadChanged || aliasesChanged) && gBar && !gInboxBadgeQueued) {
        gInboxBadgeQueued = YES;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!CLDAccountCurrent(account)) return;
            gInboxBadgeQueued = NO;
            [gBar setNeedsLayout];
        });
    }
}
static void CLDRefreshInbox(void) {
    if (!CLDTrackInboxAccount()) return;
    id sc = gDMSection;
    SEL rel = NSSelectorFromString(@"reloadAnimated:completion:");
    if (sc && [sc respondsToSelector:rel]) {
        @try { ((void (*)(id, SEL, BOOL, id))objc_msgSend)(sc, rel, YES, nil); } @catch (__unused NSException *e) {}
    }
    UIView *bar = gBar;
    for (UIView *v = bar.superview; v; v = v.superview) {
        if ([v isKindOfClass:UICollectionView.class]) { [((UICollectionView *)v).collectionViewLayout invalidateLayout]; break; }
    }
    [bar setNeedsLayout];
}

%group Folders
%hook AWEIMInboxDMSectionController
- (CGSize)sizeForItemAtIndex:(NSInteger)i model:(id)model collectionViewSize:(CGSize)size {
    CGSize r = %orig;
    @try {
        if (CLDInboxIsTako(model)) { r.height = 0.01; return r; }
        CLDInboxAccount *account = CLDTrackInboxAccount();
        if (!account) return r;
        NSArray<NSString *> *keys = CLDChatKeys(model);
        if (!CLDAllowsInboxModel(self, model, keys, account, YES)) return r;
        gDMSection = self;
        CLDNoteChat(model, keys, account);
        if (account.unreadOnly && [CLDUnreadState(model) isEqual:@NO]) { r.height = 0.01; return r; }
        NSDictionary *folder = gOpenFolder ? CLDFolder(gOpenFolder) : nil;
        if (folder) {
            NSString *key = CLDCanonicalChatKey(keys.firstObject);
            NSNumber *unread = CLDUnreadState(model);
            BOOL outside = !key || ![CLDMembers(gOpenFolder) containsObject:key];
            if (outside || (CLDFolderOnlyUnread(folder) && unread && !unread.boolValue)) r.height = 0.01;
        }
    } @catch (__unused NSException *e) {}
    return r;
}
%end

%hook AWEIMInboxChatCollectionViewCell
- (void)layoutSubviews {
    %orig;
    UIView *me = (UIView *)self;
    BOOL tiny = me.window && me.bounds.size.height < 2 &&
        ([CLDSettings.shared boolForKey:@"hide.tako"] || (CLDTrackInboxAccount() && (gOpenFolder || gAccount.unreadOnly)));
    NSArray *saved = objc_getAssociatedObject(me, kHiddenRow);
    if (tiny) {
        if (!saved) {
            saved = @[@(me.alpha), @(me.userInteractionEnabled), @(me.accessibilityElementsHidden)];
            objc_setAssociatedObject(me, kHiddenRow, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (!gCollapsedRows) gCollapsedRows = [NSHashTable weakObjectsHashTable];
            [gCollapsedRows addObject:me];
        }
        me.alpha = 0;
        me.userInteractionEnabled = NO;
        me.accessibilityElementsHidden = YES;
    } else if (saved) CLDFolderRestoreRow(me);
}
- (void)prepareForReuse {
    CLDFolderRestoreRow((UIView *)self);
    %orig;
}
%end
%end


@interface CLDFolderChip : UIButton
@property (nonatomic, copy) NSString *folderID;
@property (nonatomic, strong) CLDInboxAccount *account;
@end
@implementation CLDFolderChip @end

static const void *kChipsKey = &kChipsKey;
static const void *kInsetKey = &kInsetKey;

static UIViewController *CLDHostVC(UIView *v) {
    for (UIResponder *r = v; r; r = r.nextResponder) if ([r isKindOfClass:UIViewController.class]) return (UIViewController *)r;
    return nil;
}

static void CLDFolderSheet(NSString *fid, UIView *from);
static void CLDCompose(NSString *fid, UIView *from);

static void CLDTell(NSString *words) { [[CLDDownloadHUD showInKeyWindow] finishWithTitle:words subtitle:nil]; }
static NSString *CLDFolderNameInput(NSString *value) {
    NSString *name = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!name.length || name.length > 200) return nil;
    NSMutableCharacterSet *controls = [NSCharacterSet.controlCharacterSet mutableCopy];
    [controls removeCharactersInRange:NSMakeRange(0x200C, 2)];
    if ([name rangeOfCharacterFromSet:controls].location != NSNotFound) return nil;
    __block NSUInteger length = 0;
    [name enumerateSubstringsInRange:NSMakeRange(0, name.length) options:NSStringEnumerationByComposedCharacterSequences
        usingBlock:^(__unused NSString *part, __unused NSRange range, __unused NSRange enclosing, BOOL *stop) {
            if (++length > 24) *stop = YES;
        }];
    return length <= 24 ? name : nil;
}

static void CLDNewFolderWith(UIView *from, UIViewController *host, NSString *firstKey, NSString *firstName, CLDInboxAccount *account) {
    (void)from; (void)host;
    if (!CLDAccountCurrent(account)) return;
    CLDPanel *panel = [CLDPanel withTitle:CLDLocalized(@"New folder", @"Новая папка", @"新しいフォルダ")];
    UITextField *name = [panel field:CLDLocalized(@"Folder name", @"Название папки", @"フォルダ名") text:nil];
    __weak CLDPanel *wp = panel;
    [panel primary:CLDLocalized(@"Create", @"Создать", @"作成") keepOpen:YES tap:^{
        if (!CLDAccountCurrent(account)) return;
        NSString *text = CLDFolderNameInput(name.text);
        if (!text) { [wp setError:CLDLocalized(@"Enter a name of up to 24 characters.", @"Введите название до 24 символов.", @"24文字以内で名前を入力してください。")]; return; }
        if (CLDFolders(account).count >= 12) { [wp setError:CLDLocalized(@"You can create up to 12 folders.", @"Папок может быть не больше 12", @"フォルダは12件まで作成できます。")]; return; }
        NSMutableArray *all = [CLDFolders(account) mutableCopy];
        [all addObject:@{ @"id": NSUUID.UUID.UUIDString, @"name": text, @"members": firstKey ? @[firstKey] : @[], @"names": firstKey ? @{ firstKey: firstName ?: @"" } : @{} }];
        if (!CLDSaveFolders(all, account)) return;
        [wp close];
        CLDRefreshInbox();
        NSString *format = firstKey ? CLDLocalized(@"Added to %@", @"Добавлено в «%@»", @"「%@」に追加しました") : CLDLocalized(@"Created %@", @"Создана папка «%@»", @"「%@」を作成しました");
        CLDTell([NSString stringWithFormat:format, text]);
    }];
    [panel quiet:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル") tap:nil];
    CLDShowFolderPanel(panel, account);
}
void CLDChatFolderCreate(UIViewController *host) { CLDNewFolderWith(nil, host, nil, nil, CLDTrackInboxAccount()); }

static UIViewController *CLDTopVC(void) {
    UIViewController *top = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)sc).windows) if (w.isKeyWindow) top = w.rootViewController;
    }
    while (top.presentedViewController) top = top.presentedViewController;
    return top;
}
static void CLDFolderPick(NSString *key, NSString *name, CLDInboxAccount *account) {
    if (!key || !CLDAccountCurrent(account)) return;
    NSArray<NSDictionary *> *all = CLDFolders(account);
    CLDPanel *panel = [CLDPanel withTitle:CLDLocalized(@"Add to folder", @"Добавить в папку", @"フォルダに追加")];
    if (name.length) [panel subtitle:name];
    for (NSDictionary *f in all) {
        NSString *fid = f[@"id"], *fname = f[@"name"] ?: CLDLocalized(@"Folder", @"Папка", @"フォルダ");
        BOOL in = [CLDMembers(fid) containsObject:CLDCanonicalChatKey(key)];
        [panel option:fname chosen:in stay:NO tap:^{
            if (!CLDAccountCurrent(account)) return;
            BOOL remove = [CLDMembers(fid) containsObject:CLDCanonicalChatKey(key)];
            CLDSetMembership(fid, key, name, !remove, account);
            CLDRefreshInbox();
            NSString *format = remove ? CLDLocalized(@"Removed from %@", @"Удалено из «%@»", @"「%@」から外しました") :
                CLDLocalized(@"Added to %@", @"Добавлено в «%@»", @"「%@」に追加しました");
            CLDTell([NSString stringWithFormat:format, fname]);
        }];
    }
    [panel item:@"folder.badge.plus" title:CLDLocalized(@"New folder", @"Новая папка", @"新しいフォルダ") detail:nil tap:^{ CLDNewFolderWith(nil, nil, key, name, account); }];
    [panel quiet:CLDLocalized(@"Close", @"Закрыть", @"閉じる") tap:nil];
    CLDShowFolderPanel(panel, account);
}

static id CLDFolderMenuEntry(id sample, CLDFolderMenuContext *context) {
    void (^run)(void) = ^{ dispatch_async(dispatch_get_main_queue(), ^{
        if (CLDFolderMenuCurrent(context)) CLDFolderPick(context.key, context.name, context.account);
    }); };
    if ([sample isKindOfClass:UIAction.class])
        return [UIAction actionWithTitle:CLDLocalized(@"Add to folder", @"Добавить в папку", @"フォルダに追加") image:[UIImage systemImageNamed:@"folder.badge.plus"] identifier:nil
                                 handler:^(__unused UIAction *a) { run(); }];
    Class cls = [sample class];
    if (!cls || ![cls isSubclassOfClass:NSObject.class]) return nil;
    NSString *titleKey = nil, *blockKey = nil, *imageKey = nil;
    for (Class c = cls; c && c != NSObject.class; c = class_getSuperclass(c)) {
        unsigned n = 0;
        objc_property_t *pl = class_copyPropertyList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            NSString *pn = @(property_getName(pl[i])), *lo = pn.lowercaseString;
            const char *at = property_getAttributes(pl[i]);
            if (!at || strstr(at, ",R")) continue;
            if (!titleKey && strncmp(at, "T@\"NSString\"", 12) == 0 && ([lo containsString:@"title"] || [lo isEqualToString:@"text"])) titleKey = pn;
            else if (!blockKey && strncmp(at, "T@?", 3) == 0 && ([lo containsString:@"action"] || [lo containsString:@"handler"] || [lo containsString:@"block"] || [lo containsString:@"click"] || [lo containsString:@"tap"])) blockKey = pn;
            else if (!imageKey && strncmp(at, "T@\"UIImage\"", 11) == 0) imageKey = pn;
        }
        free(pl);
    }
    static BOOL said;
    if (!titleKey || !blockKey) { if (!said) { said = YES; CLDLog(@"chat folders: menu entry %@ not understood", NSStringFromClass(cls)); } return nil; }
    id e = nil;
    @try {
        e = [cls new];
        [e setValue:CLDLocalized(@"Add to folder", @"Добавить в папку", @"フォルダに追加") forKey:titleKey];
        [e setValue:[^(void) { run(); } copy] forKey:blockKey];
        if (imageKey) [e setValue:[UIImage systemImageNamed:@"folder.badge.plus"] forKey:imageKey];
    } @catch (__unused NSException *x) { e = nil; }
    return e;
}

@interface CLDChipTarget : NSObject
@end
@implementation CLDChipTarget
+ (void)tap:(CLDFolderChip *)c {
    if (!CLDAccountCurrent(c.account) || !CLDViewActive(c)) return;
    [[UISelectionFeedbackGenerator new] selectionChanged];
    if (!c.folderID) { CLDChatFolderManage(CLDHostVC(c)); return; }
    if (!CLDFolder(c.folderID)) return;
    if ([gOpenFolder isEqual:c.folderID]) { gOpenFolder = nil; CLDRefreshInbox(); [gBar setNeedsLayout]; return; }
    gOpenFolder = c.folderID;
    CLDRefreshInbox();
    [gBar setNeedsLayout];
    if (!CLDMembers(c.folderID).count) CLDCompose(c.folderID, c);
}
+ (void)hold:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    CLDFolderChip *c = (CLDFolderChip *)g.view;
    if (!c.folderID || !CLDAccountCurrent(c.account) || !CLDViewActive(c)) return;
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    CLDFolderSheet(c.folderID, c);
}
@end

typedef struct { UIColor *bg, *fg; } CLDChipPaint;
static UIView *CLDChipBox(UICollectionViewCell *cell, UILabel **label) {
    UIView *box = nil; UILabel *t = nil;
    NSMutableArray *q = [NSMutableArray arrayWithObject:cell.contentView];
    for (int n = 0; q.count && n < 40; n++) {
        UIView *v = q.firstObject; [q removeObjectAtIndex:0];
        if (!box && v.backgroundColor && CGColorGetAlpha(v.backgroundColor.CGColor) > 0.02 && v.bounds.size.height >= 20) box = v;
        if (!t && [v isKindOfClass:UILabel.class] && ((UILabel *)v).text.length) t = (UILabel *)v;
        [q addObjectsFromArray:v.subviews];
    }
    if (label) *label = t;
    return box;
}
static const void *kPaintSavedKey = &kPaintSavedKey;
static const void *kFilterGuard = &kFilterGuard;
static const void *kFilterReserve = &kFilterReserve;

static void CLDRestoreChip(UICollectionViewCell *cell) {
    NSArray *saved = objc_getAssociatedObject(cell, kPaintSavedKey);
    if (!saved) return;
    UILabel *label = nil;
    UIView *box = CLDChipBox(cell, &label) ?: cell.contentView;
    box.backgroundColor = saved[0] == NSNull.null ? nil : saved[0];
    label.textColor = saved[1] == NSNull.null ? nil : saved[1];
    if (saved.count > 2) {
        box.layer.cornerRadius = [saved[2] doubleValue];
        if (saved[3] != NSNull.null) label.font = saved[3];
    }
    objc_setAssociatedObject(cell, kPaintSavedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void CLDControlChip(UICollectionViewCell *cell, BOOL selected) {
    UILabel *label = nil;
    UIView *box = CLDChipBox(cell, &label) ?: cell.contentView;
    if (!label) return;
    NSArray *saved = objc_getAssociatedObject(cell, kPaintSavedKey);
    if (saved && saved.count < 4) { CLDRestoreChip(cell); saved = nil; }
    if (!saved) {
        saved = @[box.backgroundColor ?: (id)NSNull.null, label.textColor ?: (id)NSNull.null,
                  @(box.layer.cornerRadius), label.font ?: (id)NSNull.null];
        objc_setAssociatedObject(cell, kPaintSavedKey, saved, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CLDTheme *theme = CLDTheme.shared;
    UIColor *fill = selected ? theme.accentPillBg : theme.surface2;
    UIColor *ink = selected ? theme.accentPillFg : [CLDTheme colorFromHex:0xD4D2DC];
    if (![box.backgroundColor isEqual:fill]) box.backgroundColor = fill;
    if (![label.textColor isEqual:ink]) label.textColor = ink;
    if (box.layer.cornerRadius != 12) box.layer.cornerRadius = 12;
    UIFont *font = [theme bodyFontOfSize:13 weight:UIFontWeightSemibold];
    if (![label.font isEqual:font]) label.font = font;
}

// Keep the native filter's own action and hit target. The backing sits above
// the horizontal scroll view but below the button and never intercepts touches.
static void CLDFilterClearance(UICollectionView *cv, BOOL enabled) {
    UIView *host = cv.superview;
    UIView *guard = objc_getAssociatedObject(cv, kFilterGuard);
    CGFloat previous = [objc_getAssociatedObject(cv, kFilterReserve) doubleValue];
    CGFloat reserve = 0;
    if (enabled && host && cv.effectiveUserInterfaceLayoutDirection != UIUserInterfaceLayoutDirectionRightToLeft) {
        Class filterClass = NSClassFromString(@"TTKInboxFilterButton");
        NSMutableArray<UIView *> *queue = [host.subviews mutableCopy];
        for (NSUInteger i = 0; i < queue.count && i < 16; i++) {
            UIView *v = queue[i];
            if (v == cv || v == guard || v.hidden || v.alpha < 0.1) continue;
            CGRect r = [v convertRect:v.bounds toView:host];
            if (!CGRectIntersectsRect(r, cv.frame) || CGRectGetMaxX(r) < CGRectGetMaxX(cv.frame) - 48) continue;
            if ((filterClass && [v isKindOfClass:filterClass]) ||
                ([v isKindOfClass:UIControl.class] && r.size.width >= 24 && r.size.width <= 56)) {
                CGFloat needed = ceil(CGRectGetMaxX(cv.frame) - CGRectGetMinX(r)) + 6;
                if (needed > 0 && needed <= 80) { reserve = needed; break; }
            }
            [queue addObjectsFromArray:v.subviews];
        }
    }
    if (reserve > 0) {
        if (!guard) {
            guard = [UIView new];
            guard.userInteractionEnabled = NO;
            guard.accessibilityElementsHidden = YES;
            objc_setAssociatedObject(cv, kFilterGuard, guard, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        guard.backgroundColor = CLDTheme.shared.bg;
        guard.frame = CGRectMake(CGRectGetMaxX(cv.frame) - reserve, CGRectGetMinY(cv.frame), reserve, cv.frame.size.height);
        if (guard.superview != host) [host insertSubview:guard aboveSubview:cv];
    } else if (guard) {
        [guard removeFromSuperview];
        objc_setAssociatedObject(cv, kFilterGuard, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (fabs(previous - reserve) > .5) {
        UIEdgeInsets inset = cv.contentInset;
        inset.right = MAX(0, inset.right - previous) + reserve;
        cv.contentInset = inset;
        objc_setAssociatedObject(cv, kFilterReserve, @(reserve), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static NSString *CLDFolderSummary(NSString *fid) {
    NSString *format = CLDLocalized(@"Chats: %lu · Unread: %lu", @"Чаты: %lu · Непрочитанные: %lu", @"チャット %lu件・未読 %lu件");
    return [NSString stringWithFormat:format, (unsigned long)CLDMembers(fid).count, (unsigned long)CLDFolderUnread(fid)];
}

static UICollectionView *CLDFolderBarCollection(UIView *bar) {
    UIView *content = [bar isKindOfClass:UICollectionViewCell.class] ? ((UICollectionViewCell *)bar).contentView : bar;
    for (UIView *view in content.subviews) if ([view isKindOfClass:UICollectionView.class]) return (UICollectionView *)view;
    for (UIView *view in bar.subviews) if ([view isKindOfClass:UICollectionView.class]) return (UICollectionView *)view;
    return nil;
}

static void CLDRemoveFolderBar(UIView *bar) {
    UICollectionView *collection = CLDFolderBarCollection(bar);
    objc_setAssociatedObject(bar, kBarAccount, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!collection) return;
    CLDFilterClearance(collection, NO);
    NSArray<CLDFolderChip *> *chips = objc_getAssociatedObject(collection, kChipsKey);
    for (CLDFolderChip *chip in chips) {
        [chip setTitle:nil forState:UIControlStateNormal];
        chip.account = nil;
        chip.folderID = nil;
        chip.accessibilityLabel = nil;
        chip.accessibilityValue = nil;
        [chip removeFromSuperview];
    }
    objc_setAssociatedObject(collection, kChipsKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CGFloat reserve = [objc_getAssociatedObject(collection, kInsetKey) doubleValue];
    if (reserve) {
        UIEdgeInsets inset = collection.contentInset;
        BOOL atStart = collection.contentOffset.x <= -inset.left + 1;
        inset.left -= reserve;
        collection.contentInset = inset;
        if (atStart) collection.contentOffset = CGPointMake(-inset.left, collection.contentOffset.y);
        objc_setAssociatedObject(collection, kInsetKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    NSArray *selected = collection.indexPathsForSelectedItems ?: @[];
    for (UICollectionViewCell *cell in collection.visibleCells) {
        NSArray *saved = objc_getAssociatedObject(cell, kPaintSavedKey);
        if (!saved) continue;
        CLDRestoreChip(cell);
        NSIndexPath *index = [collection indexPathForCell:cell];
        if (index && [selected containsObject:index]) cell.selected = YES;
    }
    for (UIView *parent = bar.superview; parent; parent = parent.superview) {
        if (![parent isKindOfClass:UICollectionView.class]) continue;
        [((UICollectionView *)parent).collectionViewLayout invalidateLayout];
        break;
    }
}

static void CLDLayoutChips(UIView *bar) {
    CLDInboxAccount *account = CLDTrackInboxAccount();
    if (!account || !CLDViewActive(bar)) {
        if (objc_getAssociatedObject(bar, kBarAccount)) CLDRemoveFolderBar(bar);
        return;
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    UICollectionView *cv = CLDFolderBarCollection(bar);
    if (!cv || cv.bounds.size.height < 20) return;
    gBar = bar;
    if (!gOwnedBars) gOwnedBars = [NSHashTable weakObjectsHashTable];
    [gOwnedBars addObject:bar];
    objc_setAssociatedObject(bar, kBarAccount, account, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    BOOL control = CLDControlInbox();
    CLDFilterClearance(cv, control);
    NSArray<NSDictionary *> *folders = CLDFolders(account);
    if (gOpenFolder && !CLDFolder(gOpenFolder)) gOpenFolder = nil;
    Class tab = NSClassFromString(@"_TtC17TikTokIMImplSwift20DMInboxFilterTabCell");
    NSMutableArray<UICollectionViewCell *> *theirs = [NSMutableArray array];
    for (UICollectionViewCell *cell in cv.visibleCells) if (!tab || [cell isKindOfClass:tab]) [theirs addObject:cell];
    [theirs sortUsingComparator:^NSComparisonResult(UICollectionViewCell *x, UICollectionViewCell *y) {
        NSInteger a1 = [cv indexPathForCell:x].item, b1 = [cv indexPathForCell:y].item;
        return a1 < b1 ? NSOrderedAscending : a1 > b1 ? NSOrderedDescending : NSOrderedSame;
    }];
    if (!theirs.count && ![objc_getAssociatedObject(cv, kChipsKey) count]) return;
    UICollectionViewCell *first = theirs.firstObject;
    static CLDChipPaint chosenLook, plainLook;
    UIFont *font = nil; CGFloat radius = 0;
    NSMutableArray<UIColor *> *inks = [NSMutableArray array];
    for (UICollectionViewCell *cell in theirs) {
        if (!control && [objc_getAssociatedObject(cell, kPaintSavedKey) count] > 2) CLDRestoreChip(cell);
        UILabel *t = nil; UIView *box = CLDChipBox(cell, &t);
        NSArray *saved = objc_getAssociatedObject(cell, kPaintSavedKey);
        UIColor *ink = saved && saved[1] != NSNull.null ? saved[1] : t.textColor;
        [inks addObject:ink ?: UIColor.clearColor];
        if (t && !font) font = t.font;
        if (box && !radius) radius = box.layer.cornerRadius;
    }
    UICollectionViewCell *selCell = nil;
    for (UICollectionViewCell *cell in theirs) if (cell.isSelected) { selCell = cell; break; }
    if (!selCell) {
        NSIndexPath *ip = cv.indexPathsForSelectedItems.firstObject;
        UICollectionViewCell *c = ip ? [cv cellForItemAtIndexPath:ip] : nil;
        if ([theirs containsObject:c]) selCell = c;
    }
    if (!gOpenFolder && selCell && theirs.count >= 2) {
        for (UICollectionViewCell *cell in theirs) {
            UILabel *t = nil; UIView *box = CLDChipBox(cell, &t);
            NSArray *saved = objc_getAssociatedObject(cell, kPaintSavedKey);
            UIColor *bg = saved ? (saved[0] == NSNull.null ? nil : saved[0]) : box.backgroundColor;
            UIColor *fg = saved ? (saved[1] == NSNull.null ? nil : saved[1]) : t.textColor;
            if (cell == selCell) { chosenLook.bg = bg; chosenLook.fg = fg; }
            else { plainLook.bg = bg; plainLook.fg = fg; }
        }
    } else if (!gOpenFolder && theirs.count >= 2) {
        NSInteger odd = -1, oddCount = 0;
        for (NSUInteger i = 0; i < inks.count; i++) {
            NSUInteger same = 0;
            for (UIColor *c in inks) if ([c isEqual:inks[i]]) same++;
            if (same == 1) { odd = (NSInteger)i; oddCount++; }
        }
        for (NSUInteger i = 0; i < theirs.count; i++) {
            UILabel *t = nil; UIView *box = CLDChipBox(theirs[i], &t);
            if ((NSInteger)i == odd && oddCount == 1) { selCell = theirs[i]; chosenLook.bg = box.backgroundColor; chosenLook.fg = t.textColor; }
            else if (!plainLook.fg || (NSInteger)i != odd) { plainLook.bg = box.backgroundColor; plainLook.fg = t.textColor; }
        }
    }
    {
        NSArray<NSIndexPath *> *picked = cv.indexPathsForSelectedItems ?: @[];
        for (UICollectionViewCell *cell in theirs) {
            NSIndexPath *ip = [cv indexPathForCell:cell];
            BOOL listChose = ip && [picked containsObject:ip];
            if (gOpenFolder && cell.isSelected) cell.selected = NO;
            else if (!gOpenFolder && listChose && !cell.isSelected) cell.selected = YES;
        }
    }
    for (UICollectionViewCell *cell in theirs) {
        if (control) {
            CLDControlChip(cell, !gOpenFolder && (selCell ? cell == selCell : [cv indexPathForCell:cell].item == 0));
            continue;
        }
        UILabel *t = nil; UIView *box = CLDChipBox(cell, &t);
        NSArray *saved = objc_getAssociatedObject(cell, kPaintSavedKey);
        BOOL chosen = chosenLook.fg && [(saved ? saved[1] : t.textColor) isEqual:chosenLook.fg];
        if (gOpenFolder && chosen && plainLook.fg) {
            if (!saved) objc_setAssociatedObject(cell, kPaintSavedKey, @[box.backgroundColor ?: (id)NSNull.null, t.textColor ?: (id)NSNull.null], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            box.backgroundColor = plainLook.bg;
            t.textColor = plainLook.fg;
        } else if (saved && !gOpenFolder) {
            box.backgroundColor = saved[0] == NSNull.null ? nil : saved[0];
            t.textColor = saved[1] == NSNull.null ? nil : saved[1];
            objc_setAssociatedObject(cell, kPaintSavedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    NSMutableArray<CLDFolderChip *> *chips = objc_getAssociatedObject(cv, kChipsKey);
    if (!chips) { chips = [NSMutableArray array]; objc_setAssociatedObject(cv, kChipsKey, chips, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    NSUInteger desired = folders.count + (control ? 1 : 0);
    while (chips.count > desired) { [chips.lastObject removeFromSuperview]; [chips removeLastObject]; }
    while (chips.count < desired) {
        CLDFolderChip *c = [CLDFolderChip buttonWithType:UIButtonTypeCustom];
        c.layer.cornerCurve = kCACornerCurveContinuous;
        c.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        [c addTarget:CLDChipTarget.class action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
        [c addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:CLDChipTarget.class action:@selector(hold:)]];
        [chips addObject:c];
    }
    CGRect firstFrame = CGRectMake(first.center.x - first.bounds.size.width / 2 - first.transform.tx, first.center.y - first.bounds.size.height / 2,
                                   first.bounds.size.width, first.bounds.size.height);
    @try {
        NSIndexPath *ip0 = [NSIndexPath indexPathForItem:0 inSection:0];
        UICollectionViewLayoutAttributes *a0 = [cv numberOfSections] > 0 && [cv numberOfItemsInSection:0] > 0 ? [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:ip0] : nil;
        if (a0 && a0.frame.size.width > 1) firstFrame = a0.frame;
    } @catch (__unused NSException *e) {}
    CGFloat gap = 8;
    @try {
        UICollectionViewLayoutAttributes *a1 = [cv numberOfItemsInSection:0] > 1 ? [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:1 inSection:0]] : nil;
        CGFloat g = a1 ? CGRectGetMinX(a1.frame) - CGRectGetMaxX(firstFrame) : -1;
        if (g >= 0 && g <= 24) gap = g;
    } @catch (__unused NSException *e) {}
    UIColor *acc = CLDTheme.shared.accentBright;
    CGFloat h = firstFrame.size.height ?: 32, y = firstFrame.origin.y;
    if (control) { radius = 12; font = [CLDTheme.shared bodyFontOfSize:13 weight:UIFontWeightSemibold]; }
    if (!font) font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    NSMutableArray<NSNumber *> *widths = [NSMutableArray array];
    CGFloat room = 0;
    for (NSUInteger i = 0; i < chips.count; i++) {
        CLDFolderChip *c = chips[i];
        c.account = account;
        if (control && i == 0) {
            c.folderID = nil;
            [c setTitle:nil forState:UIControlStateNormal];
            UIImage *icon = [UIImage systemImageNamed:account.unreadOnly ? @"envelope.badge" : @"folder"
                                   withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium]];
            [c setImage:icon forState:UIControlStateNormal];
            c.contentEdgeInsets = UIEdgeInsetsZero;
            c.tintColor = account.unreadOnly ? CLDTheme.shared.accentPillFg : acc;
            c.backgroundColor = account.unreadOnly ? CLDTheme.shared.accentPillBg : CLDTheme.shared.surface2;
            c.layer.cornerRadius = 12;
            c.accessibilityLabel = CLDLocalized(@"Chat folders", @"Папки чатов", @"チャットフォルダ");
            c.accessibilityValue = account.unreadOnly ? CLDLocalized(@"Unread chats only", @"Только непрочитанные чаты", @"未読のチャットのみ") : nil;
            c.accessibilityTraits = UIAccessibilityTraitButton;
            [widths addObject:@40];
            room += 40 + gap;
            continue;
        }
        NSDictionary *folder = folders[i - (control ? 1 : 0)];
        c.folderID = folder[@"id"];
        BOOL on = [gOpenFolder isEqual:c.folderID];
        [c setImage:nil forState:UIControlStateNormal];
        c.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        NSString *name = folder[@"name"];
        NSUInteger count = CLDFolderUnread(c.folderID);
        NSString *title = count ? [NSString stringWithFormat:@"%@ · %@", count > 99 ? @"99+" : [@(count) stringValue], name] : name;
        [c setTitle:title forState:UIControlStateNormal];
        c.accessibilityLabel = name;
        c.accessibilityValue = CLDFolderSummary(c.folderID);
        c.accessibilityTraits = UIAccessibilityTraitButton | (on ? UIAccessibilityTraitSelected : 0);
        c.titleLabel.font = font;
        c.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        UIColor *fg = on ? CLDTheme.shared.accentPillFg : plainLook.fg ?: UIColor.labelColor;
        UIColor *bg = on ? CLDTheme.shared.accentPillBg : plainLook.bg ?: [acc colorWithAlphaComponent:0.12];
        if (control && !on) { fg = [CLDTheme colorFromHex:0xD4D2DC]; bg = CLDTheme.shared.surface2; }
        [c setTitleColor:fg forState:UIControlStateNormal];
        c.backgroundColor = bg;
        c.layer.cornerRadius = radius > 0 ? radius : h / 2;
        CGFloat w = MIN(180, ceil([c sizeThatFits:CGSizeMake(400, h)].width));
        [widths addObject:@(w)];
        room += w + gap;
    }
    CGFloat x = firstFrame.origin.x - room;
    for (NSUInteger i = 0; i < chips.count; i++) {
        CLDFolderChip *c = chips[i];
        if (c.superview != cv) [cv addSubview:c];
        c.frame = CGRectMake(x, y, widths[i].doubleValue, h);
        UIColor *tint = [c.backgroundColor colorWithAlphaComponent:.56];
        if (CLDApplyGlassBackdrop(c, c.bounds, c.layer.cornerRadius, tint))
            c.backgroundColor = UIColor.clearColor;
        x += widths[i].doubleValue + gap;
        [cv bringSubviewToFront:c];
    }
    CGFloat had = [objc_getAssociatedObject(cv, kInsetKey) doubleValue];
    if (fabs(had - room) > 0.5) {
        UIEdgeInsets in = cv.contentInset;
        BOOL atStart = cv.contentOffset.x <= -in.left + 1;
        in.left += room - had;
        cv.contentInset = in;
        objc_setAssociatedObject(cv, kInsetKey, @(room), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (atStart) cv.contentOffset = CGPointMake(-in.left, cv.contentOffset.y);
    }
}

%group Bar
%hook DMInboxFilterBarCell
- (void)layoutSubviews {
    %orig;
    @try { CLDLayoutChips((UIView *)self); } @catch (__unused NSException *e) {}
}
%end
%end

%group BarTab
%hook DMInboxFilterTabCell
- (void)prepareForReuse {
    CLDRestoreChip((UICollectionViewCell *)self);
    %orig;
}
- (void)setSelected:(BOOL)selected {
    UICollectionViewCell *cell = (UICollectionViewCell *)self;
    if (NSThread.isMainThread && cell.isSelected != selected) CLDRestoreChip(cell);
    %orig(selected && NSThread.isMainThread && !gChangingScope && gAccount && gOpenFolder ? NO : selected);
    if (NSThread.isMainThread && gBar && [cell isDescendantOfView:gBar] && CLDControlInbox()) {
        CLDControlChip(cell, !gOpenFolder && cell.isSelected);
    }
}
%end
%end

%group BarSelect
%hook DMInboxFilterBarCell
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip {
    CLDInboxAccount *account = objc_getAssociatedObject(self, kBarAccount);
    if (gOpenFolder && CLDAccountCurrent(account)) {
        gOpenFolder = nil;
        dispatch_async(dispatch_get_main_queue(), ^{ if (CLDAccountCurrent(account)) CLDRefreshInbox(); });
    }
    %orig;
    if (CLDAccountCurrent(account)) [(UIView *)self setNeedsLayout];
}
%end
%end


static void CLDRename(NSString *fid);
static void CLDMembersPanel(NSString *fid);
static void CLDComposeAll(NSString *fid, UIView *from);

static void CLDMoveFolder(NSString *fid, NSInteger delta, CLDInboxAccount *account) {
    if (!CLDAccountCurrent(account)) return;
    NSMutableArray *folders = [CLDFolders(account) mutableCopy];
    NSUInteger index = [folders indexOfObjectPassingTest:^BOOL(NSDictionary *folder, __unused NSUInteger i, __unused BOOL *stop) {
        return [folder[@"id"] isEqualToString:fid];
    }];
    if (index == NSNotFound) return;
    NSInteger destination = (NSInteger)index + delta;
    if (destination < 0 || destination >= (NSInteger)folders.count) return;
    [folders exchangeObjectAtIndex:index withObjectAtIndex:(NSUInteger)destination];
    if (CLDSaveFolders(folders, account)) [gBar setNeedsLayout];
}

static BOOL CLDCanOfferLegacyImport(CLDInboxAccount *account) {
    if (!CLDAccountCurrent(account)) return NO;
    NSDictionary *store = CLDFolderDictionary([CLDSettings.shared objectForKey:kOwnedFolders]);
    NSString *claim = CLDInboxUID(store[@"legacyClaim"]);
    return (!claim || [claim isEqualToString:account.uid]) &&
           CLDValidFolders([CLDSettings.shared objectForKey:kLegacyFolders]).count > 0;
}

static NSArray<NSDictionary *> *CLDMatchingLegacyFolders(CLDInboxAccount *account, NSDictionary *store) {
    if (!CLDAccountCurrent(account) || !gOwnedDirectKeys.count) return @[];
    NSArray *prior = [store[@"legacyImported"] isKindOfClass:NSArray.class] ? store[@"legacyImported"] : @[];
    NSMutableSet *known = [NSMutableSet setWithArray:prior];
    for (NSDictionary *folder in CLDFolders(account)) [known addObject:folder[@"id"]];
    NSMutableArray<NSDictionary *> *result = [NSMutableArray array];
    for (NSDictionary *folder in CLDValidFolders([CLDSettings.shared objectForKey:kLegacyFolders])) {
        if ([known containsObject:folder[@"id"]] || ![folder[@"members"] isKindOfClass:NSArray.class]) continue;
        NSString *name = CLDFolderNameInput(folder[@"name"]);
        if (!name) continue;
        NSMutableOrderedSet<NSString *> *members = [NSMutableOrderedSet orderedSet];
        BOOL matchingName = NO;
        for (id key in folder[@"members"]) {
            if (![key isKindOfClass:NSString.class]) continue;
            NSString *canonical = CLDCanonicalChatKey(key);
            if (!canonical || ![gOwnedDirectKeys containsObject:canonical]) continue;
            [members addObject:canonical];
            if (![canonical isEqualToString:key]) continue;
            NSString *past = CLDStoredChatName(folder, canonical);
            NSString *present = gChats[canonical][@"name"];
            if (past.length && [past.precomposedStringWithCanonicalMapping isEqualToString:present.precomposedStringWithCanonicalMapping]) matchingName = YES;
        }
        if (!matchingName) continue;
        NSDictionary *copy = @{@"id":folder[@"id"], @"name":name, @"members":members.array,
                                @"unreadOnly":@(CLDFolderOnlyUnread(folder)), @"names":@{}};
        [result addObject:copy];
    }
    return result;
}

static void CLDConfirmLegacyImport(CLDInboxAccount *account) {
    if (!CLDCanOfferLegacyImport(account)) return;
    CLDPanel *panel = [CLDPanel withTitle:CLDLocalized(@"Import previous folders", @"Импорт прежних папок", @"以前のフォルダを読み込む")];
    [panel text:CLDLocalized(@"Continue only if you created these folders on this TikTok account. Each folder needs a direct chat loaded in Inbox whose name still matches the saved name.",
        @"Продолжай, только если эти папки создавались на текущем аккаунте TikTok. Для каждой папки нужен личный чат во «Входящих», чьё имя совпадает с сохранённым.",
        @"現在のTikTokアカウントで作成したフォルダの場合のみ続行してください。フォルダごとに、保存時と同じ名前の個人チャットが受信トレイに読み込まれている必要があります。")];
    __weak CLDPanel *weakPanel = panel;
    [panel primary:CLDLocalized(@"Import into this account", @"Импортировать в этот аккаунт", @"このアカウントに読み込む") keepOpen:YES tap:^{
        if (!CLDCanOfferLegacyImport(account)) return;
        NSMutableDictionary *store = [CLDFolderDictionary([CLDSettings.shared objectForKey:kOwnedFolders]) mutableCopy];
        NSMutableArray *current = [CLDFolders(account) mutableCopy];
        if (current.count >= 12) {
            [weakPanel setError:CLDLocalized(@"Free up space for a folder first.", @"Сначала освободи место для папки.", @"先にフォルダの空きを作ってください。")];
            return;
        }
        NSArray *matches = CLDMatchingLegacyFolders(account, store);
        if (!matches.count) {
            [weakPanel setError:CLDLocalized(@"No matching folders. In Inbox, load the direct chats that still have their saved names.",
                @"Совпадений нет. Загрузи во «Входящих» те личные чаты, чьи имена с тех пор сохранились.",
                @"一致するフォルダがありません。保存時と名前が変わっていない個人チャットを受信トレイに読み込んでください。")];
            return;
        }
        NSArray *copied = [matches subarrayWithRange:NSMakeRange(0, MIN(matches.count, 12 - current.count))];
        NSArray *prior = [store[@"legacyImported"] isKindOfClass:NSArray.class] ? store[@"legacyImported"] : @[];
        NSMutableOrderedSet *imported = [NSMutableOrderedSet orderedSetWithArray:prior];
        for (NSDictionary *folder in copied) [imported addObject:folder[@"id"]];
        [current addObjectsFromArray:copied];
        NSMutableDictionary *accounts = [CLDFolderDictionary(store[@"accounts"]) mutableCopy];
        accounts[account.uid] = current;
        store[@"accounts"] = accounts;
        store[@"legacyClaim"] = account.uid;
        store[@"legacyImported"] = imported.array;
        if (!CLDAccountCurrent(account)) return;
        [CLDSettings.shared setObject:store forKey:kOwnedFolders];
        [CLDSettings.shared flush];
        [weakPanel close];
        CLDRefreshInbox();
        CLDTell(CLDLocalized(@"Folders imported", @"Папки импортированы", @"フォルダを読み込みました"));
    }];
    [panel quiet:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル") tap:nil];
    CLDShowFolderPanel(panel, account);
}

// Reorder only the folders belonging to this account. TikTok's native tabs
// remain owned by TikTok, including requests and archive on supported builds.
@interface CLDInboxFoldersController : UIViewController <UITableViewDelegate, UITableViewDataSource>
@property(nonatomic, strong) CLDInboxAccount *account;
@end
@implementation CLDInboxFoldersController {
    UITableView *_table;
    UILabel *_title, *_caption;
    UIButton *_close, *_create, *_legacy;
    UISwitch *_unread;
    NSArray<NSDictionary *> *_folders;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    CLDTheme *t = CLDTheme.shared;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = [CLDTheme colorFromHex:0x1B1B25];
    _folders = CLDFolders(_account);
    _title = [UILabel new];
    _title.text = CLDLocalized(@"Chat folders", @"Папки чатов", @"チャットフォルダ");
    _title.textColor = t.textPrimary;
    _title.font = [t bodyFontOfSize:22 weight:UIFontWeightBold];
    _title.accessibilityTraits |= UIAccessibilityTraitHeader;
    _close = [UIButton buttonWithType:UIButtonTypeSystem];
    [_close setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
    _close.accessibilityLabel = CLDLocalized(@"Close", @"Закрыть", @"閉じる");
    _close.tintColor = t.textPrimary;
    _close.backgroundColor = [CLDTheme colorFromHex:0x292934];
    _close.layer.cornerRadius = 22;
    [_close addTarget:self action:@selector(closePanel) forControlEvents:UIControlEventTouchUpInside];
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.backgroundColor = [CLDTheme colorFromHex:0x24242E];
    _table.separatorColor = [UIColor colorWithWhite:1 alpha:.12];
    _table.separatorInset = UIEdgeInsetsMake(0,58,0,14);
    _table.tableFooterView = [UIView new];
    _table.rowHeight = 58;
    _table.dataSource = self;
    _table.delegate = self;
    _table.layer.cornerRadius = 20;
    _table.layer.cornerCurve = kCACornerCurveContinuous;
    _table.layer.borderColor = [UIColor colorWithWhite:1 alpha:.11].CGColor;
    _table.layer.borderWidth = 1;
    _table.clipsToBounds = YES;
    _table.editing = _folders.count > 1;
    _table.allowsSelectionDuringEditing = YES;
    _caption = [UILabel new];
    _caption.text = CLDLocalized(@"Unread chats only", @"Только непрочитанные чаты", @"未読のチャットのみ");
    _caption.font = [t bodyFontOfSize:15 weight:UIFontWeightSemibold];
    _caption.textColor = t.textPrimary;
    _caption.numberOfLines = 2;
    _unread = [UISwitch new];
    _unread.accessibilityLabel = _caption.text;
    _unread.onTintColor = t.accentBright;
    _unread.on = _account.unreadOnly;
    [_unread addTarget:self action:@selector(changeFilter) forControlEvents:UIControlEventValueChanged];
    _create = [UIButton buttonWithType:UIButtonTypeSystem];
    [_create setImage:[UIImage systemImageNamed:@"plus"] forState:UIControlStateNormal];
    [_create setTitle:[@"  " stringByAppendingString:CLDLocalized(@"New folder", @"Новая папка", @"新しいフォルダ")] forState:UIControlStateNormal];
    _create.backgroundColor = t.accentBright;
    _create.layer.cornerRadius = 17;
    _create.tintColor = [CLDTheme colorFromHex:0x190F16];
    [_create setTitleColor:_create.tintColor forState:UIControlStateNormal];
    _create.titleLabel.font = [t bodyFontOfSize:16 weight:UIFontWeightSemibold];
    [_create addTarget:self action:@selector(newFolder) forControlEvents:UIControlEventTouchUpInside];
    _legacy = [UIButton buttonWithType:UIButtonTypeSystem];
    [_legacy setTitle:CLDLocalized(@"Import previous folders", @"Импорт прежних папок", @"以前のフォルダを読み込む") forState:UIControlStateNormal];
    _legacy.tintColor = t.accentBright;
    _legacy.hidden = !CLDCanOfferLegacyImport(_account);
    [_legacy addTarget:self action:@selector(importFolders) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *v in @[_title, _close, _table, _caption, _unread, _create, _legacy]) [self.view addSubview:v];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect area = self.view.safeAreaLayoutGuide.layoutFrame;
    CGFloat left = CGRectGetMinX(area) + 20, w = MAX(0, area.size.width - 40);
    CGFloat top = MAX(22, CGRectGetMinY(area)), bottom = CGRectGetMaxY(area) - 14;
    _title.frame = CGRectMake(left,top,w-50,44);
    _close.frame = CGRectMake(left+w-44,top,44,44);
    _legacy.frame = CGRectMake(left,bottom-44,w,44);
    if (!_legacy.hidden) bottom -= 44;
    _create.frame = CGRectMake(left,bottom-52,w,52);
    _caption.frame = CGRectMake(left+2,bottom-111,w-64,48);
    _unread.frame = CGRectMake(left+w-52,bottom-102,51,31);
    _table.frame = CGRectMake(left,top+62,w,MAX(0,bottom-183-top));
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return 1 + _folders.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"folder"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"folder"];
    NSDictionary *folder = path.row ? _folders[path.row-1] : nil;
    cell.backgroundColor = table.backgroundColor;
    cell.imageView.image = [UIImage systemImageNamed:folder ? @"folder" : @"envelope"];
    cell.imageView.tintColor = CLDTheme.shared.accentBright;
    cell.textLabel.text = folder ? folder[@"name"] : CLDLocalized(@"All chats", @"Все чаты", @"すべてのチャット");
    cell.textLabel.textColor = CLDTheme.shared.textPrimary;
    cell.textLabel.font = [CLDTheme.shared bodyFontOfSize:16 weight:UIFontWeightSemibold];
    cell.detailTextLabel.textColor = CLDTheme.shared.textMuted;
    cell.detailTextLabel.text = folder ? CLDFolderSummary(folder[@"id"]) : nil;
    cell.showsReorderControl = folder && _folders.count > 1;
    cell.accessoryType = folder ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}
- (BOOL)tableView:(UITableView *)table canMoveRowAtIndexPath:(NSIndexPath *)path { return path.row > 0; }
- (UITableViewCellEditingStyle)tableView:(UITableView *)table editingStyleForRowAtIndexPath:(NSIndexPath *)path { return UITableViewCellEditingStyleNone; }
- (BOOL)tableView:(UITableView *)table shouldIndentWhileEditingRowAtIndexPath:(NSIndexPath *)path { return NO; }
- (NSIndexPath *)tableView:(UITableView *)table targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)source toProposedIndexPath:(NSIndexPath *)dest {
    return dest.row ? dest : [NSIndexPath indexPathForRow:1 inSection:0];
}
- (void)tableView:(UITableView *)table moveRowAtIndexPath:(NSIndexPath *)source toIndexPath:(NSIndexPath *)dest {
    if (!CLDAccountCurrent(_account) || !source.row || !dest.row) return;
    NSMutableArray *folders = [CLDFolders(_account) mutableCopy];
    if (![[folders valueForKey:@"id"] isEqual:[_folders valueForKey:@"id"]]) {
        _folders = folders;
        [table reloadData];
        return;
    }
    NSDictionary *moved = folders[source.row-1];
    [folders removeObjectAtIndex:source.row-1];
    [folders insertObject:moved atIndex:dest.row-1];
    if (CLDSaveFolders(folders, _account)) { _folders = folders; [gBar setNeedsLayout]; }
    else [table reloadData];
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:NO];
    if (!CLDAccountCurrent(_account)) return;
    CLDInboxAccount *account = _account;
    NSString *fid = path.row ? _folders[path.row-1][@"id"] : nil;
    [self dismissViewControllerAnimated:YES completion:^{
        if (!CLDAccountCurrent(account)) return;
        if (fid) CLDFolderSheet(fid, gBar);
        else { gOpenFolder = nil; account.unreadOnly = NO; CLDRefreshInbox(); }
    }];
}
- (void)closePanel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)changeFilter {
    if (!CLDAccountCurrent(_account)) return;
    _account.unreadOnly = _unread.on;
    CLDRefreshInbox();
}
- (void)newFolder {
    CLDInboxAccount *account = _account;
    [self dismissViewControllerAnimated:YES completion:^{ CLDNewFolderWith(nil, nil, nil, nil, account); }];
}
- (void)importFolders {
    CLDInboxAccount *account = _account;
    [self dismissViewControllerAnimated:YES completion:^{ CLDConfirmLegacyImport(account); }];
}
@end

void CLDChatFolderManage(UIViewController *host) {
    CLDInboxAccount *account = CLDTrackInboxAccount();
    if (account && CLDControlInbox() && host.viewIfLoaded.window && !host.presentedViewController) {
        CLDInboxFoldersController *manager = [CLDInboxFoldersController new];
        manager.account = account;
        manager.modalPresentationStyle = UIModalPresentationPageSheet;
        UISheetPresentationController *sheet = manager.sheetPresentationController;
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28;
        if ([UISheetPresentationControllerDetent respondsToSelector:@selector(customDetentWithIdentifier:resolver:)]) {
            CGFloat desired = 228 + MAX(1, MIN(6, CLDFolders(account).count + 1)) * 58 + (CLDCanOfferLegacyImport(account) ? 44 : 0);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
            sheet.detents = @[[UISheetPresentationControllerDetent customDetentWithIdentifier:@"folders" resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> context) {
                return MIN(context.maximumDetentValue, desired);
            }], [UISheetPresentationControllerDetent largeDetent]];
#pragma clang diagnostic pop
        } else sheet.detents = @[[UISheetPresentationControllerDetent mediumDetent], [UISheetPresentationControllerDetent largeDetent]];
        gFolderManager = manager;
        [host presentViewController:manager animated:YES completion:nil];
        return;
    }
    CLDPanel *panel = [CLDPanel withTitle:CLDLocalized(@"Chat folders", @"Папки чатов", @"チャットフォルダ")];
    if (!account) {
        [panel text:CLDLocalized(@"Sign in to TikTok to manage your chat folders.",
            @"Войди в TikTok, чтобы управлять своими папками чатов.", @"TikTokにログインするとチャットフォルダを管理できます。")];
        [panel quiet:CLDLocalized(@"Close", @"Закрыть", @"閉じる") tap:nil];
        [panel show];
        return;
    }
    for (NSDictionary *folder in CLDFolders(account)) {
        NSString *fid = folder[@"id"];
        [panel item:@"folder" title:folder[@"name"] detail:CLDFolderSummary(fid) tap:^{
            if (CLDAccountCurrent(account)) CLDFolderSheet(fid, gBar);
        }];
    }
    [panel item:@"folder.badge.plus" title:CLDLocalized(@"New folder", @"Новая папка", @"新しいフォルダ") detail:nil tap:^{
        CLDNewFolderWith(nil, host, nil, nil, account);
    }];
    if (CLDCanOfferLegacyImport(account))
        [panel item:@"tray.and.arrow.down" title:CLDLocalized(@"Import previous folders", @"Импорт прежних папок", @"以前のフォルダを読み込む")
              detail:nil tap:^{ CLDConfirmLegacyImport(account); }];
    [panel quiet:CLDLocalized(@"Close", @"Закрыть", @"閉じる") tap:nil];
    CLDShowFolderPanel(panel, account);
}

static void CLDFolderSheet(NSString *fid, UIView *from) {
    CLDInboxAccount *account = CLDTrackInboxAccount();
    if (!account) return;
    NSDictionary *f = CLDFolder(fid);
    if (!f) return;
    CLDPanel *panel = [CLDPanel withTitle:f[@"name"]];
    [panel subtitle:CLDFolderSummary(fid)];
    BOOL unreadOnly = CLDFolderOnlyUnread(f);
    [panel option:CLDLocalized(@"Show only unread chats", @"Только непрочитанные чаты", @"未読のチャットのみ") chosen:unreadOnly stay:NO tap:^{
        if (!CLDAccountCurrent(account)) return;
        CLDUpdateFolder(fid, account, ^NSDictionary *(NSDictionary *old) {
            NSMutableDictionary *folder = [old mutableCopy];
            if (CLDFolderOnlyUnread(old)) [folder removeObjectForKey:@"unreadOnly"]; else folder[@"unreadOnly"] = @YES;
            return folder;
        });
        CLDRefreshInbox();
    }];
    NSArray<NSDictionary *> *folders = CLDFolders(account);
    NSUInteger index = [folders indexOfObject:f];
    if (index != NSNotFound && index > 0) {
        [panel item:@"arrow.left" title:CLDLocalized(@"Move earlier", @"Переместить левее", @"前へ移動") detail:nil tap:^{ CLDMoveFolder(fid, -1, account); }];
    }
    if (index != NSNotFound && index + 1 < folders.count) {
        [panel item:@"arrow.right" title:CLDLocalized(@"Move later", @"Переместить правее", @"後ろへ移動") detail:nil tap:^{ CLDMoveFolder(fid, 1, account); }];
    }
    [panel item:@"pencil" title:CLDLocalized(@"Rename", @"Переименовать", @"名前を変更") detail:nil tap:^{ if (CLDAccountCurrent(account)) CLDRename(fid); }];
    [panel item:@"person.2" title:CLDLocalized(@"Folder members", @"Состав папки", @"フォルダ内のチャット") detail:nil tap:^{ if (CLDAccountCurrent(account)) CLDMembersPanel(fid); }];
    [panel danger:@"trash" title:CLDLocalized(@"Delete folder", @"Удалить папку", @"フォルダを削除") detail:CLDLocalized(@"Chats stay in Inbox", @"Чаты останутся на месте", @"チャットは受信トレイに残ります") tap:^{
        if (!CLDAccountCurrent(account)) return;
        CLDUpdateFolder(fid, account, ^NSDictionary *(__unused NSDictionary *o) { return nil; });
        if ([gOpenFolder isEqual:fid]) gOpenFolder = nil;
        CLDRefreshInbox();
    }];
    [panel quiet:CLDLocalized(@"Close", @"Закрыть", @"閉じる") tap:nil];
    (void)from;
    CLDShowFolderPanel(panel, account);
}
static void CLDRename(NSString *fid) {
    CLDInboxAccount *account = CLDTrackInboxAccount();
    if (!account) return;
    NSDictionary *f = CLDFolder(fid);
    if (!f) return;
    CLDPanel *panel = [CLDPanel withTitle:CLDLocalized(@"Folder name", @"Название папки", @"フォルダ名")];
    UITextField *name = [panel field:CLDLocalized(@"Folder name", @"Название папки", @"フォルダ名") text:f[@"name"]];
    __weak CLDPanel *wp = panel;
    [panel primary:CLDLocalized(@"Save", @"Сохранить", @"保存") keepOpen:YES tap:^{
        if (!CLDAccountCurrent(account)) return;
        NSString *text = CLDFolderNameInput(name.text);
        if (!text) { [wp setError:CLDLocalized(@"Enter a name of up to 24 characters.", @"Введите название до 24 символов.", @"24文字以内で名前を入力してください。")]; return; }
        CLDUpdateFolder(fid, account, ^NSDictionary *(NSDictionary *o) { NSMutableDictionary *m = [o mutableCopy]; m[@"name"] = text; return m; });
        [wp close];
        [gBar setNeedsLayout];
    }];
    [panel quiet:CLDLocalized(@"Cancel", @"Отмена", @"キャンセル") tap:nil];
    CLDShowFolderPanel(panel, account);
}
static void CLDMembersPanel(NSString *fid) {
    CLDInboxAccount *account = CLDTrackInboxAccount();
    if (!account) return;
    NSDictionary *f = CLDFolder(fid);
    if (!f) return;
    NSArray<NSString *> *members = CLDMembers(fid);
    CLDPanel *panel = [CLDPanel withTitle:f[@"name"]];
    if (!members.count) [panel text:CLDLocalized(@"Hold a chat in Inbox to add it to this folder.", @"В папке нет чатов. Удерживайте диалог в списке и выберите «Добавить в папку».", @"受信トレイでチャットを長押しするとフォルダに追加できます。")];
    for (NSString *k in members) {
        NSString *shown = gChats[k][@"name"] ?: CLDStoredChatName(f, k);
        if (!shown.length) shown = CLDLocalized(@"Chat", @"Чат", @"チャット");
        [panel option:shown chosen:YES stay:NO tap:^{
            if (!CLDAccountCurrent(account)) return;
            CLDSetMembership(fid, k, nil, NO, account);
            CLDRefreshInbox();
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ if (CLDAccountCurrent(account)) CLDMembersPanel(fid); });
        }];
    }
    [panel item:@"person.badge.plus" title:CLDLocalized(@"Choose chats", @"Добавить чаты", @"チャットを選択") detail:CLDLocalized(@"From chats already loaded in Inbox", @"из тех, что уже видны во «Входящих»", @"受信トレイに表示されたチャットから選択") tap:^{ if (CLDAccountCurrent(account)) CLDComposeAll(fid, gBar); }];
    [panel quiet:CLDLocalized(@"Close", @"Закрыть", @"閉じる") tap:nil];
    CLDShowFolderPanel(panel, account);
}
static void CLDCompose(NSString *fid, UIView *from) { (void)from; CLDMembersPanel(fid); }
static void CLDComposeAll(NSString *fid, UIView *from) {
    CLDInboxAccount *account = CLDTrackInboxAccount();
    if (!account) return;
    NSDictionary *f = CLDFolder(fid);
    UIViewController *vc = CLDHostVC(from) ?: CLDTopVC();
    if (!f || !vc) return;
    NSMutableArray<NSString *> *keys = [NSMutableArray arrayWithArray:gChatOrder ?: @[]];
    for (NSString *k in CLDMembers(fid)) if (![keys containsObject:k]) [keys addObject:k];
    NSMutableArray *items = [NSMutableArray array], *states = [NSMutableArray array], *leads = [NSMutableArray array];
    NSArray *members = CLDMembers(fid);
    for (NSString *k in keys) {
        NSDictionary *c = gChats[k];
        [items addObject:c[@"name"] ?: CLDStoredChatName(f, k) ?: CLDLocalized(@"Chat", @"Чат", @"チャット")];
        [states addObject:@([members containsObject:k])];
        UIImageView *av = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 32, 32)];
        av.layer.cornerRadius = 16;
        av.clipsToBounds = YES;
        av.contentMode = UIViewContentModeScaleAspectFill;
        av.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.25];
        NSString *url = c[@"avatar"];
        if (url.length) { __weak UIImageView *w = av; CLDBadgeImage(url, ^(UIImage *img) {
            if (CLDAccountCurrent(account)) w.image = img;
        }); }
        [leads addObject:av];
    }
    CLDInboxAccount *previousPicker = gConstructingPicker;
    gConstructingPicker = account;
    @try {
        [CLDSheet showSwitchListFrom:vc title:CLDLocalized(@"Choose chats", @"Добавить чаты", @"チャットを選択") subtitle:f[@"name"] items:items leads:leads states:states
                       emptyText:CLDLocalized(@"Open Inbox and scroll to load chats into this list.", @"Открой «Входящие» и пролистай чаты, они появятся здесь.", @"受信トレイを開き、スクロールするとチャットが表示されます。") onToggle:^(NSInteger i, BOOL on) {
            if (!CLDAccountCurrent(account) || i < 0 || i >= (NSInteger)keys.count) return;
            NSString *k = keys[(NSUInteger)i];
            NSString *nm = items[(NSUInteger)i];
            CLDSetMembership(fid, k, nm, on, account);
            CLDRefreshInbox();
        }];
    } @finally { gConstructingPicker = previousPicker; }
}

BOOL CLDChatIsLocked(NSString *handle);
void CLDToggleChatLock(NSString *handle);
static const void *kTUXFolderKey = &kTUXFolderKey;

static BOOL CLDFolderMenuCurrent(CLDFolderMenuContext *context) {
    if (!context.section || !CLDAccountCurrent(context.account) || !CLDSectionActive(context.section)) return NO;
    return [objc_getAssociatedObject(context.section, kSectionUID) isEqualToString:context.account.uid];
}

static void CLDAddFolderToTUX(UIViewController *menu, BOOL reload) {
    CLDFolderMenuContext *context = gFolderMenu;
    if (!context || CACurrentMediaTime() - context.createdAt > 2.5 || !CLDFolderMenuCurrent(context)) {
        if (context == gFolderMenu) gFolderMenu = nil;
        return;
    }
    if (!menu.presentingViewController || objc_getAssociatedObject(menu, kTUXFolderKey)) return;
    Class ac = NSClassFromString(@"_TtC8TUXSwift13TUXMenuAction");
    SEL add = NSSelectorFromString(@"addAction:"), setTitle = NSSelectorFromString(@"setTitle:");
    SEL setHandler = NSSelectorFromString(@"setHandler:"), setLeft = NSSelectorFromString(@"setLeftImage:");
    if (!ac || ![menu respondsToSelector:add] || ![ac instancesRespondToSelector:setTitle] || ![ac instancesRespondToSelector:setHandler]) return;
    UIViewController *sourceVC = CLDSafeKV(context.section, @"viewController");
    if ([sourceVC isKindOfClass:UIViewController.class] &&
        menu.presentingViewController.viewIfLoaded.window != sourceVC.viewIfLoaded.window) return;
    gFolderMenu = nil;
    id action = [ac new];
    ((void (*)(id, SEL, id))objc_msgSend)(action, setTitle, CLDLocalized(@"Add to folder", @"Добавить в папку", @"フォルダに追加"));
    if ([action respondsToSelector:setLeft])
        ((void (*)(id, SEL, id))objc_msgSend)(action, setLeft, [[UIImage systemImageNamed:@"folder.badge.plus"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]);
    void (^tap)(id) = ^(__unused id item) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (CLDFolderMenuCurrent(context)) CLDFolderPick(context.key, context.name, context.account);
        });
    };
    ((void (*)(id, SEL, id))objc_msgSend)(action, setHandler, [tap copy]);
    ((void (*)(id, SEL, id))objc_msgSend)(menu, add, action);
    if (context.handle.length) {
        BOOL locked = CLDChatIsLocked(context.handle);
        id lock = [ac new];
        ((void (*)(id, SEL, id))objc_msgSend)(lock, setTitle, locked
            ? CLDLocalized(@"Unlock chat", @"Убрать пароль с чата", @"チャットのロックを解除")
            : CLDLocalized(@"Lock chat", @"Пароль на чат", @"チャットをロック"));
        if ([lock respondsToSelector:setLeft])
            ((void (*)(id, SEL, id))objc_msgSend)(lock, setLeft, [[UIImage systemImageNamed:locked ? @"lock.open" : @"lock"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]);
        void (^toggle)(id) = ^(__unused id item) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                if (CLDFolderMenuCurrent(context)) CLDToggleChatLock(context.handle);
            });
        };
        ((void (*)(id, SEL, id))objc_msgSend)(lock, setHandler, [toggle copy]);
        ((void (*)(id, SEL, id))objc_msgSend)(menu, add, lock);
    }
    objc_setAssociatedObject(menu, kTUXFolderKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    SEL refresh = NSSelectorFromString(@"reload");
    if (reload && [menu respondsToSelector:refresh]) ((void (*)(id, SEL))objc_msgSend)(menu, refresh);
}

%group FolderMenu
%hook AWEIMInboxDMSectionController
- (id)menuActionsFor:(id)chat {
    id original = %orig;
    @try {
        CLDInboxAccount *account = CLDTrackInboxAccount();
        if (!account || ![original isKindOfClass:NSArray.class] || ![(NSArray *)original count]) return original;
        NSArray<NSString *> *keys = CLDChatKeys(chat);
        if (!CLDAllowsInboxModel(self, chat, keys, account, NO)) return original;
        CLDNoteChat(chat, keys, account);
        NSString *key = CLDChatKey(chat);
        if (!key) return original;
        id user = CLDSafeKV(chat, @"peerUser");
        id nickname = CLDSafeKV(user, @"nickname");
        CLDFolderMenuContext *context = [CLDFolderMenuContext new];
        context.account = account;
        context.section = self;
        context.key = key;
        context.name = [nickname isKindOfClass:NSString.class] ? nickname : gChats[key][@"name"];
        context.createdAt = CACurrentMediaTime();
        for (NSString *field in @[@"uniqueID", @"customID", @"uniqueId"]) {
            id handle = CLDSafeKV(user, field);
            if ([handle isKindOfClass:NSString.class] && [handle length]) { context.handle = [handle lowercaseString]; break; }
        }
        id entry = CLDFolderMenuEntry([(NSArray *)original firstObject], context);
        if (entry) {
            gFolderMenu = nil;
            NSMutableArray *actions = [(NSArray *)original mutableCopy];
            [actions insertObject:entry atIndex:MIN((NSUInteger)3, actions.count)];
            return actions;
        }
        gFolderMenu = context;
    } @catch (__unused NSException *e) {}
    return original;
}
%end
%end

%group FolderTUX
%hook TUXMenu
- (void)viewDidLoad {
    @try { CLDAddFolderToTUX((UIViewController *)self, NO); } @catch (__unused NSException *e) {}
    %orig;
}
- (void)viewWillAppear:(BOOL)animated {
    @try { CLDAddFolderToTUX((UIViewController *)self, YES); } @catch (__unused NSException *e) {}
    %orig;
}
%end
%end

%group FolderPickerIsolation
%hook CLDSheet
+ (id)sheetWithTitle:(id)title subtitle:(id)subtitle fill:(id)fill {
    CLDSheet *sheet = %orig;
    CLDInboxAccount *account = NSThread.isMainThread ? gConstructingPicker : nil;
    if (sheet && account) {
        objc_setAssociatedObject(sheet, kPickerAccount, account, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gFolderPickers) gFolderPickers = [NSHashTable weakObjectsHashTable];
        [gFolderPickers addObject:sheet];
    }
    return sheet;
}
- (void)presentFrom:(id)host attempt:(int)attempt {
    CLDInboxAccount *account = objc_getAssociatedObject(self, kPickerAccount);
    if (account && !CLDAccountCurrent(account)) return;
    %orig;
}
%end
%end

%group FolderIdentity
%hook AWEUserService
- (void)updateCurrentUser:(id)user {
    NSString *expected = CLDInboxUserUID(user);
    if (NSThread.isMainThread && expected.length && [expected isEqualToString:gAccount.uid] &&
        !atomic_load(&gPendingIdentityUpdates)) {
        %orig;
        CLDTrackInboxAccount();
        return;
    }
    unsigned sequence = atomic_fetch_add(&gIdentitySequence, 1) + 1;
    atomic_fetch_add(&gPendingIdentityUpdates, 1);
    if (NSThread.isMainThread) CLDTrackInboxAccount();
    else dispatch_async(dispatch_get_main_queue(), ^{ if (atomic_load(&gPendingIdentityUpdates)) CLDTrackInboxAccount(); });
    @try { %orig; } @finally {
        void (^refresh)(void) = ^{
            if (sequence >= gLastIdentityUpdate) {
                gLastIdentityUpdate = sequence;
                gHasExpectedUID = YES;
                gExpectedUID = expected;
            }
            atomic_fetch_sub(&gPendingIdentityUpdates, 1);
            CLDTrackInboxAccount();
        };
        if (NSThread.isMainThread) refresh();
        else dispatch_async(dispatch_get_main_queue(), refresh);
    }
}
%end
%end

%ctor {
    if (CLDModDisabled()) return;
    Class dm = NSClassFromString(@"AWEIMInboxDMSectionController");
    Method size = dm ? class_getInstanceMethod(dm, NSSelectorFromString(@"sizeForItemAtIndex:model:collectionViewSize:")) : NULL;
    const char *enc = size ? method_getTypeEncoding(size) : NULL;
    Class cell = NSClassFromString(@"AWEIMInboxChatCollectionViewCell");
    Class bar = NSClassFromString(@"_TtC17TikTokIMImplSwift20DMInboxFilterBarCell");
    BOOL sizeOK = enc && strncmp(enc, "{CGSize", 7) == 0;
    if (!sizeOK || !cell || !bar) { CLDLog(@"chat folders: off (TikTok's inbox differs: size %d cell %d bar %d)", sizeOK, cell != nil, bar != nil); return; }
    %init(Folders);
    %init(FolderPickerIsolation);
    Class service = objc_getClass("AWEUserService");
    Method update = service ? class_getInstanceMethod(service, NSSelectorFromString(@"updateCurrentUser:")) : NULL;
    if (update && method_getNumberOfArguments(update) == 3) {
        char result[8] = {0}, argument[8] = {0};
        method_getReturnType(update, result, sizeof result);
        method_getArgumentType(update, 2, argument, sizeof argument);
        if (result[0] == 'v' && argument[0] == '@') { %init(FolderIdentity); }
    }
    NSNotificationCenter *events = NSNotificationCenter.defaultCenter;
    for (NSString *name in @[CLDSettingsDidChangeNotification, CLDDesignDidChangeNotification]) {
        [events addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *event) {
            if (!CLDControlInbox() && gAccount.unreadOnly) {
                gAccount.unreadOnly = NO;
                CLDRefreshInbox();
            }
            [gBar setNeedsLayout];
        }];
    }
    for (NSString *name in @[UIApplicationWillResignActiveNotification, UIApplicationDidBecomeActiveNotification]) {
        [events addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *event) {
            gInboxSuspended = [event.name isEqualToString:UIApplicationWillResignActiveNotification];
            CLDTrackInboxAccount();
        }];
    }
    Method mm = class_getInstanceMethod(dm, NSSelectorFromString(@"menuActionsFor:"));
    char mrt[4] = {0};
    if (mm) method_getReturnType(mm, mrt, sizeof mrt);
    if (mm && mrt[0] == '@' && method_getNumberOfArguments(mm) == 3) {
        %init(FolderMenu);
        Class tux = NSClassFromString(@"_TtC8TUXSwift7TUXMenu");
        if (tux && [tux isSubclassOfClass:UIViewController.class]) %init(FolderTUX, TUXMenu = tux);
    }
    %init(Bar, DMInboxFilterBarCell = bar);
    Class tabCell = NSClassFromString(@"_TtC17TikTokIMImplSwift20DMInboxFilterTabCell");
    if (tabCell) %init(BarTab, DMInboxFilterTabCell = tabCell);
    if (class_getInstanceMethod(bar, @selector(collectionView:didSelectItemAtIndexPath:))) %init(BarSelect, DMInboxFilterBarCell = bar);
    CLDLog(@"chat folders: on");
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
