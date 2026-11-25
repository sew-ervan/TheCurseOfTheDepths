//go:build !windows

package main

import (
	"io"
	"net"
)

// Ouvre un socket Unix (IPC Discord sous Linux/macOS).
func dial(path string) io.ReadWriteCloser {
	c, err := net.Dial("unix", path)
	if err != nil {
		return nil
	}
	return c
}
