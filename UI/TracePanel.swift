import SwiftUI

struct TracePanel:View{
    let app:App
    @ObservedObject var scan:Scan
    @State private var replay:[Probe:Reading]=[:]
    @State private var index=0
    @State private var task:Task<Void,Never>?
    @Environment(\.accessibilityReduceMotion) var reduced
    func stop(){
        task?.cancel();task=nil;replay.removeAll()
    }
    func play(){
        if !replay.isEmpty {stop();return}
        replay=scan.full;index=0
        task=Task { @MainActor in
            for i in 1...6 {
                do {try await Task.sleep(for:.milliseconds(i==6 ? 1600:680))}catch{return}
                if i==6 {stop();return}
                index=i
            }
        }
    }
    func visible(_ p:Probe)->Reading {
        if replay.isEmpty {return scan.readings[p] ?? Reading()}
        if p.id<index || (p.id==index && replay[p]?.phase == .skipped){return replay[p] ?? Reading()}
        if p.id==index{return Reading(phase:.running)}
        return Reading()
    }
    var body:some View{
        VStack(alignment:.leading,spacing:0){
            HStack{
                Text(replay.isEmpty ? "检测流程":"上次完整检测 · 慢速回放").font(.headline)
                Spacer()
                Button(action:play){
                    Label(replay.isEmpty ? "回放":"结束回放",systemImage:replay.isEmpty ? "play.circle":"stop.circle")
                }.buttonStyle(.borderless).disabled(replay.isEmpty && scan.full.isEmpty)
            }.frame(height:33)
            Divider().padding(.vertical,6)
            ForEach(Probe.allCases){p in StepRow(probe:p,record:visible(p))}
            Divider().padding(.vertical,7)
            HStack {
                if app.check.issue=="出口 IP 待确认" && !app.check.ip.isEmpty && replay.isEmpty {
                    Text("出口与已确认地址不一致").foregroundStyle(.orange)
                    Spacer();Button("核对新出口…",action:app.approve)
                }else{
                    Text(replay.isEmpty ? "本地约 4 秒一次 · 出口与 DNS 约 60 秒一次":"回放仅展示记录，不会改变网关状态").foregroundStyle(.secondary)
                }
            }.font(.callout).frame(height:24)
        }.padding(.horizontal,19).padding(.vertical,12)
        .background(Color(nsColor:.controlBackgroundColor),in:RoundedRectangle(cornerRadius:16))
        .onChange(of:scan.manualPass){if !reduced && !scan.full.isEmpty{stop();play()}}
        .onDisappear {stop()}.onChange(of:scan.locked){stop()}.onChange(of:scan.full){if scan.full.isEmpty {stop()}}.onChange(of:scan.checkingFull){if scan.checkingFull{stop()}}
    }
}
