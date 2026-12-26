// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "../CLDExportState.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    assert(CLDExportCancellation(false, false, false, true) == CLDExportCancelImmediately);
    assert(CLDExportCancellation(false, false, true, true) == CLDExportCancelAfterCommit);
    assert(CLDExportCancellation(false, false, true, false) == CLDExportCancelBlocked);
    assert(CLDExportCancellation(false, true, false, true) == CLDExportCancelBlocked);
    assert(CLDExportCancellation(true, false, false, true) == CLDExportCancelBlocked);
    assert(CLDPhotoOutcome(0,0,0,false) == CLDPhotoFailed);
    assert(CLDPhotoOutcome(0,0,8,true) == CLDPhotoCancelled);
    assert(CLDPhotoOutcome(8,0,8,false) == CLDPhotoFailed);
    assert(CLDPhotoOutcome(2,2,8,true) == CLDPhotoPartial);
    assert(CLDPhotoOutcome(8,8,8,true) == CLDPhotoComplete);
    assert(CLDPhotoPlan(true,true) == CLDPhotoAlreadySaved);
    assert(CLDPhotoPlan(false,true) == CLDPhotoReserved);

    // Fail the third item of eight, then retry. Each PhotoKit asset is committed once.
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    bool saved[8] = {false};
    int fetches[8] = {0};
    size_t count = 0;
    for (int attempt = 0; attempt < 2; ++attempt) {
        for (size_t i = 0; i < 8; ++i) {
            if (CLDPhotoPlan(saved[i],false) != CLDPhotoDownload) continue;
            assert(CLDPhotoOutcome(i,count,8,false) == CLDPhotoContinue);
            fetches[i]++;
            if (!attempt && i == 2) continue;
            assert(!saved[i]);
            saved[i] = true;
            count++;
        }
        assert(CLDPhotoOutcome(8,count,8,false) == (attempt ? CLDPhotoComplete : CLDPhotoPartial));
    }
    for (size_t i = 0; i < 8; ++i) assert(fetches[i] == (i == 2 ? 2 : 1));
    puts("Photo export state: cancellation, partial import, duplicate prevention and retry passed");
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
