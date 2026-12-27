package main

import (
	"bytes"
	"fmt"
	"io"
	"os"
	"runtime"
)

func main() {
	if len(os.Args) == 1 {
		copyStdinToStdout()
		return
	}

	for _, filename := range os.Args[1:] {
		if err := catFile(filename); err != nil {
			fmt.Fprintf(os.Stderr, "cat: %v\n", err)
			os.Exit(1)
		}
	}
}

// ctrlDReader signals EOF at the first Ctrl+D (ASCII 4).
type ctrlDReader struct {
	r io.Reader
}

func (c ctrlDReader) Read(p []byte) (int, error) {
	n, err := c.r.Read(p)
	if i := bytes.IndexByte(p[:n], 4); i >= 0 {
		return i, io.EOF
	}
	return n, err
}

// stdin returns a reader where Ctrl+D ends the input of a terminal on every platform.
//
// On Unix, the terminal driver already translates Ctrl+D to EOF. A Windows console passes it on as a
// regular character, and only Ctrl+Z is EOF. Pipes and files may contain any byte, so they are never filtered.
func stdin() io.Reader {
	if runtime.GOOS == "windows" {
		if info, err := os.Stdin.Stat(); err == nil && info.Mode()&os.ModeCharDevice != 0 {
			return ctrlDReader{r: os.Stdin}
		}
	}
	return os.Stdin
}

// copyStdinToStdout copies stdin to stdout
func copyStdinToStdout() {
	_, err := io.Copy(os.Stdout, stdin())
	if err != nil {
		fmt.Fprintf(os.Stderr, "cat: error reading from stdin: %v\n", err)
		os.Exit(1)
	}
}

// catFile reads a file and prints its content
func catFile(filename string) error {
	// "-" for stdin
	if filename == "-" {
		copyStdinToStdout()
		return nil
	}

	file, err := os.Open(filename)
	if err != nil {
		return fmt.Errorf("cannot open '%s': %w", filename, err)
	}
	defer file.Close()

	_, err = io.Copy(os.Stdout, file)
	if err != nil {
		return fmt.Errorf("error reading '%s': %w", filename, err)
	}

	return nil
}
