import SwiftUI

enum Keke:String, CaseIterable {
    case happy,inspect,sleep,alert
    static let pictures:[Keke:NSImage]=Dictionary(uniqueKeysWithValues:allCases.compactMap { mood in
        guard let path=Bundle.main.url(forResource:mood.rawValue,withExtension:"png"),
              let image=NSImage(contentsOf:path) else {return nil}
        return (mood,image)
    })
    static func mood(_ scan:Scan)->Self {
        if scan.locked || scan.gateway=="休眠锁定" {return .sleep}
        if scan.checkingFull || ["正在启动","唤醒复检","正在验证网络","网络变化，正在复检","重新检查中"].contains(scan.gateway) {return .inspect}
        return scan.allowed ? .happy:.alert
    }
}
struct Mascot:View {
    let mood:Keke
    var body:some View{
        if let picture=Keke.pictures[mood] {
            Image(nsImage:picture).resizable().interpolation(.high).scaledToFit().accessibilityHidden(true)
        } else {
            Image(systemName:"atom").resizable().scaledToFit().accessibilityHidden(true)
        }
    }
}
