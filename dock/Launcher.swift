import Cocoa

@main struct HarborLauncher {
    static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        func error(_ text:String){
            app.activate(ignoringOtherApps:true)
            let a=NSAlert();a.messageText=text;a.runModal()
        }
        guard let name=Bundle.main.object(forInfoDictionaryKey:"HarborTarget") as? String, ["Claude","Orca"].contains(name) else{return}
        let personal=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/克学上网 · Claude Control.app")
        let id="local.netharbor.monitor"
        let global=URL(fileURLWithPath:"/Applications/"+personal.lastPathComponent)
        guard let url=[personal,global].first(where:{Bundle(url:$0)?.bundleIdentifier==id}) else{error("请先安装克学上网 · Claude Control。");return}
        let cfg=NSWorkspace.OpenConfiguration()
        cfg.activates=false
        cfg.createsNewApplicationInstance=true
        cfg.arguments=["--dock-"+name]
        NSWorkspace.shared.openApplication(at:url,configuration:cfg){_,err in
            DispatchQueue.main.async{
                if let err=err {error(err.localizedDescription)}
                app.terminate(nil)
            }
        }
        app.run()
    }
}
