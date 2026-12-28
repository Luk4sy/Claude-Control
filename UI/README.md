# 检测视图

`Dashboard.swift` 组装主窗口，`Scan` 在主线程发布最近的读数和网关状态。局部检测沿用上次完整检测的出口信息。网络变化会清空读数，回放只读内存快照。

应用面板和菜单栏共用 `AppNetworkStatus`。后台通过 `DesktopMonitor` 采样桌面应用的连接，网关授权状态变化时清空网关连接数，丢弃跨越切换的旧采样。网关外连接提醒独立于放行状态。原始套接字列表不写入日志。

`PathDetails` 展示两处 IPv4 读数、代理 IPv6、代理 DNS 和系统解析器路由。检测和采样代码位于 `Network/`。

运行 `./build.sh` 后，用 `bash tests/visual.sh` 将示例数据渲染到 `build/visual`。脚本使用临时配置，不调用公网服务。其他验证步骤见[故障测试](../docs/verification.md)。
