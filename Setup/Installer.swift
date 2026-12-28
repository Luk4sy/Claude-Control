import Cocoa
import ServiceManagement

enum Installer {
    static let apps=home.appendingPathComponent("Applications")
    static let system=URL(fileURLWithPath:"/Applications")
    static let legacy=home.appendingPathComponent("Library/LaunchAgents/local.netharbor.monitor.plist")
    static var stable:Bool {
        [apps,system].contains{ $0.standardizedFileURL.path == Bundle.main.bundleURL.deletingLastPathComponent().standardizedFileURL.path }
    }
    static var hasCode:Bool {
        if fm.fileExists(atPath:settings.path) {return true}
        let choices=["/opt/homebrew/bin/claude","/usr/local/bin/claude",home.path+"/.local/bin/claude",home.path+"/.claude/local/claude"]
        let nvm=home.appendingPathComponent(".nvm/versions/node")
        let bins=(try? fm.contentsOfDirectory(atPath:nvm.path))?.map{nvm.path+"/"+$0+"/bin/claude"} ?? []
        return (choices+bins).contains{fm.isExecutableFile(atPath:$0)}
    }
    static func installLauncher(_ target:Desktop,from assets:URL,to folder:URL)throws -> URL {
        let name=target.rawValue+" · 克学版.app"
        let source=assets.appendingPathComponent(name)
        let dest=folder.appendingPathComponent(name)
        let expected="local.netharbor.launch."+target.rawValue
        guard Bundle(url:source)?.bundleIdentifier==expected else {throw SetupError.message("安装包缺少启动器")}
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        if fm.fileExists(atPath:dest.path) {
            guard Bundle(url:dest)?.bundleIdentifier==expected,
                  (try dest.resourceValues(forKeys:[.isSymbolicLinkKey])).isSymbolicLink != true else{
                throw SetupError.message("已存在同名文件，未覆盖")
            }
            if fm.contentsEqual(atPath:source.path,andPath:dest.path){return dest}
        }
        let temp=folder.appendingPathComponent(".cc-"+UUID().uuidString+".app")
        try fm.copyItem(at:source,to:temp)
        defer {if fm.fileExists(atPath:temp.path){try? fm.removeItem(at:temp)}}
        if fm.fileExists(atPath:dest.path) {
            _=try fm.replaceItemAt(dest,withItemAt:temp)
        } else {try fm.moveItem(at:temp,to:dest)}
        return dest
    }
    static func pins(_ links:[URL],in initial:[[String:Any]])->[[String:Any]] {
        var items=initial
        for link in links {
            guard let id=Bundle(url:link)?.bundleIdentifier else{continue}
            let name=link.deletingPathExtension().lastPathComponent
            let file=URL(fileURLWithPath:link.path,isDirectory:true).absoluteString
            let data:[String:Any]=["file-data":["_CFURLString":file,"_CFURLStringType":15],"file-label":name,"bundle-identifier":id,"file-type":41]
            let tile:[String:Any]=["tile-type":"file-tile","tile-data":data]
            if let index=items.firstIndex(where:{($0["tile-data"] as? [String:Any])?["bundle-identifier"] as? String == id}){
                let prev=items[index]["tile-data"] as? [String:Any]
                if (prev?["file-data"] as? [String:Any])?["_CFURLString"] as? String != file {items[index]=tile}
            } else {items.append(tile)}
        }
        return items
    }
    static func pin(_ links:[URL])throws {
        let key="persistent-apps" as CFString, domain="com.apple.dock" as CFString
        guard let old=CFPreferencesCopyAppValue(key,domain) as? [[String:Any]] else{throw SetupError.message("无法读取 Dock，启动器已放入个人应用目录")}
        let new=pins(links,in:old)
        if (old as NSArray).isEqual(to:new){return}
        try PropertyListSerialization.data(fromPropertyList:old,format:.binary,options:0).write(to:dir.appendingPathComponent("dock-before.plist"),options:.atomic)
        CFPreferencesSetAppValue(key,new as CFArray,domain)
        guard CFPreferencesAppSynchronize(domain) else{throw SetupError.message("Dock 写入失败，请手动固定入口")}
        _=run("/usr/bin/killall",["-u",NSUserName(),"Dock"])
    }
    static func configure(_ targets:Set<Desktop>,code:Bool,login:Bool)->[String] {
        var results=[String](),links=[URL]()
        for target in Desktop.allCases where targets.contains(target) {
            do {
                guard target.installed,let resources=Bundle.main.resourceURL else{throw SetupError.message("未安装")}
                let link=try installLauncher(target,from:resources.appendingPathComponent("Launchers"),to:apps)
                links.append(link)
                results.append("✓ "+target.title+" 启动器已就绪")
            }catch{results.append("⚠ "+target.title+" · "+error.localizedDescription)}
        }
        if !links.isEmpty {
            do{try pin(links)}catch{results.append("⚠ "+error.localizedDescription)}
        }
        if code {
            do {try codeSettings.apply(true);results.append("✓ Claude Code 已配置，新会话生效")}
            catch{results.append("⚠ Claude Code · "+error.localizedDescription)}
        }
        if login && !fm.fileExists(atPath:legacy.path) {
            do {
                if SMAppService.mainApp.status != .enabled {try SMAppService.mainApp.register()}
                if SMAppService.mainApp.status != .enabled {results.append("⚠ 请在系统设置的登录项中允许启动")}
            }catch {results.append("⚠ 登录启动未启用，请在系统设置中添加")}
        }
        return results
    }
}
