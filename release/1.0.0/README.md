# T5 1.0.0 交付产物

SHA-256 校验见同目录 `SHA256SUMS.txt`。

## 一次性绑定码

手机和桌面端使用同一套 6 位一次性绑定码。已配对设备可在设置页按需生成，弹窗打开期间每 30 秒自动轮换；服务器 CLI 也可生成。新码作废旧码，码只能使用一次，配对尝试有限流。长设备令牌仅由客户端内部安全存储，不需要用户复制。

## 应用内更新

服务端提供 `/api/v1/app-updates/latest` 版本公告；客户端设置页“应用更新”可手动检查，启动、恢复前台及每 6 小时自动接收更新提示。

Android：应用内下载 APK、强制校验公告 SHA-256、通过 FileProvider 调起系统安装器；需要用户允许“安装未知应用”，不会静默安装。Windows：打开外部下载页面。

## Windows EXE 安装包（推荐给当前无法安装 MSIX 的机器）

文件：`windows/t5-setup-1.0.0-x64.exe`

- Inno Setup 6.7.4 per-user 安装包，默认安装到 `%LOCALAPPDATA%\Programs\T5`。
- 不依赖 MSIX/AppX 信任链，不需要管理员权限，提供开始菜单快捷方式和卸载器。
- 已在本机实际执行静默安装、安装后启动、静默卸载；程序目录被移除，业务数据目录 `%APPDATA%\com.t5plan` 保留。
- **未使用正式代码签名证书**，Windows SmartScreen 可能提示“未知发布者”；这是测试构建，不是正式发布签名。
- 安装包内含 app-local VC++ 运行库，便携 ZIP 也已同步包含它。

## Windows MSIX（测试签名，当前机器安装阻塞）

文件：`windows/t5_plan.msix`

- Identity：`com.t5plan.T5Plan`
- Publisher：`CN=T5Plan`
- Version：`1.0.0.0`
- 主界面：Flutter 原生窗口（Windows C++ runner + Flutter 渲染引擎），无 WebView2/Chromium/CEF 运行组件。
- 签名：自签名测试证书 `signing/T5Plan-Test.pfx` / `.cer`，已使用 SHA-256 时间戳。测试证书已导入 CurrentUser Root/TrustedPeople，`Get-AuthenticodeSignature` 显示 Valid。

安装尝试：

```powershell
Add-AppxPackage .\t5_plan.msix
```

本机仍返回 `0x800B0109`（处理证书链失败）。机器级 MSIX 部署需要机器信任存储或 Windows Developer Mode，本机无管理员权限，故**真实安装未完成**。正式发布请使用正式代码签名证书重签并按企业证书链部署。

## Windows portable（备用，不是 MSIX 替代）

文件：`windows/t5-windows-release-portable.zip`

解压后运行 `t5_plan.exe`，已包含 app-local VC++ 运行库。用于免安装运行；不写开始菜单、不创建卸载器。

## Android APK（测试签名）

文件：`android/t5-plan-android-release-test.apk`

- Package：`com.t5plan.app`，versionName `1.0.0`
- minSdk 26（Android 8.0），targetSdk 36，compileSdk 37
- ABI：arm64-v8a、armeabi-v7a、x86_64
- 签名：APK Signature Scheme v2，测试证书 `CN=T5 Test Build`
- **这是测试签名包，不是应用商店/正式发布签名产物。**
- 应用内更新要求后续 APK 使用同一签名证书才能覆盖安装。
- 未连接真机/模拟器，未验证安装、启动、升级、通知和后台调度。

## Linux 服务端

- `server/t5d-linux-amd64`：静态 Go 二进制。
- `server/t5d-windows-amd64.exe`：Windows 本地验证用服务端。
- `deploy/t5-deploy-1.0.0.tar.gz`：Compose、Caddy、部署/备份脚本、Go 服务、文档。
- 数据库迁移会在 t5d 启动时自动执行。
- 未在本机执行 Docker Compose（环境无 Docker）；使用 MySQL 8.4.6 原生实例完成等价后端与恢复验证。

## 源码

`source/t5-source-1.0.0.zip` 包含客户端、服务端、部署、文档、测试结果、性能原始数据和测试签名材料；不含本机设备令牌、生产密钥或个人数据。

## 明确缺口

- MSIX 真实安装/升级：阻塞（测试根证书未受本机信任、无管理员权限）；EXE 安装包已实测可用。
- Android 真机与模拟器：未执行。
- 真实模型 API：未执行（无真实凭证）。
- Docker Compose 实际启动：未执行（无 Docker）。
- 60Hz 滚动、屏幕阅读器、DPI 三档、Windows 10：未执行。
- 详见源码归档中的 `docs/STATUS.md`、`docs/TEST_REPORT.md`、`docs/ACCEPTANCE.md`。
