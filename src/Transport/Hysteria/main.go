// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
package main

import "C"

import (
	"context"
	"crypto/x509"
	"net"
	"sync"
	"time"

	hy "github.com/apernet/hysteria/core/v2/client"
)

const (
	apiAuthority  = "api.yukihoshi.online:60000"
	relaySNI      = "api.yukihoshi.online"
	gatewayPort   = 18487
	handshakeTime = 6 * time.Second
)

type relayConfig struct {
	sni, ca, auth string
}

type runningRoute struct {
	config  relayConfig
	proxy   *loopbackProxy
	client  hy.Client
	packets *relayPackets
}

var routeState struct {
	sync.Mutex
	route *runningRoute
}

//export KyoHyStart
func KyoHyStart(sni, ca, auth, authority *C.char, port C.int) C.int {
	if C.GoString(authority) != apiAuthority || int(port) != gatewayPort {
		return -1
	}
	config := relayConfig{C.GoString(sni), C.GoString(ca), C.GoString(auth)}
	return C.int(startRoute(config))
}

func startRoute(config relayConfig) int {
	if config.sni != relaySNI ||
		config.auth == "" || len(config.auth) > 1024 || len(config.ca) > 16384 {
		return -1
	}
	trust := x509.NewCertPool()
	if !trust.AppendCertsFromPEM([]byte(config.ca)) {
		return -1
	}

	routeState.Lock()
	defer routeState.Unlock()
	if active := routeState.route; active != nil {
		if active.config == config {
			return active.proxy.port()
		}
		return -2
	}

	ctx, cancel := context.WithCancel(context.Background())
	packets := &relayPackets{ctx: ctx, cancel: cancel}
	client, err := hy.NewReconnectableClient(func() (*hy.Config, error) {
		addr, err := resolveRelayAddress(ctx, config.sni)
		if err != nil {
			return nil, err
		}
		return &hy.Config{
			ConnFactory: packets,
			ServerAddr:  addr,
			Auth:        config.auth,
			TLSConfig:   hy.TLSConfig{ServerName: config.sni, RootCAs: trust},
			FastOpen:    true,
		}, nil
	}, func(hy.Client, *hy.HandshakeInfo, int) {
		packets.connected()
	}, true)
	if err != nil {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
		packets.close()
		return -3
	}
	proxy, err := startLoopbackProxy(apiAuthority, client.TCP)
	if err != nil {
		packets.close()
		_ = client.Close()
		return -3
	}
	routeState.route = &runningRoute{config, proxy, client, packets}
	return proxy.port()
}

//export KyoHyStop
func KyoHyStop() {
	routeState.Lock()
	active := routeState.route
	routeState.route = nil
	routeState.Unlock()
	if active != nil {
		active.proxy.close()
		// Closing UDP first wakes a QUIC handshake still holding the core client lock.
		active.packets.close()
		_ = active.client.Close()
	}
}

type relayPackets struct {
	ctx    context.Context
	cancel context.CancelFunc
	mu     sync.Mutex
	conn   net.PacketConn
	timer  *time.Timer
}

func (p *relayPackets) New(addr net.Addr) (net.PacketConn, error) {
	network, local := "udp4", "0.0.0.0:0"
	if target := addr.(*net.UDPAddr); target.IP.To4() == nil {
		network, local = "udp6", "[::]:0"
	}
	var listener net.ListenConfig
	conn, err := listener.ListenPacket(p.ctx, network, local)
	if err != nil {
		return nil, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if err := p.ctx.Err(); err != nil {
		_ = conn.Close()
		return nil, err
	}
	p.closePacket()
	p.conn = conn
	p.timer = time.AfterFunc(handshakeTime, func() { _ = conn.Close() })
	return conn, nil
}

func (p *relayPackets) connected() {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.timer != nil {
		p.timer.Stop()
		p.timer = nil
	}
}

func (p *relayPackets) close() {
	p.cancel()
	p.mu.Lock()
	defer p.mu.Unlock()
	p.closePacket()
}

func (p *relayPackets) closePacket() {
	if p.timer != nil {
		p.timer.Stop()
		p.timer = nil
	}
	if p.conn != nil {
		_ = p.conn.Close()
		p.conn = nil
	}
}

func main() {}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
