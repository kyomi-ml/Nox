//go:build cgo

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
package main

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"fmt"
	"io"
	"math/big"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"testing"
	"time"

	hy "github.com/apernet/hysteria/core/v2/client"
	server "github.com/apernet/hysteria/core/v2/server"
)

const testRelayAuth = "fixture-account:fixture-credential"

type testRelayAuthPolicy struct{}

func (testRelayAuthPolicy) Authenticate(_ net.Addr, auth string, _ uint64) (bool, string) {
	return auth == testRelayAuth, "fixture-account"
}

type testRelayGateway string

func (gateway testRelayGateway) TCP(_ *server.RequestInfo, target string) (net.Conn, error) {
	if target != gatewayAddress {
		return nil, fmt.Errorf("unexpected gateway target %q", target)
	}
	return net.DialTimeout("tcp", string(gateway), time.Second)
}

func (testRelayGateway) CheckUDP(*server.RequestInfo, string) error {
	return fmt.Errorf("fixture disallows UDP forwarding")
}

func (gateway testRelayGateway) UDP(info *server.RequestInfo, target string) (server.UDPConn, error) {
	return nil, gateway.CheckUDP(info, target)
}

func createRelayCertificate(t *testing.T) (tls.Certificate, *x509.CertPool) {
	t.Helper()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	now := time.Now()
	template := &x509.Certificate{
		SerialNumber: big.NewInt(1), DNSNames: []string{relaySNI}, NotBefore: now.Add(-time.Hour), NotAfter: now.Add(time.Hour),
		BasicConstraintsValid: true, IsCA: true, KeyUsage: x509.KeyUsageDigitalSignature | x509.KeyUsageCertSign,
		ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
	}
	der, err := x509.CreateCertificate(rand.Reader, template, template, key.Public(), key)
	if err != nil {
		t.Fatal(err)
	}
	cert, err := x509.ParseCertificate(der)
	if err != nil {
		t.Fatal(err)
	}
	roots := x509.NewCertPool()
	roots.AddCert(cert)
	return tls.Certificate{Certificate: [][]byte{der}, PrivateKey: key}, roots
}

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
func TestHysteriaRelayPreservesSeparateTLSRoots(t *testing.T) {
	innerCert, innerRoots := createRelayCertificate(t)
	backend := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.TLS.ServerName != relaySNI || r.Host != apiAuthority || r.URL.Path != "/release" {
			http.Error(w, "unexpected host or path", http.StatusBadRequest)
			return
		}
		_, _ = io.WriteString(w, "verified nested TLS")
	}))
	backend.TLS = &tls.Config{Certificates: []tls.Certificate{innerCert}}
	backend.StartTLS()
	t.Cleanup(backend.Close)

	outerCert, outerRoots := createRelayCertificate(t)
	udp, err := net.ListenPacket("udp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = udp.Close() })
	relay, err := server.NewServer(&server.Config{
		Conn: udp, TLSConfig: server.TLSConfig{Certificates: []tls.Certificate{outerCert}},
		DisableUDP: true, Authenticator: testRelayAuthPolicy{}, Outbound: testRelayGateway(backend.Listener.Addr().String()),
	})
	if err != nil {
		t.Fatal(err)
	}
	go relay.Serve()
	t.Cleanup(func() { _ = relay.Close() })

	ctx, cancel := context.WithCancel(context.Background())
	packets := &relayPackets{ctx: ctx, cancel: cancel}
	t.Cleanup(packets.close)
	config := func(roots *x509.CertPool) *hy.Config {
		return &hy.Config{
			ServerAddr: udp.LocalAddr(), ConnFactory: packets, Auth: testRelayAuth, FastOpen: true,
			TLSConfig: hy.TLSConfig{ServerName: relaySNI, RootCAs: roots},
		}
	}
	if wrong, _, err := hy.NewClient(config(innerRoots)); err == nil {
		_ = wrong.Close()
		t.Fatal("the relay wrongly accepted the inner API trust root")
	}
	upstream, _, err := hy.NewClient(config(outerRoots))
	if err != nil {
		t.Fatal(err)
	}
	packets.connected()
	t.Cleanup(func() { _ = upstream.Close() })
	proxy, err := startLoopbackProxy(apiAuthority, upstream.TCP)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(proxy.close)
	transport := &http.Transport{
		Proxy:           http.ProxyURL(&url.URL{Scheme: "http", Host: loopbackAddress(proxy)}),
		TLSClientConfig: &tls.Config{RootCAs: innerRoots},
	}
	t.Cleanup(transport.CloseIdleConnections)
	client := &http.Client{Transport: transport, Timeout: 3 * time.Second}
	response, err := client.Get("https://" + apiAuthority + "/release")
	if err != nil {
		t.Fatal(err)
	}
	defer response.Body.Close()
	body, err := io.ReadAll(response.Body)
	if err != nil || response.StatusCode != http.StatusOK || string(body) != "verified nested TLS" {
		t.Fatalf("relayed TLS request: status=%d body=%q error=%v", response.StatusCode, body, err)
	}
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
