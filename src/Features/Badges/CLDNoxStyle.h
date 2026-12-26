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
    NSString *clean = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!clean.length || [clean hasPrefix:@"@"] ||
        [clean rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound ||
        [clean rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location != NSNotFound) return nil;
    __block NSUInteger n = 0;
    [clean enumerateSubstringsInRange:NSMakeRange(0, clean.length) options:NSStringEnumerationByComposedCharacterSequences
        usingBlock:^(__unused NSString *ch, __unused NSRange r, __unused NSRange full, BOOL *stop) {
            if (++n > 32) *stop = YES;
        }];
    return n <= 32 ? clean : nil;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
