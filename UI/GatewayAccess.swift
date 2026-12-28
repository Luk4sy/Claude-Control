enum GatewayAccess: Equatable {
    case checking(String)
    case allowed
    case unavailable
    case blocked(String)

    var message: String {
        switch self {
        case .checking(let reason), .blocked(let reason): reason
        case .allowed: "本地网关已放行"
        case .unavailable: "本地网关未就绪"
        }
    }
}
