// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
package main

import (
	"context"
	"net"
	"time"
)

const relayPort = 54443

func resolveRelayAddress(ctx context.Context, host string) (*net.UDPAddr, error) {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
	lookupCtx, cancel := context.WithTimeout(ctx, 6*time.Second)
	defer cancel()
	addresses, err := net.DefaultResolver.LookupNetIP(lookupCtx, "ip4", host)
	if err != nil {
		return nil, err
	}
	if len(addresses) == 0 {
		return nil, &net.DNSError{Err: "no IPv4 address", Name: host}
	}
	return &net.UDPAddr{IP: addresses[0].AsSlice(), Port: relayPort}, nil
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
