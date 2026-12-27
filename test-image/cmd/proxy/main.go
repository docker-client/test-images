// The proxy forwards TCP connections to the Docker engine's unix socket, or to its named pipe on Windows.
package main

import (
	"flag"
	"io"
	"log"
	"net"
)

func main() {
	listenAddr := flag.String("listen", ":2375", "TCP address to listen on")
	target := flag.String("target", defaultTarget, "path of the unix socket or named pipe")
	flag.Parse()

	listener, err := net.Listen("tcp", *listenAddr)
	if err != nil {
		log.Fatal(err)
	}
	log.Printf("forwarding %s to %s", listener.Addr(), *target)
	for {
		client, err := listener.Accept()
		if err != nil {
			log.Fatal(err)
		}
		go forward(client, *target)
	}
}

func forward(client net.Conn, target string) {
	defer client.Close()

	engine, err := dial(target)
	if err != nil {
		log.Printf("cannot connect to %s: %v", target, err)
		return
	}
	defer engine.Close()

	go func() {
		_, _ = io.Copy(engine, client)
		// The client may only have finished sending, like `docker attach` at the end of stdin.
		// The engine must see that, but its response is still on the way.
		closeWrite(engine)
	}()

	// When the engine is done, there's nothing left to forward in either direction.
	_, _ = io.Copy(client, engine)
}

func closeWrite(conn net.Conn) {
	if c, ok := conn.(interface{ CloseWrite() error }); ok {
		_ = c.CloseWrite()
		return
	}
	_ = conn.Close()
}
