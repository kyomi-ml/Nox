// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
    uint64_t generation;
    bool queued;
} CLDVisualWork;

static inline uint64_t CLDVisualSchedule(CLDVisualWork *work) {
    if (work->queued) return 0;
    work->queued = true;
    return ++work->generation;
}

static inline void CLDVisualCancel(CLDVisualWork *work) {
    ++work->generation;
    work->queued = false;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

static inline bool CLDVisualTake(CLDVisualWork *work, uint64_t generation) {
    if (!work->queued || work->generation != generation) return false;
    work->queued = false;
    return true;
}

#ifdef __OBJC__
#import <UIKit/UIKit.h>

static inline BOOL CLDVisualAppReady(void) {
    UIApplication *app = UIApplication.sharedApplication;
    return app.applicationState == UIApplicationStateActive && app.protectedDataAvailable;
}

static inline BOOL CLDVisualWindowReady(UIWindow *window) {
    return window && !window.hidden && window.alpha > 0.01 && CLDVisualAppReady() &&
        (!window.windowScene || window.windowScene.activationState == UISceneActivationStateForegroundActive);
}
#endif
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
