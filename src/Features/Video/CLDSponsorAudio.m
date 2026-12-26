// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <Accelerate/Accelerate.h>
#import <stdatomic.h>
#import <mach/mach_time.h>
#import "CLDRebind.h"
#import "CLDLogger.h"
#import "CLDSponsorSounds.h"

#define FP_SR    8000.0
#define FP_LOG2N 11
#define FP_N     (1 << FP_LOG2N)
#define FP_HOP   128
#define FP_BANDS 33
#define FP_K     160
#define FP_THR   0.30

#pragma mark - the ring (audio thread → analyser)

#define RING (1u << 19)
static float gRing[RING];
static _Atomic uint64_t gWritten;
static _Atomic uint32_t gRingRate;
static _Atomic uintptr_t gSource;
static _Atomic uint64_t gSourceAt;
static _Atomic bool gWanted;
static _Atomic bool gSrcEngine;
static bool gWantSponsor, gWantBeat;

static void CLDRingPush(uintptr_t source, const AudioStreamBasicDescription *f, const AudioBufferList *abl, uint32_t frames) {
    if (!atomic_load_explicit(&gWanted, memory_order_relaxed) || !f || !abl || !frames || f->mFormatID != kAudioFormatLinearPCM) return;
    uint64_t now = mach_absolute_time();
    uintptr_t cur = atomic_load_explicit(&gSource, memory_order_relaxed);
    if (cur != source) {
        static mach_timebase_info_data_t tb;
        if (!tb.denom) mach_timebase_info(&tb);
        uint64_t idle = (now - atomic_load_explicit(&gSourceAt, memory_order_relaxed)) * tb.numer / tb.denom;
        if (cur && idle < 500000000ull) return;
        atomic_store(&gSource, source);
        atomic_store(&gSrcEngine, false);
    }
    atomic_store_explicit(&gSourceAt, now, memory_order_relaxed);
    atomic_store_explicit(&gRingRate, (uint32_t)f->mSampleRate, memory_order_relaxed);
    BOOL isFloat = (f->mFormatFlags & kAudioFormatFlagIsFloat) != 0, nonInter = (f->mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0;
    uint32_t bits = f->mBitsPerChannel, ch = MAX(1u, f->mChannelsPerFrame);
    uint64_t w = atomic_load_explicit(&gWritten, memory_order_relaxed);
    for (uint32_t i = 0; i < frames; i++) {
        float s = 0;
        if (isFloat && bits == 32) {
            if (nonInter) {
                uint32_t nb = MIN(abl->mNumberBuffers, 2u);
                for (uint32_t b = 0; b < nb; b++) if (abl->mBuffers[b].mData && abl->mBuffers[b].mDataByteSize >= (i + 1) * 4) s += ((const float *)abl->mBuffers[b].mData)[i];
                s /= MAX(1u, nb);
            } else if (abl->mBuffers[0].mData && abl->mBuffers[0].mDataByteSize >= (i + 1) * ch * 4) {
                const float *p = (const float *)abl->mBuffers[0].mData + i * ch;
                for (uint32_t c = 0; c < ch && c < 2; c++) s += p[c];
                s /= MIN(ch, 2u);
            }
        } else if (!isFloat && bits == 16) {
            if (nonInter) {
                if (abl->mBuffers[0].mData && abl->mBuffers[0].mDataByteSize >= (i + 1) * 2) s = ((const int16_t *)abl->mBuffers[0].mData)[i] / 32768.0f;
            } else if (abl->mBuffers[0].mData && abl->mBuffers[0].mDataByteSize >= (i + 1) * ch * 2) {
                const int16_t *p = (const int16_t *)abl->mBuffers[0].mData + i * ch;
                s = (ch >= 2 ? (p[0] + p[1]) * 0.5f : p[0]) / 32768.0f;
            }
        } else return;
        gRing[(w + i) & (RING - 1)] = s;
    }
    atomic_store_explicit(&gWritten, w + frames, memory_order_release);
}

static void CLDRingPushPlanar(uintptr_t source, float *const *data, int channels, int frames, int rate) {
    if (!atomic_load_explicit(&gWanted, memory_order_relaxed) || !data || !data[0] || frames <= 0 || rate < 8000 || rate > 192000) return;
    uint64_t now = mach_absolute_time();
    uintptr_t cur = atomic_load_explicit(&gSource, memory_order_relaxed);
    if (cur != source) {
        static mach_timebase_info_data_t tb;
        if (!tb.denom) mach_timebase_info(&tb);
        uint64_t idle = (now - atomic_load_explicit(&gSourceAt, memory_order_relaxed)) * tb.numer / tb.denom;
        if (cur && idle < 500000000ull && atomic_load_explicit(&gSrcEngine, memory_order_relaxed)) return;
        atomic_store(&gSource, source);
        atomic_store(&gSrcEngine, true);
    }
    atomic_store_explicit(&gSourceAt, now, memory_order_relaxed);
    atomic_store_explicit(&gRingRate, (uint32_t)rate, memory_order_relaxed);
    const float *l = data[0], *r = channels >= 2 ? data[1] : NULL;
    uint64_t w = atomic_load_explicit(&gWritten, memory_order_relaxed);
    for (int i = 0; i < frames; i++) gRing[(w + i) & (RING - 1)] = r ? (l[i] + r[i]) * 0.5f : l[i];
    atomic_store_explicit(&gWritten, w + (uint64_t)frames, memory_order_release);
}

#pragma mark - TikTok's player audio processor (2.1.7)

typedef struct CLDEngineAudioWrapper {
    void (*open)(void *ctx, int samplerate, int channels, int duration);
    void (*process)(void *ctx, float **data, int samples, int64_t timestamp);
    void (*close)(void *ctx);
    void (*release)(void *ctx);
    void *context;
} CLDEngineAudioWrapper;
#define CLD_CHAIN_MAGIC 0x534B5954u
typedef struct {
    CLDEngineAudioWrapper pub;
    uint32_t magic;
    CLDEngineAudioWrapper *inner;
    CLDEngineAudioWrapper innerCopy;
    _Atomic int rate, channels;
} CLDChain;

static void cld_eng_open(void *ctx, int sr, int ch, int dur) {
    CLDChain *c = ctx;
    if (!c || c->magic != CLD_CHAIN_MAGIC) return;
    if (sr >= 8000 && sr <= 192000) atomic_store(&c->rate, sr);
    if (ch >= 1 && ch <= 8) atomic_store(&c->channels, ch);
    if (c->inner && c->inner->open) c->inner->open(c->inner->context, sr, ch, dur);
}
static void cld_eng_process(void *ctx, float **data, int samples, int64_t ts) {
    CLDChain *c = ctx;
    if (!c || c->magic != CLD_CHAIN_MAGIC) return;
    if (c->inner && c->inner->process) c->inner->process(c->inner->context, data, samples, ts);
    int rate = atomic_load_explicit(&c->rate, memory_order_relaxed), ch = atomic_load_explicit(&c->channels, memory_order_relaxed);
    if (data && samples > 0 && samples <= 32768 && rate) CLDRingPushPlanar((uintptr_t)c, data, ch, samples, rate);
}
static void cld_eng_close(void *ctx) {
    CLDChain *c = ctx;
    if (!c || c->magic != CLD_CHAIN_MAGIC) return;
    if (c->inner && c->inner->close) c->inner->close(c->inner->context);
}
static void cld_eng_release(void *ctx) {
    CLDChain *c = ctx;
    if (!c || c->magic != CLD_CHAIN_MAGIC) return;
    if (c->inner && c->inner->release) c->inner->release(c->inner->context);
    c->magic = 0;
    free(c);
}

void *CLDSponsorEngineWrap(void *inner) {
    CLDEngineAudioWrapper *w = inner;
    if (w && w->context && w->process == cld_eng_process) return inner;
    CLDChain *c = calloc(1, sizeof *c);
    if (!c) return inner;
    c->pub.open = cld_eng_open; c->pub.process = cld_eng_process; c->pub.close = cld_eng_close; c->pub.release = cld_eng_release;
    c->pub.context = c;
    c->magic = CLD_CHAIN_MAGIC;
    if (w) { c->innerCopy = *w; c->inner = &c->innerCopy; }
    atomic_store(&c->rate, 44100);
    atomic_store(&c->channels, 2);
    return &c->pub;
}
BOOL CLDSponsorAudioWanted(void) { return atomic_load_explicit(&gWanted, memory_order_relaxed); }

size_t CLDSponsorAudioRead(uint64_t *cursor, float *out, size_t max, uint32_t *rate) {
    uint64_t w = atomic_load_explicit(&gWritten, memory_order_acquire);
    uint32_t r = atomic_load_explicit(&gRingRate, memory_order_relaxed);
    if (rate) *rate = r;
    if (!cursor || !out || !max || !r) return 0;
    if (*cursor > w || w - *cursor > RING / 2) *cursor = w > r / 2 ? w - r / 2 : 0;
    size_t n = (size_t)MIN((uint64_t)max, w - *cursor);
    for (size_t i = 0; i < n; i++) out[i] = gRing[(*cursor + i) & (RING - 1)];
    *cursor += n;
    return n;
}
static _Atomic bool gWantSpeech;
void CLDSponsorAudioWantSpeech(BOOL on) {
    atomic_store(&gWantSpeech, on);
    atomic_store(&gWanted, gWantSponsor || gWantBeat || on);
}

#pragma mark - catching the player's output

typedef struct { AURenderCallback proc; void *refCon; AudioUnit unit; } CLDWrapped;
#define MAX_UNITS 8
static struct { AudioUnit unit; AudioStreamBasicDescription f; } gUnitFmt[MAX_UNITS];
static const AudioStreamBasicDescription *CLDUnitFormat(AudioUnit u) {
    for (int i = 0; i < MAX_UNITS; i++) if (gUnitFmt[i].unit == u) return &gUnitFmt[i].f;
    return NULL;
}
static void CLDUnitFormatSet(AudioUnit u, const AudioStreamBasicDescription *f) {
    int free = -1;
    for (int i = 0; i < MAX_UNITS; i++) {
        if (gUnitFmt[i].unit == u) { gUnitFmt[i].f = *f; return; }
        if (!gUnitFmt[i].unit && free < 0) free = i;
    }
    if (free >= 0) { gUnitFmt[free].f = *f; gUnitFmt[free].unit = u; }
}

static OSStatus CLDRender(void *ref, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *ts, UInt32 bus, UInt32 frames, AudioBufferList *io) {
    CLDWrapped *w = (CLDWrapped *)ref;
    OSStatus st = w->proc ? w->proc(w->refCon, flags, ts, bus, frames, io) : noErr;
    if (st == noErr && !(flags && (*flags & kAudioUnitRenderAction_OutputIsSilence))) {
        const AudioStreamBasicDescription *f = CLDUnitFormat(w->unit);
        AudioStreamBasicDescription def;
        if (!f) {
            memset(&def, 0, sizeof def);
            def.mFormatID = kAudioFormatLinearPCM;
            def.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsNonInterleaved;
            def.mBitsPerChannel = 32;
            def.mChannelsPerFrame = io && io->mNumberBuffers ? io->mNumberBuffers : 1;
            def.mSampleRate = 44100;
            f = &def;
        }
        CLDRingPush((uintptr_t)w->unit, f, io, frames);
    }
    return st;
}

static OSStatus cld_AudioUnitSetProperty(AudioUnit u, AudioUnitPropertyID pid, AudioUnitScope scope, AudioUnitElement el, const void *data, UInt32 size) {
    if (pid == kAudioUnitProperty_StreamFormat && scope == kAudioUnitScope_Input && el == 0 && data && size >= sizeof(AudioStreamBasicDescription))
        CLDUnitFormatSet(u, (const AudioStreamBasicDescription *)data);
    if (pid == kAudioUnitProperty_SetRenderCallback && data && size >= sizeof(AURenderCallbackStruct)) {
        const AURenderCallbackStruct *cb = (const AURenderCallbackStruct *)data;
        if (cb->inputProc && cb->inputProc != CLDRender) {
            CLDWrapped *w = calloc(1, sizeof *w);
            if (w) {
                w->proc = cb->inputProc;
                w->refCon = cb->inputProcRefCon;
                w->unit = u;
                AURenderCallbackStruct mine = { CLDRender, w };
                OSStatus st = AudioUnitSetProperty(u, pid, scope, el, &mine, sizeof mine);
                if (st == noErr) return st;
                free(w);
            }
        }
    }
    return AudioUnitSetProperty(u, pid, scope, el, data, size);
}

#define MAX_QUEUES 8
static struct { AudioQueueRef q; AudioStreamBasicDescription f; } gQueueFmt[MAX_QUEUES];
static OSStatus cld_AudioQueueNewOutput(const AudioStreamBasicDescription *f, AudioQueueOutputCallback cb, void *ud, CFRunLoopRef rl, CFStringRef mode, UInt32 flags, AudioQueueRef *out) {
    OSStatus st = AudioQueueNewOutput(f, cb, ud, rl, mode, flags, out);
    if (st == noErr && out && *out && f) {
        for (int i = 0; i < MAX_QUEUES; i++) if (!gQueueFmt[i].q || gQueueFmt[i].q == *out) { gQueueFmt[i].q = *out; gQueueFmt[i].f = *f; break; }
    }
    return st;
}
static OSStatus cld_AudioQueueEnqueueBuffer(AudioQueueRef q, AudioQueueBufferRef b, UInt32 n, const AudioStreamPacketDescription *pd) {
    if (b && b->mAudioDataByteSize && atomic_load_explicit(&gWanted, memory_order_relaxed)) {
        for (int i = 0; i < MAX_QUEUES; i++) {
            if (gQueueFmt[i].q != q) continue;
            const AudioStreamBasicDescription *f = &gQueueFmt[i].f;
            if (f->mFormatID == kAudioFormatLinearPCM && f->mBytesPerFrame) {
                AudioBufferList abl = { 1, { { f->mChannelsPerFrame, b->mAudioDataByteSize, b->mAudioData } } };
                CLDRingPush((uintptr_t)q, f, &abl, b->mAudioDataByteSize / f->mBytesPerFrame);
            }
            break;
        }
    }
    return AudioQueueEnqueueBuffer(q, b, n, pd);
}

#pragma mark - the fingerprint

typedef struct {
    double step, pos;
    double acc; int accN;
    float frame[FP_N]; int head;
    long count; int sinceHop;
    float prevE[FP_BANDS]; bool havePrev;
    uint32_t *fp; size_t fpN, fpCap;
} CLDFP;

static FFTSetup gFFT;
static float gWin[FP_N];
static int gBandLo[FP_BANDS + 1];

static void CLDFPSetup(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gFFT = vDSP_create_fftsetup(FP_LOG2N, kFFTRadix2);
        vDSP_hann_window(gWin, FP_N, vDSP_HANN_NORM);
        for (int b = 0; b <= FP_BANDS; b++) {
            double hz = 300.0 * pow(2000.0 / 300.0, (double)b / FP_BANDS);
            gBandLo[b] = (int)lround(hz / (FP_SR / FP_N));
        }
    });
}

