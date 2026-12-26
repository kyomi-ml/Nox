// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "../CLDProfileBannerModel.h"
#include <assert.h>
#include <limits.h>
#include <math.h>

int main(void) {
    // Existing profiles and themes use 0/1 for cropping and 0/1/2 for shading.
    for (int fit = 0; fit <= 1; fit++) {
        for (int shade = 0; shade <= 2; shade++) {
            CLDBannerLook saved = CLDBannerLookMake(fit, shade);
            assert(saved.fit == fit && saved.shade == shade);
            CLDBannerComparison state = CLDBannerComparisonStart(saved);
            assert(!CLDBannerChanged(state) && state.originalFraction == 0);
            CLDBannerReveal(&state, 0.9);
            assert(state.originalFraction == 0);
            CLDBannerCompare(&state, CLDBannerLookMake(1 - fit, shade));
            assert(CLDBannerChanged(state) && state.originalFraction == 0.5);
            CLDBannerReveal(&state, 0.2);
            CLDBannerCompare(&state, state.current);
            assert(state.originalFraction == 0.2);
            CLDBannerCompare(&state, CLDBannerLookMake(fit, (shade + 1) % 3));
            assert(CLDBannerChanged(state) && state.originalFraction == 0.2);
            CLDBannerReveal(&state, 1.6);
            assert(state.originalFraction == 1);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            CLDBannerCompare(&state, CLDBannerLookMake(1 - fit, (shade + 1) % 3));
            assert(state.originalFraction == 0.5);
            CLDBannerReveal(&state, -1.1);
            assert(state.originalFraction == 0);
            CLDBannerReveal(&state, NAN);
            assert(state.originalFraction == 0);
            CLDBannerCompare(&state, saved);
            assert(!CLDBannerChanged(state) && state.originalFraction == 0);
            assert(state.original.fit == fit && state.original.shade == shade);
        }
    }
    CLDBannerLook fallback = CLDBannerLookMake(LLONG_MAX, LLONG_MIN);
    assert(!fallback.fit && !fallback.shade);
    CLDBannerShade balanced = CLDBannerShadeForLook(fallback);
    CLDBannerShade light = CLDBannerShadeForLook(CLDBannerLookMake(0, 1));
    CLDBannerShade deep = CLDBannerShadeForLook(CLDBannerLookMake(1, 2));
    assert(balanced.extent == 0.42 && balanced.heightLimit == 104);
    assert(balanced.firstAlpha == 0.16 && balanced.secondAlpha == 0.84);
    assert(light.extent == 0.32 && light.heightLimit == 104);
    assert(light.firstAlpha == 0.10 && light.secondAlpha == 0.76);
    assert(deep.extent == 0.54 && deep.heightLimit == 132);
    assert(deep.firstAlpha == 0.25 && deep.secondAlpha == 0.90);
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
