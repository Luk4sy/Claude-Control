import Foundation

enum SetupError: LocalizedError {
    case message(String)
    var errorDescription:String? {if case .message(let text)=self{return text};return nil}
}

// Keep only the previous HTTPS proxy for rollback, never other environment secrets.
struct CodeSettings {
    let file:URL
    let backup:URL
    let gateway:String
    let fallback:String
    private struct Previous:Codable {var proxy:String?;var hadEnv:Bool}
    func readData() throws -> Data? {
        let fs=FileManager.default
        if (try? fs.destinationOfSymbolicLink(atPath:file.path)) != nil ||
           (try? fs.destinationOfSymbolicLink(atPath:file.deletingLastPathComponent().path)) != nil {
            throw SetupError.message("配置使用符号链接，已跳过")
        }
        guard fs.fileExists(atPath:file.path) else{return nil}
        return try Data(contentsOf:file)
    }
    func apply(_ enable:Bool)throws {
        let fs=FileManager.default
        let before=try readData()
        guard var root=try JSONSerialization.jsonObject(with:before ?? Data("{}".utf8)) as? [String:Any],
            var env=(root["env"] ?? [String:String]()) as? [String:Any],
            env["HTTPS_PROXY"] == nil || env["HTTPS_PROXY"] is String else {
            throw SetupError.message("settings.json 格式异常，未改写")
        }
        let current=env["HTTPS_PROXY"] as? String
        if enable == (current==gateway) {return}
        if let lower=env["https_proxy"] as? String, !lower.isEmpty && lower != gateway && enable {
            throw SetupError.message("已有小写 https_proxy，需先处理冲突")
        }
        if enable {
            let record=Previous(proxy:current,hadEnv:root["env"] != nil)
            try JSONEncoder().encode(record).write(to:backup,options:.atomic)
            try fs.setAttributes([.posixPermissions:0o600],ofItemAtPath:backup.path)
            env["HTTPS_PROXY"]=gateway
            root["env"]=env
        }else{
            let prior=fs.fileExists(atPath:backup.path) ? try JSONDecoder().decode(Previous.self,from:Data(contentsOf:backup)) : Previous(proxy:fallback,hadEnv:true)
            env["HTTPS_PROXY"]=prior.proxy
            if !prior.hadEnv && env.isEmpty {root.removeValue(forKey:"env")} else {root["env"]=env}
        }
        let data=try JSONSerialization.data(withJSONObject:root,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
        try fs.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        guard try readData()==before else {throw SetupError.message("配置刚被其他程序更改，请重试")}
        try data.write(to:file,options:.atomic)
        try fs.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path)
        if !enable && fs.fileExists(atPath:backup.path) {try fs.removeItem(at:backup)}
    }
}
