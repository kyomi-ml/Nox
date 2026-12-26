// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <UIKit/UIKit.h>
#import "CLDLoc.h"
#import <Security/Security.h>
#import <mach-o/dyld.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "CLDMachHash.h"
#import "CLDLogger.h"
#import "CLDStartupNotice.h"
#import "CLDServerConfig.h"

BOOL CLDIntegrityOK(void);

static const uint8_t kCLDPub[65] = {
    0x04,0x04,0x04,0xfb,0xc1,0xb9,0x04,0x0a,0x71,0xef,0x89,0xe5,0x6d,0x28,0x3b,0x1f,
    0x7c,0xc4,0xb9,0x46,0xac,0x5f,0x3a,0xf9,0xd9,0x1c,0x5b,0x53,0x46,0x7b,0xb0,0x4d,
    0x0d,0x87,0xe1,0x7e,0x4a,0x50,0x36,0x74,0xe2,0xac,0x57,0xe6,0x5d,0x31,0x6d,0xa2,
    0xb3,0x09,0x22,0x19,0xdf,0x1f,0xa9,0x0e,0xa1,0x4b,0xf7,0x8f,0x8b,0xd9,0xfa,0x5c,
    0xce };

static UIWindow *gBlockWindow = nil;

static const void *cld_self_image(long *slideOut) {
    Dl_info info;
    if (!dladdr((const void *)&CLDIntegrityOK, &info) || !info.dli_fbase) return NULL;
    const void *base = info.dli_fbase;
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        if ((const void *)_dyld_get_image_header(i) == base) {
            *slideOut = _dyld_get_image_vmaddr_slide(i);
            return base;
        }
    }
    return NULL;
}

static BOOL cld_verify(void) {
    NSBundle *bundle = NSBundle.mainBundle;
    id sigObj = [bundle objectForInfoDictionaryKey:@"KyoTokBuildSignature"];
    id hashObj = [bundle objectForInfoDictionaryKey:@"KyoTokBuildHash"];
    if (!sigObj && !hashObj) {
        CLDLog(@"integrity: unsigned dev build — allow");
        return YES;
    }
    NSData *sig = [sigObj isKindOfClass:NSString.class] ? [[NSData alloc] initWithBase64EncodedString:sigObj options:0] : nil;
    if (!sig.length) { CLDLog(@"integrity: signature unreadable — BLOCK"); return NO; }

    long slide = 0;
    const void *base = cld_self_image(&slide);
    if (!base) { CLDLog(@"integrity: self image not found — BLOCK"); return NO; }

    uint8_t digest[32];
    if (cld_image_text_sha256(base, slide, 1, digest) != 0) {
        CLDLog(@"integrity: __TEXT hash failed — BLOCK");
        return NO;
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

    NSData *digestData = [NSData dataWithBytes:digest length:sizeof(digest)];
    if (hashObj) {
        NSData *declared = [hashObj isKindOfClass:NSString.class] ? [[NSData alloc] initWithBase64EncodedString:hashObj options:0] : nil;
        if (![digestData isEqualToData:declared]) { CLDLog(@"integrity: build hash metadata mismatch — BLOCK"); return NO; }
    }

    NSDictionary *attrs = @{ (id)kSecAttrKeyType:  (id)kSecAttrKeyTypeECSECPrimeRandom,
                             (id)kSecAttrKeyClass: (id)kSecAttrKeyClassPublic,
                             (id)kSecAttrKeySizeInBits: @256 };
    CFErrorRef err = NULL;
    SecKeyRef key = SecKeyCreateWithData((__bridge CFDataRef)[NSData dataWithBytes:kCLDPub length:sizeof(kCLDPub)],
                                         (__bridge CFDictionaryRef)attrs, &err);
    if (!key) { if (err) CFRelease(err); CLDLog(@"integrity: pubkey import failed — BLOCK"); return NO; }

    BOOL ok = SecKeyVerifySignature(key, kSecKeyAlgorithmECDSASignatureDigestX962SHA256,
                                    (__bridge CFDataRef)digestData, (__bridge CFDataRef)sig, &err);
    CFRelease(key);
    if (err) { CFRelease(err); err = NULL; }
    if (!ok) { CLDLog(@"integrity: signature MISMATCH — BLOCK"); return NO; }
    CLDLog(@"integrity: verified");
    return YES;
}

static void cld_show_block(void) {
    UIWindowScene *scene = gBlockWindow.windowScene;
    if (scene && scene.activationState == UISceneActivationStateForegroundActive) return;
    gBlockWindow.hidden = YES;
    gBlockWindow = nil;
    NSString *title = CLDLocalized(@"Build verification failed", @"Проверка сборки не пройдена", @"ビルドを検証できませんでした");
    NSString *message = CLDLocalized(@"This copy of KyoTok could not be verified. Download the ready-made IPA from the KyoTok release page.",
                                     @"Не удалось проверить эту копию KyoTok. Скачай готовый IPA со страницы загрузок KyoTok.",
                                     @"このKyoTokを検証できません。KyoTokの配布ページでIPAを入手してください。");
    NSString *open = CLDLocalized(@"Open IPA catalog", @"Открыть каталог IPA", @"IPA一覧を開く");
    gBlockWindow = CLDMakeStartupNotice(UIWindowLevelAlert + 1000, @"checkmark.shield", title, message, open, ^{
        [UIApplication.sharedApplication openURL:[NSURL URLWithString:KYOTOK_RELEASE_PAGE] options:@{} completionHandler:nil];
    }, nil, nil);
    [gBlockWindow makeKeyAndVisible];
}

BOOL CLDIntegrityOK(void) {
    static dispatch_once_t once;
    static BOOL verified;
    dispatch_once(&once, ^{ verified = cld_verify(); });
    return verified;
}

__attribute__((constructor))
static void cld_integrity_ctor(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (CLDIntegrityOK()) return;
        cld_show_block();
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
             queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note) { cld_show_block(); }];
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
