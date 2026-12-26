// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#import "CLDLogger.h"
#import <os/log.h>
#include <stdatomic.h>
#include <unistd.h>

static const NSUInteger kRingCap = 500;

static char gTail[12288];
static atomic_uint gTailState;
static void CLDTailPut(const char *s, size_t n) {
    const size_t cap = sizeof gTail;
    if (n >= cap) { s += n - (cap - 1); n = cap - 1; }
    unsigned state = atomic_load_explicit(&gTailState, memory_order_relaxed);
    size_t position = state % cap;
    size_t first = n < cap - position ? n : cap - position;
    memcpy(gTail + position, s, first);
    memcpy(gTail, s + first, n - first);
    unsigned next = (unsigned)((position + n) % cap);
    if (state >= cap || position + n >= cap) next += (unsigned)cap;
    atomic_store_explicit(&gTailState, next, memory_order_release);
}
void CLDLogTailWrite(int fd) {
    const size_t cap = sizeof gTail;
    unsigned state = atomic_load_explicit(&gTailState, memory_order_acquire);
    size_t position = state % cap;
    if (state >= cap) write(fd, gTail + position, cap - position);
    if (position) write(fd, gTail, position);
}

@implementation CLDLogger

+ (os_log_t)log_ {
    static os_log_t l;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ l = os_log_create("com.claudetok.ios", "mod"); });
    return l;
}

+ (NSMutableArray<NSString *> *)ring_ {
    static NSMutableArray *r;
    static dispatch_once_t once;
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    dispatch_once(&once, ^{ r = [NSMutableArray arrayWithCapacity:kRingCap]; });
    return r;
}

+ (NSDateFormatter *)stamp_ {
    static NSDateFormatter *f;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ f = [NSDateFormatter new]; f.dateFormat = @"HH:mm:ss.SSS"; });
    return f;
}

+ (void)log:(NSString *)format, ... {
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    os_log(self.log_, "[kyotok] %{public}@", msg);

    NSMutableArray *ring = self.ring_;
    @synchronized (ring) {
        NSString *line = [NSString stringWithFormat:@"%@ %@", [self.stamp_ stringFromDate:NSDate.date], msg];
        [ring addObject:line];
        const char *c = line.UTF8String;
        if (c) { CLDTailPut(c, strlen(c)); CLDTailPut("\n", 1); }
        if (ring.count > kRingCap) [ring removeObjectsInRange:NSMakeRange(0, ring.count - kRingCap)];
    }
}

+ (NSString *)dump {
    NSMutableArray *ring = self.ring_;
    @synchronized (ring) { return [ring componentsJoinedByString:@"\n"]; }
}

+ (void)clear {
    NSMutableArray *ring = self.ring_;
    @synchronized (ring) {
        [ring removeAllObjects];
        atomic_store_explicit(&gTailState, 0, memory_order_release);
    }
}

@end
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
