import SwiftUI
struct Activity:View {
    let app:App
    @ObservedObject var scan:Scan
    var body:some View{
        VStack(spacing:14) {
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    Text("应用联网状态").font(.headline)
                    Spacer()
                    Button("一键配置…",action:app.showSetup).buttonStyle(.borderedProminent)
                }
                Divider()
                DesktopRows(app:app,monitor:app.desktop,gateway:scan.access)
                Divider()
                HStack(spacing:10) {
                    Image(systemName:"terminal.fill").font(.title2).frame(width:34).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:3) {
                        Text("Claude Code").fontWeight(.medium)
                        AppNetworkLabel(status:.code(configured:scan.code,gateway:scan.access))
                    }.accessibilityElement(children:.combine)
                    Spacer(minLength:0)
                    Button(scan.code ? "恢复原代理…":"接入…",action:app.integrate)
                        .buttonStyle(.borderless).help(scan.code ? "恢复原代理":"接入本地网关")
                }
                if scan.auditWarning {
                    Button("查看网关外连接详情", systemImage: "exclamationmark.triangle.fill", action:app.showDetails)
                        .buttonStyle(.borderless).font(.callout.weight(.medium))
                } else {
                    Text("桌面连接约 4 秒检查一次。Claude Code 仅显示配置。")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
            }.padding(17).background(Color(nsColor:.controlBackgroundColor),in:RoundedRectangle(cornerRadius:16))
            VStack(alignment:.leading,spacing:10) {
                HStack{
                    Text("最近动态").font(.headline)
                    Spacer()
                    Button("全部日志",action:app.logs).buttonStyle(.borderless)
                }
                ForEach(Array(scan.events.prefix(4).enumerated()),id:\.offset){_,event in
                    let message=String(event.dropFirst(10)).components(separatedBy:" · ").first ?? ""
                    HStack(spacing:10){
                        Text(String(event.prefix(8))).monospacedDigit().foregroundStyle(.secondary)
                        Text(message=="Dock 启动请求" ? String(event.dropFirst(10)):message).lineLimit(1).help(event)
                    }.font(.callout)
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(17).frame(maxHeight:.infinity,alignment:.top).background(Color(nsColor:.controlBackgroundColor),in:RoundedRectangle(cornerRadius:16))
        }
    }
}