static void CLDFPReset(CLDFP *s, double rate) {
    free(s->fp);
    memset(s, 0, sizeof *s);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    s->step = rate / FP_SR;
}

static void CLDFPFrame(CLDFP *s) {
    float re[FP_N / 2], im[FP_N / 2], w[FP_N];
    int tail = FP_N - s->head;
    vDSP_vmul(s->frame + s->head, 1, gWin, 1, w, 1, tail);
    if (s->head) vDSP_vmul(s->frame, 1, gWin + tail, 1, w + tail, 1, s->head);
    DSPSplitComplex sc = { re, im };
    vDSP_ctoz((const DSPComplex *)w, 2, &sc, 1, FP_N / 2);
    vDSP_fft_zrip(gFFT, &sc, 1, FP_LOG2N, FFT_FORWARD);
    float e[FP_BANDS];
    for (int b = 0; b < FP_BANDS; b++) {
        float sum = 0;
        for (int k = gBandLo[b]; k < gBandLo[b + 1] && k < FP_N / 2; k++) sum += re[k] * re[k] + im[k] * im[k];
        e[b] = sum;
    }
    if (s->havePrev) {
        uint32_t word = 0;
        for (int m = 0; m < 32; m++) {
            float d = (e[m] - e[m + 1]) - (s->prevE[m] - s->prevE[m + 1]);
            if (d > 0) word |= (1u << m);
        }
        if (s->fpN == s->fpCap) {
            size_t cap = s->fpCap ? s->fpCap * 2 : 512;
            uint32_t *n = realloc(s->fp, cap * sizeof(uint32_t));
            if (!n) return;
            s->fp = n; s->fpCap = cap;
        }
        s->fp[s->fpN++] = word;
    }
    memcpy(s->prevE, e, sizeof e);
    s->havePrev = true;
}

