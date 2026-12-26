// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once

// Match CLDBannerFit and CLDBannerBlendFrame in CLDM3Hook.x, including the
// original persisted ordering of the shading choices (balanced, light, deep).
typedef struct {
    int fit;
    int shade;
} CLDBannerLook;

typedef struct {
    double extent;
    double heightLimit;
    double firstAlpha;
    double secondAlpha;
} CLDBannerShade;

static inline CLDBannerLook CLDBannerLookMake(long long fit, long long shade) {
    CLDBannerLook look = {fit == 1, shade == 1 ? 1 : shade == 2 ? 2 : 0};
    return look;
}

static inline CLDBannerShade CLDBannerShadeForLook(CLDBannerLook look) {
    static const CLDBannerShade shades[3] = {
        {0.42, 104, 0.16, 0.84},
        {0.32, 104, 0.10, 0.76},
        {0.54, 132, 0.25, 0.90}
    };
    return shades[look.shade == 1 ? 1 : look.shade == 2 ? 2 : 0];
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

typedef struct {
    CLDBannerLook original;
    CLDBannerLook current;
    double originalFraction;
} CLDBannerComparison;

static inline CLDBannerComparison CLDBannerComparisonStart(CLDBannerLook look) {
    CLDBannerComparison comparison = {look, look, 0};
    return comparison;
}

static inline int CLDBannerChanged(CLDBannerComparison comparison) {
    return comparison.current.fit != comparison.original.fit ||
           comparison.current.shade != comparison.original.shade;
}

static inline void CLDBannerReveal(CLDBannerComparison *comparison, double fraction) {
    if (!CLDBannerChanged(*comparison) || !(fraction > 0)) fraction = 0;
    comparison->originalFraction = fraction > 1 ? 1 : fraction;
}

static inline void CLDBannerCompare(CLDBannerComparison *comparison, CLDBannerLook look) {
    // Ignore unrelated settings notifications and keep a user-adjusted split.
    if (look.fit == comparison->current.fit && look.shade == comparison->current.shade) return;
    comparison->current = look;
    if (!CLDBannerChanged(*comparison)) comparison->originalFraction = 0;
    else if (comparison->originalFraction == 0 || comparison->originalFraction == 1)
        comparison->originalFraction = 0.5;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
