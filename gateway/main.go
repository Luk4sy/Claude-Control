// Only the local upstream may be dialed. No target lookup or direct fallback.
package main

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

type Gate struct {
	sync.Mutex
	until    time.Time
	epoch    uint64
	peers    map[net.Conn]bool
	upstream string
}

func (g *Gate) closeLocked() {
	g.until = time.Time{}
	g.epoch++
	for c := range g.peers {
		c.Close()
		delete(g.peers, c)
	}
}
func (g *Gate) grant(d time.Duration) {
	g.Lock()
	defer g.Unlock()
	if !time.Now().Before(g.until) || d <= 0 {
		g.closeLocked()
	}
	if d > 0 {
		g.until = time.Now().Add(d)
	}
}
func (g *Gate) expire() {
	g.Lock()
	defer g.Unlock()
	if !g.until.IsZero() && !time.Now().Before(g.until) {
		g.closeLocked()
	}
}
func (g *Gate) keep(c net.Conn, id uint64) bool {
	g.Lock()
	defer g.Unlock()
	if id != g.epoch || !time.Now().Before(g.until) {
		return false
	}
	g.peers[c] = true
	return true
}
func (g *Gate) drop(c net.Conn) { c.Close(); g.Lock(); delete(g.peers, c); g.Unlock() }
func (g *Gate) serve(c net.Conn) {
	defer g.drop(c)
	c.SetDeadline(time.Now().Add(12 * time.Second))
	g.Lock()
	id, upstream := g.epoch, g.upstream
	g.Unlock()
	if !g.keep(c, id) {
		io.WriteString(c, "HTTP/1.1 503 Service Unavailable\r\nConnection: close\r\n\r\n")
		return
	}
	limit := &io.LimitedReader{R: c, N: 16384}
	r := bufio.NewReader(limit)
	req, e := http.ReadRequest(r)
	if e != nil || req.Method != "CONNECT" || req.ContentLength != 0 || len(req.TransferEncoding) > 0 {
		return
	}
	h, p, e := net.SplitHostPort(req.RequestURI)
	n, err := strconv.Atoi(p)
	if e != nil || err != nil || h == "" || n < 1 || n > 65535 || strings.ContainsAny(h, " /@?#\\\r\n\t") {
		return
	}
	dest := net.JoinHostPort(h, strconv.Itoa(n))
	u, e := net.DialTimeout("tcp4", upstream, 3*time.Second)
	if e != nil {
		io.WriteString(c, "HTTP/1.1 502 Bad Gateway\r\n\r\n")
		return
	}
	defer g.drop(u)
	if !g.keep(u, id) {
		return
	}
	u.SetDeadline(time.Now().Add(10 * time.Second))
	fmt.Fprintf(u, "CONNECT %s HTTP/1.1\r\nHost: %s\r\n\r\n", dest, dest)
	b := bufio.NewReader(u)
	resp, e := http.ReadResponse(b, req)
	if e != nil || resp.StatusCode != 200 {
		io.WriteString(c, "HTTP/1.1 502 Bad Gateway\r\n\r\n")
		return
	}
	c.SetDeadline(time.Time{})
	u.SetDeadline(time.Time{})
	if _, e = io.WriteString(c, "HTTP/1.1 200 Connection Established\r\n\r\n"); e != nil {
		return
	}
	go func() { io.Copy(u, io.MultiReader(io.LimitReader(r, int64(r.Buffered())), c)); u.Close() }()
	io.Copy(c, b)
}
func main() {
	l, e := net.Listen("tcp4", "127.0.0.1:17897")
	if e != nil {
		os.Exit(2)
	}
	serveGateway(l)
}

func serveGateway(l net.Listener) {
	g := &Gate{peers: map[net.Conn]bool{}}
	go func() {
		for {
			c, e := l.Accept()
			if e != nil {
				os.Exit(3)
			}
			go g.serve(c)
		}
	}()
	go func() {
		for range time.Tick(200 * time.Millisecond) {
			g.expire()
		}
	}()
	fmt.Println("ready")
	s := bufio.NewScanner(os.Stdin)
	for s.Scan() {
		port, err := strconv.Atoi(strings.TrimPrefix(s.Text(), "allow:"))
		if strings.HasPrefix(s.Text(), "allow:") && err == nil && port > 0 && port <= 65535 && port != 17897 {
			g.Lock()
			next := "127.0.0.1:" + strconv.Itoa(port)
			if g.upstream != next {
				g.closeLocked()
				g.upstream = next
			}
			g.Unlock()
			g.grant(12 * time.Second)
		} else {
			g.grant(0)
		}
	}
	g.grant(0)
}
