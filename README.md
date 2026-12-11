# SSH Helper

面向 Android、Windows 和 iOS 的中文 SSH 工作台。原生应用由设备直接连接用户指定的服务器。

## 功能

- **主机管理**支持分组、收藏、搜索、IPv6、自定义端口和多跳板路径。可以备份主机配置与自定义命令。
- **交互终端**支持多标签页、窗口大小同步、复制粘贴和移动端常用按键。
- **身份认证**支持密码、OpenSSH 或 PEM 私钥、键盘交互式认证。首次连接需核对 SHA256 主机指纹。主机指纹变更时会阻止连接。
- **SFTP**支持浏览目录、上传、下载、创建目录、重命名和删除，也可建立专用 SFTP 会话。
- **本地端口转发**将远程主机可访问的服务映射到本机环回地址，关闭 SSH 会话时停止转发。
- **快捷命令与使用手册**支持查找、复制、自定义和插入命令。命令插入后可在终端确认并执行。手册覆盖首次连接、密钥、SFTP、跳板和故障排查。

主机配置保存在当前设备。选择记住凭据时，应用在成功连接后使用 Android Keystore、iOS Keychain 或 Windows 系统保护的存储。JSON 备份仅包含主机资料和命令文本。请将命令中的机密值保留在自己的密钥管理工具中。

## 构建

安装 Flutter 3.50.3 或兼容版本，然后在项目目录运行 `flutter pub get`。

| 平台 | 环境和构建命令 | 产物 |
| --- | --- | --- |
| Android 7.0 及以上 | Android SDK 36、JDK 21。`flutter build apk --release --split-per-abi` | `build/app/outputs/flutter-apk/` 中对应架构的测试 APK。当前使用调试证书，正式分发时请配置发布签名。 |
| Windows | 安装 Visual Studio 的 **Desktop development with C++** 工作负载。`flutter build windows --release` | `build/windows/x64/runner/Release/`。保留整个目录，启动其中的 `ssh_helper.exe`。 |
| iOS 15 及以上 | 在 macOS 安装 Xcode。`flutter build ios --release --no-codesign` 可验证设备构建。 | `build/ios/iphoneos/Runner.app`。在 Xcode 中为 Runner 选择签名团队并配置 App ID 后，可部署到设备或导出 IPA。 |
| 浏览器演示 | `flutter build web --release --no-web-resources-cdn` | 静态目录 `build/web/`。可体验本地示例终端、主机管理、快捷命令与 SFTP 文件操作。真实 SSH 连接使用原生客户端。 |

GitHub Actions 配置包含静态检查、测试和三端构建。Windows 构建输出可下载的应用目录，iOS 构建输出待签名的设备应用。

## 本地检查

~~~sh
flutter analyze
flutter test
~~~

界面使用 Inter、Noto Sans SC 与 JetBrains Mono，字体许可位于 `assets/fonts/`。
