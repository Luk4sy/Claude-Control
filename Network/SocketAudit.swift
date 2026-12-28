import Foundation

/// Only counters survive sampling. A peer outside this gateway may still be
/// routed through a TUN, a local service or another proxy.
struct SocketAudit: Equatable {
    private(set) var gateway = 0
    private(set) var tcp = 0
    private(set) var udp = 0
    private(set) var upstream = 0
    var outside: Int { tcp + udp + upstream }
    var description: String { "TCP \(tcp) · UDP \(udp) · 直连本机代理 \(upstream)" }

    init(report: String, proxyPort: Int) {
        var transport = ""
        var endpoint = ""
        var established = false
        // lsof -F starts each file with f. TCP state may follow the name.
        for item in report.split(separator: "\n") {
            switch item.first {
            case "p", "f":
                record(transport, endpoint, established, proxyPort)
                transport = ""
                endpoint = ""
                established = false
            case "P": transport = String(item.dropFirst())
            case "n": endpoint = String(item.dropFirst())
            case "T": if item == "TST=ESTABLISHED" { established = true }
            default: break
            }
        }
        record(transport, endpoint, established, proxyPort)
    }

    private mutating func record(_ transport: String, _ endpoint: String, _ established: Bool, _ proxyPort: Int) {
        guard (transport == "TCP" && established) || transport == "UDP",
            let arrow = endpoint.range(of: "->"), let colon = endpoint.lastIndex(of: ":"),
            colon > arrow.upperBound, let port = Int(endpoint[endpoint.index(after: colon)...])
        else { return }
        let host = endpoint[arrow.upperBound..<colon].trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if IPAddress.isLoopback(host) {
            if transport == "TCP" && host == "127.0.0.1" && port == 17897 {
                gateway += 1
            } else if port == proxyPort && proxyPort > 0 {
                upstream += 1
            }
        } else if transport == "TCP" {
            tcp += 1
        } else {
            udp += 1
        }
    }
}