static void CLDFPFeed(CLDFP *s, const float *in, size_t n) {
    for (size_t i = 0; i < n; i++) {
        s->acc += in[i];
        s->accN++;
        s->pos += 1.0;
        if (s->pos < s->step) continue;
        s->pos -= s->step;
        float v = (float)(s->acc / MAX(1, s->accN));
        s->acc = 0; s->accN = 0;
        s->frame[s->head] = v;
        s->head = (s->head + 1) & (FP_N - 1);
        s->count++;
        if (s->count < FP_N) continue;
        if (s->count == FP_N || ++s->sinceHop >= FP_HOP) { s->sinceHop = 0; CLDFPFrame(s); }
    }
}

#pragma mark - the owner's clips

typedef struct { const char *sid; const unsigned char *mp3; size_t len; uint32_t *fp; size_t n; double dur; } CLDRef;
static CLDRef gRefs[] = {
    { "rubup", cld_snd_rubup, sizeof cld_snd_rubup, NULL, 0, 0 },
    { "musordrop", cld_snd_musordrop, sizeof cld_snd_musordrop, NULL, 0, 0 },
    { "natriavpn", cld_snd_natriavpn, sizeof cld_snd_natriavpn, NULL, 0, 0 },
};
static const int kRefs = sizeof gRefs / sizeof gRefs[0];
static _Atomic bool gRefsReady;

