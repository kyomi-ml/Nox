// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
package main

import (
	"context"
	"testing"
)

func TestResolveRelayAddress(t *testing.T) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
	addr, err := resolveRelayAddress(context.Background(), "localhost")
	if err != nil {
		t.Fatal(err)
	}
	if !addr.IP.IsLoopback() || addr.IP.To4() == nil || addr.Port != relayPort {
		t.Fatalf("unexpected relay address: %s", addr)
	}
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
