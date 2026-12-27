//go:build !windows

package main

import "net"

const defaultTarget = "/var/run/docker.sock"

func dial(target string) (net.Conn, error) {
	return net.Dial("unix", target)
}