static void CLDLoadRefs(void) {
    NSString *dir = NSTemporaryDirectory();
    for (int r = 0; r < kRefs; r++) {
        @autoreleasepool {
            NSString *p = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"cld-sponsor-%s.mp3", gRefs[r].sid]];
            [[NSData dataWithBytesNoCopy:(void *)gRefs[r].mp3 length:gRefs[r].len freeWhenDone:NO] writeToFile:p atomically:YES];
            NSError *err = nil;
            AVAudioFile *file = [[AVAudioFile alloc] initForReading:[NSURL fileURLWithPath:p] commonFormat:AVAudioPCMFormatFloat32 interleaved:NO error:&err];
            if (!file) { CLDLog(@"sponsor sound: %s unreadable (%@)", gRefs[r].sid, err.localizedDescription); continue; }
            AVAudioFrameCount n = (AVAudioFrameCount)file.length;
            AVAudioPCMBuffer *buf = [[AVAudioPCMBuffer alloc] initWithPCMFormat:file.processingFormat frameCapacity:n];
            if (![file readIntoBuffer:buf error:&err] || !buf.floatChannelData) continue;
            AVAudioFrameCount got = buf.frameLength;
            float *mono = malloc(got * sizeof(float));
            if (!mono) continue;
            AVAudioChannelCount ch = buf.format.channelCount;
            for (AVAudioFrameCount i = 0; i < got; i++) {
                float s = 0;
                for (AVAudioChannelCount c = 0; c < ch && c < 2; c++) s += buf.floatChannelData[c][i];
                mono[i] = s / MIN(ch, 2u);
            }
            CLDFP fp = {0};
            CLDFPReset(&fp, file.processingFormat.sampleRate);
            CLDFPFeed(&fp, mono, got);
            free(mono);
            gRefs[r].fp = fp.fp;
            gRefs[r].n = fp.fpN;
            gRefs[r].dur = got / file.processingFormat.sampleRate;
            CLDLog(@"sponsor sound: %s %.1f s, %zu frames", gRefs[r].sid, gRefs[r].dur, gRefs[r].n);
            [NSFileManager.defaultManager removeItemAtPath:p error:nil];
        }
    }
    atomic_store(&gRefsReady, true);
}

