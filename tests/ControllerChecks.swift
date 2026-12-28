let application = NSApplication.shared
application.setActivationPolicy(.prohibited)
let control = App()
let channel = Pipe()
control.writer = channel.fileHandleForWriting
control.ready = true
control.online = true
var sounds = 0
control.sound = { sounds += 1 }
func expect(_ message: String) {
    let r = String(decoding: channel.fileHandleForReading.availableData, as: UTF8.self)
    assert(r == message + "\n", "unexpected gateway decision: \(r)")
}
try "9.9.9.9".write(to: baseline, atomically: true, encoding: .utf8)
let e = PathEvidence(cloudflare: "9.9.9.9", ipify: "9.9.9.9", ipv6: nil, dns: true, resolver: .tunnel)
let valid = Check(port: 7890, tun: "utun4", v4: "utun4", v6: "utun4", proxy: true, evidence: e, last: Date())
func finish(_ c: Check, epoch: Int? = nil, age: TimeInterval = 0) {
    control.complete(
        c, records: [:], generation: epoch ?? control.epoch,
        started: Date().addingTimeInterval(-age), manual: false)
}
finish(valid)
expect("allow:7890")
assert(control.open)
var boundary = valid
boundary.last = Date().addingTimeInterval(-20.01)
finish(boundary, age: 0.1)
expect("allow:7890")
assert(control.open, "A local check crossing the refresh boundary should not disconnect an active user")
let beforeSleep = control.epoch
control.willSleep()
expect("deny")
assert(!control.open && control.sleeping && control.check.evidence == nil)
control.didWake()
expect("deny")
assert(!control.open && !control.sleeping)
finish(valid, epoch: beforeSleep)
assert(!control.open, "A result from before sleep must not reopen the gateway")
finish(valid)
expect("allow:7890")
let beforeChange = control.epoch
control.networkChanged(available: false)
expect("deny")
control.networkChanged(available: true)
expect("deny")
finish(valid, epoch: beforeChange)
assert(!control.open)
var conflict = valid
conflict.evidence = PathEvidence(cloudflare: "9.9.9.9", ipify: "8.8.8.8", ipv6: nil, dns: true, resolver: .other)
finish(conflict)
expect("deny")
assert(!control.open && control.check.ip.isEmpty)
finish(valid)
expect("allow:7890")
finish(valid, age: 11)
expect("deny")
assert(!control.open, "A late result must not refresh a stale authorization")
print("PASS sleep/wake, offline/online, prior network, conflicting exits, delayed results and clean recovery")
let outside = SocketAudit(
    report: "p2\nf2\nPTCP\nn192.0.2.1:50111->203.0.113.22:443\nTST=ESTABLISHED\n", proxyPort: 7890)
let flagged = DesktopState(running: true, configured: true, connections: 0, audit: outside)
let previous = sounds
control.desktop.receive([.orca: flagged])
control.desktop.receive([.orca: flagged])
assert(sounds == previous + 1 && control.scan.auditWarning)
assert(control.scan.events.first?.contains("Orca") == true)
assert(!read(logfile).contains("203.0.113.22") && !read(logfile).contains("9.9.9.9"))
control.desktop.receive([.orca: DesktopState()])
assert(!control.scan.auditWarning && control.scan.events.first?.contains("Orca") == true)
print("PASS off-gateway alerts logged once, menu updated, no target or exit IP in new events")
