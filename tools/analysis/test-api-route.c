// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDAPIRoute.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    static const struct {
        const char *method;
        const char *path;
        CLDAPIRoute route;
    } cases[] = {
        {"GET", "/release", CLDAPIRouteRead},
        {"GET", "/versions/status.json", CLDAPIRouteRead},
        {"GET", "/badges.json", CLDAPIRouteRead},
        {"GET", "/me.json", CLDAPIRouteRead},
        {"GET", "/rec.json", CLDAPIRouteRead},
        {"GET", "/verify.json", CLDAPIRouteRead},
        {"GET", "/tg.json", CLDAPIRouteRead},
        {"GET", "/profile-extras.json", CLDAPIRouteRead},
        {"GET", "/chat/messages", CLDAPIRouteRead},
        {"GET", "/party/WV66CE", CLDAPIRouteRead},
        {"GET", "/community/themes/ABCD123456", CLDAPIRouteRead},
        {"GET", "/account/backup/123", CLDAPIRouteRead},
        {"GET", "/account/backup/123/history", CLDAPIRouteRead},
        {"GET", "/account/backup/123/history/0123456789abcdef0123456789abcdef", CLDAPIRouteRead},

        {"POST", "/reports", CLDAPIRouteWrite},
        {"POST", "/release/qa", CLDAPIRouteWrite},
        {"POST", "/release/stability", CLDAPIRouteWrite},
        {"POST", "/profile-extras", CLDAPIRouteWrite},
        {"POST", "/chat/messages", CLDAPIRouteWrite},
        {"POST", "/party/create", CLDAPIRouteWrite},
        {"POST", "/party/sync", CLDAPIRouteWrite},
        {"POST", "/party/claim", CLDAPIRouteWrite},
        {"POST", "/community/themes", CLDAPIRouteWrite},
        {"POST", "/account/login/cancel", CLDAPIRouteWrite},
        {"POST", "/account/login/confirm", CLDAPIRouteWrite},
        {"POST", "/account/refresh", CLDAPIRouteWrite},
        {"POST", "/account/tg/visibility", CLDAPIRouteWrite},
        {"POST", "/account/telegram", CLDAPIRouteWrite},
        {"POST", "/account/backup", CLDAPIRouteWrite},
        {"POST", "/account/redeem", CLDAPIRouteWrite},
        {"POST", "/verify/123", CLDAPIRouteWrite},
        {"POST", "/verify/123/check", CLDAPIRouteWrite},
        {"PUT", "/me/123", CLDAPIRouteWrite},

        {"GET", "/", CLDAPIRouteDirect},
        {"GET", "/release/qa/download/cc-202", CLDAPIRouteDirect},
        {"GET", "/files/KyoTok_1.0.0_cc-202.ipa", CLDAPIRouteDirect},
        {"GET", "/img/frame-123.png", CLDAPIRouteDirect},
        {"GET", "/account/avatar/123-124.jpg", CLDAPIRouteDirect},
        {"PUT", "/img/frame-123.png", CLDAPIRouteDirect},
        {"PUT", "/badges.json", CLDAPIRouteDirect},
        {"PUT", "/rec/123", CLDAPIRouteDirect},
        {"DELETE", "/sec/123", CLDAPIRouteDirect},
        {"POST", "/rebind/123", CLDAPIRouteDirect},
        {"POST", "/release/control", CLDAPIRouteDirect},
        {"POST", "/account/bot/gifts", CLDAPIRouteDirect},
        {"POST", "/account/tg/send-video", CLDAPIRouteDirect},
        {"GET", "/release/", CLDAPIRouteDirect},
        {"GET", "/release?path-includes-query", CLDAPIRouteDirect},
        {"GET", "/%72elease", CLDAPIRouteDirect},
        {"GET", "//release", CLDAPIRouteDirect},
        {"GET", "/x/../release", CLDAPIRouteDirect},
        {"GET", "/party/WV66CEF", CLDAPIRouteDirect},
        {"GET", "/party/ABCIO1", CLDAPIRouteDirect},
        {"GET", "/community/themes/ABCD12345G", CLDAPIRouteDirect},
        {"GET", "/account/backup/123/history/0123456789ABCDEF0123456789ABCDEF", CLDAPIRouteDirect},
        {"POST", "/verify/1234567890123456789012345678901/check", CLDAPIRouteDirect},
        {"POST", "/verify/123%2Fcheck", CLDAPIRouteDirect},
        {"PUT", "/me/123/", CLDAPIRouteDirect},
        {"DELETE", "/release", CLDAPIRouteDirect},
        {"POST", "/release", CLDAPIRouteDirect},
        {"GET", "/reports", CLDAPIRouteDirect},
        {"HEAD", "/release", CLDAPIRouteDirect},
    };

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    for (size_t i = 0; i < sizeof cases / sizeof *cases; ++i) {
        CLDAPIRoute actual = CLDAPIRouteClassify("https", "api.yukihoshi.online", 60000,
              cases[i].path, cases[i].method, false);
        if (actual != cases[i].route) fprintf(stderr, "Route mismatch: %s %s\n", cases[i].method, cases[i].path);
        assert(actual == cases[i].route);
    }
    assert(CLDAPIRouteClassify("HTTPS", "API.YUKIHOSHI.ONLINE", 60000, "/release", "GET", false) == CLDAPIRouteRead);
    assert(CLDAPIRouteClassify("https", "api.yukihoshi.online", 60000, "/release", "GET", true) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("https", "api.yukihoshi.online", 443, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("https", "api.yukihoshi.online", 0, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("https", "api.yukihoshi.online.", 60000, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("https", "api.yukihoshi.online.example", 60000, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("https", "tt.yukihoshi.online", 60000, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("https", "192.0.2.1", 60000, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify("http", "api.yukihoshi.online", 60000, "/release", "GET", false) == CLDAPIRouteDirect);
    assert(CLDAPIRouteClassify(NULL, NULL, 60000, NULL, NULL, false) == CLDAPIRouteDirect);
    puts("KyoTok API route: eligible reads and writes plus direct-only origins, downloads, media and admin passed");
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