#pragma mark - the analyser

static dispatch_queue_t gQ;
static dispatch_source_t gTimer;
static CLDFP gLive;
static uint64_t gRead;
static uint32_t gLiveRate;
static void (^gOnHit)(NSString *sid, double left, double into);
static BOOL (^gEnabledRef)(NSString *sid);
static double gQuietUntil;

static void CLDAnalyse(void) {
    if (!atomic_load(&gRefsReady)) return;
    uint64_t w = atomic_load_explicit(&gWritten, memory_order_acquire);
    uint32_t rate = atomic_load_explicit(&gRingRate, memory_order_relaxed);
    if (!rate) return;
    if (rate != gLiveRate || w < gRead || w - gRead > RING / 2) { CLDFPReset(&gLive, rate); gLiveRate = rate; gRead = w; return; }
    float chunk[4096];
    while (gRead < w) {
        size_t n = (size_t)MIN((uint64_t)4096, w - gRead);
        for (size_t i = 0; i < n; i++) chunk[i] = gRing[(gRead + i) & (RING - 1)];
        CLDFPFeed(&gLive, chunk, n);
        gRead += n;
    }
    if (gLive.fpN > 1200) { memmove(gLive.fp, gLive.fp + (gLive.fpN - 600), 600 * sizeof(uint32_t)); gLive.fpN = 600; }
    if (gLive.fpN < FP_K || CFAbsoluteTimeGetCurrent() < gQuietUntil) return;
    const uint32_t *live = gLive.fp + (gLive.fpN - FP_K);
    static int candRef = -1; static size_t candO; static double candAt;
    static double lastNear;
    double nowT = CFAbsoluteTimeGetCurrent();
    for (int r = 0; r < kRefs; r++) {
        CLDRef *ref = &gRefs[r];
        if (ref->n < FP_K) continue;
        NSString *sid = @(ref->sid);
        if (gEnabledRef && !gEnabledRef(sid)) continue;
        int best = INT_MAX; size_t bestO = 0;
        for (size_t o = 0; o + FP_K <= ref->n; o++) {
            int errs = 0;
            for (int k = 0; k < FP_K && errs < best; k++) errs += __builtin_popcount(live[k] ^ ref->fp[o + k]);
            if (errs < best) { best = errs; bestO = o; }
        }
        double ber = best / (double)(FP_K * 32);
        BOOL sure = ber < 0.22;
        if (!sure && ber < 0.34) {
            double dt = nowT - candAt;
            double expect = dt * FP_SR / FP_HOP;
            if (candRef == r && dt >= 0.3 && dt <= 1.5 && fabs(((double)bestO - (double)candO) - expect) <= 12) sure = YES;
            else if (candRef != r || dt > 1.5) { candRef = r; candO = bestO; candAt = nowT; }
        }
        if (ber < 0.42 && nowT - lastNear > 5) {
            lastNear = nowT;
            CLDLog(@"sponsor sound: closest %s BER %.2f at %.1f s%@", ref->sid, ber, bestO * (double)FP_HOP / FP_SR, sure ? @" → match" : @"");
        }
        if (sure) {
            candRef = -1;
            double into = (bestO + FP_K) * (double)FP_HOP / FP_SR + 0.05;
            double left = ref->dur - into;
            CLDLog(@"sponsor sound: %s matched (BER %.2f) %.1f s in, %.1f s left", ref->sid, ber, into, left);
            gQuietUntil = CFAbsoluteTimeGetCurrent() + MAX(2.0, left + 1.5);
            CLDFPReset(&gLive, rate);
            if (gOnHit && left > 0.4) dispatch_async(dispatch_get_main_queue(), ^{ gOnHit(sid, left, into); });
            return;
        }
    }
}

