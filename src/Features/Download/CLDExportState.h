// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#include <stdbool.h>
#include <stddef.h>

// PhotoKit writes cannot be undone. Keep the distinction between "stop after
// the current write" and "safe to cancel immediately" explicit and testable.
typedef enum {
    CLDExportCancelBlocked,
    CLDExportCancelImmediately,
    CLDExportCancelAfterCommit
} CLDExportCancelMode;

static inline CLDExportCancelMode CLDExportCancellation(bool finished, bool cancelled, bool committing, bool photos) {
    if (finished || cancelled) return CLDExportCancelBlocked;
    if (!committing) return CLDExportCancelImmediately;
    return photos ? CLDExportCancelAfterCommit : CLDExportCancelBlocked;
}

typedef enum {
    CLDPhotoContinue,
    CLDPhotoComplete,
    CLDPhotoPartial,
    CLDPhotoCancelled,
    CLDPhotoFailed
} CLDPhotoResult;

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
static inline CLDPhotoResult CLDPhotoOutcome(size_t index, size_t saved, size_t count, bool cancelled) {
    if (count && saved == count) return CLDPhotoComplete;
    if (!cancelled && index < count) return CLDPhotoContinue;
    if (saved && saved < count) return CLDPhotoPartial;
    return cancelled ? CLDPhotoCancelled : CLDPhotoFailed;
}

// Existing successes belong in the record and must never be attempted twice.
// Other jobs may already have written or reserved some of our missing indices.
typedef enum {
    CLDPhotoAlreadySaved,
    CLDPhotoReserved,
    CLDPhotoDownload
} CLDPhotoDecision;

static inline CLDPhotoDecision CLDPhotoPlan(bool savedHere, bool reservedElsewhere) {
    if (savedHere) return CLDPhotoAlreadySaved;
    return reservedElsewhere ? CLDPhotoReserved : CLDPhotoDownload;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
