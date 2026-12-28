import Cocoa
import SwiftUI
import Combine

enum Desktop: String,CaseIterable {
    case claude="Claude",orca="Orca"
    var title:String { self == .claude ? "Claude 桌面版" : "Orca" }
    var id:String { self == .claude ? "com.anthropic.claudefordesktop":"com.stablyai.orca" }
    var url:URL {
        let system=URL(fileURLWithPath:"/Applications/"+rawValue+".app")
        return [system,Installer.apps.appendingPathComponent(rawValue+".app")].first{Bundle(url:$0)?.bundleIdentifier==id} ?? system
    }
    var installed:Bool {Bundle(url:url)?.bundleIdentifier==id}
    var running:NSRunningApplication? { NSRunningApplication.runningApplications(withBundleIdentifier:id).first{!$0.isTerminated} }
    var flag:String { "--proxy-server="+local }
    func usesFlag(_ pid:pid_t)->Bool {
        run("/bin/ps",["-ww","-p",String(pid),"-o","command="]).split(whereSeparator:{$0.isWhitespace}).contains(Substring(flag))
    }
    func snapshot(processes: String, proxyPort: Int,
                  query: (String, [String]) -> String? = output) -> DesktopState {
        let prefix = url.path + "/Contents/"
        let pairs: [[Substring]] = processes.split(separator: "\n").map {
            $0.split(maxSplits: 1, whereSeparator: \.isWhitespace)
        }
        let rows = pairs.filter { row -> Bool in
            guard row.count == 2, Int32(row[0]) != nil else { return false }
            return row[1].hasPrefix(prefix)
        }
        guard let main = rows.first(where: { $0[1] == prefix+"MacOS/"+rawValue }) else { return DesktopState() }
        guard let arguments = query("/bin/ps", ["-ww", "-p", String(main[0]), "-o", "command="]) else {
            return DesktopState(running: true, auditFailed: true)
        }
        let managed = arguments.split(whereSeparator: \.isWhitespace).contains(Substring(flag))
        let ids = rows.map { String($0[0]) }.joined(separator: ",")
        let options = ["-nP", "-a", "-p", ids, "-i", "-FpfPnT"]
        guard let report = query("/usr/sbin/lsof", options) else {
            return DesktopState(running: true, configured: managed, auditFailed: true)
        }
        let sample = SocketAudit(report: report, proxyPort: proxyPort)
        return DesktopState(running: true, configured: managed, connections: sample.gateway, audit: sample)
    }
}
final class DesktopMonitor:ObservableObject {
    @Published var states=[Desktop:DesktopState]()
    @Published var pending=Set<Desktop>()
    private var sampling=false
    private var generation=0
    private var warningApps = Set<Desktop>()
    var onAudit: ((Desktop, SocketAudit?) -> Void)?
    var hasWarning: Bool { !warningApps.isEmpty }
    var proxyPort = 0

    func receive(_ readings: [Desktop:DesktopState]) {
        if states != readings { states = readings }
        for (target, state) in readings where !state.auditFailed {
            if let warning = state.warning {
                if warningApps.insert(target).inserted { onAudit?(target, warning) }
            } else if warningApps.remove(target) != nil {
                onAudit?(target, nil)
            }
        }
    }

    func status(for target:Desktop, installed:Bool, gateway:GatewayAccess)->AppNetworkStatus {
        .desktop(states[target],installed:installed,pending:pending.contains(target),gateway:gateway)
    }

    func invalidateConnections(){
        generation += 1
        states=states.mapValues { state in
            var next=state
            next.connections=nil
            return next
        }
    }

    func sample(){
        guard !sampling else{return}
        sampling=true
        let current=generation
        let currentPort = proxyPort
        DispatchQueue.global(qos:.utility).async {
            let processes = output("/bin/ps", ["-axo", "pid=,comm="])
            let port = currentPort > 0 ? currentPort : NetworkProfile.saved?.port ?? 0
            let next = Dictionary(uniqueKeysWithValues: Desktop.allCases.map { target in
                let state = processes.map { target.snapshot(processes: $0, proxyPort: port) }
                    ?? DesktopState(auditFailed: true)
                return (target, state)
            })
            DispatchQueue.main.async {
                self.sampling=false
                // A sample that straddled a lock cannot describe the new tunnels.
                guard self.generation==current else { self.sample(); return }
                self.receive(next)
            }
        }
    }

