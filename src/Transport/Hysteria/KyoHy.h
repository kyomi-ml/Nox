// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#ifndef KYOHY_H
#define KYOHY_H

#ifdef __cplusplus
extern "C" {
#endif

/* A positive result is the local HTTP CONNECT port. Relay connect is lazy. */
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
int KyoHyStart(const char *relaySNI, const char *relayCA,
               const char *auth, const char *apiAuthority, int gatewayPort);
void KyoHyStop(void);

#ifdef __cplusplus
}
#endif

#endif
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
