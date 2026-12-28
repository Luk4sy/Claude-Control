let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let model = App()
model.online = true
model.ready = true
model.sound = {}
let scan = model.scan
let monitor = model.desktop
let ip = "203.0.113.42"
try ip.write(to: baseline, atomically: true, encoding: .utf8)
let proof = PathEvidence(cloudflare: ip, ipify: ip, ipv6: nil, dns: true, resolver: .other)
let check = Check(port: 7890, tun: "utun4", v4: "utun4", v6: "utun4", proxy: true, evidence: proof, last: Date())
model.check = check
let examples = [check.endpoint, "utun4", "utun4", ip, "DoH 解析成功"]
let passing = Dictionary(
    uniqueKeysWithValues: Probe.allCases.map {
        ($0, Reading(phase: .pass, value: examples[$0.id], time: "09:41:06", ms: [5, 8, 7, 359, 359][$0.id]))
    })
scan.finish(passing)
scan.last = "09:41:06"
scan.evidence = proof
scan.code = true
scan.access = .allowed
scan.events = ["09:41:06  本地网关已放行", "09:41:05  唤醒复检", "09:12:48  休眠锁定", "09:12:18  Dock 启动请求 · Orca"]
let idle = DesktopState(running: true, configured: true, connections: 0)
let active = DesktopState(running: true, configured: true, connections: 3)
monitor.states = [.claude: idle, .orca: active]

let dashboard = NSHostingController(rootView: Dashboard(controller: model, scan: scan))
let window = NSWindow(contentViewController: dashboard)
window.setContentSize(NSSize(width: 854, height: 610))
let menu = NSHostingController(
    rootView: Card(app: model, scan: scan, monitor: monitor).background(Color(nsColor: .windowBackgroundColor)))
let menuWindow = NSWindow(contentViewController: menu)
menuWindow.appearance = NSAppearance(named: .aqua)
let detail = NSHostingController(rootView: PathDetails(scan: scan, monitor: monitor))
let detailWindow = NSWindow(contentViewController: detail)
detailWindow.appearance = NSAppearance(named: .aqua)
func snapshot(_ name: String, _ view: NSView) throws {
    RunLoop.main.run(until: Date().addingTimeInterval(0.28))
    view.layoutSubtreeIfNeeded()
    let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: image)
    print(name, image.pixelsWide, image.pixelsHigh)
    try image.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: "build/visual/\(name).png"))
}
window.appearance = NSAppearance(named: .aqua)
try snapshot("ready", dashboard.view)
try snapshot("menu", menu.view)
window.appearance = NSAppearance(named: .darkAqua)
try snapshot("ready-dark", dashboard.view)
window.appearance = NSAppearance(named: .aqua)
let external = SocketAudit(
    report: "p1\nf1\nPTCP\nn192.0.2.1:42000->198.51.100.4:443\nTST=ESTABLISHED", proxyPort: 7890)
monitor.states[.orca] = DesktopState(running: true, configured: true, connections: 3, audit: external)
scan.auditWarning = true
scan.events.insert("09:41:07  Orca 网关外连接 1 条 · TCP 1 · UDP 0", at: 0)
try snapshot("alert", dashboard.view)
detailWindow.setContentSize(detail.view.fittingSize)
try snapshot("details", detail.view)
monitor.states[.orca] = active
scan.auditWarning = false
scan.access = .blocked("两处出口不一致")
scan.readings[.exitIP] = Reading(phase: .fail, value: "两处结果不一致", time: "09:41:13", ms: 255)
scan.events.insert("09:41:13  两处出口不一致", at: 0)
try snapshot("blocked", dashboard.view)
scan.reset()
scan.locked = true
scan.access = .blocked("已手动锁定")
try snapshot("locked", dashboard.view)
scan.locked = false
scan.access = .checking("唤醒复检")
scan.begin(true)
try snapshot("checking", dashboard.view)
let setup = NSHostingController(rootView: SetupPanel(app: model, scan: scan))
let setupWindow = NSWindow(contentViewController: setup)
try snapshot("setup", setup.view)
