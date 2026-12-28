struct DesktopState: Equatable {
    var running = false
    var configured = false
    // nil until a socket sample has completed for this gateway authorization.
    var connections: Int?
    var audit: SocketAudit?
    var auditFailed = false

    var warning: SocketAudit? {
        guard configured, let audit, audit.outside > 0 else { return nil }
        return audit
    }
}
