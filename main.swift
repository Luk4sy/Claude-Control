import Cocoa
import SwiftUI
import Network
import Darwin

let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser
let dir = home.appendingPathComponent("Library/Application Support/NetHarbor")
let logfile = dir.appendingPathComponent("events.log")
let baseline = dir.appendingPathComponent("approved-ip")
let lockfile = dir.appendingPathComponent("paused")
let settings = home.appendingPathComponent(".claude/settings.json")
let local = "http://127.0.0.1:17897"
let codeSettings=CodeSettings(file:settings,backup:dir.appendingPathComponent("previous-https.json"),gateway:local,fallback:"http://127.0.0.1:7890")
let stamp = DateFormatter()
stamp.dateFormat = "yyyy-MM-dd HH:mm:ss"
try! fm.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
func read(_ file: URL)->String { (try? String(contentsOf:file,encoding:.utf8))?.trimmingCharacters(in:.whitespacesAndNewlines) ?? "" }
func run(_ name:String,_ args:[String])->String {
    let process=Process(), pipe=Pipe()
    process.executableURL=URL(fileURLWithPath:name); process.arguments=args
    process.standardOutput=pipe; process.standardError=FileHandle.nullDevice
    process.environment=["PATH":"/usr/bin:/bin:/usr/sbin:/sbin","LC_ALL":"C"]
    do {try process.run()} catch {return ""}
    let data=pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return process.terminationStatus == 0 ? String(decoding:data,as:UTF8.self) : ""
}
func ipProbe(_ upstream:String)->String {
    let result=run("/usr/bin/curl",["-q","-fsS","--max-time","5","--proxy",upstream,"--noproxy","","https://www.cloudflare.com/cdn-cgi/trace"])
    for line in result.split(separator:"\n") where line.hasPrefix("ip=") {
        let ip=String(line.dropFirst(3))
        var addr=in_addr()
        if inet_pton(AF_INET,ip,&addr)==1 {return ip}
    }
    return ""
}
struct Check {
    var port=0, tun=""
    var endpoint:String {"127.0.0.1:"+String(port)}
    var profile:NetworkProfile {NetworkProfile(port:port,device:tun)}
    var v4="—",v6="—",proxy=false,dns=false,ip="",last=Date.distantPast
    var issue:String {
        if !proxy {return "系统 HTTPS 代理异常"}
        if v4 != tun || v6 != tun {return "TUN 路由偏离预期"}
        if ip.isEmpty {return "代理出口未确认"}
        if !dns {return "本机域名解析失败"}
        if ip != read(baseline) {return "出口 IP 待确认"}
        return ""
    }
    mutating func sample(_ full:Bool, report:(Probe,Reading)->Void)->[Probe:Reading] {
        var records=[Probe:Reading]()
        var start=DispatchTime.now().uptimeNanoseconds
        func begin(_ probe:Probe){
            report(probe,Reading(phase:.running))
            start=DispatchTime.now().uptimeNanoseconds
        }
        func end(_ probe:Probe,_ pass:Bool,_ value:String){
            let ms=Int((DispatchTime.now().uptimeNanoseconds-start)/1_000_000)
            let r=Reading(phase:pass ? .pass:.fail,value:value,time:Date().formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute().second()),ms:ms)
            records[probe]=r;report(probe,r)
        }
        func skip(_ probe:Probe){
            let r=Reading(phase:.skipped,value:"前置检查未通过")
            records[probe]=r;report(probe,r)
        }
        func route(_ args:[String])->String {
            let text=run("/sbin/route",["-n","get"]+args)
            return text.split(separator:"\n").first{$0.contains("interface:")}?.split(separator:" ").last.map(String.init) ?? "无"
        }
        begin(.proxy)
        let saved=NetworkProfile.saved
        let seen=NetworkProfile.proxyPort(run("/usr/sbin/scutil",["--proxy"]))
        let oldPort=port,oldDevice=tun
        port=seen ?? 0
        proxy=seen != nil && (saved==nil || saved?.port==port)
        end(.proxy,proxy,proxy ? endpoint:"本机代理不匹配")
        begin(.v4);v4=route(["1.1.1.1"]);tun=saved?.device ?? (NetworkProfile.valid(v4) ? v4:"");end(.v4,v4==tun,v4)
        begin(.v6);v6=route(["-inet6","2606:4700:4700::1111"]);end(.v6,v6==tun,v6)
        guard proxy && v4==tun && v6==tun else{
            ip="";dns=false;last = .distantPast;skip(.exitIP);skip(.dns);return records
        }
        if full || oldPort != port || oldDevice != tun {
            begin(.exitIP);ip=ipProbe("http://"+endpoint);dns=false
            end(.exitIP,!ip.isEmpty && ip==read(baseline),ip.isEmpty ? "未取得出口":ip)
            if !ip.isEmpty {
                begin(.dns)
                dns=run("/usr/bin/dscacheutil",["-q","host","-a","name","www.cloudflare.com"]).contains("ip_address:")
                end(.dns,dns,dns ? "解析成功":"解析失败")
            }else {skip(.dns)}
            last=Date()
        }
        return records
    }
}
struct Card: View {
    let app:App
    @ObservedObject var scan:Scan
    @ObservedObject var monitor:DesktopMonitor
    var body: some View {
        let check=app.check
        VStack(alignment:.leading,spacing:12){
            HStack(spacing:10){
                Mascot(mood:Keke.mood(scan)).frame(width:52,height:54)
                VStack(alignment:.leading,spacing:3) {
                    Text("克学上网 · Claude Control").font(.caption).foregroundStyle(.secondary)
                    Text(scan.gateway).font(.system(size:15,weight:.semibold))
                }
            }
            Divider()
            Grid(alignment:.leading,horizontalSpacing:18,verticalSpacing:7){
                row("系统代理",check.proxy ? check.endpoint : "未确认")
                row("IPv4 · IPv6",check.v4+" · "+check.v6)
                row("域名解析",check.dns ? "可用 · 未验证防泄漏" : "未确认")
                row("代理出口",check.ip.isEmpty ? "未确认" : check.ip)
                row("最近检查",scan.last)
            }.font(.system(size:12))
            Divider()
            Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:6) {
                ForEach(Desktop.allCases,id:\.self){ target in
                    GridRow {
                        Text(target.title)
                        AppNetworkLabel(status:monitor.status(for:target,installed:target.installed,gateway:scan.access))
                    }.accessibilityElement(children:.combine)
                }
            }.font(.callout)
            Text("仅管控接入 127.0.0.1:17897 的 HTTPS 隧道").font(.system(size:11)).foregroundStyle(.secondary)
        }.padding(.horizontal,17).padding(.vertical,12).frame(width:320,alignment:.leading)
    }
    func row(_ key:String,_ val:String)->some View{
        GridRow {Text(key).foregroundStyle(.secondary); Text(val).monospacedDigit()}
    }
}
class App:NSObject,NSApplicationDelegate,NSMenuDelegate {
    let status=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    let menu=NSMenu(), path=NWPathMonitor()
    let queue=DispatchQueue(label:"net.harbor.check")
    var proc:Process?, writer:FileHandle?, ready=false
    var check=Check(),epoch=0,busy=false,sleeping=false,paused=fm.fileExists(atPath:lockfile.path)
    var online=false,lastOK=Date.distantPast
    private(set) var access:GatewayAccess = .checking("正在启动")
    var open:Bool {access == .allowed}
    private var menuVisible=false
    private var showingStatus:Bool {menuVisible || window?.isVisible == true}
    let scan=Scan()
    let desktop=DesktopMonitor()
    var window:NSWindow?
    var timer:Timer?
    func log(_ message:String){
        var lines=read(logfile).components(separatedBy:"\n").suffix(199).map{$0}
        lines.append(stamp.string(from:Date())+"  "+message)
        try? lines.joined(separator:"\n").write(to:logfile,atomically:true,encoding:.utf8)
    }
    func set(_ requested:GatewayAccess){
        var next:GatewayAccess
        if paused {next = .blocked("已手动锁定")}
        else if sleeping {next = .blocked("休眠锁定")}
        else if !ready || writer == nil {next = .unavailable}
        else if !online {next = .blocked("网络不可用")}
        else {next=requested}
        if let writer {
            let command=next == .allowed ? "allow:\(check.port)\n" : "deny\n"
            do {try writer.write(contentsOf:Data(command.utf8))}
            catch {next = .unavailable}
        }
        let valid=next == .allowed
        let value=next.message
        let changed=access != next
        if changed {
            log(value+(check.ip.isEmpty ? "" : " · "+check.ip))
            if open && !valid && !sleeping && !paused {NSSound.beep()}
        }
        if open != valid {
            desktop.invalidateConnections()
            if showingStatus {desktop.sample()}
        }
        access=next
        scan.update(self,changed)
        if changed || status.button?.image == nil {
            let image=NSImage(systemSymbolName:valid ? "checkmark.shield.fill":"exclamationmark.shield.fill",accessibilityDescription:value)
            image?.isTemplate=true;status.button?.image=image
            status.button?.contentTintColor=valid ? nil:.systemOrange
            status.button?.toolTip="克学上网 · Claude Control · "+value
        }
    }
    func invalidate(_ reason:String){
        scan.reset();epoch+=1;busy=false;check=Check();lastOK = .distantPast
        set(.checking(reason))
        let id=epoch
        DispatchQueue.main.asyncAfter(deadline:.now()+0.7){if self.epoch==id {self.tick()}}
    }
    func tick(_ force:Bool=false){
        if showingStatus { desktop.sample() }
        guard ready && !paused && !sleeping && online else{return}
        if open && Date().timeIntervalSince(lastOK)>10 {invalidate("检查过期，重新验证");return}
        if busy{return}
        busy=true
        let id=epoch,prev=check
        let age=Date().timeIntervalSince(prev.last)
        let full=force || age>=60 || ((prev.ip.isEmpty || !prev.dns) && age>14)
        scan.begin(full)
        queue.async {
            var result=prev
            let records=result.sample(full){probe,row in
                DispatchQueue.main.async {
                    guard self.epoch==id else{return}
                    if full || row.phase != .running {self.scan.readings[probe]=row}
                }
            }
            let c=result
            DispatchQueue.main.async {
                guard self.epoch==id else{return}
                self.busy=false;self.check=c;self.scan.finish(records)
                if force {
                    self.log("完整检测通过 "+String(records.values.filter{$0.phase == .pass}.count)+"/5 项")
                    self.scan.manualPass+=1
                    self.scan.update(self,true)
                }
                let reason=c.issue
                if reason.isEmpty {self.lastOK=Date();self.set(.allowed)}
                else {
                    self.set(.blocked(reason))
                }
            }
        }
    }
    func startGate(){
        let child=Process(),input=Pipe(),output=Pipe()
        child.executableURL=Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/harbor-gate")
        child.standardInput=input;child.standardOutput=output
        proc=child;writer=input.fileHandleForWriting
        child.terminationHandler={p in DispatchQueue.main.async {
            guard self.proc===p else{return}
            self.writer=nil;self.ready=false;self.invalidate("网关退出")
            DispatchQueue.main.asyncAfter(deadline:.now()+5){self.startGate()}
        }}
        do {try child.run()}catch{set(.unavailable);return}
        DispatchQueue.global().async {
            let data=output.fileHandleForReading.availableData
            DispatchQueue.main.async {
                guard self.proc===child && child.isRunning && String(decoding:data,as:UTF8.self)=="ready\n" else{return}
                self.ready=true;self.invalidate("正在验证网络")
            }
        }
    }
    func applicationDidFinishLaunching(_ notification:Notification){
        signal(SIGPIPE,SIG_IGN)
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(requestOpen(_:)),name:showName,object:nil)
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(dockRequest(_:)),name:dockName,object:nil)
        if let target=dockTarget {DispatchQueue.main.async {self.openFromDock(target)}}
        else if !CommandLine.arguments.contains("--background") {DispatchQueue.main.async { self.showWindow() }}
        menu.delegate=self;status.menu=menu;set(.checking("正在启动"));startGate()
        let nc=NSWorkspace.shared.notificationCenter
        nc.addObserver(forName:NSWorkspace.willSleepNotification,object:nil,queue:.main){_ in self.sleeping=true;self.invalidate("休眠锁定")}
        nc.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:.main){_ in self.sleeping=false;self.invalidate("唤醒复检")}
        path.pathUpdateHandler={p in DispatchQueue.main.async {
            self.online=p.status == .satisfied
            self.invalidate(self.online ? "网络变化，正在复检" : "网络不可用")
        }}
        path.start(queue:DispatchQueue(label:"net.harbor.path"))
        timer=Timer(timeInterval:4,repeats:true){_ in self.tick()}
        RunLoop.main.add(timer!,forMode:.common)
    }
    func applicationWillTerminate(_ notification:Notification){try? writer?.close();proc?.terminate()}
    func item(_ title:String,_ action:Selector){
        let i=NSMenuItem(title:title,action:action,keyEquivalent:"");i.target=self;menu.addItem(i)
    }
    func menuWillOpen(_ menu:NSMenu){
        menuVisible=true
        desktop.sample()
    }
    func menuDidClose(_ menu:NSMenu){menuVisible=false}
    func menuNeedsUpdate(_ menu:NSMenu){
        menu.removeAllItems()
        let view=NSHostingView(rootView:Card(app:self,scan:scan,monitor:desktop))
        view.frame.size=view.fittingSize
        let head=NSMenuItem();head.view=view;menu.addItem(head);menu.addItem(.separator())
        item("打开克学上网 · Claude Control",#selector(showWindow))
        item("一键配置…",#selector(showSetup))
        item("Claude 桌面版…",#selector(startClaude))
        item("Orca…",#selector(startOrca))
        item(paused ? "解除锁定并复检":"立即锁定网关",#selector(toggle))
        if !paused {item("重新检查并更新出口读数",#selector(refresh))}
        if check.issue=="出口 IP 待确认" {item("确认新出口…",#selector(approve))}
        menu.addItem(.separator())
        if configured(local){item("Claude Code 已接入 · 恢复原代理…",#selector(integrate))}
        else {item("接入 Claude Code…",#selector(integrate))}
        item("复制终端代理设置",#selector(copyProxy))
        item("打开检查日志",#selector(logs))
        item("使用说明与保护范围",#selector(help))
        menu.addItem(.separator());item("退出克学上网 · Claude Control",#selector(quit))
    }
    func configured(_ s:String)->Bool {
        guard let raw=try? Data(contentsOf:settings),let obj=try? JSONSerialization.jsonObject(with:raw) as? [String:Any],let env=obj["env"] as? [String:Any] else{return false}
        return env["HTTPS_PROXY"] as? String == s
    }
    @objc func integrate(){
        let active=configured(local)
        if !active {showSetup();return}
        let a=NSAlert()
        a.messageText="恢复 Claude Code 原代理？"
        a.informativeText="仅恢复 HTTPS_PROXY。请重新开启 Claude Code 会话。"
        a.addButton(withTitle:"取消");a.addButton(withTitle:"恢复")
        guard a.runModal() == .alertSecondButtonReturn else{return}
        do {try codeSettings.apply(false);scan.update(self,false);log("Claude Code 已恢复原代理")}
        catch {desktop.alert(error.localizedDescription)}
    }
    @objc func toggle(){
        do {if paused {try fm.removeItem(at:lockfile)} else {try Data().write(to:lockfile)}}
        catch {NSSound.beep();return}
        paused.toggle();invalidate("重新检查中")
    }
    @objc func refresh(){if ready && online && !paused && !sleeping {tick(true)}else{showWindow()}}
    func rediscover(){
        let a=NSAlert()
        a.messageText="重新检测本机代理和虚拟网卡？"
        a.informativeText="暂时锁定连接，保留原有可信公网 IP。请在重新检测后核对本机参数并点击一键配置。"
        a.addButton(withTitle:"取消");a.addButton(withTitle:"重新检测")
        guard a.runModal() == .alertSecondButtonReturn else{return}
        do {
            if fm.fileExists(atPath:NetworkProfile.file.path){try fm.removeItem(at:NetworkProfile.file)}
            invalidate("网络变化，正在复检")
        }catch{desktop.alert("无法重置网络参数")}
    }
    @objc func approve(){
        let ip=check.ip;guard !ip.isEmpty else{return}
        let alert=NSAlert();alert.messageText="将 "+ip+" 设为可信出口？"
        alert.informativeText="旧出口为 "+read(baseline)+"。请先独立确认新地址。确认后会重新检测。"
        alert.addButton(withTitle:"取消");alert.addButton(withTitle:"确认")
        if alert.runModal() == .alertSecondButtonReturn && check.ip==ip {
            do{try check.profile.save();try ip.write(to:baseline,atomically:true,encoding:.utf8);invalidate("重新检查中")}catch{NSSound.beep()}
        }
    }
    @objc func dockRequest(_ n:Notification){
        guard let raw=n.object as? String,let target=Desktop(rawValue:raw) else{return}
        DispatchQueue.main.async {self.openFromDock(target)}
    }
    func openFromDock(_ target:Desktop,attempt:Int=0){
        if attempt==0 {log("Dock 启动请求 · "+target.rawValue)}
        if let active=target.running,target.usesFlag(active.processIdentifier){
            active.activate(options:[]);return
        }
        if open {
            if target.running != nil {NSApp.activate(ignoringOtherApps:true)}
            desktop.start(target,self)
        }else if !paused && !sleeping && attempt<20 && check.issue != "出口 IP 待确认" {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.5){self.openFromDock(target,attempt:attempt+1)}
        }else{
            showWindow()
            desktop.alert("网关尚未放行，未启动"+target.title+"。请在面板检查状态后再试。")
        }
    }
    @objc func startClaude(){desktop.start(.claude,self)}
    @objc func startOrca(){desktop.start(.orca,self)}
    @objc func copyProxy(){
        let p=NSPasteboard.general;p.clearContents();p.setString("export HTTPS_PROXY="+local+" https_proxy="+local,forType:.string)
    }
    @objc func logs(){NSWorkspace.shared.open(logfile)}
    @objc func help(){NSWorkspace.shared.open(Bundle.main.url(forResource:"使用说明",withExtension:"txt") ?? dir.appendingPathComponent("使用说明.txt"))}
    @objc func quit(){NSApp.terminate(nil)}
}
let dockName=Notification.Name("local.netharbor.monitor.launch")
let dockTarget=Desktop.allCases.first{CommandLine.arguments.contains("--dock-"+$0.rawValue)}
let showName=Notification.Name("local.netharbor.monitor.show")
let instanceFD=Darwin.open(dir.appendingPathComponent("instance.lock").path,O_CREAT | O_RDWR | O_CLOEXEC,0o600)
if instanceFD >= 0 && flock(instanceFD, LOCK_EX | LOCK_NB) != 0 {
    DistributedNotificationCenter.default().postNotificationName(dockTarget == nil ? showName : dockName,object:dockTarget?.rawValue,userInfo:nil,deliverImmediately:true)
    exit(0)
}
let app=NSApplication.shared
let delegate=App()
app.delegate=delegate
app.setActivationPolicy(.accessory)
app.run()
