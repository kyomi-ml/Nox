// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDShareCleanCore.h"
#include <stdbool.h>
#include <string.h>

static unsigned char CLDLowerASCII(unsigned char c) {
    return c >= 'A' && c <= 'Z' ? (unsigned char)(c + ('a' - 'A')) : c;
}

static bool CLDASCIIEqual(const char *value, size_t length, const char *literal) {
    if (strlen(literal) != length) return false;
    for (size_t i = 0; i < length; i++)
        if (CLDLowerASCII((unsigned char)value[i]) != (unsigned char)literal[i]) return false;
    return true;
}

static bool CLDASCIIStartsWith(const char *value, size_t length, const char *prefix) {
    size_t bytes = strlen(prefix);
    return length >= bytes && CLDASCIIEqual(value, bytes, prefix);
}

static bool CLDIsContentID(const char *p, const char *end) {
    size_t length = (size_t)(end - p);
    if (length < 6 || length > 25) return false;
    for (; p < end; p++) if (*p < '0' || *p > '9') return false;
    return true;
}

static bool CLDPublicTikTokPath(const char *path, const char *end) {
    if (path == end || *path++ != '/') return false;
    if (path < end && end[-1] == '/') end--;
    if (path == end) return false;
    bool hasHandle = *path == '@';
    if (hasHandle) {
        const char *handle = ++path;
        while (path < end && *path != '/') {
            unsigned char c = CLDLowerASCII((unsigned char)*path++);
            if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '.')) return false;
        }
        if (path == handle) return false;
        if (path == end) return true;
        path++;
    }
    const char *edge = memchr(path, '/', (size_t)(end - path));
    if (!edge || edge + 1 == end) return false;
    const char *value = edge + 1;
    size_t typeLength = (size_t)(edge - path);
    if (CLDASCIIEqual(path, typeLength, "video") || CLDASCIIEqual(path, typeLength, "photo"))
        return CLDIsContentID(value, end);
    if (CLDASCIIEqual(path, typeLength, "v")) {
        if ((size_t)(end - value) > 5 && CLDASCIIEqual(end - 5, 5, ".html")) end -= 5;
        return CLDIsContentID(value, end);
    }
    if (hasHandle || memchr(value, '/', (size_t)(end - value))) return false;
    if (CLDASCIIEqual(path, typeLength, "tag")) return true;
    if (!CLDASCIIEqual(path, typeLength, "music")) return false;
    const char *lastDash = NULL;
    for (const char *p = value; p < end; p++) if (*p == '-') lastDash = p;
    return lastDash && CLDIsContentID(lastDash + 1, end);
}

static int CLDHexValue(unsigned char c) {
    c = CLDLowerASCII(c);
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return -1;
}

typedef enum { CLDQueryKeep, CLDQueryRemove, CLDQueryProtect } CLDQueryRule;

static CLDQueryRule CLDParameterRule(const char *start, const char *end) {
    char name[48];
    size_t count = 0;
    while (start < end && *start != '=') {
        if (count + 1 >= sizeof name) return CLDQueryKeep;
        unsigned char c = (unsigned char)*start++;
        if (c == '%') {
            if (end - start < 2) return CLDQueryKeep;
            int hi = CLDHexValue((unsigned char)start[0]), lo = CLDHexValue((unsigned char)start[1]);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            if (hi < 0 || lo < 0) return CLDQueryKeep;
            c = (unsigned char)(16 * hi + lo);
            start += 2;
        }
        c = CLDLowerASCII(c);
        if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-')) return CLDQueryKeep;
        name[count++] = (char)c;
    }
    name[count] = '\0';
    static const char *const protect[] = {
        "sign", "signature", "_signature", "sig", "hmac", "hash", "checksum", "enable_checksum",
        "x-bogus", "x-gnarly", "token", "share_token", "sessionid", "ms_token", "mstoken", "ticket",
        "x-amz-signature", "auth", "verifyfp",
    };
    static const char *const remove[] = {
        "_t", "_r", "is_from_webapp", "sender_device", "share_app_id", "share_link_id",
        "sender_web_id", "social_sharing", "tt_from", "utm_campaign", "utm_content",
        "utm_creative_format", "utm_id", "utm_marketing_tactic", "utm_medium", "utm_source",
        "utm_source_platform", "utm_term",
    };
    for (size_t i = 0; i < sizeof protect / sizeof *protect; i++)
        if (!strcmp(name, protect[i])) return CLDQueryProtect;
    for (size_t i = 0; i < sizeof remove / sizeof *remove; i++)
        if (!strcmp(name, remove[i])) return CLDQueryRemove;
    return CLDQueryKeep;
}

size_t CLDShareCleanURLBytes(const char *source, size_t length, char *output, size_t capacity) {
    if (!source || !output || !length || length >= capacity || length > 16384) return 0;
    size_t scheme;
    if (CLDASCIIStartsWith(source, length, "https://")) scheme = 8;
    else if (CLDASCIIStartsWith(source, length, "http://")) scheme = 7;
    else return 0;
    for (size_t i = scheme; i < length; i++) {
        unsigned char c = (unsigned char)source[i];
        if (c <= 0x20 || c == 0x7f || c == '\\') return 0;
    }
    const char *end = source + length;
    const char *host = source + scheme;
    const char *path = host;
    while (path < end && *path != '/' && *path != '?' && *path != '#') path++;
    size_t hostLength = (size_t)(path - host);
    if (!(CLDASCIIEqual(host, hostLength, "tiktok.com") || CLDASCIIEqual(host, hostLength, "www.tiktok.com") ||
          CLDASCIIEqual(host, hostLength, "m.tiktok.com"))) return 0;
    const char *query = path;
    while (query < end && *query != '?' && *query != '#') query++;
    if (query == end || *query != '?' || !CLDPublicTikTokPath(path, query)) return 0;
    const char *last = query + 1;
    while (last < end && *last != '#') {
        if (*last == ';') return 0;
        last++;
    }

    size_t removed = 0, written = (size_t)(query - source);
    memcpy(output, source, written);
    bool wroteParameter = false;
    const char *parameter = query + 1;
    for (;;) {
        const char *next = parameter;
        while (next < last && *next != '&') next++;
        CLDQueryRule rule = CLDParameterRule(parameter, next);
        if (rule == CLDQueryProtect) return 0;
        if (rule == CLDQueryRemove) removed++;
        else {
            output[written++] = wroteParameter ? '&' : '?';
            size_t bytes = (size_t)(next - parameter);
            memcpy(output + written, parameter, bytes);
            written += bytes;
            wroteParameter = true;
        }
        if (next == last) break;
        parameter = next + 1;
    }
    if (!removed) return 0;
    size_t fragment = (size_t)(end - last);
    memcpy(output + written, last, fragment);
    output[written + fragment] = '\0';
    return removed;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
