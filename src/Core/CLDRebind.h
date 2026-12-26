// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include <stddef.h>

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
typedef struct {
    const char *name;
    void *replacement;
    void **original;
} CLDRebinding;

int CLDRebindSymbols(CLDRebinding *rebindings, size_t count, const char *pathNeedle, const char *skipNeedle);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
