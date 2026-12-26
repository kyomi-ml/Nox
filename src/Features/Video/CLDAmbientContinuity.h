// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#include <stdbool.h>

typedef enum {
    CLDAmbientInputReady,
    CLDAmbientInputMissing,
    CLDAmbientInputHandoff,
} CLDAmbientInput;

typedef struct {
    CLDAmbientInput input;
    double since;
} CLDAmbientContinuity;

static inline void CLDAmbientSampleReady(CLDAmbientContinuity *state) {
    state->input = CLDAmbientInputReady;
}

static inline bool CLDAmbientKeepSample(CLDAmbientContinuity *state, bool visible, bool sameSelection, double now) {
    if (!visible) return false;
    CLDAmbientInput input = sameSelection ? CLDAmbientInputMissing : CLDAmbientInputHandoff;
    if (state->input != input) {
        state->input = input;
        state->since = now;
    }
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    return input != CLDAmbientInputHandoff || now - state->since < 0.36;
}

static inline bool CLDAmbientInsideMedia(double width, double height, double mediaWidth, double mediaHeight) {
    return width - mediaWidth < 32 && height - mediaHeight < 32;
}

static inline double CLDAmbientEdgeDepth(double length) {
    double depth = length * 0.075;
    return depth < 44 ? depth : 44;
}

static inline double CLDAmbientPollingInterval(bool batterySaver, bool autoPower, bool lowPower) {
    return batterySaver || (autoPower && lowPower) ? 1.0 : 0.5;
}

static inline double CLDAmbientWakeDelay(unsigned attempt) {
    static const double delays[] = {0.034, 0.063, 0.098, 0.151};
    return attempt < sizeof(delays) / sizeof(delays[0]) ? delays[attempt] : 0;
}

static inline double CLDAmbientSwitchDuration(double response, bool reduceMotion) {
    if (reduceMotion) return 0.12;
    double duration = response * 0.18;
    if (duration < 0.16) return 0.16;
    return duration > 0.30 ? 0.30 : duration;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
