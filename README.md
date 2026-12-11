# SSH Helper

[![构建状态](https://github.com/DeepShawn/SSH-Helper/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/DeepShawn/SSH-Helper/actions/workflows/build.yml)

SSH Helper 是面向 Android、Windows 和 iOS 的开源 SSH 客户端。从一个工作区管理远程主机、交互终端、文件传输和日常服务器运维。

[在线功能演示](https://deepshawn.github.io/SSH-Helper/) · [下载与发行说明](https://github.com/DeepShawn/SSH-Helper/releases) · [AGPL-3.0 许可证](LICENSE)

![SSH Helper 的主机、终端和快捷命令工作台](docs/images/workspace.png)

## 功能

| 模块 | 能力 |
| --- | --- |
| 主机和认证 | 主机分组、收藏和搜索，支持 IPv6、自定义端口和多跳板路径。登录方式包括密码、OpenSSH 或 PEM 私钥和键盘交互认证。客户端验证 SHA256 主机指纹。 |
| 终端和快捷命令 | 多标签交互终端、窗口尺寸同步、复制粘贴、移动端按键、自定义命令和内置中文手册。 |
| 文件传输 | SFTP 目录浏览、上传、下载、新建目录、重命名和删除，支持专用 SFTP 会话。 |
| 容器与服务器 | Docker 镜像和 Compose 部署、容器启停与日志、Linux 巡检、服务安装、systemd 服务管理和主机重启。 |
| 账号和端口 | 创建 Linux 账号、设置密码、维护 sudo 或 wheel 组，通过 UFW 或 firewalld 管理按来源 IP 限定的 TCP、UDP 规则。 |
| 转发和远程桌面 | 本地端口转发、经 SSH 隧道连接的内置 VNC 查看器，以及 RDP 客户端接入和 `.rdp` 文件导出。 |

运维操作会先显示目标主机、命令和预期影响。确认执行后，客户端通过独立 SSH 通道显示日志和退出状态。需要输入口令的操作可以插入终端交互执行。

## 开始使用

1. 从 [Releases](https://github.com/DeepShawn/SSH-Helper/releases) 下载适用的客户端。Android 的测试 APK 按架构提供，大多数新款手机使用 ARM64。Windows 便携版解压后运行 `ssh_helper.exe`，将程序和随附文件保留在同一目录。
2. 打开「新建连接」，填写服务器地址、端口、用户名和认证方式。首次连接时，通过可信渠道核对服务器的 SHA256 指纹。
3. 连接后可打开终端、使用 SFTP 或进入「运维工具」。使用远程桌面前，请确认目标已经配置了 RDP 或 VNC 服务。

GitHub Pages 演示使用本地示例会话，可以体验多标签终端、文件操作、Docker 部署表单和命令预览。连接真实 SSH 主机请使用原生客户端。 [体验在线演示](https://deepshawn.github.io/SSH-Helper/)

## 平台与构建

使用 Flutter 3.50.3，先在项目目录运行 `flutter pub get`。

| 平台 | 构建要求 | 命令与产物 |
| --- | --- | --- |
| Android 7.0 及以上 | Android SDK 36、JDK 21 | `flutter build apk --release --split-per-abi`。APK 位于 `build/app/outputs/flutter-apk/`。当前配置使用调试证书签名，正式分发时请配置自己的发布签名。 |
| Windows | Visual Studio 的 **Desktop development with C++** 工作负载、NuGet。VNC 查看器使用 Microsoft Edge WebView2 运行时。 | `flutter build windows --release`。应用目录位于 `build/windows/x64/runner/Release/`。 |
| iOS 15 及以上 | macOS、Xcode。真机安装需配置签名团队和 App ID。 | `flutter build ios --release --no-codesign`。待签名的 `Runner.app` 位于 `build/ios/iphoneos/`。可使用 Xcode 签名、安装或导出 IPA。 |
| Web 功能演示 | Flutter Web 工具链 | `flutter build web --release --no-web-resources-cdn`。静态网站位于 `build/web/`。 |

## 数据和连接

- 主机配置和自定义命令保存在当前设备。选择记住凭据时，客户端使用操作系统的安全存储。
- JSON 备份包含主机配置和自定义命令。凭据及信任记录由当前设备管理。
- 本地端口转发监听环回地址，并随 SSH 会话关闭。移动系统在切换到外部 RDP 客户端后可能暂停隧道。

## 开发与贡献

`lib/core/` 包含 SSH、SFTP、转发和运维任务逻辑，`lib/ui/` 包含 Flutter 界面。提交问题时可附上平台、应用版本和已去除凭据的复现信息。 [GitHub Issues](https://github.com/DeepShawn/SSH-Helper/issues)

~~~sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
~~~

GitHub Actions 检查源码并构建 Android、Windows 和 iOS 产物。主分支的 Web 演示由独立工作流发布到 GitHub Pages。

## 许可证

SSH Helper 自有代码采用 **GNU Affero General Public License v3.0**（`AGPL-3.0-only`）。第三方依赖和资源继续适用各自的许可证。Inter、Noto Sans SC 和 JetBrains Mono 的许可文本位于 `assets/fonts/`，noVNC 的许可文本及对应源码地址位于 `assets/desktop/`。 [查看许可证全文](LICENSE)