    func alert(_ message:String){
        let a=NSAlert();a.messageText=message;a.runModal()
    }
    func start(_ target:Desktop,_ app:App){
        guard !pending.contains(target) else{return}
        if let current=target.running, target.usesFlag(current.processIdentifier) {
            current.activate(options:[]);return
        }
        guard app.open else{alert("请先等待本地网关放行。");return}
        if let old=target.running {
            let a=NSAlert()
            a.messageText="退出并重新打开"+target.title+"？"
            a.informativeText="启动代理只在新进程生效。请先保存工作，重开会中断正在进行的会话和任务。若应用拒绝退出，不会强制结束。"
            a.addButton(withTitle:"取消");a.addButton(withTitle:"退出并接入")
            guard a.runModal() == .alertSecondButtonReturn,app.open else{return}
            pending.insert(target)
            guard old.terminate() else{pending.remove(target);alert("无法请求退出，请手动退出后再接入。");return}
            waitForExit(old,target,app,until:Date().addingTimeInterval(40))
        }else{launch(target,app)}
    }
    func waitForExit(_ old:NSRunningApplication,_ target:Desktop,_ app:App,until:Date){
        if old.isTerminated && target.running == nil {launch(target,app);return}
        if Date()>until {pending.remove(target);alert("原应用仍在运行，已取消接入。");return}
        DispatchQueue.main.asyncAfter(deadline:.now()+0.5){self.waitForExit(old,target,app,until:until)}
    }
    func launch(_ target:Desktop,_ app:App){
        guard app.open, target.running == nil,Bundle(url:target.url)?.bundleIdentifier==target.id else{
            pending.remove(target);alert("请检查网关状态、应用安装路径及是否已完全退出。");return
        }
        pending.insert(target)
        let config=NSWorkspace.OpenConfiguration()
        config.arguments=[target.flag,"--disable-quic"]
        config.environment=["HTTP_PROXY":local,"HTTPS_PROXY":local,"http_proxy":local,"https_proxy":local,"NO_PROXY":"localhost,127.0.0.1,::1","no_proxy":"localhost,127.0.0.1,::1"]
        NSWorkspace.shared.openApplication(at:target.url,configuration:config){process,error in
            DispatchQueue.main.async {
                self.pending.remove(target);self.sample()
                if let err=error {self.alert(err.localizedDescription);return}
                guard let p=process,target.usesFlag(p.processIdentifier) else {
                    self.alert("未检测到启动代理参数，请完全退出应用后重试。");return
                }
                app.log(target.title+" 已带代理参数启动")
            }
        }
    }
}
struct DesktopRows:View {
    let app:App
    @ObservedObject var monitor:DesktopMonitor
    let gateway:GatewayAccess
    var body:some View{
        VStack(spacing:12) {
            ForEach(Desktop.allCases,id:\.self){ target in
                let state=monitor.states[target] ?? DesktopState()
                let pending=monitor.pending.contains(target)
                let installed=target.installed
                let status=monitor.status(for:target,installed:installed,gateway:gateway)
                HStack(spacing:10){
                    Image(nsImage:NSWorkspace.shared.icon(forFile:target.url.path)).resizable().frame(width:34,height:34).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:3){
                        Text(target.title).fontWeight(.medium)
                        AppNetworkLabel(status:status)
                    }.accessibilityElement(children:.combine)
                    Spacer(minLength:0)
                    Button(state.configured ? "显示应用":(state.running ? "重开接入…":"通过网关启动")){
                        monitor.start(target,app)
                    }.disabled(!installed || pending || status == .sampling || (gateway != .allowed && !state.configured))
                }
            }
        }
    }
}
