import SwiftUI

struct PathDetails: View {
    @ObservedObject var scan: Scan
    @ObservedObject var monitor: DesktopMonitor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let result = scan.evidence
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Mascot(mood: scan.auditWarning ? .alert : .inspect)
                    .frame(width: 50, height: 52)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text("网络路径详情").font(.title2.bold())
                    Text(scan.checkingFull ? "正在复检，以下为上次结果" : scan.gateway)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("代理出口", systemImage: "globe").font(.headline)
                    Spacer()
                    Text(scan.readings[.exitIP]?.time ?? "").foregroundStyle(.secondary).monospacedDigit()
                }
                detail("Cloudflare · IPv4", result?.cloudflare)
                detail("ipify · IPv4", result?.ipify)
                detail("ipify · IPv6", result?.ipv6)
                if result?.mismatch == true {
                    Text("两处 IPv4 不一致，已暂停网关。请核对代理分流。")
                        .foregroundStyle(.orange).font(.callout)
                } else {
                    Text("只有两处 IPv4 都与可信地址相符才放行。IPv6 出口供核对，未测得时仍检查两条 IPv6 路由。")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Divider()
                Label("DNS 路径", systemImage: "network").font(.headline)
                detail("经代理查询 AAAA", result.map { $0.dns ? "解析成功" : "验证失败" })
                detail("系统默认 DNS 路由", result?.resolver.label, caution: result?.resolver == .other)
                Text("代理查询使用 Cloudflare DoH。系统 DNS 仅检查默认服务器的路由，无法确认每次查询的实际去向。")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(16).background(.background, in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 8) {
                Label("桌面应用连接", systemImage: "point.3.connected.trianglepath.dotted").font(.headline)
                ForEach(Desktop.allCases, id: \.self) { target in
                    let state = monitor.states[target]
                    let status = monitor.status(for: target, installed: target.installed, gateway: scan.access)
                    HStack {
                        Text(target.title)
                        Spacer()
                        AppNetworkLabel(status: status)
                    }.accessibilityElement(children: .combine)
                    if let audit = state?.warning {
                        Text(audit.description).font(.callout).foregroundStyle(.secondary)
                    }
                }
                Text("约每 4 秒查看已接入应用及包内辅助进程。网关外连接可能仍经 TUN 转发，提醒不会切断这些连接。")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(16).background(.background, in: RoundedRectangle(cornerRadius: 14))
            HStack {
                Text("截图分享前请遮住地址。").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("完成") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(18).frame(width: 512)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func detail(_ key: String, _ value: String?, caution: Bool = false) -> some View {
        HStack {
            Text(key)
            Spacer()
            if caution {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    .accessibilityLabel("需核对")
            }
            Text(value ?? (scan.evidence == nil ? "未检查" : "未测得"))
                .monospacedDigit().textSelection(.enabled)
                .foregroundStyle(value == nil ? .secondary : .primary)
        }.accessibilityElement(children: .combine)
    }
}
