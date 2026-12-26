// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDVisualActivity.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    CLDVisualWork work = {0};
    uint64_t beforeLock = CLDVisualSchedule(&work);
    assert(beforeLock);
    assert(!CLDVisualSchedule(&work));

    CLDVisualCancel(&work);
    uint64_t afterUnlock = CLDVisualSchedule(&work);
    assert(afterUnlock && beforeLock != afterUnlock);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    assert(!CLDVisualTake(&work, beforeLock));
    assert(!CLDVisualSchedule(&work));
    assert(CLDVisualTake(&work, afterUnlock));
    assert(!CLDVisualTake(&work, afterUnlock));

    uint64_t beforeRelock = CLDVisualSchedule(&work);
    CLDVisualCancel(&work);
    CLDVisualCancel(&work);
    assert(!CLDVisualTake(&work, beforeRelock));
    uint64_t afterRelock = CLDVisualSchedule(&work);
    assert(afterRelock && CLDVisualTake(&work, afterRelock));
    puts("visual activity: duplicate notifications, stale callbacks, relock and resumption passed");
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
