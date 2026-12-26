// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDLoc.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/lock.h>
#import "CLDSettings.h"
#include "CLDLocTable.h"

NSNotificationName const CLDLanguageDidChangeNotification = @"CLDLanguageDidChangeNotification";
static os_unfair_lock gCLDLanguageLock = OS_UNFAIR_LOCK_INIT;
static NSString *gCLDNativeLanguage;

static NSString *CLDSupportedLanguage(NSString *code) {
    if (![code isKindOfClass:NSString.class]) return nil;
    NSString *value = [code stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *base = [[value.lowercaseString componentsSeparatedByCharactersInSet:
                      [NSCharacterSet characterSetWithCharactersInString:@"-_"]] firstObject];
    if ([base isEqualToString:@"ja"] || [base isEqualToString:@"jpn"]) return @"ja";
    if ([base isEqualToString:@"ru"] || [base isEqualToString:@"rus"]) return @"ru";
    if ([base isEqualToString:@"en"] || [base isEqualToString:@"eng"]) return @"en";
    return nil;
}

static NSString *CLDSystemLanguage(void) {
    for (NSString *value in NSLocale.preferredLanguages) {
        NSString *candidate = CLDSupportedLanguage(value);
        if (candidate) return candidate;
    }
    return @"en";
}

NSString *CLDPreferredLanguageMode(void) {
    return CLDSupportedLanguage([CLDSettings.shared objectForKey:@"app.language"]) ?: @"auto";
}

NSString *CLDLang(void) {
    NSString *mode = CLDPreferredLanguageMode();
    if (![mode isEqualToString:@"auto"]) return mode;
    os_unfair_lock_lock(&gCLDLanguageLock);
    NSString *native = gCLDNativeLanguage;
    os_unfair_lock_unlock(&gCLDLanguageLock);
    return native ?: CLDSystemLanguage();
}

static BOOL CLDLanguageObjectAccessor(Method method) {
    char encoding[16] = {0};
    if (!method || method_getNumberOfArguments(method) != 2) return NO;
    method_getReturnType(method, encoding, sizeof encoding);
    return encoding[0] == '@';
}

static NSString *CLDReadTikTokLanguage(void) {
    @try {
        Class managerClass = NSClassFromString(@"AWELanguageManager");
        SEL shared = NSSelectorFromString(@"sharedInstance");
        SEL current = NSSelectorFromString(@"currentLanguage");
        if (!CLDLanguageObjectAccessor(class_getClassMethod(managerClass, shared))) return nil;
        id manager = ((id (*)(id, SEL))objc_msgSend)(managerClass, shared);
        if (!CLDLanguageObjectAccessor(class_getInstanceMethod(object_getClass(manager), current))) return nil;
        return CLDSupportedLanguage(((id (*)(id, SEL))objc_msgSend)(manager, current));
    } @catch (__unused NSException *error) { return nil; }
}

void CLDRefreshLanguage(void) {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ CLDRefreshLanguage(); });
        return;
    }
    UIApplication *app = UIApplication.sharedApplication;
    if (app.applicationState != UIApplicationStateBackground && app.connectedScenes.count) {
        NSString *native = CLDReadTikTokLanguage();
        os_unfair_lock_lock(&gCLDLanguageLock);
        gCLDNativeLanguage = native;
        os_unfair_lock_unlock(&gCLDLanguageLock);
    }
    static NSString *last;
    NSString *language = CLDLang();
    if ([last isEqualToString:language]) return;
    BOOL changed = last != nil;
    last = language;
    if (changed) [NSNotificationCenter.defaultCenter postNotificationName:CLDLanguageDidChangeNotification object:nil];
}

void CLDLocalizationStart(void) {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNotificationName name in @[UIApplicationDidBecomeActiveNotification, UISceneDidActivateNotification, NSCurrentLocaleDidChangeNotification]) {
        [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue
                         usingBlock:^(__unused NSNotification *note) { CLDRefreshLanguage(); }];
    }
    __block NSString *mode = CLDPreferredLanguageMode();
    [center addObserverForName:CLDSettingsDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                     usingBlock:^(__unused NSNotification *note) {
        NSString *next = CLDPreferredLanguageMode();
        if ([mode isEqualToString:next]) return;
        mode = next;
        CLDRefreshLanguage();
    }];
    dispatch_async(dispatch_get_main_queue(), ^{ CLDRefreshLanguage(); });
}

static NSString *CLDBrandText(NSString *text) {
    if (!text.length) return text;
    NSString *branded = [text stringByReplacingOccurrencesOfString:@"KyoTok" withString:@"Nox"];
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    return [branded stringByReplacingOccurrencesOfString:@"kyotok" withString:@"Nox"];
}

NSString *CLDLocalized(NSString *english, NSString *russian, NSString *japanese) {
    NSString *language = CLDLang();
    if ([language isEqualToString:@"ru"]) return CLDBrandText(russian);
    if ([language isEqualToString:@"ja"]) return CLDBrandText(japanese);
    return CLDBrandText(english);
}

