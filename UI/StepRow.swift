import SwiftUI
struct StepRow:View {
    let probe:Probe
    let record:Reading
    @Environment(\.colorScheme) var scheme
    var body:some View {
        let done=record.phase == .pass
        let bad=record.phase == .fail
        let running=record.phase == .running
        let tone:Color=bad ? .red : running ? .blue : done ? (scheme == .dark ? .mint : Color(red:0,green:0.43,blue:0.36)):.secondary
        let label=bad ? "异常":done ? "通过":running ? "检测中":record.phase == .skipped ? "跳过":"等待"
        HStack(spacing:12){
            ZStack{
                VStack(spacing:0){
                    Rectangle().fill(probe == .proxy ? Color.clear:Color.secondary.opacity(0.2))
                    Rectangle().fill(probe == .dns ? Color.clear:Color.secondary.opacity(0.2))
                }.frame(width:1)
                Circle().fill(Color(nsColor:.controlBackgroundColor)).frame(width:36,height:36)
                Circle().fill(tone.opacity(0.11)).frame(width:34,height:34)
                if running {ProgressView().controlSize(.small)}
                else {Image(systemName:probe.icon).font(.system(size:15,weight:.medium)).foregroundStyle(tone)}
            }.frame(width:36).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:5) {
                HStack(spacing:9){
                    Text(probe.title).font(.body.weight(.semibold))
                    Text(record.value).font(.callout).foregroundStyle(.secondary).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                }
                Text(bad ? probe.remedy : probe.hint).font(.caption).foregroundStyle(bad ? tone:.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength:2)
            VStack(alignment:.trailing,spacing:5) {
                Label(label,systemImage:done ? "checkmark.circle.fill":bad ? "exclamationmark.circle.fill":running ? "waveform.path.ecg":"clock")
                    .foregroundStyle(tone).font(.callout.weight(.medium))
                if done || bad {
                    Text(record.time+" · "+(record.ms==0 ? "<1":String(record.ms))+" ms").font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                }
            }
        }.frame(height:61).accessibilityElement(children:.combine)
    }
}
