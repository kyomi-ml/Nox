// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#include <stdbool.h>
#include <stdint.h>

// A frame belongs to the account in a live model, never to an image URL.
static inline uint64_t CLDFrameParseUID(const char *text) {
    if (!text || *text < '1' || *text > '9') return 0;
    uint64_t value = 0;
    for (const char *p = text; *p; ++p) {
        if (*p < '0' || *p > '9') return 0;
        uint64_t digit = (uint64_t)(*p - '0');
        if (value > (UINT64_MAX - digit) / 10) return 0;
        value = value * 10 + digit;
    }
    return value;
}

typedef struct {
    uint64_t model;
    uint64_t profile;
    uint64_t page;
    uint64_t account;
    bool profileView;
    bool otherPage;
    bool homePage;
} CLDFrameIdentity;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static inline uint64_t CLDFrameResolve(CLDFrameIdentity identity) {
    if (!identity.profileView) return identity.model;
    if (!identity.profile) return 0;
    if (identity.model && identity.model != identity.profile) return 0;
    if (identity.page && identity.page != identity.profile) return 0;
    if (identity.homePage && identity.account != identity.profile) return 0;
    if (identity.otherPage && identity.account == identity.profile) return 0;
    return identity.profile;
}

static inline bool CLDFrameMayRetain(uint64_t bound, uint64_t live, bool sameImage, bool sameHost) {
    return bound && bound == live && sameImage && sameHost;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
