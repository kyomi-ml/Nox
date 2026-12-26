// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once

#include <math.h>

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static inline double CLDProfileRadius(double width, double height) {
    const double radius = 16.0;
    if (!isfinite(width) || !isfinite(height) || width <= 0.0 || height <= 0.0) return 0.0;
    return fmin(radius, fmin(width, height) * 0.5);
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
