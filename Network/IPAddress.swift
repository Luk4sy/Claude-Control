import Darwin
import Foundation

enum IPAddress {
    // Parse literals only. Never resolve a name while inspecting a route or socket.
    static func bytes(_ string: String, family: Int32) -> [UInt8]? {
        guard !string.isEmpty, !string.utf8.contains(0) else { return nil }
        var result = [UInt8](repeating: 0, count: family == AF_INET ? 4 : 16)
        guard inet_pton(family, string, &result) == 1 else { return nil }
        return result
    }

    static func publicV4(_ value: String) -> String? {
        guard let a = bytes(value, family: AF_INET) else { return nil }
        switch (a[0], a[1], a[2]) {
        case (0, _, _), (10, _, _), (127, _, _), (100, 64...127, _), (169, 254, _),
            (172, 16...31, _), (192, 0, 0), (192, 0, 2), (192, 168, _),
            (198, 18...19, _), (198, 51, 100), (203, 0, 113), (224...255, _, _):
            return nil
        default: return value
        }
    }

    static func publicV6(_ value: String) -> String? {
        guard let a = bytes(value, family: AF_INET6), a[0] & 0xe0 == 0x20,
            !a.starts(with: [0x20, 0x01, 0x0d, 0xb8])
        else { return nil }
        return value
    }

    static func isLoopback(_ host: String) -> Bool {
        if let v4 = bytes(host, family: AF_INET) { return v4[0] == 127 }
        guard let v6 = bytes(host, family: AF_INET6) else { return false }
        if v6.prefix(15).allSatisfy({ $0 == 0 }) { return v6[15] == 1 }
        return v6.prefix(10).allSatisfy { $0 == 0 } && v6[10...12].elementsEqual([255, 255, 127])
    }
}
