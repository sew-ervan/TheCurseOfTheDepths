//go:build windows

package main

import (
	"io"
	"os"
)

// Ouvre un named pipe Windows (IPC Discord).
func dial(path string) io.ReadWriteCloser {
	f, err := os.OpenFile(path, os.O_RDWR, 0)
	if err != nil {
		return nil
	}
	return f
}
