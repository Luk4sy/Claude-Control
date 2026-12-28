import Foundation

struct ProbeClient {
    typealias Command = (String, [String]) -> String
    let command: Command

    func route(_ address: String) -> String {
        let args = address.contains(":") ? ["-inet6", address] : [address]
        let output = command("/sbin/route", ["-n", "get"] + args)
        let line = output.split(separator: "\n").first { $0.contains("interface:") }
        return line?.split(whereSeparator: \.isWhitespace).last.map(String.init) ?? ""
    }

    func measure(port: Int, tunnel: String) -> PathEvidence {
        let urls = [
            "https://1.1.1.1/cdn-cgi/trace",
            "https://api.ipify.org/",
            "https://api6.ipify.org/",
            "https://cloudflare-dns.com/dns-query?name=example.com&type=AAAA",
        ]
        let results = Results()
        // One bounded batch, not four sequential timeouts. Never try a direct fallback.
        DispatchQueue.concurrentPerform(iterations: urls.count + 1) { i in
            if i == urls.count {
                let dns = command("/usr/sbin/scutil", ["--dns"])
                results.setResolver(ResolverPath.inspect(dns, tunnel: tunnel, route: route))
            } else {
                var args = [
                    "-q", "-fsS", "--proto", "=https", "--max-filesize", "16384",
                    "--connect-timeout", "3", "--max-time", "4",
                    "--proxy", "http://127.0.0.1:\(port)", "--noproxy", "",
                ]
                if i == 3 { args += ["--header", "accept: application/dns-json"] }
                let value = command("/usr/bin/curl", args + [urls[i]])
                results.set(value.trimmingCharacters(in: .whitespacesAndNewlines), for: i)
            }
        }
        return results.evidence()
    }

    private final class Results: @unchecked Sendable {
        private let lock = NSLock()
        private var values = Array(repeating: "", count: 4)
        private var resolver: ResolverPath = .unknown

        func set(_ value: String, for index: Int) {
            lock.withLock { values[index] = value }
        }
        func setResolver(_ path: ResolverPath) {
            lock.withLock { resolver = path }
        }
        func evidence() -> PathEvidence {
            lock.withLock {
                PathEvidence(
                    cloudflare: PathEvidence.traceAddress(values[0]),
                    ipify: IPAddress.publicV4(values[1]),
                    ipv6: IPAddress.publicV6(values[2]),
                    dns: PathEvidence.validAnswer(values[3]),
                    resolver: resolver)
            }
        }
    }
}
