// The status describes this Mac's gateway path, never the remote service.
enum AppNetworkStatus: Equatable {
    case sampling, starting, missing, stopped
    case ordinary(Int), outside(Int), auditUnavailable
    case checking, unavailable, blocked(String)
    case allowed, idle, connected(Int)
    case codeConfigured, codeChecking, codeBlocked, codeUnconfigured

    static func desktop(_ state: DesktopState?, installed: Bool, pending: Bool, gateway: GatewayAccess) -> Self {
        if pending { return .starting }
        guard installed else { return .missing }
        guard let state else { return .sampling }
        if state.auditFailed && !state.configured { return .auditUnavailable }
        guard state.running else { return .stopped }
        guard state.configured else { return .ordinary(gateway == .allowed ? state.connections ?? 0 : 0) }
        if let warning = state.warning { return .outside(warning.outside) }
        // A lock takes effect before the next process/socket sample.
        switch gateway {
        case .checking: return .checking
        case .unavailable: return .unavailable
        case .blocked(let reason): return .blocked(reason)
        case .allowed:
            if state.auditFailed { return .auditUnavailable }
            guard let count = state.connections else { return .allowed }
            return count > 0 ? .connected(count) : .idle
        }
    }

    static func code(configured: Bool, gateway: GatewayAccess) -> Self {
        guard configured else { return .codeUnconfigured }
        if case .checking = gateway { return .codeChecking }
        return gateway == .allowed ? .codeConfigured : .codeBlocked
    }

    var text: String {
        switch self {
        case .sampling: "正在读取状态…"
        case .starting: "正在接入…"
        case .missing: "未安装"
        case .stopped: "未运行"
        case .ordinary(0): "普通启动 · 未指定网关"
        case .ordinary(let count): "普通启动 · \(count) 条连接到网关"
        case .outside(let count): "网关外连接 · \(count) 条"
        case .auditUnavailable: "无法读取连接"
        case .checking: "暂停连接 · 等待复检"
        case .unavailable: "网关不可用"
        case .blocked("已手动锁定"): "已阻断 · 手动锁定"
        case .blocked(let reason): "已阻断 · " + reason
        case .allowed: "已放行 · 正在读取连接"
        case .idle: "已放行 · 暂无连接"
        case .connected(let count): "已连网关 · \(count) 条连接"
        case .codeConfigured: "已配置 · 网关已放行"
        case .codeChecking: "已配置 · 等待复检"
        case .codeBlocked: "已配置 · 网关未放行"
        case .codeUnconfigured: "未配置网关"
        }
    }
}