static void CLDAudioInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        CLDFPSetup();
        gQ = dispatch_queue_create("kyotok.sponsor.audio", DISPATCH_QUEUE_SERIAL);
        CLDRebinding rb[] = {
            { "AudioUnitSetProperty", (void *)cld_AudioUnitSetProperty, NULL },
            { "AudioQueueNewOutput", (void *)cld_AudioQueueNewOutput, NULL },
            { "AudioQueueEnqueueBuffer", (void *)cld_AudioQueueEnqueueBuffer, NULL },
        };
        const char *app = NSBundle.mainBundle.bundlePath.fileSystemRepresentation;
        int n = CLDRebindSymbols(rb, sizeof rb / sizeof rb[0], app, "KyoTok.dylib");
        CLDLog(@"sponsor sound: %d audio call sites watched", n);
        dispatch_async(gQ, ^{ CLDLoadRefs(); });
    });
}

void CLDSponsorAudioRun(BOOL on, BOOL (^enabled)(NSString *sid), void (^onHit)(NSString *sid, double left, double into)) {
    CLDAudioInstall();
    dispatch_async(gQ, ^{
        gOnHit = [onHit copy];
        gEnabledRef = [enabled copy];
        gWantSponsor = on;
        atomic_store(&gWanted, gWantSponsor || gWantBeat || atomic_load(&gWantSpeech));
        if (on && !gTimer) {
            gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, gQ);
            dispatch_source_set_timer(gTimer, dispatch_time(DISPATCH_TIME_NOW, 0), (uint64_t)(0.1 * NSEC_PER_SEC), (uint64_t)(0.02 * NSEC_PER_SEC));
            dispatch_source_set_event_handler(gTimer, ^{ CLDAnalyse(); });
            dispatch_resume(gTimer);
        } else if (!on && gTimer) {
            dispatch_source_cancel(gTimer);
            gTimer = nil;
            CLDFPReset(&gLive, gLiveRate ?: 44100);
        }
    });
}

