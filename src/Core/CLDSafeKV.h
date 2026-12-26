// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static inline id CLDSafeKV(id o, NSString *k) {
    if (!o || !k.length) return nil;
    @try {
        if ([o isKindOfClass:NSDictionary.class]) return [(NSDictionary *)o objectForKey:k];
        SEL sel = NSSelectorFromString(k);
        Class cls = object_getClass(o);
        Method m = class_isMetaClass(cls) ? class_getClassMethod((Class)o, sel) : class_getInstanceMethod(cls, sel);
        if (m) {
            if (method_getNumberOfArguments(m) != 2) return nil;
            char t[32] = {0};
            method_getReturnType(m, t, sizeof t);
            const char *p = t;
            while (*p == 'r' || *p == 'n' || *p == 'N' || *p == 'o' || *p == 'O' || *p == 'R' || *p == 'V') p++;
            if (*p == '@' || *p == '#') return ((id (*)(id, SEL))objc_msgSend)(o, sel);
            switch (*p) {
                case 'c': case 'C': case 's': case 'S': case 'i': case 'I': case 'l': case 'L':
                case 'q': case 'Q': case 'f': case 'd': case 'B':
                    return [o valueForKey:k];
                default:
                    return nil;
            }
        }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        if (class_isMetaClass(cls)) return nil;
        for (NSString *name in @[[@"_" stringByAppendingString:k], k]) {
            Ivar iv = class_getInstanceVariable(cls, name.UTF8String);
            if (!iv) continue;
            const char *enc = ivar_getTypeEncoding(iv);
            if (enc && enc[0] == '@') return object_getIvar(o, iv);
            return nil;
        }
    } @catch (__unused NSException *e) {}
    return nil;
}

#include <malloc/malloc.h>
static inline NSURL *CLDImageURLOf(id iv) {
    SEL sel = sel_registerName("bd_imageURL");
    if (!iv || ![iv respondsToSelector:sel]) return nil;
    Method m = class_getInstanceMethod(object_getClass(iv), sel);
    if (!m || method_getNumberOfArguments(m) != 2) return nil;
    char t[16] = {0};
    method_getReturnType(m, t, sizeof t);
    if (t[0] != '@') return nil;
    void *raw = ((void *(*)(id, SEL))objc_msgSend)(iv, sel);
    if (!raw) return nil;
    if ((intptr_t)raw >= 0 && malloc_zone_from_ptr(raw) == NULL) return nil;
    id o = (__bridge id)raw;
    return [o isKindOfClass:NSURL.class] ? (NSURL *)o : nil;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
