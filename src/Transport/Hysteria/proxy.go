// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
package main

import (
	"io"
	"net"
	"net/http"
	"sync"
	"time"
)

const gatewayAddress = "127.0.0.1:18487"

type loopbackProxy struct {
	authority string
	listener  net.Listener
	server    *http.Server
	dial      func(string) (net.Conn, error)
	slots     chan struct{}
	mu        sync.Mutex
	closed    bool
	tunnels   map[net.Conn]net.Conn
}

func startLoopbackProxy(authority string, dial func(string) (net.Conn, error)) (*loopbackProxy, error) {
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return nil, err
	}
	proxy := &loopbackProxy{
		authority: authority, listener: listener, dial: dial,
		slots: make(chan struct{}, 16), tunnels: make(map[net.Conn]net.Conn),
	}
	proxy.server = &http.Server{
		Handler: http.HandlerFunc(proxy.connect), ReadHeaderTimeout: 4 * time.Second,
		IdleTimeout: 5 * time.Second, MaxHeaderBytes: 4096,
	}
	go proxy.server.Serve(listener)
	return proxy, nil
}

func (p *loopbackProxy) port() int {
	return p.listener.Addr().(*net.TCPAddr).Port
}

func (p *loopbackProxy) connect(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Connection", "close")
	if r.Method != http.MethodConnect || r.RequestURI != p.authority || r.ContentLength != 0 || len(r.TransferEncoding) != 0 {
		http.Error(w, "Forbidden", http.StatusForbidden)
		return
	}
	select {
	case p.slots <- struct{}{}:
		defer func() { <-p.slots }()
	default:
		http.Error(w, "Unavailable", http.StatusServiceUnavailable)
		return
	}
	upstream, err := p.dial(gatewayAddress)
	if err != nil {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
		http.Error(w, "Unavailable", http.StatusBadGateway)
		return
	}
	defer upstream.Close()
	if r.Context().Err() != nil {
		return
	}
	client, buffered, err := http.NewResponseController(w).Hijack()
	if err != nil {
		return
	}
	defer client.Close()
	p.mu.Lock()
	if p.closed {
		p.mu.Unlock()
		return
	}
	p.tunnels[client] = upstream
	p.mu.Unlock()
	defer func() {
		p.mu.Lock()
		delete(p.tunnels, client)
		p.mu.Unlock()
	}()
	deadline := time.Now().Add(2 * time.Minute)
	_ = client.SetDeadline(deadline)
	_ = upstream.SetDeadline(deadline)
	if _, err := buffered.WriteString("HTTP/1.1 200 Connection Established\r\n\r\n"); err != nil {
		return
	}
	if err := buffered.Flush(); err != nil {
		return
	}
	uploadDone := make(chan struct{})
	go func() {
		defer close(uploadDone)
		_, _ = io.Copy(upstream, buffered.Reader)
		_ = upstream.Close()
	}()
	_, _ = io.Copy(client, upstream)
	_ = client.Close()
	_ = upstream.Close()
	<-uploadDone
}

func (p *loopbackProxy) close() {
	p.mu.Lock()
	p.closed = true
	for client, upstream := range p.tunnels {
		_ = client.Close()
		_ = upstream.Close()
	}
	p.mu.Unlock()
	_ = p.listener.Close()
	_ = p.server.Close()
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
