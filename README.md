<!-- README 图片取自已发布的 v1.8 标签。更新截图时同步调整图片地址中的版本。 -->
<h1 align="center">
  <a href="docs/app-icon.png"><img src="https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/app-icon.png" width="120" height="120" alt="小克举着绿色盾牌"></a><br>
  克学上网　Claude&nbsp;Control
</h1>

<p align="center">
  <strong>相信克学，拒绝玄学。</strong><br>
  唤醒或切网后，先检查网络再重连。<br>
  <sub>Claude Desktop　·　Claude Code　·　Orca</sub>
</p>

<p align="center">
  <a href="https://github.com/Luk4sy/Claude-Control/releases/download/v1.8/Claude-Control-1.8-arm64.dmg"><img src="https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/download.svg" width="226" height="50" alt="下载 macOS 版 v1.8（DMG）"></a><br>
  <sub>Apple 芯片 · macOS 14+ · <a href="https://github.com/Luk4sy/Claude-Control/releases/latest">版本说明</a> · <a href="LICENSE">MIT</a></sub>
</p>

<p align="center">
  <a href="#开始使用">开始使用</a> · <a href="#网关怎么工作">工作原理</a> · <a href="使用说明.txt">使用说明</a> · <a href="https://github.com/Luk4sy/Claude-Control/issues/new">反馈</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/dashboard-dark.webp">
    <img src="https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/dashboard-light.webp" width="800" alt="克学上网主面板，显示五项网络检查、应用联网状态和最近动态">
  </picture><br>
  <sub>主面板示例　·　<a href="docs/dashboard-light.png">浅色原图</a>　·　<a href="docs/dashboard-dark.png">深色原图</a></sub>
</p>

## 为什么做这个项目

<a href="docs/keke-alert.png"><img align="right" src="https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/keke-alert.png" alt="举着警示牌的小克" width="80"></a>

2026 年，我一共被封了 **6 个 Claude 号**，实在受不了了。

**克劳德你个王八蛋给我等着。**

Mac 刚睡醒，Wi-Fi 连上了，代理还没准备好，后台的应用可能已经在发请求了。我总不能每次合盖前都先把 Claude 退了吧。

之前我一直用 [Cage](https://github.com/Lee-xeo/Claude-Cage)，挺稳的。后来用惯了 Mac 上的 Orca，就懒得来回切虚拟机了。于是我们参考了 Cage 的[网络检查和故障处理机制](https://github.com/Lee-xeo/Claude-Cage/blob/v0.2.8/docs/guide/network.md)，做了能直接在 Mac 上跑的「克学上网」。

## 开始使用

克学上网常驻 macOS 菜单栏。准备好支持系统 HTTPS 代理和 TUN 的代理客户端，打开 [DMG 安装包](https://github.com/Luk4sy/Claude-Control/releases/download/v1.8/Claude-Control-1.8-arm64.dmg)，按图配置。

[![开启系统 HTTPS 代理和 TUN，核对出口并一键配置。Claude Desktop 和 Orca 从 Dock 的克学版入口启动。若面板显示「普通启动」，先保存工作再点「重开接入」。Claude Code 新开会话即可，原代理可从菜单栏恢复](https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/diagrams/setup.svg)](docs/diagrams/setup.svg)

启动 Claude Desktop 或 Orca 时，认准 **Dock 里带小克角标的「克学版」**。从原图标启动不会自动接入网关。

点菜单栏盾牌或打开主面板，就能看到每个应用的联网状态。「已放行 · 暂无连接」在空闲时很常见。「已阻断」旁边会写明原因。这里显示的是本地网关状态，无法判断远端服务是否可用。

<details>
<summary><strong>第一次打开被 macOS 拦住了？</strong></summary>

这个版本还没做 Apple 公证。如果 macOS 提示无法验证应用或开发者，确认来源可信、文件未被改动后，去「系统设置 → 隐私与安全性」点「仍要打开」。[苹果图文说明](https://support.apple.com/zh-cn/102445)

</details>

切换节点、恢复原代理或卸载，见[使用说明](使用说明.txt)。

## 网关怎么工作

网关收到休眠、唤醒或切网通知后，会断开已有连接。复检通过后，应用就能重新连接。

[![应用经本地网关连接本机代理。网关锁定时断开旧连接并拒绝新请求，网络恢复后重新检查。五项通过才允许重连，否则保持锁定，修复后可点「完整检测」](https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/diagrams/gateway.svg)](docs/diagrams/gateway.svg)

网关只管经过它的 HTTPS 连接。应用或子进程自行直连时，网关拦不到。

## 五项全绿意味着什么？

每一项最近一次检查都通过了。想看现在的结果，点一下「完整检测」。

[![约每 4 秒检查本机 HTTPS 代理及 IPv4、IPv6 测试路由，任一失败则跳过后两项。约每分钟核对出口 IPv4 和 DNS 解析。出口变化时，先独立核实新地址，再到菜单栏点「确认新出口」](https://cdn.jsdelivr.net/gh/Luk4sy/Claude-Control@v1.8/docs/diagrams/checks.svg)](docs/diagrams/checks.svg)

只有 IPv4 会核对实际出口，依据是通过代理访问 Cloudflare 时返回的地址。IPv6 只查路由，DNS 只测本机能否解析域名。

## 构建与反馈

<details>
<summary><strong>从源码构建</strong></summary>

安装 Xcode 和 Go 1.22 或更高版本，在项目根目录运行下面的命令。

```sh
./build.sh
```

编译完成后，把 `build/克学上网 · Claude Control.app` 拖到「应用程序」。

</details>

我会持续维护这个项目。遇到问题欢迎[提 Issue](https://github.com/Luk4sy/Claude-Control/issues/new)，写上 macOS 版本、代理客户端、复现步骤和卡住的检查项。发截图前记得遮住 IP 和账号。
