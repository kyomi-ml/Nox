// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#pragma once
#include <stdbool.h>

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
bool CLDSettingsSearchMatches(const char *query, const char *text);

// Inputs are normalized by the caller. A smaller rank means a better result.
int CLDSettingsSearchRank(const char *query, const char *titles, const char *fields);
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
