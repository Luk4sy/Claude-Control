import Foundation

struct NetworkProfile:Codable,Equatable {
    let port:Int
    let device:String
    static var file:URL {dir.appendingPathComponent("network-profile.json")}
    static var exists: Bool { fm.fileExists(atPath: file.path) }
    static var saved:Self? {
        guard let raw=try? Data(contentsOf:file) else{return nil}
        return try? JSONDecoder().decode(Self.self,from:raw)
    }
    static func proxyPort(_ output:String)->Int? {
        let rows=output.components(separatedBy:"\n").map{$0.trimmingCharacters(in:.whitespaces)}
        guard rows.contains("HTTPSEnable : 1"),
            rows.contains("HTTPSProxy : 127.0.0.1") || rows.contains("HTTPSProxy : localhost"),
            let row=rows.first(where:{$0.hasPrefix("HTTPSPort : ")}),
            let port=Int(row.dropFirst(12)), (1...65535).contains(port),port != 17897 else{return nil}
        return port
    }
    static func valid(_ name:String)->Bool {
        name.hasPrefix("utun") && UInt32(name.dropFirst(4)) != nil
    }
    func save() throws {
        try JSONEncoder().encode(self).write(to:Self.file,options:.atomic)
    }
}
