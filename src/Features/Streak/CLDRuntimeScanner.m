// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDRuntimeScanner.h"
#import <objc/runtime.h>

static const struct {
    const char *cls;
    const char *sel;
    BOOL meta;
} kAPI[] = {
    {"HTSServiceCenter", "defaultCenter", YES},
    {"HTSServiceCenter", "getProtocolService:", NO},
    {"AWEStreakManager", "sharedInstance", YES},
    {"AWEStreakManager", "p_conversationIDForUniqueID:", YES},
    {"AWEStreakManager", "p_peerUIDForConversationID:", YES},
    {"AWEStreakManager", "syncGetStreakModelWithConversationID:", NO},
    {"AWEStreakManager", "asyncGetStreakModelWithConversationID:completion:", NO},
    {"AWEStreakManager", "fetchStreakInfoWithConversationIDs:completion:", NO},
    {"AWEStreakManager", "streakModelsDidUpdateAfterAllFetched:", NO},
    {"AWEStreakManager", "didLoadAllConversations:", NO},

    {"AWEStreakModel", "days", NO},
    {"AWEStreakModel", "isEmptyModel", NO},
    {"AWEStreakModel", "status", NO},
    {"AWEStreakModel", "p_statusString", NO},
    {"AWEStreakModel", "endAtTime", NO},
    {"AWEStreakModel", "endTime", NO},
    {"AWEStreakModel", "expireTimeForStreakContinue", NO},
    {"AWEStreakModel", "remindAtTime", NO},
    {"AWEStreakModel", "expireTimeForStreakRemind", NO},
    {"AWEStreakModel", "activeStartTime", NO},
    {"AWEStreakModel", "selfTimestamp", NO},
    {"AWEStreakModel", "peerTimestamp", NO},
    {"AWEStreakModel", "otherTimestamp", NO},

    {"AWEIMInboxDataManager", "sharedInstance", YES},
    {"AWEIMInboxDataManager", "getAllChatModels", NO},
    {"AWEIMInboxDataManager", "loadMoreConversationsWithCompletion:", NO},
    {"AWEIMInboxDataManager", "setHasFetchedChatList:", NO},
    {"AWEIMCoreConversationUtil", "conversationCache", YES},
    {"TIMOConversationDataSource", "allConversations", NO},

    {"AWEIMSendMessageController", "sharedInstance", YES},
    {"AWEIMSendMessageController", "sendMessage:conversation:", NO},
    {"AWEIMSendMessageController", "p_sendMessage:toConversation:sentMessageDict:", NO},
    {"AWEIMStickerMessage", "setStickerID:", NO},
    {"AWEIMStickerMessage", "setEmoticonModel:", NO},
    {"AWEIMEmoticonDataManager", "sharedInstance", YES},
    {"AWEIMTextMessage", "setContent:", NO},
    {"AWEIMTextMessageContent", "initWithText:", NO},

    {"AWEAccountManager", "sharedInstance", YES},
    {"AWEIMUserManager", "sharedInstance", YES}
};

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
NSString *CLDRuntimeDiagnosticReport(void) {
    NSMutableString *report = [NSMutableString string];
    for (size_t i = 0; i < sizeof(kAPI) / sizeof(*kAPI); i++) {
        Class cls = objc_getClass(kAPI[i].cls);
        SEL selector = sel_registerName(kAPI[i].sel);
        Method method = cls ? (kAPI[i].meta ? class_getClassMethod(cls, selector) : class_getInstanceMethod(cls, selector)) : NULL;
        const char *encoding = method ? method_getTypeEncoding(method) : (cls ? "missing method" : "missing class");
        [report appendFormat:@"%c[%s %s]  %s\n", kAPI[i].meta ? '+' : '-', kAPI[i].cls, kAPI[i].sel, encoding ?: "?"];
    }

    Protocol *service = objc_getProtocol("TTKIMContactStreakService");
    SEL list = sel_registerName("allStreakUniqueIDsForSingleChatWithLimitCount:");
    struct objc_method_description description = {0};
    if (service) {
        description = protocol_getMethodDescription(service, list, YES, YES);
        if (!description.name) description = protocol_getMethodDescription(service, list, NO, YES);
    }
    [report appendFormat:@"<TTKIMContactStreakService> %s  %s\n",
                         sel_getName(list), description.types ?: (service ? "missing method" : "missing protocol")];
    return report;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
