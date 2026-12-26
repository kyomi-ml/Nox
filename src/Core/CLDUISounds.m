// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDUISounds.h"
#import "CLDSettings.h"
#import <AudioToolbox/AudioToolbox.h>
#import <math.h>

static SystemSoundID gSounds[3] = {0, 0, 0};

static NSURL *CLDGenerateToneWAV(NSString *name, double f0, double f1, double durSec, double gain) {
    NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    if ([NSFileManager.defaultManager fileExistsAtPath:url.path]) return url;
    const uint32_t sr = 22050;
    uint32_t n = (uint32_t)(sr * durSec);
    uint32_t dataBytes = n * 2;
    NSMutableData *wav = [NSMutableData dataWithCapacity:44 + dataBytes];
    uint32_t chunkSize = 36 + dataBytes, byteRate = sr * 2;
    uint16_t fmt = 1, ch = 1, align = 2, bps = 16;
    uint32_t sub1 = 16, srate = sr;
    [wav appendBytes:"RIFF" length:4]; [wav appendBytes:&chunkSize length:4];
    [wav appendBytes:"WAVEfmt " length:8]; [wav appendBytes:&sub1 length:4];
    [wav appendBytes:&fmt length:2]; [wav appendBytes:&ch length:2];
    [wav appendBytes:&srate length:4]; [wav appendBytes:&byteRate length:4];
    [wav appendBytes:&align length:2]; [wav appendBytes:&bps length:2];
    [wav appendBytes:"data" length:4]; [wav appendBytes:&dataBytes length:4];
    double phase = 0;
    for (uint32_t i = 0; i < n; i++) {
        double t = (double)i / n;
        double freq = f0 + (f1 - f0) * t;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
        double env = sin(M_PI * t) * pow(1.0 - t, 1.4);
        phase += 2.0 * M_PI * freq / sr;
        int16_t sample = (int16_t)(sin(phase) * env * gain * 32767.0);
        [wav appendBytes:&sample length:2];
    }
    [wav writeToURL:url atomically:YES];
    return url;
}

static void CLDEnsureSounds(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURL *u0 = CLDGenerateToneWAV(@"cld_ui_tap.wav", 660, 880, 0.055, 0.22);
        NSURL *u1 = CLDGenerateToneWAV(@"cld_ui_like.wav", 784, 1175, 0.095, 0.28);
        NSURL *u2 = CLDGenerateToneWAV(@"cld_ui_send.wav", 523, 784, 0.080, 0.25);
        AudioServicesCreateSystemSoundID((__bridge CFURLRef)u0, &gSounds[0]);
        AudioServicesCreateSystemSoundID((__bridge CFURLRef)u1, &gSounds[1]);
        AudioServicesCreateSystemSoundID((__bridge CFURLRef)u2, &gSounds[2]);
    });
}

void CLDPlayUISound(CLDSoundKind kind) {
    if (![CLDSettings.shared boolForKey:@"ui.customSounds"]) return;
    CLDEnsureSounds();
    if (kind >= 0 && kind <= 2 && gSounds[kind]) {
        AudioServicesPlaySystemSound(gSounds[kind]);
    }
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
