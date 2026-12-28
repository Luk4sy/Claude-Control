let raw = """
    p22
    f1
    PTCP
    n127.0.0.1:42322->127.0.0.1:17897
    TST=ESTABLISHED
    f2
    PTCP
    n192.0.2.1:55555->203.0.113.7:443
    TST=ESTABLISHED
    f3
    PTCP
    n[::1]:50111->[::1]:8000
    TST=ESTABLISHED
    f4
    PTCP
    n127.0.0.1:50432->127.0.0.1:7890
    TST=ESTABLISHED
    f5
    PTCP
    n192.0.2.1:55544->203.0.113.8:443
    TST=CLOSED
    f6
    PTCP
    n*:8080
    TST=LISTEN
    p24
    f1
    PUDP
    n*:5353
    f2
    PUDP
    n[2001:db8::2]:43533->[2001:db8::5]:443
    f3
    PTCP
    n[::ffff:127.0.0.1]:5000->[::ffff:127.0.0.1]:8888
    TST=ESTABLISHED
    f4
    PUDP
    n127.0.0.1:4000->127.0.0.1:17897
    f5
    PTCP
    n192.0.2.1:55500->198.18.0.5:443
    TST=ESTABLISHED
    """
let summary = SocketAudit(report: raw, proxyPort: 7890)
assert(summary.gateway == 1 && summary.tcp == 2 && summary.udp == 1 && summary.upstream == 1)
assert(!summary.description.contains("203.0.113") && !summary.description.contains("443"))
let mixed = DesktopState(running: true, configured: true, connections: 1, audit: summary)
func badge(_ s: DesktopState, _ g: GatewayAccess) -> AppNetworkStatus {
    .desktop(s, installed: true, pending: false, gateway: g)
}
assert(badge(mixed, .allowed) == .outside(4))
assert(badge(mixed, .blocked("手动锁定")) == .outside(4))
assert(badge(mixed, .checking("复检")) == .outside(4))
let empty = SocketAudit(report: "", proxyPort: 7890)
assert(empty.outside == 0)
let missing = DesktopState(running: true, configured: true, auditFailed: true)
assert(badge(missing, .allowed) == .auditUnavailable)
assert(badge(missing, .blocked("网络不可用")) == .blocked("网络不可用"))
let normal = DesktopState(running: true, configured: true, connections: 0, audit: empty)
let notManaged = DesktopState(running: true, configured: false, connections: 0, audit: summary)
assert(badge(normal, .allowed) == .idle && badge(notManaged, .allowed) == .ordinary(0))
print("PASS mixed TCP, connected UDP, direct upstream, loopback exclusions, closed sockets, missing audit")
let monitor = DesktopMonitor()
var events = [String]()
monitor.onAudit = { target, warning in
    events.append(target.rawValue + (warning == nil ? " clear" : " warning"))
}
monitor.receive([.orca: mixed])
assert(monitor.hasWarning && events == ["Orca warning"])
monitor.invalidateConnections()
assert(monitor.hasWarning && monitor.states[.orca]?.connections == nil)
monitor.receive([.orca: mixed])
monitor.receive([.orca: missing])
assert(events == ["Orca warning"], "No false recovery on loss of visibility")
monitor.receive([.orca: normal])
monitor.receive([.orca: normal])
monitor.receive([.claude: mixed, .orca: notManaged])
assert(events == ["Orca warning", "Orca clear", "Claude warning"])
print("PASS deduplicated alerts, unknown is not recovery, other app audited separately")
let captured = Desktop.orca.snapshot(
    processes:
        "22 /Applications/Orca.app/Contents/MacOS/Orca\n24 /Applications/Orca.app/Contents/Frameworks/Orca Helper\n",
    proxyPort: 7890
) { command, args in
    if command == "/bin/ps" { return "Orca --proxy-server=http://127.0.0.1:17897" }
    if command == "/usr/sbin/lsof" { return args.contains("22,24") && args.contains("-i") ? raw : nil }
    return nil
}
assert(captured == mixed)
let unreadable = Desktop.orca.snapshot(
    processes: "22 /Applications/Orca.app/Contents/MacOS/Orca\n", proxyPort: 7890
) { command, _ in
    command == "/bin/ps" ? "Orca --proxy-server=http://127.0.0.1:17897" : nil
}
assert(unreadable.auditFailed && unreadable.connections == nil)
print("PASS bundle helper detection and failure reporting")
