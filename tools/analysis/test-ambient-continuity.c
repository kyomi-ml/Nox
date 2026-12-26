// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDAmbientContinuity.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    CLDAmbientContinuity state = {0};
    for (unsigned loop = 1; loop <= 8; loop++) {
        double now = loop * 15.0;
        assert(CLDAmbientKeepSample(&state, true, true, now));
        assert(CLDAmbientKeepSample(&state, true, true, now + 2.0));
        CLDAmbientSampleReady(&state);
    }

    assert(CLDAmbientKeepSample(&state, true, false, 135.0));
    assert(CLDAmbientKeepSample(&state, true, false, 135.33));
    assert(!CLDAmbientKeepSample(&state, true, false, 135.40));

    CLDAmbientSampleReady(&state);
    assert(CLDAmbientKeepSample(&state, true, false, 135.45));
    assert(!CLDAmbientKeepSample(&state, false, false, 135.46));

    CLDAmbientSampleReady(&state);
    assert(CLDAmbientInsideMedia(390, 844, 390, 844));
    assert(CLDAmbientInsideMedia(390, 844, 380, 825));
    assert(!CLDAmbientInsideMedia(390, 844, 390, 600));
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    assert(!CLDAmbientInsideMedia(390, 844, 300, 844));
    assert(CLDAmbientEdgeDepth(390) > 28 && CLDAmbientEdgeDepth(390) < 30);
    assert(CLDAmbientEdgeDepth(844) == 44);
    assert(CLDAmbientPollingInterval(false, true, false) == 0.5);
    assert(CLDAmbientPollingInterval(false, true, true) == 1.0);
    assert(CLDAmbientPollingInterval(true, false, false) == 1.0);
    assert(CLDAmbientPollingInterval(false, false, true) == 0.5);

    CLDAmbientSampleReady(&state);
    assert(!CLDAmbientKeepSample(&state, false, true, 150.0));
    assert(!CLDAmbientKeepSample(&state, false, false, 150.5));
    assert(CLDAmbientWakeDelay(0) > 0 && CLDAmbientWakeDelay(0) < 0.04);
    double burst = 0;
    for (unsigned attempt = 0; attempt < 4; attempt++) {
        assert(CLDAmbientWakeDelay(attempt) > 0);
        burst += CLDAmbientWakeDelay(attempt);
    }
    assert(burst < 0.35 && CLDAmbientWakeDelay(4) == 0);
    assert(CLDAmbientSwitchDuration(0.50, false) == 0.16);
    assert(CLDAmbientSwitchDuration(1.35, false) > 0.24 && CLDAmbientSwitchDuration(1.35, false) < 0.25);
    assert(CLDAmbientSwitchDuration(2.40, false) == 0.30);
    assert(CLDAmbientSwitchDuration(2.40, true) == 0.12);
    puts("ambient: frame gaps, full-bleed and letterbox geometry, low-power polling and bounded handoff passed");
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
