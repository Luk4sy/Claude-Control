import Foundation

struct PathEvidence: Equatable {
    let cloudflare: String?
    let ipify: String?
    let ipv6: String?
    let dns: Bool
    let resolver: ResolverPath

    var consensus: String? { cloudflare == ipify ? cloudflare : nil }
    var mismatch: Bool { cloudflare != nil && ipify != nil && cloudflare != ipify }

    static func traceAddress(_ body: String) -> String? {
        let lines = body.split(whereSeparator: \.isNewline).filter { $0.hasPrefix("ip=") }
        guard lines.count == 1 else { return nil }
        return IPAddress.publicV4(String(lines[0].dropFirst(3)))
    }

    static func validAnswer(_ body: String) -> Bool {
        struct Response: Decodable {
            struct Record: Decodable {
                let name: String
                let type: Int
                let data: String
            }
            let Status: Int
            let Answer: [Record]
        }
        guard let reply = try? JSONDecoder().decode(Response.self, from: Data(body.utf8)),
            reply.Status == 0
        else { return false }
        return reply.Answer.contains { record in
            record.type == 28 && ["example.com", "example.com."].contains(record.name.lowercased())
                && IPAddress.publicV6(record.data) != nil
        }
    }
}
