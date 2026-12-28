import SwiftUI

enum Keke:String, CaseIterable {
    case happy,inspect,sleep,alert
    static let pictures:[Keke:NSImage]=Dictionary(uniqueKeysWithValues:allCases.compactMap { mood in
        guard let path=Bundle.main.url(forResource:mood.rawValue,withExtension:"png"),
              let image=NSImage(contentsOf:path) else {return nil}
        return (mood,image)
    })
    static func mood(_ scan:Scan)->Self {
        if scan.auditWarning {return .alert}
        if scan.locked || scan.gateway=="休眠锁定" {return .sleep}
        if scan.checkingFull {return .inspect}
        if case .checking = scan.access {return .inspect}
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
