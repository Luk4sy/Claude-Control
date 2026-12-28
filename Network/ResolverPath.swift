import Darwin
import Foundation

enum ResolverPath: Equatable {
    case unknown, local, tunnel, other

    var label: String {
        switch self {
        case .unknown: "未能核对"
        case .local: "含本机转发"
        case .tunnel: "均经指定 TUN"
        case .other: "含其他网卡"
        }
    }

    // scutil describes configured resolvers, not the destination of every query.
    // Ignore per-domain, mDNS and interface-scoped sections. No DNS packets are sent.
    static func inspect(_ text: String, tunnel: String, route: (String) -> String) -> Self {
        let unscoped = text.components(separatedBy: "DNS configuration (for scoped queries)")[0]
        var addresses = Set<String>()
        for block in unscoped.components(separatedBy: "resolver #").dropFirst() {
            let rows = block.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            guard !rows.contains(where: { $0.hasPrefix("domain ") || $0.hasPrefix("domain:") }) else { continue }
            for row in rows where row.hasPrefix("nameserver[") {
                guard let value = row.split(separator: ":", maxSplits: 1).last else { continue }
                addresses.insert(value.trimmingCharacters(in: .whitespaces))
            }
        }
        guard !addresses.isEmpty, addresses.count <= 12 else { return .unknown }
        var local = false
        var unknown = false
        for address in addresses {
            let parts = address.components(separatedBy: "%")
            let host = parts[0]
            guard
                parts.count == 1
                    || (parts.count == 2 && !parts[1].isEmpty
                        && parts[1].utf8.allSatisfy({ $0.isASCIIAlphaNumeric })),
                IPAddress.bytes(host, family: AF_INET) != nil || IPAddress.bytes(host, family: AF_INET6) != nil
            else {
                unknown = true
                continue
            }
            if IPAddress.isLoopback(host) {
                local = true
                continue
            }
            let device = route(address)
            if device.isEmpty { unknown = true } else if device != tunnel { return .other }
        }
        return unknown ? .unknown : (local ? .local : .tunnel)
    }
}

extension UInt8 {
    fileprivate var isASCIIAlphaNumeric: Bool {
        (48...57).contains(self) || (65...90).contains(self) || (97...122).contains(self)
    }
}
