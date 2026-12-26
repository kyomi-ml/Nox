// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import "CLDRebind.h"
#import "CLDLogger.h"

extern NSString *CLDInstalledBundleID(void);

static OSStatus (*gCopy)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*gAdd)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*gUpdate)(CFDictionaryRef, CFDictionaryRef);
static OSStatus (*gDelete)(CFDictionaryRef);

static BOOL gLog = YES;

static int gTraceN = 0;
static NSString *CLDKCStr(CFDictionaryRef q, CFStringRef key) {
    if (!q) return @"-";
    CFTypeRef v = CFDictionaryGetValue(q, key);
    if (!v || CFGetTypeID(v) != CFStringGetTypeID()) return @"-";
    NSString *str = (__bridge NSString *)v;
    return str.length > 48 ? [[str substringToIndex:48] stringByAppendingString:@"…"] : str;
}
void CLDKeychainTraceRearm(void) { gTraceN = 0; CLDLog(@"kc: account switch — keychain trace on again"); }
static void CLDKCTrace(const char *fn, CFDictionaryRef q, OSStatus first, OSStatus final) {
    if (gTraceN >= 80) return;
    gTraceN++;
    CLDLog(@"kc %s class=%@ svc=%@ group=%@ → %d%@", fn, CLDKCStr(q, kSecClass), CLDKCStr(q, kSecAttrService),
           CLDKCStr(q, kSecAttrAccessGroup), (int)first, final != first ? [NSString stringWithFormat:@" → %d", (int)final] : @"");
}
static void CLDKCNote(const char *fn, OSStatus first, OSStatus second) {
    static int n = 0;
    if (!gLog || n >= 20) return;
    n++;
    CLDLog(@"keychain: %s %d → stripped group → %d", fn, (int)first, (int)second);
}

static CFDictionaryRef CLDStripGroup(CFDictionaryRef query) {
    if (!query || !CFDictionaryContainsKey(query, kSecAttrAccessGroup)) return NULL;
    CFMutableDictionaryRef m = CFDictionaryCreateMutableCopy(NULL, 0, query);
    CFDictionaryRemoveValue(m, kSecAttrAccessGroup);
    return m;
}

static BOOL CLDGroupFail(OSStatus s) {
    return s == errSecMissingEntitlement || s == errSecParam || s == errSecNoAccessForItem;
}

static BOOL gStripAlways = NO;

static OSStatus CLDCopy(CFDictionaryRef query, CFTypeRef *result) {
    CFDictionaryRef pre = gStripAlways ? CLDStripGroup(query) : NULL;
    OSStatus s = gCopy(pre ? pre : query, result);
    if (pre) CFRelease(pre);
    if (!CLDGroupFail(s) || pre) { CLDKCTrace("Copy", query, s, s); return s; }
    CFDictionaryRef q = CLDStripGroup(query);
    if (!q) { CLDKCTrace("Copy", query, s, s); return s; }
    OSStatus s2 = gCopy(q, result);
    CLDKCNote("CopyMatching", s, s2);
    CFRelease(q);
    OSStatus out = s2 == errSecSuccess ? s2 : s;
    CLDKCTrace("Copy", query, s, s2);
    return out;
}

static OSStatus CLDAdd(CFDictionaryRef attrs, CFTypeRef *result) {
    CFDictionaryRef pre = gStripAlways ? CLDStripGroup(attrs) : NULL;
    OSStatus s = gAdd(pre ? pre : attrs, result);
    if (pre) CFRelease(pre);
    if (!CLDGroupFail(s) || pre) { CLDKCTrace("Add", attrs, s, s); return s; }
    CFDictionaryRef q = CLDStripGroup(attrs);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    if (!q) { CLDKCTrace("Add", attrs, s, s); return s; }
    OSStatus s2 = gAdd(q, result);
    CLDKCNote("Add", s, s2);
    CFRelease(q);
    CLDKCTrace("Add", attrs, s, s2);
    return s2 == errSecSuccess || s2 == errSecDuplicateItem ? s2 : s;
}

