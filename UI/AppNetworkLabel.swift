import SwiftUI

struct AppNetworkLabel: View {
    let status: AppNetworkStatus
    @Environment(\.colorScheme) private var scheme

    private var symbol: String {
        switch status {
        case .connected: "link"
        case .blocked, .unavailable, .codeBlocked: "lock.fill"
        case .ordinary, .outside, .auditUnavailable: "exclamationmark.triangle.fill"
        case .allowed, .idle, .codeConfigured: "checkmark.circle"
        case .sampling, .starting, .checking, .codeChecking: "clock"
        case .missing, .stopped, .codeUnconfigured: "minus.circle"
        }
    }

    private var tint: Color {
        switch status {
        case .connected, .idle, .allowed, .codeConfigured:
            scheme == .dark ? .mint : Color(red: 0, green: 0.40, blue: 0.33)
        case .blocked, .unavailable, .codeBlocked:
            scheme == .dark ? Color(red: 1, green: 0.59, blue: 0.55) : Color(red: 0.72, green: 0.15, blue: 0.12)
        case .ordinary, .outside, .auditUnavailable, .checking, .codeChecking:
            scheme == .dark ? .orange : Color(red: 0.57, green: 0.31, blue: 0.02)
        default: .secondary
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(status.text).monospacedDigit()
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(tint)
        .lineLimit(1)
        .minimumScaleFactor(0.9)
        .accessibilityElement(children: .combine)
        .help(status.text)
    }
}
