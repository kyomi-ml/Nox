// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#import <QuartzCore/QuartzCore.h>

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static inline void CLDCapRate(CAAnimation *a, float hz) {
    if (!a) return;
    if (@available(iOS 15.0, *)) a.preferredFrameRateRange = CAFrameRateRangeMake(hz / 2, hz, hz);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
