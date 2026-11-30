package modbus

import (
	"bytes"
	"errors"
	"io"
	"log"
	"strings"
	"testing"
	"time"
)

type nopCloser struct {
	io.ReadWriter

	closed bool
}

type failingClosePort struct{ io.ReadWriter }

func (failingClosePort) Close() error { return errors.New("close failed") }

func TestSerialCloseIdleReportsError(t *testing.T) {
	var output bytes.Buffer
	s := serialPort{
		port:         failingClosePort{&bytes.Buffer{}},
		IdleTimeout:  time.Millisecond,
		lastActivity: time.Now().Add(-time.Second),
		Logger:       log.New(&output, "", 0),
	}
	s.closeIdle()
	if !strings.Contains(output.String(), "close failed") {
		t.Fatalf("close error was not logged: %s", output.String())
	}
}

func (n *nopCloser) Close() error {
	n.closed = true
	return nil
}

func TestSerialCloseIdle(t *testing.T) {
	port := &nopCloser{
		ReadWriter: &bytes.Buffer{},
	}
	s := serialPort{
		port:        port,
		IdleTimeout: 100 * time.Millisecond,
	}
	s.lastActivity = time.Now()
	s.startCloseTimer()

	time.Sleep(150 * time.Millisecond)
	s.mu.Lock()
	defer s.mu.Unlock()
	if !port.closed || s.port != nil {
		t.Fatalf("serial port is not closed when inactivity: %+v", port)
	}
}
