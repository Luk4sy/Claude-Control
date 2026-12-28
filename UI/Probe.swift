import Foundation

enum Probe:Int,CaseIterable,Identifiable {
    case proxy,v4,v6,exitIP,dns
    var id:Int{rawValue}
    var title:String {["系统代理","IPv4 路由","IPv6 路由","IPv4 出口","代理 DNS"][id]}
    var icon:String {["switch.2","arrow.triangle.branch","point.3.connected.trianglepath.dotted","globe.asia.australia","network"][id]}
    var hint:String {["HTTPS 指向本机代理","两个 IPv4 地址经指定 TUN","两个 IPv6 地址经指定 TUN","Cloudflare 和 ipify 双重核对","经代理查询 example.com 的 AAAA 记录"][id]}
    var remedy:String {["检查本机 HTTPS 代理及端口","检查 Clash 虚拟网卡和 IPv4 路由","检查 Clash 虚拟网卡和 IPv6 路由","在路径详情中查看两个出口读数","检查代理能否访问 Cloudflare DoH"][id]}
}
struct Reading:Equatable {
    enum Phase { case waiting,running,pass,fail,skipped }
    var phase:Phase = .waiting
    var value=""
    var time=""
    var ms=0
}
