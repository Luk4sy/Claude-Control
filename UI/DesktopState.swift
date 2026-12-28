struct DesktopState: Equatable {
    var running = false
    var configured = false
    // nil until a socket sample has completed for this gateway authorization.
    var connections: Int?
}
