// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
package main

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strconv"
	"sync/atomic"
	"testing"
	"time"
)

func loopbackAddress(proxy *loopbackProxy) string {
	return net.JoinHostPort("127.0.0.1", strconv.Itoa(proxy.port()))
}

func openProxyConnection(t *testing.T, proxy *loopbackProxy) net.Conn {
	t.Helper()
	conn, err := net.DialTimeout("tcp", loopbackAddress(proxy), time.Second)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = conn.Close() })
	_ = conn.SetDeadline(time.Now().Add(time.Second))
	return conn
}

func TestProxyRejectsNonAPIRequests(t *testing.T) {
	const authority = "example.com:60000"
	var dialed atomic.Bool
	proxy, err := startLoopbackProxy(authority, func(string) (net.Conn, error) {
		dialed.Store(true)
		return nil, fmt.Errorf("unexpected dial")
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(proxy.close)
	for _, request := range []string{
		"CONNECT other.example:60000 HTTP/1.1\r\nHost: other.example:60000\r\n\r\n",
		"CONNECT example.com:443 HTTP/1.1\r\nHost: example.com:443\r\n\r\n",
		"GET http://example.com:60000/ HTTP/1.1\r\nHost: example.com:60000\r\n\r\n",
	} {
		conn := openProxyConnection(t, proxy)
		if _, err := io.WriteString(conn, request); err != nil {
			t.Fatal(err)
		}
		response, err := http.ReadResponse(bufio.NewReader(conn), nil)
		if err != nil {
			t.Fatal(err)
		}
		_ = response.Body.Close()
		if response.StatusCode != http.StatusForbidden {
			t.Fatalf("unexpected proxy status %d", response.StatusCode)
		}
	}
	if dialed.Load() {
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
		t.Fatal("an unrelated request opened a relay stream")
	}
}

func TestProxyPreservesInnerTLS(t *testing.T) {
	const authority = "example.com:60000"
	backend := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.TLS.ServerName != "example.com" || r.Host != authority || r.URL.Path != "/release" {
			http.Error(w, "unexpected host or path", http.StatusBadRequest)
			return
		}
		_, _ = io.WriteString(w, "verified TLS")
	}))
	t.Cleanup(backend.Close)
	proxy, err := startLoopbackProxy(authority, func(target string) (net.Conn, error) {
		if target != gatewayAddress {
			return nil, fmt.Errorf("unexpected relay destination %q", target)
		}
		return net.DialTimeout("tcp", backend.Listener.Addr().String(), time.Second)
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(proxy.close)
	client := backend.Client()
	client.Timeout = 2 * time.Second
	client.Transport.(*http.Transport).Proxy = http.ProxyURL(&url.URL{Scheme: "http", Host: loopbackAddress(proxy)})
	response, err := client.Get("https://" + authority + "/release")
	if err != nil {
		t.Fatal(err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil || response.StatusCode != http.StatusOK || string(body) != "verified TLS" {
		t.Fatalf("inner TLS request: status=%d body=%q error=%v", response.StatusCode, body, err)
	}
}

func TestProxyStopClosesActiveTunnel(t *testing.T) {
	const authority = "example.com:60000"
	peer, relay := net.Pipe()
	t.Cleanup(func() { _ = peer.Close(); _ = relay.Close() })
	proxy, err := startLoopbackProxy(authority, func(string) (net.Conn, error) { return relay, nil })
	if err != nil {
		t.Fatal(err)
	}
	conn := openProxyConnection(t, proxy)
	if _, err := fmt.Fprintf(conn, "CONNECT %s HTTP/1.1\r\nHost: %s\r\n\r\n", authority, authority); err != nil {
		t.Fatal(err)
	}
	response, err := http.ReadResponse(bufio.NewReader(conn), &http.Request{Method: http.MethodConnect})
	if err != nil || response.StatusCode != http.StatusOK {
		t.Fatalf("CONNECT response: %v, %v", response, err)
	}
	proxy.close()
	_ = peer.SetReadDeadline(time.Now().Add(time.Second))
	if _, err := peer.Read(make([]byte, 1)); err != io.EOF {
		t.Fatalf("waiting for relay shutdown: %v", err)
	}
	if _, err := conn.Read(make([]byte, 1)); err != io.EOF {
		t.Fatalf("waiting for loopback shutdown: %v", err)
	}
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
