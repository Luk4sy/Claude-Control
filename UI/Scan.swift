import Foundation
import Combine

final class Scan:ObservableObject {
    @Published var readings=[Probe:Reading]()
    @Published var setup=false
    @Published var gateway="正在启动"
    @Published var allowed=false
    @Published var locked=false
    @Published var running=false
    @Published var last="—"
    @Published var events=[String]()
    @Published var code=false
    @Published var checkingFull=false
    @Published var manualPass=0
    var full=[Probe:Reading]()
    func reset(){
        readings.removeAll();full.removeAll();running=false;checkingFull=false;last="—"
    }
    func begin(_ all:Bool){
        running=true;checkingFull=all
        if all {readings.removeAll()}
    }
    func finish(_ result:[Probe:Reading]){
        readings.merge(result){_,new in new}
        if result.count==5 {full=result}
        running=false;checkingFull=false
        last=String(stamp.string(from:Date()).suffix(8))
    }
    func update(_ app:App,_ changed:Bool){
        if gateway != app.state {gateway=app.state}
        if allowed != app.open {allowed=app.open}
        if locked != app.paused {locked=app.paused}
        if changed || events.isEmpty {
            events=read(logfile).components(separatedBy:"\n").filter{!$0.isEmpty}.suffix(5).reversed().map{String($0.dropFirst(11))}
        }
        let configured=app.configured(local)
        if code != configured {code=configured}
    }
}