void CLDSponsorAudioNewVideo(void) {
    if (!gQ) return;
    dispatch_async(gQ, ^{ gRead = atomic_load(&gWritten); CLDFPReset(&gLive, gLiveRate ?: 44100); gQuietUntil = 0; });
}

#pragma mark - beats (2.1.6, «Вибрация в такт»)

static dispatch_queue_t gBQ;
static dispatch_source_t gBTimer;
static uint64_t gBRead;
static uint32_t gBRate;
static double gLP, gFrameE, gHist[160], gPrevE[4];
static int gFrameN, gHistN, gHistI;
static double gLastBeat;
static void (^gOnBeat)(double power);

static void CLDBeatReset(uint64_t written, uint32_t rate) {
    gBRead = written;
    gBRate = rate;
    gLP = gFrameE = gLastBeat = 0;
    gFrameN = gHistN = gHistI = 0;
    memset(gPrevE, 0, sizeof gPrevE);
}

static void CLDBeatAnalyse(void) {
    uint64_t w = atomic_load_explicit(&gWritten, memory_order_acquire);
    uint32_t rate = atomic_load_explicit(&gRingRate, memory_order_relaxed);
    if (rate < 8000 || rate > 192000 || rate != gBRate || w < gBRead || w - gBRead > rate) {
        CLDBeatReset(w, rate);
        return;
    }
    double a = exp(-2 * M_PI * 160.0 / rate);
    int frame = (int)(rate / 100);
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    while (gBRead < w) {
        float sample = gRing[gBRead & (RING - 1)];
        float x = isfinite(sample) ? MIN(1, MAX(-1, sample)) : 0;
        gBRead++;
        gLP = (1 - a) * x + a * gLP;
        gFrameE += 0.75 * gLP * gLP + 0.25 * x * x;
        if (++gFrameN < frame) continue;
        double e = 10 * log10(1e-9 + gFrameE / frame);
        gFrameN = 0; gFrameE = 0;
        double before = (gPrevE[0] + gPrevE[1] + gPrevE[2] + gPrevE[3]) / 4;
        double d = e - before;
        memmove(gPrevE, gPrevE + 1, 3 * sizeof(double));
        gPrevE[3] = e;
        gHist[gHistI] = MAX(0, d);
        gHistI = (gHistI + 1) % 160;
        if (gHistN < 160) gHistN++;
        double mean = 0, sq = 0;
        for (int i = 0; i < gHistN; i++) { mean += gHist[i]; sq += gHist[i] * gHist[i]; }
        mean /= MAX(1, gHistN);
        double sd = sqrt(MAX(0, sq / MAX(1, gHistN) - mean * mean));
        if (gHistN >= 40 && e > -48 && d > 2.2 && d > mean + 1.6 * sd && now - gLastBeat > 0.18) {
            gLastBeat = now;
            double power = MIN(1.0, MAX(0.35, (d - mean) / (mean + 4 * sd + 1e-6)));
            void (^cb)(double) = gOnBeat;
            if (cb) dispatch_async(dispatch_get_main_queue(), ^{ cb(power); });
        }
    }
}

void CLDBeatAudioRun(BOOL on, void (^onBeat)(double power)) {
    if (!on && !gBQ) return;
    CLDAudioInstall();
    if (!gBQ) gBQ = dispatch_queue_create("kyotok.beat.audio", DISPATCH_QUEUE_SERIAL);
    dispatch_async(gQ, ^{ gWantBeat = on; atomic_store(&gWanted, gWantSponsor || gWantBeat || atomic_load(&gWantSpeech)); });
    dispatch_async(gBQ, ^{
        gOnBeat = [onBeat copy];
        if (on && !gBTimer) {
            CLDBeatReset(atomic_load(&gWritten), atomic_load(&gRingRate));
            gBTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, gBQ);
            dispatch_source_set_timer(gBTimer, dispatch_time(DISPATCH_TIME_NOW, 0), (uint64_t)(0.02 * NSEC_PER_SEC), (uint64_t)(0.005 * NSEC_PER_SEC));
            dispatch_source_set_event_handler(gBTimer, ^{ CLDBeatAnalyse(); });
            dispatch_resume(gBTimer);
        } else if (!on && gBTimer) {
            dispatch_source_cancel(gBTimer);
            gBTimer = nil;
            CLDBeatReset(atomic_load(&gWritten), 0);
        }
    });
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
