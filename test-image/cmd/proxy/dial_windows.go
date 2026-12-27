package main

import (
	"net"

	"github.com/Microsoft/go-winio"
)

const defaultTarget = `\\.\pipe\docker_engine`

func dial(target string) (net.Conn, error) {
	return winio.DialPipe(target, nil)
}
