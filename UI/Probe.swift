import Foundation

enum Probe:Int,CaseIterable,Identifiable {
    case proxy,v4,v6,exitIP,dns
    var id:Int{rawValue}
    var title:String {["系统代理","IPv4 路由","IPv6 路由","公网出口","DNS 解析"][id]}
    var icon:String {["switch.2","arrow.triangle.branch","point.3.connected.trianglepath.dotted","globe.asia.australia","network"][id]}
    var hint:String {["HTTPS 指向本机代理","1.1.1.1 经虚拟网卡","2606:4700:4700::1111 经虚拟网卡","与已确认的公网 IPv4 比对","解析 www.cloudflare.com"][id]}
    var remedy:String {["检查本机 HTTPS 代理及端口","检查 Clash 虚拟网卡和 IPv4 路由","检查 Clash 虚拟网卡和 IPv6 路由","核对节点及已确认的出口地址","检查本机 DNS 能否解析 Cloudflare"][id]}
}
struct Reading:Equatable {
    enum Phase { case waiting,running,pass,fail,skipped }
    var phase:Phase = .waiting
    var value=""
    var time=""
    var ms=0
}
