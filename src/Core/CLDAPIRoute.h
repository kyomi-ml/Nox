// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#ifndef CLD_API_ROUTE_H
#define CLD_API_ROUTE_H

#include <stdbool.h>

typedef enum {
    CLDAPIRouteDirect,
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    CLDAPIRouteRead,
    CLDAPIRouteWrite,
} CLDAPIRoute;

CLDAPIRoute CLDAPIRouteClassify(const char *scheme, const char *host, unsigned port,
                               const char *percentEncodedPath, const char *method, bool hasUserInfo);

#endif
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
