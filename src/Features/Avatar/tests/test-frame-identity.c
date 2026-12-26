// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "../CLDFrameIdentity.h"
#include <assert.h>
#include <stddef.h>

int main(void) {
    const uint64_t me = 111, peer = 222;
    assert(!CLDFrameParseUID(NULL));
    assert(!CLDFrameParseUID(""));
    assert(!CLDFrameParseUID("0"));
    assert(!CLDFrameParseUID("00111"));
    assert(!CLDFrameParseUID("111:222"));
    assert(!CLDFrameParseUID("uid:111"));
    assert(!CLDFrameParseUID("111 "));
    assert(!CLDFrameParseUID("18446744073709551616"));
    assert(CLDFrameParseUID("18446744073709551615") == UINT64_MAX);
    assert(CLDFrameParseUID("111") == me);

    CLDFrameIdentity current = {0};
    current.homePage = true;
    current.profileView = true;
    current.account = current.model = current.page = current.profile = me;
    uint64_t attached = CLDFrameResolve(current);
    assert(attached == me);
    assert(CLDFrameMayRetain(attached, attached, true, true));

    // A reused profile can keep the exact image and container while its user is temporarily nil.
    current.profile = 0;
    assert(!CLDFrameResolve(current));
    assert(!CLDFrameMayRetain(attached, CLDFrameResolve(current), true, true));
    current.profile = me;
    current.homePage = false;
    current.otherPage = true;
    assert(!CLDFrameResolve(current));

    // Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    current.profile = peer;
    assert(!CLDFrameResolve(current));
    current.page = peer;
    assert(!CLDFrameResolve(current));
    current.model = peer;
    assert(CLDFrameResolve(current) == peer);
    assert(!CLDFrameMayRetain(attached, CLDFrameResolve(current), true, true));

    // An old image completion, a replacement host or a stale header must invalidate the layer.
    attached = peer;
    assert(!CLDFrameMayRetain(attached, CLDFrameResolve(current), false, true));
    assert(!CLDFrameMayRetain(attached, CLDFrameResolve(current), true, false));
    current.page = me;
    assert(!CLDFrameResolve(current));
    current.homePage = true;
    current.otherPage = false;
    current.page = peer;
    assert(!CLDFrameResolve(current));

    // A non-profile avatar needs its own live model. Neither cached artwork nor login is proof.
    current.profileView = false;
    current.model = 0;
    assert(!CLDFrameResolve(current));
    current.model = me;
    assert(CLDFrameResolve(current) == me);
    assert(!CLDFrameMayRetain(peer, CLDFrameResolve(current), true, true));
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