static NSDictionary<NSString *, NSArray<NSString *> *> *CLDTranslationCatalog(void) {
    static NSDictionary<NSString *, NSArray<NSString *> *> *table;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        size_t n = sizeof kCLDLocRows / sizeof kCLDLocRows[0];
        NSMutableDictionary *t = [NSMutableDictionary dictionaryWithCapacity:n];
        for (size_t i = 0; i < n; i++)
            t[@(kCLDLocRows[i][0])] = @[ @(kCLDLocRows[i][1]), @(kCLDLocRows[i][2]) ];
        table = t;
    });
    return table;
}

NSString *CLDL(NSString *ru) {
    if (![ru isKindOfClass:NSString.class] || !ru.length) return ru;
    NSString *lang = CLDLang();
    if ([lang isEqualToString:@"ru"]) return CLDBrandText(ru);
    NSArray<NSString *> *row = CLDTranslationCatalog()[ru];
    if (!row) return CLDBrandText(ru);
    NSString *out = [lang isEqualToString:@"ja"] ? row[1] : row[0];
    return CLDBrandText(out.length ? out : (row[0].length ? row[0] : ru));
}

static void CLDLabelIndex(NSDictionary **names, NSDictionary **keys, NSDictionary **families) {
    static NSDictionary *labels, *aliases, *variantsByKey;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableDictionary *byKey = [CLDTranslationCatalog() mutableCopy];
        NSMutableDictionary *byLabel = [NSMutableDictionary dictionary];
        NSMutableDictionary<NSString *, NSMutableOrderedSet<NSString *> *> *equivalent = [NSMutableDictionary dictionary];
        const char *(*tables[])[3] = {kCLDLocRows, kCLDInlineLocRows};
        size_t sizes[] = {sizeof kCLDLocRows / sizeof kCLDLocRows[0], sizeof kCLDInlineLocRows / sizeof kCLDInlineLocRows[0]};
        for (size_t table = 0; table < 2; table++) {
            for (size_t i = 0; i < sizes[table]; i++) {
                NSString *key = @(tables[table][i][0]);
                NSArray *variants = @[CLDBrandText(@(tables[table][i][1])), CLDBrandText(@(tables[table][i][2])), CLDBrandText(key)];
                if (!byKey[key]) byKey[key] = variants;
                NSMutableOrderedSet<NSString *> *family = equivalent[key];
                if (!family) equivalent[key] = family = [NSMutableOrderedSet orderedSetWithObject:key];
                for (NSString *variant in variants) {
                    if (!variant.length || [variant isEqualToString:key]) continue;
                    [family addObject:variant];
                    id stored = byLabel[variant];
                    if (!stored) byLabel[variant] = key;
                    else if (![stored isEqual:key]) byLabel[variant] = NSNull.null;
                }
            }
        }
        labels = [byKey copy];
        aliases = [byLabel copy];
        NSMutableDictionary *familiesByKey = [NSMutableDictionary dictionaryWithCapacity:equivalent.count];
        NSMutableDictionary<NSString *, NSMutableOrderedSet<NSString *> *> *variantsForAmbiguousLabel = [NSMutableDictionary dictionary];
        [equivalent enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSMutableOrderedSet<NSString *> *values, __unused BOOL *stop) {
            familiesByKey[key] = values.array;
            for (NSString *label in values) {
                if (byLabel[label] != NSNull.null || equivalent[label]) continue;
                NSMutableOrderedSet<NSString *> *combined = variantsForAmbiguousLabel[label];
                if (!combined) variantsForAmbiguousLabel[label] = combined = [NSMutableOrderedSet orderedSet];
                [combined addObjectsFromArray:values.array];
            }
        }];
        [variantsForAmbiguousLabel enumerateKeysAndObjectsUsingBlock:^(NSString *label, NSMutableOrderedSet<NSString *> *values, __unused BOOL *stop) {
            familiesByKey[label] = values.array;
        }];
        variantsByKey = [familiesByKey copy];
    });
    if (names) *names = labels;
    if (keys) *keys = aliases;
    if (families) *families = variantsByKey;
}

NSString *CLDLocalizationKey(NSString *text) {
    if (!text.length) return text;
    NSDictionary *names, *keys;
    CLDLabelIndex(&names, &keys, NULL);
    id mapped = keys[text];
    return !names[text] && [mapped isKindOfClass:NSString.class] ? mapped : text;
}

NSString *CLDLocalizedLabel(NSString *key) {
    if (!key.length) return key;
    NSDictionary *names;
    CLDLabelIndex(&names, NULL, NULL);
    NSArray *variants = names[key];
    return variants ? CLDLocalized(variants[0], key, variants[1]) : key;
}

NSArray<NSString *> *CLDLocalizationVariants(NSString *text) {
    if (!text.length) return @[];
    NSDictionary *families;
    CLDLabelIndex(NULL, NULL, &families);
    return families[CLDLocalizationKey(text)] ?: @[text];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
