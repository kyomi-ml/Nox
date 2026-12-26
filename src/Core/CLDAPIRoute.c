// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDAPIRoute.h"
#include <string.h>

static const char kDigits[] = "0123456789";
static const char kPartyAlphabet[] = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

static bool CLDMatchesOriginPart(const char *value, const char *expected) {
    if (!value) return false;
    while (*value && *expected) {
        unsigned char character = (unsigned char)*value++;
        if (character >= 'A' && character <= 'Z') character += 'a' - 'A';
        if (character != (unsigned char)*expected++) return false;
    }
    return *value == *expected;
}

static bool CLDListedPath(const char *path, const char *const *routes, size_t count) {
    for (size_t i = 0; i < count; ++i) {
        if (strcmp(path, routes[i]) == 0) return true;
    }
    return false;
}

static const char *CLDPathSuffix(const char *path, const char *prefix) {
    size_t length = strlen(prefix);
    return strncmp(path, prefix, length) == 0 ? path + length : NULL;
}

static const char *CLDAfterUID(const char *path, const char *prefix) {
    const char *value = CLDPathSuffix(path, prefix);
    if (!value) return NULL;
    size_t length = strspn(value, kDigits);
    return length > 0 && length <= 30 ? value + length : NULL;
}

static bool CLDMatchesToken(const char *value, const char *alphabet, size_t length) {
    return value && strspn(value, alphabet) == length && !value[length];
}

static bool CLDReadPath(const char *path) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    static const char *const exact[] = {
        "/release", "/versions/status.json", "/badges.json", "/me.json", "/rec.json",
        "/verify.json", "/tg.json", "/profile-extras.json", "/chat/messages",
    };
    if (CLDListedPath(path, exact, sizeof exact / sizeof *exact)) return true;
    if (CLDMatchesToken(CLDPathSuffix(path, "/party/"), kPartyAlphabet, 6)) return true;
    if (CLDMatchesToken(CLDPathSuffix(path, "/community/themes/"), "0123456789ABCDEF", 10)) return true;
    const char *backup = CLDAfterUID(path, "/account/backup/");
    if (!backup) return false;
    if (!*backup || strcmp(backup, "/history") == 0) return true;
    return CLDMatchesToken(CLDPathSuffix(backup, "/history/"), "0123456789abcdef", 32);
}

static bool CLDPostPath(const char *path) {
    static const char *const exact[] = {
        "/release/qa", "/release/stability", "/reports", "/profile-extras", "/chat/messages",
        "/party/create", "/party/sync", "/party/claim", "/community/themes",
        "/account/login/cancel", "/account/login/confirm", "/account/refresh",
        "/account/tg/visibility", "/account/telegram",
        "/account/backup", "/account/redeem",
    };
    if (CLDListedPath(path, exact, sizeof exact / sizeof *exact)) return true;
    const char *verify = CLDAfterUID(path, "/verify/");
    return verify && (!*verify || strcmp(verify, "/check") == 0);
}

CLDAPIRoute CLDAPIRouteClassify(const char *scheme, const char *host, unsigned port,
                               const char *percentEncodedPath, const char *method, bool hasUserInfo) {
    if (!percentEncodedPath || !method || hasUserInfo || port != 60000 ||
        !CLDMatchesOriginPart(scheme, "https") || !CLDMatchesOriginPart(host, "api.yukihoshi.online"))
        return CLDAPIRouteDirect;

    // Only the explicit API methods use the relay. The same origin also serves user media and QA archives.
    if (strcmp(method, "GET") == 0 && CLDReadPath(percentEncodedPath)) return CLDAPIRouteRead;
    if (strcmp(method, "POST") == 0 && CLDPostPath(percentEncodedPath)) return CLDAPIRouteWrite;
    if (strcmp(method, "PUT") == 0) {
        const char *me = CLDAfterUID(percentEncodedPath, "/me/");
        if (me && !*me) return CLDAPIRouteWrite;
    }
    return CLDAPIRouteDirect;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
