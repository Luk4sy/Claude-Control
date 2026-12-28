import Foundation

struct Check {
    static let refreshInterval: TimeInterval = 20
    var port = 0, tun = ""
    var endpoint: String { "127.0.0.1:" + String(port) }
    var profile: NetworkProfile { NetworkProfile(port: port, device: tun) }
    var v4 = "—", v6 = "—", proxy = false
    var invalidProfile = false
    var evidence: PathEvidence?
    var last = Date.distantPast
    var ip: String { evidence?.consensus ?? "" }
    var dns: Bool { evidence?.dns == true }

    var issue: String {
        if invalidProfile { return "请重新选择网络" }
        if !proxy { return "系统 HTTPS 代理异常" }
        if !NetworkProfile.valid(tun) || v4 != tun || v6 != tun { return "TUN 路由偏离预期" }
        if evidence?.mismatch == true { return "两处出口不一致" }
        if ip.isEmpty { return "代理出口未确认" }
        if !dns { return "代理 DNS 验证失败" }
        if ip != read(baseline) { return "出口 IP 待确认" }
        return ""
    }

    func needsFull(at now: Date) -> Bool {
        let age = now.timeIntervalSince(last)
        return evidence == nil || age < 0 || age >= Self.refreshInterval
    }
    var canApprove: Bool { issue == "出口 IP 待确认" && !needsFull(at: Date()) }

    mutating func sample(
        _ full: Bool, command: @escaping ProbeClient.Command = run,
        report: (Probe, Reading) -> Void
    ) -> [Probe: Reading] {
        let client = ProbeClient(command: command)
        var records = [Probe: Reading]()
        var start = DispatchTime.now().uptimeNanoseconds
        func begin(_ probe: Probe) {
            report(probe, Reading(phase: .running))
            start = DispatchTime.now().uptimeNanoseconds
        }
        func end(_ probe: Probe, _ pass: Bool, _ value: String) {
            let ms = Int((DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
            let time = Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().second())
            let reading = Reading(phase: pass ? .pass : .fail, value: value, time: time, ms: ms)
            records[probe] = reading
            report(probe, reading)
        }
        func routePair(_ first: String, _ second: String) -> String {
            let a = client.route(first)
            let b = client.route(second)
            guard !a.isEmpty, !b.isEmpty else { return "无路由" }
            return a == b ? a : "路由不一致"
        }
        let oldPort = port
        let oldDevice = tun
        func localChecks(confirming: Bool) -> Bool {
            if !confirming { begin(.proxy) }
            let saved = NetworkProfile.saved
            invalidProfile = saved == nil && NetworkProfile.exists
            let seen = NetworkProfile.proxyPort(command("/usr/sbin/scutil", ["--proxy"]))
            let wanted = confirming ? port : saved?.port
            port = seen ?? 0
            proxy = !invalidProfile && seen != nil && (wanted == nil || wanted == port)
            if !confirming || !proxy {
                end(.proxy, proxy, proxy ? endpoint : (invalidProfile ? "配置不可用" : "本机代理不匹配"))
            }
            if !confirming { begin(.v4) }
            v4 = routePair("1.1.1.1", "8.8.8.8")
            if !confirming { tun = saved?.device ?? (NetworkProfile.valid(v4) ? v4 : "") }
            if !confirming || v4 != tun { end(.v4, v4 == tun && NetworkProfile.valid(tun), v4) }
            if !confirming { begin(.v6) }
            v6 = routePair("2606:4700:4700::1111", "2001:4860:4860::8888")
            if !confirming || v6 != tun { end(.v6, v6 == tun && NetworkProfile.valid(tun), v6) }
            return proxy && NetworkProfile.valid(tun) && v4 == tun && v6 == tun
        }
        func discard(_ message: String) {
            evidence = nil
            last = .distantPast
            for probe in [Probe.exitIP, .dns] {
                let skipped = Reading(phase: .skipped, value: message)
                records[probe] = skipped
                report(probe, skipped)
            }
        }
        guard localChecks(confirming: false) else {
            discard("前置检查未通过")
            return records
        }
        if full || needsFull(at: Date()) || oldPort != port || oldDevice != tun {
            begin(.exitIP)
            begin(.dns)
            last = Date()
            let result = client.measure(port: port, tunnel: tun)
            // A proxy toggle need not generate an NWPath event. Do not
            // authorize a result from an earlier proxy or an earlier route.
            guard localChecks(confirming: true) else {
                discard("网络已变化，结果作废")
                return records
            }
            evidence = result
            let address = result.consensus ?? (result.mismatch ? "两处结果不一致" : "未取得双重结果")
            end(.exitIP, !ip.isEmpty && ip == read(baseline), address)
            end(.dns, dns, dns ? "DoH 解析成功" : "DoH 未验证")
        }
        return records
    }
}
