<p align="center">
  <img src="docs/app-icon.png" width="128" height="128" alt="克学上网应用图标，小克举着绿色盾牌">
</p>

<h1 align="center">克学上网 · Claude Control</h1>

<p align="center">
  <strong>相信克学，拒绝玄学。</strong><br>
  克劳德你个王八蛋给我等着。
</p>

给 Claude Desktop、Claude Code 和 Orca 用的 macOS 菜单栏工具。电脑唤醒或切换网络时，先检查代理和网络，再让应用重连。

**[下载 v1.7 · Apple 芯片](https://github.com/Luk4sy/Claude-Control/releases/download/v1.7/Claude-Control-1.7-arm64.dmg)** · [版本说明](https://github.com/Luk4sy/Claude-Control/releases/latest) · [MIT 许可证](LICENSE)

## 为什么做这个项目

2026 年，我一共被封了 6 个 Claude 号，实在受不了了。

Mac 刚睡醒，Wi-Fi 连上了，代理还没准备好，后台的应用可能已经在发请求了。我总不能每次合盖前都先把 Claude 退了吧。

之前我一直用 [Cage](https://github.com/Lee-xeo/Claude-Cage)，挺稳的。后来用惯了 Mac 上的 Orca，就懒得来回切虚拟机了。于是我们参考了 Cage 的[网络检查和故障处理机制](https://github.com/Lee-xeo/Claude-Cage/blob/v0.2.8/docs/guide/network.md)，做了能直接在 Mac 上跑的「克学上网」。

## 开始使用

支持搭载 Apple 芯片、运行 macOS 14 或更高版本的 Mac。你需要一个支持系统 HTTPS 代理和 TUN 的代理客户端。

打开 `.dmg`，按图配置。以后启动 Claude Desktop 或 Orca，点 Dock 里**带小克角标的「克学版」**。用原图标启动不会自动接入网关。

![开启系统 HTTPS 代理和 TUN，核对出口并一键配置。Claude Desktop 和 Orca 从 Dock 的克学版入口启动。若面板显示「普通启动」，先保存工作再点「重开接入」。Claude Code 新开会话即可，原代理可从菜单栏恢复](docs/diagrams/setup.svg)

**第一次打开被拦了？** 这个版本还没做 Apple 公证。如果 macOS 提示无法验证应用或开发者，确认来源可信、文件未被改动后，去「系统设置 → 隐私与安全性」点「仍要打开」。[苹果图文说明](https://support.apple.com/zh-cn/102445)

切换节点、恢复原代理或卸载，见[使用说明](使用说明.txt)。

## 网关怎么工作

网关收到休眠、唤醒或切网通知后，会断开已有连接。复检通过后，应用就能重新连接。

![应用经本地网关连接本机代理。网关锁定时断开旧连接并拒绝新请求，网络恢复后重新检查。五项通过才允许重连，否则保持锁定，修复后可点「完整检测」](docs/diagrams/gateway.svg)

网关只管经过它的 HTTPS 连接。应用或子进程自行直连时，网关拦不到。

## 五项全绿意味着什么？

每一项最近一次检查都通过了。想看现在的结果，点一下「完整检测」。

![约每 4 秒检查本机 HTTPS 代理及 IPv4、IPv6 测试路由，任一失败则跳过后两项。约每分钟核对出口 IPv4 和 DNS 解析。出口变化时，先独立核实新地址，再到菜单栏点「确认新出口」](docs/diagrams/checks.svg)

只有 IPv4 会核对实际出口，依据是通过代理访问 Cloudflare 时返回的地址。IPv6 只查路由，DNS 只测本机能否解析域名。

## 从源码构建

安装 Xcode 和 Go 1.22 或更高版本，在项目根目录运行 `./build.sh`。编译完成后，把 `build/克学上网 · Claude Control.app` 拖到「应用程序」。

## 反馈

我会持续维护这个项目。遇到问题欢迎[提 Issue](https://github.com/Luk4sy/Claude-Control/issues/new)，写上 macOS 版本、代理客户端、复现步骤和卡住的检查项。发截图前记得遮住 IP 和账号。
