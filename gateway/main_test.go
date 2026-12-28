package main

import (
	"bufio"
	"io"
	"net"
	"strings"
	"testing"
	"time"
)

func TestGate(t *testing.T) {
	l, e := net.Listen("tcp4", "127.0.0.1:0")
	if e != nil {
		t.Fatal(e)
	}
	g := Gate{peers: map[net.Conn]bool{}, upstream: l.Addr().String()}
	connect := func(code string) net.Conn {
		a, b := net.Pipe()
		go g.serve(a)
		b.SetDeadline(time.Now().Add(2 * time.Second))
		if code != "503" {
			go io.WriteString(b, "CONNECT example.invalid:443 HTTP/1.1\r\nHost: example.invalid\r\n\r\n")
		}
		r := bufio.NewReader(b)
		s, _ := r.ReadString('\n')
		if !strings.Contains(s, code) {
			t.Fatal(s, code)
		}
		for {
			v, e := r.ReadString('\n')
			if e != nil || v == "\r\n" {
				break
			}
		}
		return b
	}
	connect("503").Close()
	go func() {
		c, e := l.Accept()
		if e != nil {
			return
		}
		defer c.Close()
		r := bufio.NewReader(c)
		for {
			s, e := r.ReadString('\n')
			if e != nil {
				return
			}
			if s == "\r\n" {
				break
			}
		}
		io.WriteString(c, "HTTP/1.1 200 OK\r\n\r\n")
		io.Copy(c, r)
	}()
	g.grant(time.Second)
	b := connect("200")
	io.WriteString(b, "ok")
	v := make([]byte, 2)
	io.ReadFull(b, v)
	if string(v) != "ok" {
		t.Fatal("relay")
	}
	g.grant(0)
	if _, e := b.Read(v); e != io.EOF {
		t.Fatal("did not close", e)
	}
	l.Close()
	g.grant(time.Second)
	connect("502").Close()
	g.grant(time.Millisecond)
	time.Sleep(5 * time.Millisecond)
	g.expire()
	connect("503").Close()
}
