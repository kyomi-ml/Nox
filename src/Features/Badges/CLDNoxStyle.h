// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#import <Foundation/Foundation.h>

static inline NSArray<NSString *> *CLDNoxEffectIDs(void) {
    return @[@"silver", @"aurora", @"prism", @"ember", @"wave", @"stars"];
}

static inline NSArray<NSNumber *> *CLDNoxStops(NSString *name) {
    if ([name isEqual:@"silver"]) return @[@0x939FAB, @0xFFFFFF, @0xB9C8DC];
    if ([name isEqual:@"aurora"]) return @[@0x60F7D2, @0x87DCFF, @0xAD87FF];
    if ([name isEqual:@"prism"]) return @[@0xFF97C7, @0xE9DEFF, @0x7DEBFF, @0xFFC08E];
    if ([name isEqual:@"ember"]) return @[@0xFF815B, @0xFFE0A3, @0xFF536C];
    if ([name isEqual:@"wave"]) return @[@0x68ADFF, @0xB2F8FF, @0x5793FF];
    if ([name isEqual:@"stars"]) return @[@0xCDC0FF, @0xFFFFFF, @0x8DB3FF];
    return nil;
}

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static inline NSString *CLDNoxDisplayName(id value) {
    if (![value isKindOfClass:NSString.class] || ![value length] || [value length] > 128) return nil;
    // Match visualName in appearance.mjs: NFC, ECMAScript trim and Unicode scalar count.
    static NSCharacterSet *trim;
    static NSRegularExpression *invalid, *visible;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        trim = [NSCharacterSet characterSetWithCharactersInString:
                @"\t\n\v\f\r \u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000\ufeff"];
        invalid = [NSRegularExpression regularExpressionWithPattern:@"[\\p{C}\\p{Zl}\\p{Zp}\u2800\u3164\u115f\u1160\uffa0✔✓☑✅]" options:0 error:nil];
        visible = [NSRegularExpression regularExpressionWithPattern:@"[\\p{L}\\p{N}\\p{So}]" options:0 error:nil];
    });
    NSString *clean = [[value precomposedStringWithCanonicalMapping] stringByTrimmingCharactersInSet:trim];
    NSUInteger bytes = [clean lengthOfBytesUsingEncoding:NSUTF32LittleEndianStringEncoding];
    if (!bytes || bytes > 32 * sizeof(uint32_t) || [clean hasPrefix:@"@"] || !invalid) return nil;
    NSRange range = NSMakeRange(0, clean.length);
    if ([invalid firstMatchInString:clean options:0 range:range] ||
        ![visible firstMatchInString:clean options:0 range:range]) return nil;
    return clean;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
