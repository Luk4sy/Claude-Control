import SwiftUI
struct SetupPanel:View {
    let app:App
    @ObservedObject var scan:Scan
    @State private var picks=Set(Desktop.allCases.filter{$0.installed})
    @State private var code=Installer.hasCode
    @State private var login=true
    @State private var report=[String]()
    @State private var working=false
    @State private var hasCLI=Installer.hasCode
    @Environment(\.dismiss) var dismiss
    private var first:Bool {read(baseline).isEmpty}
    private var available:Bool {
        !working && Installer.stable && app.ready && app.online && !scan.locked && !scan.checkingFull &&
        (scan.allowed || (first && app.check.issue=="出口 IP 待确认")) && (code || !picks.isEmpty)
    }
    func apply() {
        guard available else{return}
        let c=app.check
        guard !c.ip.isEmpty,c.dns,c.proxy,c.v4==c.tun,c.v6==c.tun,Date().timeIntervalSince(c.last)<75 else{
            app.refresh();report=["请等待出口复检后再试"];return
        }
        do {
            try c.profile.save()
            if first {
                try c.ip.write(to:baseline,atomically:true,encoding:.utf8)
                app.invalidate("首次配置复检")
            }
        }catch{report=["保存网络配置失败"];return}
        working=true
        let chosen=picks,cli=code,start=login
        DispatchQueue.global(qos:.userInitiated).async {
            let messages=Installer.configure(chosen,code:cli,login:start)
            DispatchQueue.main.async {
                report=messages;working=false
                app.log(messages.contains(where:{$0.hasPrefix("⚠")}) ? "一键配置需检查":"一键配置完成")
                scan.update(app,true)
                app.desktop.sample()
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16){
            HStack(spacing:14){
                Mascot(mood:report.isEmpty ? .inspect : (report.contains{$0.hasPrefix("⚠")} ? .alert:.happy)).frame(width:64,height:66)
                VStack(alignment:.leading,spacing:5){
                    Text(report.isEmpty ? "一键配置" : "配置结果").font(.title2.bold())
                    Text("克学上网 · Claude Control").foregroundStyle(.secondary)
                }
                Spacer()
            }
            if report.isEmpty {
                VStack(alignment:.leading,spacing:14){
                    ForEach(Desktop.allCases,id:\.self){t in
                        Toggle(isOn:Binding(get:{picks.contains(t)},set:{on in if on {picks.insert(t)}else{picks.remove(t)}})){
                            HStack{
                                Text(t.title).fontWeight(.medium)
                                Spacer()
                                Text(t.installed ? "添加克学版 Dock 入口":"未找到应用").foregroundStyle(.secondary)
                            }
                        }.disabled(!t.installed)
                    }
                    Toggle(isOn:$code){
                        HStack{ Text("Claude Code").fontWeight(.medium);Spacer();Text(hasCLI ? "设置 HTTPS_PROXY":"未检测到 CLI，可预先配置").foregroundStyle(.secondary)}
                    }
                    Divider()
                    if !fm.fileExists(atPath:Installer.legacy.path) {Toggle("登录 Mac 时自动启动网关",isOn:$login)}
                    Text("只配置已选项目，不改原版应用，不退出运行中的会话。Claude Code 原代理值会保存在本机。").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.padding(16).background(.background,in:RoundedRectangle(cornerRadius:14)).disabled(working)
                VStack(alignment:.leading,spacing:5){
                    if !Installer.stable {
                        Text("先将应用拖入「应用程序」文件夹，再从那里打开。").foregroundStyle(.orange)
                    }else if first && app.check.issue=="出口 IP 待确认" {
                        Text("请核对首次使用的网络").bold()
                        Text(app.check.endpoint+"   ·   "+app.check.tun+"   ·   "+app.check.ip).monospacedDigit()
                        Text("点击配置将此出口设为可信地址。").foregroundStyle(.secondary)
                    }else if scan.allowed {
                        Text(app.check.endpoint+"   ·   "+app.check.tun+"   ·   "+app.check.ip).monospacedDigit()
                    }else{
                        Text(scan.gateway).bold()
                        Text("请开启本机 HTTPS 代理和 TUN，确保 IPv4、IPv6 使用同一虚拟网卡。端口 17897 需可用。").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    }
                }
            }else{
                ForEach(report.indices,id:\.self){i in Text(report[i]).fixedSize(horizontal:false,vertical:true)}
                Divider()
                Text("桌面应用下次请点带小克角标的入口。原图标不变；需要重开时请先保存工作。网关关闭后，已接入的 HTTPS 连接会失败。").fixedSize(horizontal:false,vertical:true)
            }
            HStack{
                if !report.isEmpty {Button("重新选择"){report=[]}}
                else if NetworkProfile.saved != nil {Button("重选网络…"){app.rediscover()}.disabled(working)}
                Spacer()
                Button(report.isEmpty ? "稍后配置":"完成"){dismiss()}.disabled(working)
                if report.isEmpty {
                    Button(working ? "配置中…" : (first ? "信任出口并一键配置":"一键配置"),action:apply).buttonStyle(.borderedProminent).disabled(!available)
                }
            }
        }.toggleStyle(.checkbox).padding(24).frame(width:490).interactiveDismissDisabled(working)
    }
}
