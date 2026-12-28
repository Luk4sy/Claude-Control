import SwiftUI

struct Overview:View {
    let app:App
    @ObservedObject var scan:Scan
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        let count=scan.readings.values.filter{$0.phase == .pass}.count
        let dark=scheme == .dark
        let ink=dark ? Color(red:1,green:0.94,blue:0.86):Color(red:0.27,green:0.14,blue:0.10)
        let accent=dark ? Color(red:1,green:0.71,blue:0.49):Color(red:0.63,green:0.235,blue:0.10)
        let mint=dark ? Color.mint : Color(red:0,green:0.45,blue:0.39)
        let mood=Keke.mood(scan)
        HStack(spacing:20) {
            ZStack {
                Circle().fill(.white.opacity(dark ? 0.08:0.48)).frame(width:119,height:119).offset(y:9)
                Mascot(mood:mood).id(mood).frame(width:124,height:126)
                    .shadow(color:.brown.opacity(0.18),radius:3,y:2).offset(y:6)
                    .animation(reduced ? nil:.easeInOut(duration:0.18),value:mood)
                Image(systemName:"sparkle").font(.system(size:17)).offset(x:-58,y:-25)
                Image(systemName:"sparkle").font(.system(size:11)).offset(x:52,y:-42)
            }.foregroundStyle(accent).frame(width:132).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:7) {
                HStack(spacing:10) {
                    Label("克学上网 · Claude Control",systemImage:"atom").font(.callout.weight(.semibold)).foregroundStyle(accent)
                    Text("相信克学，拒绝玄学。").font(.caption).foregroundStyle(ink.opacity(0.77))
                }
                Text(scan.auditWarning ? "发现网关外连接" : scan.gateway).font(.system(size:25,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.78)
                Text(scan.auditWarning ? scan.gateway+"  ·  请查看路径详情" :
                     (scan.checkingFull ? "小克正在检查网络路径…" : "最近检查  "+scan.last+"    ·    本地网关  127.0.0.1:17897"))
                    .font(.callout).monospacedDigit().foregroundStyle(ink.opacity(0.8))
            }
            Spacer(minLength:0)
            ZStack {
                if scan.auditWarning {
                    Circle().fill(accent.opacity(0.11))
                    Image(systemName:"exclamationmark.triangle.fill")
                        .font(.system(size:32,weight:.semibold)).foregroundStyle(accent)
                } else {
                    ForEach(Probe.allCases){probe in
                        let phase=scan.readings[probe]?.phase
                        Circle().trim(from:0.014,to:0.186)
                            .stroke(phase == .fail ? Color.red : phase == .pass ? mint : phase == .running ? accent : ink.opacity(0.14),style:StrokeStyle(lineWidth:5,lineCap:.round))
                            .rotationEffect(.degrees(-90+72*Double(probe.id)))
                    }
                    HStack(alignment:.firstTextBaseline,spacing:1) {
                        Text(String(count)).font(.system(size:27,weight:.bold,design:.rounded))
                        Text("/5").font(.system(size:14,weight:.medium,design:.rounded)).foregroundStyle(ink.opacity(0.73))
                    }.monospacedDigit()
                }
            }.frame(width:72,height:72).accessibilityElement(children:.ignore).accessibilityLabel(scan.auditWarning ? "发现网关外连接" : "最近结果，五项中通过 \(count) 项")
            VStack(spacing:9){
                Button(action:app.refresh){
                    Label("完整检测",systemImage:"arrow.clockwise").frame(width:102,height:32)
                        .foregroundStyle(.white).background(Color(red:0.67,green:0.245,blue:0.11),in:Capsule())
                }.disabled(scan.locked || scan.running || !app.ready || !app.online)
                Button(action:app.toggle){
                    Label(scan.locked ? "解除锁定":"锁定网关",systemImage:scan.locked ? "lock.open":"lock")
                        .frame(width:102,height:30).background(.white.opacity(dark ? 0.12:0.62),in:Capsule())
                }
            }.buttonStyle(.plain).font(.callout.weight(.semibold))
        }.padding(.leading,18).padding(.trailing,24).frame(height:136).foregroundStyle(ink)
        .background {
            LinearGradient(colors:dark ? [Color(red:0.33,green:0.18,blue:0.13),Color(red:0.2,green:0.15,blue:0.15)] : [Color(red:1,green:0.79,blue:0.60),Color(red:1,green:0.93,blue:0.84),Color(red:1,green:0.87,blue:0.74)],startPoint:.leading,endPoint:.trailing)
        }.clipShape(RoundedRectangle(cornerRadius:19))
    }
}
