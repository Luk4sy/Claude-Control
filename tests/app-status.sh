#!/bin/bash
# Use a private home and a pipe instead of the user's live gateway.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/claude-control-status.XXXXXX")
trap 'rm -rf "$work"' EXIT
sed -e '/^let dockName=/,$d' -e 's|^let home = fm.homeDirectoryForCurrentUser$|let home = URL(fileURLWithPath:CommandLine.arguments[1])|' main.swift > "$work/main.swift"
grep -q '^let home = URL(fileURLWithPath:CommandLine.arguments' "$work/main.swift"
cat >> "$work/main.swift" <<'SWIFT'
let showName=Notification.Name("test.show"),dockName=Notification.Name("test.dock")
let dockTarget:Desktop?=nil
let app=NSApplication.shared
app.setActivationPolicy(.prohibited)
let controller=App()
controller.sound = {}
let pipe=Pipe()
controller.writer=pipe.fileHandleForWriting
controller.ready=true
controller.online=true
controller.check.port=7890
let active=DesktopState(running:true,configured:true,connections:3)
let idle=DesktopState(running:true,configured:true,connections:0)
let ordinary=DesktopState(running:true,configured:false,connections:0)
let monitor=controller.desktop

func expect(_ request:GatewayAccess, _ expected:GatewayAccess, _ command:String) {
    controller.set(request)
    assert(controller.access == expected && controller.scan.access == expected)
    assert(controller.open == (expected == .allowed))
    let sent=String(decoding:pipe.fileHandleForReading.availableData,as:UTF8.self)
    assert(sent == command+"\n", sent)
}
func status(_ state:DesktopState?) -> AppNetworkStatus {
    .desktop(state,installed:true,pending:false,gateway:controller.scan.access)
}
expect(.allowed,.allowed,"allow:7890")
assert(status(active) == .connected(3) && status(idle) == .idle)
assert(status(ordinary) == .ordinary(0) && status(nil) == .sampling)
assert(status(DesktopState()) == .stopped)
assert(AppNetworkStatus.desktop(nil,installed:false,pending:false,gateway:.allowed) == .missing)
assert(AppNetworkStatus.desktop(nil,installed:true,pending:true,gateway:.allowed) == .starting)
controller.scan.begin(true)
assert(status(active) == .connected(3))
controller.scan.reset()
print("PASS active, idle, unmanaged, stopped, missing, pending, sampling and manual diagnostics")

monitor.states=[.claude:idle,.orca:active]
controller.paused=true
expect(.allowed,.blocked("已手动锁定"),"deny")
assert(status(active) == .blocked("已手动锁定") && status(ordinary) == .ordinary(0))
assert(monitor.states[.orca]?.connections == nil)
controller.paused=false
controller.sleeping=true
expect(.allowed,.blocked("休眠锁定"),"deny")
controller.sleeping=false
expect(.checking("唤醒复检"),.checking("唤醒复检"),"deny")
assert(status(active) == .checking)
assert(AppNetworkStatus.code(configured:true,gateway:controller.access) == .codeChecking)
controller.online=false
expect(.allowed,.blocked("网络不可用"),"deny")
controller.online=true
controller.ready=false
expect(.allowed,.unavailable,"deny")
assert(status(active) == .unavailable)
controller.ready=true
for cause in ["系统 HTTPS 代理异常","TUN 路由偏离预期","出口 IP 待确认","代理出口未确认","代理 DNS 验证失败","两处出口不一致","请重新选择网络"] {
    expect(.blocked(cause),.blocked(cause),"deny")
    assert(status(active) == .blocked(cause) && status(ordinary) == .ordinary(0))
    assert(AppNetworkStatus.code(configured:true,gateway:controller.access) == .codeBlocked)
    assert(AppNetworkStatus.code(configured:false,gateway:controller.access) == .codeUnconfigured)
}
monitor.states[.orca]=active
expect(.allowed,.allowed,"allow:7890")
assert(status(monitor.states[.orca]) == .allowed)
assert(AppNetworkStatus.code(configured:true,gateway:controller.access) == .codeConfigured)
print("PASS deny on lock, sleep, wake, network change, missing helper, failed probes and stale sockets after recovery")

controller.paused=true
expect(.blocked("已手动锁定"),.blocked("已手动锁定"),"deny")
controller.paused=false
try pipe.fileHandleForWriting.close()
controller.set(.allowed)
assert(!controller.open && status(active) == .unavailable)
controller.writer=nil
controller.set(.allowed)
assert(!controller.open && status(active) == .unavailable)
print("PASS missing or closed control channel cannot show an allowed gateway")
SWIFT
swiftc -target arm64-apple-macosx14.0 -swift-version 5 "$work/main.swift" Desktop.swift Dashboard.swift UI/*.swift Setup/*.swift Network/*.swift -o "$work/check"
"$work/check" "$work/home"
