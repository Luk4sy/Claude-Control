// Fixtures replace only the OS command boundary. A failed assertion must not
// fall back to curl, change the user's routing table, or touch a real profile.
struct ProbeFixture {
    var proxy = "HTTPSEnable : 1\nHTTPSProxy : 127.0.0.1\nHTTPSPort : 7890"
    var v4 = "utun4", v6 = "utun4", other6 = "utun4"
    var trace = "fl=abc\nip=9.9.9.9\nloc=XX\n"
    var ipify = "9.9.9.9\n"
    var ipv6 = "2606:4700:4700::1111"
    var dns =
        #"{"Status":0,"Question":[{"name":"example.com","type":28}],"Answer":[{"name":"example.com.","type":28,"data":"2606:4700::1"}]}"#
    var resolvers = "DNS configuration\nresolver #1\n  nameserver[0] : 9.9.9.9\n  flags : Request A records\n"
    var resolverPath = "utun4"
    var forbidExternal = false

    func execute(_ command: String, _ args: [String]) -> String {
        switch command {
        case "/usr/sbin/scutil": return args == ["--proxy"] ? proxy : resolvers
        case "/sbin/route":
            let device: String
            switch args.last {
            case "1.1.1.1", "8.8.8.8": device = v4
            case "2606:4700:4700::1111": device = v6
            case "2001:4860:4860::8888": device = other6
            case "9.9.9.9", "2001:db8::1": device = resolverPath
            default: return ""
            }
            return device.isEmpty ? "" : "   interface: \(device)\n"
        case "/usr/bin/curl":
            precondition(!forbidExternal, "A failed prerequisite must stop all outbound tests")
            guard let p = args.firstIndex(of: "--proxy"), args[p + 1] == "http://127.0.0.1:7890",
                let n = args.firstIndex(of: "--noproxy"), args[n + 1].isEmpty,
                args.first == "-q", args.contains("--max-time"),
                let url = args.last, url.hasPrefix("https://")
            else { fatalError("Missing proxy or deadline") }
            if url.hasSuffix("/cdn-cgi/trace") { return trace }
            if url.hasPrefix("https://api.ipify.org") { return ipify }
            if url.hasPrefix("https://api6.ipify.org") { return ipv6 }
            if url.hasPrefix("https://cloudflare-dns.com/dns-query?") { return dns }
            fatalError("Unexpected service")
        case "/usr/bin/dscacheutil": return "ip_address: 9.9.9.9"
        default: fatalError("Unexpected OS command \(command)")
        }
    }
}
var fixture = ProbeFixture()
func checked(_ input: ProbeFixture, _ prev: Check = Check(), full: Bool = true) -> Check {
    var next = prev
    let result = next.sample(full, command: input.execute) { _, _ in }
    assert(result.count == (full ? 5 : 3))
    return next
}
try NetworkProfile(port: 7890, device: "utun4").save()
try "9.9.9.9".write(to: baseline, atomically: true, encoding: .utf8)
let good = checked(fixture)
assert(good.issue.isEmpty && good.ip == "9.9.9.9" && good.dns)
fixture.ipify = "8.8.8.8"
let split = checked(fixture, good)
assert(!split.issue.isEmpty && split.ip.isEmpty, "Two disagreeing providers must not yield a trusted address")
fixture.ipify = ""
let missing = checked(fixture, good)
assert(!missing.issue.isEmpty && missing.ip.isEmpty, "One provider cannot authorize alone")
fixture = ProbeFixture()
fixture.trace = ""
assert(!checked(fixture, good).issue.isEmpty)
fixture.trace = "ip=8.8.8.8\n"
fixture.ipify = "8.8.8.8"
let changed = checked(fixture, good)
assert(changed.issue == "出口 IP 待确认" && changed.ip == "8.8.8.8" && read(baseline) == "9.9.9.9")
for address in ["127.0.0.1", "10.0.0.9", "0.0.0.0", "::1", "bad", "9.9.9.9\n8.8.8.8", "198.18.0.2"] {
    fixture.trace = "ip=\(address)\n"
    fixture.ipify = address
    assert(checked(fixture, good).ip.isEmpty)
}
print("PASS two matching public IPv4 results required, failed samples erase old trust")
fixture = ProbeFixture()
fixture.forbidExternal = true
assert(checked(fixture, good, full: false).issue.isEmpty)
fixture.other6 = "en0"
assert(!checked(fixture, good).issue.isEmpty)
fixture.other6 = "utun4"
fixture.v4 = "utun3"
let lost = checked(fixture, good)
assert(!lost.issue.isEmpty && lost.ip.isEmpty && !lost.dns)
fixture.v4 = "utun4"
fixture.proxy = ""
assert(!checked(fixture, good).issue.isEmpty)
print("PASS fast samples reuse recent results, local failures skip all remote probes")
fixture = ProbeFixture()
for answer in [
    "", "{}", #"{"Status":3}"#,
    #"{"Status":0,"Answer":[{"type":28,"name":"other.example","data":"2606:4700::1"}]}"#,
    #"{"Status":0,"Answer":[{"type":28,"name":"example.com","data":"not-an-address"}]}"#,
] {
    fixture.dns = answer
    let denied = checked(fixture, good)
    assert(!denied.dns && !denied.issue.isEmpty)
}
print("PASS refused DNS errors, wrong domain and malformed AAAA data")
assert(good.evidence?.resolver == .tunnel && good.evidence?.ipv6 == "2606:4700:4700::1111")
fixture = ProbeFixture()
fixture.resolverPath = "en0"
fixture.ipv6 = "9.9.9.9"
let uncertain = checked(fixture, good)
assert(uncertain.issue.isEmpty && uncertain.evidence?.ipv6 == nil && uncertain.evidence?.resolver == .other)
fixture.resolvers =
    "resolver #1\n  nameserver[0] : ::1\nDNS configuration (for scoped queries)\nresolver #1\n  nameserver[0] : 9.9.9.9"
assert(checked(fixture, good).evidence?.resolver == .local)
fixture.resolvers = "resolver #1\n  domain : example.test\n  nameserver[0] : 9.9.9.9"
assert(checked(fixture, good).evidence?.resolver == .unknown)
assert(lost.evidence == nil && !split.canApprove && changed.canApprove)
assert(!good.needsFull(at: good.last.addingTimeInterval(18)))
assert(good.needsFull(at: good.last.addingTimeInterval(20)))
assert(good.needsFull(at: good.last.addingTimeInterval(-2)))
assert(!good.canApprove)
print("PASS IPv6 diagnostics and DNS route warnings are separate from gateway authorization")
// With a slow upstream the system proxy may change without a path notification
// while the remote batch is still running. Do not commit that old decision.
let stable = ProbeFixture()
var proxyReads = 0
var moved = good
let moveReport = moved.sample(
    true,
    command: { command, arguments in
        if command == "/usr/sbin/scutil" && arguments == ["--proxy"] {
            proxyReads += 1
            if proxyReads > 1 { return "" }
        }
        return stable.execute(command, arguments)
    }
) { _, _ in }
assert(
    !moved.issue.isEmpty && moved.evidence == nil && moveReport[.proxy]?.phase == .fail,
    "A network change during the remote checks must discard the whole result")
try "bad profile".write(to: NetworkProfile.file, atomically: true, encoding: .utf8)
var mustStayLocal = ProbeFixture()
mustStayLocal.forbidExternal = true
assert(!checked(mustStayLocal, good).issue.isEmpty, "A corrupt binding must not be silently rediscovered")
print("PASS stale local proxy after remote batch and damaged network profile")
