package main

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"strings"
	"testing"
	"time"
)

// This test starts a separate gateway on an ephemeral loopback port. The proxy
// echoes bytes locally. No installed gateway, public host or real account is used.
func TestProcessLifecycle(t *testing.T) {
	if os.Getenv("CC_GATE_TEST_CHILD") == "yes" {
		listener, err := net.Listen("tcp4", "127.0.0.1:0")
		if err != nil {
			t.Fatal(err)
		}
		fmt.Println(listener.Addr())
		serveGateway(listener)
		return
	}

	proxy := fakeUpstream(t)
	second := fakeUpstream(t)
	child := exec.Command(os.Args[0], "-test.run=^TestProcessLifecycle$")
	child.Env = append(os.Environ(), "CC_GATE_TEST_CHILD=yes")
	child.Stderr = os.Stderr
	stdin, err := child.StdinPipe()
	if err != nil {
		t.Fatal(err)
	}
	stdout, err := child.StdoutPipe()
	if err != nil {
		t.Fatal(err)
	}
	if err := child.Start(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		stdin.Close()
		if child.ProcessState == nil {
			child.Process.Kill()
			child.Wait()
		}
	})
	reader := bufio.NewReader(stdout)
	line, err := reader.ReadString('\n')
	if err != nil {
		t.Fatal(err)
	}
	address := strings.TrimSpace(line)
	if !strings.HasPrefix(address, "127.0.0.1:") || address == "127.0.0.1:17897" {
		t.Fatal("not a test listener")
	}
	if line, err = reader.ReadString('\n'); err != nil || line != "ready\n" {
		t.Fatal("missing ready")
	}
	command := func(value string) {
		t.Helper()
		if _, e := fmt.Fprintln(stdin, value); e != nil {
			t.Fatal(e)
		}
	}
	allow := func(p net.Listener) { command(fmt.Sprintf("allow:%d", p.Addr().(*net.TCPAddr).Port)) }
	client := func(code int) net.Conn {
		t.Helper()
		// The listener and the control pipe are intentionally asynchronous.
		deadline := time.Now().Add(2 * time.Second)
		for {
			c, e := net.DialTimeout("tcp4", address, time.Second)
			if e != nil {
				t.Fatal(e)
			}
			c.SetDeadline(time.Now().Add(2 * time.Second))
			if code != 503 {
				fmt.Fprint(c, "CONNECT test.invalid:443 HTTP/1.1\r\nHost: test.invalid\r\n\r\n")
			}
			response, e := http.ReadResponse(bufio.NewReader(c), &http.Request{Method: "CONNECT"})
			if e != nil {
				c.Close()
				t.Fatal(e)
			}
			if code == 200 && response.StatusCode == 503 && time.Now().Before(deadline) {
				c.Close()
				time.Sleep(10 * time.Millisecond)
				continue
			}
			if response.StatusCode != code {
				c.Close()
				t.Fatalf("got %d, expected %d", response.StatusCode, code)
			}
			if code == 200 {
				if _, e = c.Write([]byte("ok")); e != nil {
					t.Fatal(e)
				}
				data := make([]byte, 2)
				if _, e = io.ReadFull(c, data); e != nil || string(data) != "ok" {
					t.Fatal("no relay")
				}
			}
			return c
		}
	}
	closed := func(c net.Conn, deadline time.Duration) {
		t.Helper()
		defer c.Close()
		c.SetReadDeadline(time.Now().Add(deadline))
		if _, e := c.Read(make([]byte, 1)); e != io.EOF {
			t.Fatalf("expected closed tunnel: %v", e)
		}
	}
	client(503).Close()
	allow(proxy)
	a, b := client(200), client(200)
	command("deny")
	closed(a, time.Second)
	closed(b, time.Second)
	client(503).Close()
	t.Log("lock closed both live connections and refused a new one")
	allow(proxy)
	a = client(200)
	allow(second)
	closed(a, time.Second)
	client(200).Close()
	second.Close()
	client(502).Close()
	t.Log("new upstream invalidated old sockets, offline upstream returned 502")
	allow(proxy)
	a = client(200)
	command("allow:17897")
	closed(a, time.Second)
	client(503).Close()
	start := time.Now()
	allow(proxy)
	a = client(200)
	closed(a, 15*time.Second)
	elapsed := time.Since(start)
	if elapsed < 12*time.Second || elapsed > 15*time.Second {
		t.Fatalf("unexpected lease %v", elapsed)
	}
	client(503).Close()
	t.Logf("no renewal closed tunnel after %v", elapsed.Round(time.Millisecond))
	allow(proxy)
	a = client(200)
	stdin.Close()
	closed(a, time.Second)
	if err := child.Wait(); err != nil {
		t.Fatal(err)
	}
	t.Log("restored after fresh approval, stopped on controller EOF")
}

func fakeUpstream(t *testing.T) net.Listener {
	t.Helper()
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { listener.Close() })
	go func() {
		for {
			client, err := listener.Accept()
			if err != nil {
				return
			}
			go func(c net.Conn) {
				defer c.Close()
				in := bufio.NewReader(c)
				req, err := http.ReadRequest(in)
				if err != nil || req.Method != "CONNECT" || req.Host != "test.invalid:443" {
					return
				}
				io.WriteString(c, "HTTP/1.1 200 Connection Established\r\n\r\n")
				io.Copy(c, in)
			}(client)
		}
	}()
	return listener
}