static OSStatus CLDUpdate(CFDictionaryRef query, CFDictionaryRef attrs) {
    CFDictionaryRef pre = gStripAlways ? CLDStripGroup(query) : NULL;
    OSStatus s = gUpdate(pre ? pre : query, attrs);
    if (pre) CFRelease(pre);
    if (!CLDGroupFail(s) || pre) { CLDKCTrace("Update", query, s, s); return s; }
    CFDictionaryRef q = CLDStripGroup(query);
    if (!q) { CLDKCTrace("Update", query, s, s); return s; }
    OSStatus s2 = gUpdate(q, attrs);
    CLDKCNote("Update", s, s2);
    CFRelease(q);
    CLDKCTrace("Update", query, s, s2);
    return s2 == errSecSuccess ? s2 : s;
}

static OSStatus CLDDelete(CFDictionaryRef query) {
    CFDictionaryRef pre = gStripAlways ? CLDStripGroup(query) : NULL;
    OSStatus s = gDelete(pre ? pre : query);
    if (pre) CFRelease(pre);
    if (!CLDGroupFail(s) || pre) { CLDKCTrace("Delete", query, s, s); return s; }
    CFDictionaryRef q = CLDStripGroup(query);
    if (!q) { CLDKCTrace("Delete", query, s, s); return s; }
    OSStatus s2 = gDelete(q);
    CLDKCNote("Delete", s, s2);
    CFRelease(q);
    CLDKCTrace("Delete", query, s, s2);
    return s2 == errSecSuccess || s2 == errSecItemNotFound ? s2 : s;
}

void CLDKeychainFixInit(void) {
    const char *app = [NSBundle.mainBundle.bundlePath fileSystemRepresentation];
    CLDRebinding rb[] = {
        { "SecItemCopyMatching", (void *)CLDCopy,   (void **)&gCopy },
        { "SecItemAdd",          (void *)CLDAdd,    (void **)&gAdd },
        { "SecItemUpdate",       (void *)CLDUpdate, (void **)&gUpdate },
        { "SecItemDelete",       (void *)CLDDelete, (void **)&gDelete },
    };
    int n = CLDRebindSymbols(rb, sizeof rb / sizeof rb[0], app, "KyoTok.dylib");
    if (!gCopy)   gCopy   = (void *)SecItemCopyMatching;
    if (!gAdd)    gAdd    = (void *)SecItemAdd;
    if (!gUpdate) gUpdate = (void *)SecItemUpdate;
    if (!gDelete) gDelete = (void *)SecItemDelete;
    CLDLog(@"keychain fix: rebound %d SecItem slots (fallback on -34018, strips access group)", n);
    NSDictionary *probe = @{ (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                             (__bridge id)kSecAttrService: @"kyotok.identity.probe",
                             (__bridge id)kSecAttrAccount: @"probe",
                             (__bridge id)kSecValueData: [@"1" dataUsingEncoding:NSUTF8StringEncoding],
                             (__bridge id)kSecReturnAttributes: @YES };
    CFTypeRef attrs = NULL;
    OSStatus ps = gAdd((__bridge CFDictionaryRef)probe, &attrs);
    if (ps == errSecDuplicateItem) {
        NSDictionary *q = @{ (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                             (__bridge id)kSecAttrService: @"kyotok.identity.probe",
                             (__bridge id)kSecReturnAttributes: @YES };
        ps = gCopy((__bridge CFDictionaryRef)q, &attrs);
    }
    NSString *group = attrs ? ((__bridge NSDictionary *)attrs)[(__bridge id)kSecAttrAccessGroup] : nil;
    if (attrs) CFRelease(attrs);
    gStripAlways = ![group hasPrefix:@"MJ797D8U6F."];
    CLDLog(@"identity: bundle id %@, default keychain group %@ (probe %d)%@ — %@", CLDInstalledBundleID() ?: NSBundle.mainBundle.bundleIdentifier,
           group ?: @"?", (int)ps, [group hasPrefix:@"MJ797D8U6F."] ? @" — original TikTok team" : @" — re-signed (another team)",
           gStripAlways ? @"stripping ByteDance keychain group on all calls" : @"keeping original keychain group");
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
