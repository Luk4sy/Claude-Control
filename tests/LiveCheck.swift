// Opt-in only. Uses the existing local HTTPS proxy, never the user's gateway.
let installed = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/NetHarbor")
guard installed.standardizedFileURL != dir.standardizedFileURL else { fatalError("need private test home") }
let known = read(installed.appendingPathComponent("approved-ip"))
guard !known.isEmpty else { fatalError("no approved IPv4 for comparison") }
try known.write(to: baseline, atomically: true, encoding: .utf8)
try fm.copyItem(at: installed.appendingPathComponent("network-profile.json"), to: NetworkProfile.file)
var sample = Check()
let records = sample.sample(true) { _, _ in }
for probe in Probe.allCases {
    print(probe.title, records[probe]!.phase, records[probe]!.ms, "ms")
}
if let e = sample.evidence {
    print("出口一致", e.consensus == known, "IPv6 读数", e.ipv6 != nil, "系统 DNS", e.resolver.label)
}
let listing = run("/bin/ps", ["-axo", "pid=,comm="])
for app in Desktop.allCases {
    let state = app.snapshot(processes: listing, proxyPort: sample.port)
    let status = AppNetworkStatus.desktop(
        state, installed: app.installed, pending: false,
        gateway: sample.issue.isEmpty ? .allowed : .blocked(sample.issue))
    print(app.title, status.text, state.audit?.description ?? "")
}
if !sample.issue.isEmpty {
    print(sample.issue)
    exit(1)
}
