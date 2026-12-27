//go:build !windows

package main

import (
	"io"
	"net"
	"path/filepath"
	"testing"
	"time"
)

// The engine only answers after the client finished sending, so a lost half-close would block forever.
func TestForwardHalfClose(t *testing.T) {
	target := filepath.Join(t.TempDir(), "engine.sock")
	engine, err := net.Listen("unix", target)
	if err != nil {
		t.Fatal(err)
	}
	defer engine.Close()
	go func() {
		conn, err := engine.Accept()
		if err != nil {
			return
		}
		defer conn.Close()
		request, _ := io.ReadAll(conn)
		_, _ = conn.Write(append([]byte("got "), request...))
	}()

	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	go func() {
		conn, err := listener.Accept()
		if err == nil {
			forward(conn, target)
		}
	}()

	client, err := net.Dial("tcp", listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	defer client.Close()
	_ = client.SetDeadline(time.Now().Add(5 * time.Second))
	_, _ = client.Write([]byte("hello"))
	_ = client.(*net.TCPConn).CloseWrite()
	response, err := io.ReadAll(client)
	if err != nil || string(response) != "got hello" {
		t.Fatalf("unexpected response %q, %v", response, err)
	}
}
