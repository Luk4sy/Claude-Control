import Foundation
let d=UserDefaults.standard
let domain="com.apple.dock"
let root=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
var prefs=d.persistentDomain(forName:domain)!
var items=prefs["persistent-apps"] as! [[String:Any]]
let remove=CommandLine.arguments.contains("--remove")
let key="persistent-apps" as CFString
for name in ["Claude","Orca"] {
    let label=name+" · 克学版"
    let url=root.appendingPathComponent(label+".app",isDirectory:true)
    let id="local.netharbor.launch."+name
    let match:([String:Any])->Bool={v in
        guard let tile=v["tile-data"] as? [String:Any] else{return false}
        return tile["bundle-identifier"] as? String == id || tile["file-label"] as? String == label
    }
    if remove {items.removeAll(where:match);continue}
    guard Bundle(url:url)?.bundleIdentifier==id else{fatalError("Missing launcher")}
    let index=items.firstIndex(where:match)
    let data:[String:Any]=["file-data":["_CFURLString":url.absoluteString,"_CFURLStringType":15],"file-label":label,"bundle-identifier":id,"file-type":41]
    let tile:[String:Any]=["tile-type":"file-tile","tile-data":data]
    if let index {items[index]=tile} else {items.append(tile)}
}
CFPreferencesSetAppValue(key,items as CFArray,domain as CFString)
guard CFPreferencesAppSynchronize(domain as CFString) else{exit(1)}
print("Dock",items.count)
