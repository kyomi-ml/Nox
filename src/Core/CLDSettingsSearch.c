// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDSettingsSearch.h"
#include <string.h>

bool CLDSettingsSearchMatches(const char *query, const char *text) {
    if (!query || !*query) return true;
    if (!text || !*text) return false;
    while (*query) {
        size_t length = strcspn(query, " ");
        if (length) {
            const char *match = strchr(text, *query);
            while (match && strncmp(match, query, length) != 0) match = strchr(match + 1, *query);
            if (!match) return false;
        }
        query += length;
        if (*query == ' ') query++;
    }
    return true;
}

static bool wordStarts(const char *query, const char *text, bool whole) {
    if (!text || !*text) return false;
    while (*query) {
        size_t len = strcspn(query, " ");
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        if (len) {
            const char *p = text;
            do {
                if (!strncmp(p, query, len) && (!whole || !p[len] || p[len] == ' ')) break;
                p = strchr(p, ' ');
                if (p) p++;
            } while (p);
            if (!p) return false;
        }
        query += len;
        if (*query) query++;
    }
    return true;
}

int CLDSettingsSearchRank(const char *query, const char *titles, const char *fields) {
    if (!query || !*query) return 0;
    if (wordStarts(query, titles, true)) return 0;
    if (wordStarts(query, titles, false)) return 1;
    if (CLDSettingsSearchMatches(query, titles)) return 2;
    if (wordStarts(query, fields, false)) return 3;
    return CLDSettingsSearchMatches(query, fields) ? 4 : -1;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
