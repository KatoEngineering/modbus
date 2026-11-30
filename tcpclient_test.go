// Copyright 2014 Quoc-Viet Nguyen. All rights reserved.
// This software may be modified and distributed under the terms
// of the BSD license. See the LICENSE file for details.

package modbus

import (
	"bytes"
	"encoding/binary"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"strings"
	"testing"
	"time"
)

func TestTCPEncoding(t *testing.T) {
	packager := tcpPackager{}
	pdu := ProtocolDataUnit{}
	pdu.FunctionCode = 3
	pdu.Data = []byte{0, 4, 0, 3}

	adu, err := packager.Encode(&pdu)
	if err != nil {
		t.Fatal(err)
	}

	expected := []byte{0, 1, 0, 0, 0, 6, 0, 3, 0, 4, 0, 3}
	if !bytes.Equal(expected, adu) {
		t.Fatalf("Expected %v, actual %v", expected, adu)
	}
}

func TestTCPDecoding(t *testing.T) {
	packager := tcpPackager{}
	packager.transactionId = 1
	packager.SlaveId = 17
	adu := []byte{0, 1, 0, 0, 0, 6, 17, 3, 0, 120, 0, 3}

	pdu, err := packager.Decode(adu)
	if err != nil {
		t.Fatal(err)
	}

	if pdu.FunctionCode != 3 {
		t.Fatalf("Function code: expected %v, actual %v", 3, pdu.FunctionCode)
	}
	expected := []byte{0, 120, 0, 3}
	if !bytes.Equal(expected, pdu.Data) {
		t.Fatalf("Data: expected %v, actual %v", expected, adu)
	}
}

func TestTCPTransporter(t *testing.T) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	serverDone := make(chan struct{})
	go func() {
		defer close(serverDone)
		conn, err := ln.Accept()
		if err != nil {
			t.Error(err)
			return
		}
		defer func() {
			if err := conn.Close(); err != nil {
				t.Error(err)
			}
		}()
		_, err = io.Copy(conn, conn)
		if err != nil {
			t.Error(err)
			return
		}
	}()
	client := &tcpTransporter{
		Address:     ln.Addr().String(),
		Timeout:     1 * time.Second,
		IdleTimeout: 100 * time.Millisecond,
	}
	defer func() {
		if err := client.Close(); err != nil {
			t.Error(err)
		}
		if err := ln.Close(); err != nil {
			t.Error(err)
		}
		<-serverDone
	}()
	req := []byte{0, 1, 0, 2, 0, 2, 1, 2}
	rsp, err := client.Send(req)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(req, rsp) {
		t.Fatalf("unexpected response: %x", rsp)
	}
	time.Sleep(150 * time.Millisecond)
	client.mu.Lock()
	defer client.mu.Unlock()
	if client.conn != nil {
		t.Fatalf("connection is not closed: %+v", client.conn)
	}
}

type failingWriteConn struct {
	net.Conn
	writeErr error
	closeErr error
}

func (c *failingWriteConn) SetDeadline(time.Time) error { return nil }
func (c *failingWriteConn) Write([]byte) (int, error)   { return 0, c.writeErr }
func (c *failingWriteConn) Close() error                { return c.closeErr }

func TestTCPWriteErrorReportsCloseError(t *testing.T) {
	writeErr := errors.New("write failed")
	closeErr := errors.New("close failed")
	var output bytes.Buffer
	client := &tcpTransporter{
		conn:   &failingWriteConn{writeErr: writeErr, closeErr: closeErr},
		Logger: log.New(&output, "", 0),
	}

	_, err := client.Send([]byte{1})
	if err != writeErr {
		t.Fatalf("expected write error, got %v", err)
	}
	if !strings.Contains(output.String(), closeErr.Error()) {
		t.Fatalf("close error was not logged: %s", output.String())
	}
}

type failingFlushConn struct {
	net.Conn
	response *bytes.Reader
	flushErr error
}

func (c *failingFlushConn) SetDeadline(time.Time) error     { return nil }
func (c *failingFlushConn) SetReadDeadline(time.Time) error { return c.flushErr }
func (c *failingFlushConn) Write(data []byte) (int, error)  { return len(data), nil }
func (c *failingFlushConn) Read(data []byte) (int, error)   { return c.response.Read(data) }

func TestTCPInvalidLengthReportsFlushError(t *testing.T) {
	for _, length := range []uint16{0, tcpMaxLength} {
		t.Run(fmt.Sprint(length), func(t *testing.T) {
			header := make([]byte, tcpHeaderSize)
			binary.BigEndian.PutUint16(header[4:], length)
			var output bytes.Buffer
			client := &tcpTransporter{
				conn:   &failingFlushConn{response: bytes.NewReader(header), flushErr: errors.New("flush failed")},
				Logger: log.New(&output, "", 0),
			}
			_, err := client.Send([]byte{1})
			if err == nil || !strings.Contains(err.Error(), "length in response header") {
				t.Fatalf("expected invalid length error, got %v", err)
			}
			if !strings.Contains(output.String(), "flush failed") {
				t.Fatalf("flush error was not logged: %s", output.String())
			}
		})
	}
}

func BenchmarkTCPEncoder(b *testing.B) {
	encoder := tcpPackager{
		SlaveId: 10,
	}
	pdu := ProtocolDataUnit{
		FunctionCode: 1,
		Data:         []byte{2, 3, 4, 5, 6, 7, 8, 9},
	}
	for i := 0; i < b.N; i++ {
		_, err := encoder.Encode(&pdu)
		if err != nil {
			b.Fatal(err)
		}
	}
}

func BenchmarkTCPDecoder(b *testing.B) {
	decoder := tcpPackager{
		SlaveId: 10,
	}
	adu := []byte{0, 1, 0, 0, 0, 6, 17, 3, 0, 120, 0, 3}
	for i := 0; i < b.N; i++ {
		_, err := decoder.Decode(adu)
		if err != nil {
			b.Fatal(err)
		}
	}
}
