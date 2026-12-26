// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#ifndef CLD_MACH_HASH_H
#define CLD_MACH_HASH_H
#include <stdint.h>
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
void cld_sha256(const uint8_t *data, size_t len, uint8_t out[32]);

int cld_image_text_sha256(const void *base, long slide, int from_memory, uint8_t out[32]);

#ifdef __cplusplus
}
#endif
#endif
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
