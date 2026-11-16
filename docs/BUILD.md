# 构建、安装与签名

## 1. 已验证工具链

| 工具 | 版本 |
| --- | --- |
| Flutter | 3.50.0 stable / Dart 3.14.0 |
| Visual Studio | Community 2026 18.8.2，Windows 10 SDK 10.0.26100 |
| Go | 1.27.3 windows/amd64（模块声明 go 1.23） |
| JDK | Microsoft OpenJDK 21.0.12 |
| Android SDK | platform 36/37.0，build-tools 36.0.0，NDK 28.2.13676358，CMake 3.22.1 |
| MySQL | 8.4.6 portable（测试用端口 3307） |

## 2. Windows Release

```powershell
cd client
flutter pub get
dart run build_runner build
flutter build windows --release
```

产物：`client/build/windows/x64/runner/Release/t5_plan.exe` 及其依赖目录。

本机未开启 Windows Developer Mode，Flutter 插件符号链接创建被系统拒绝。为使构建继续进行，本工作区对本地 Flutter SDK 的插件链接逻辑做了 NTFS junction 回退（仅工具链环境，不修改应用代码）。正常开发机建议开启 Developer Mode，不要依赖此 workaround。

### EXE 安装包（per-user，推荐）

```powershell
powershell -ExecutionPolicy Bypass -File packaging\windows\stage-release.ps1
```

生成：

- `release/1.0.0/windows/t5-setup-1.0.0-x64.exe`
- `release/1.0.0/windows/t5-windows-release-portable.zip`

安装包由 Inno Setup 6.7.4 编译，默认安装到 `%LOCALAPPDATA%\Programs\T5`，
不依赖 MSIX/AppX 信任链，不需要管理员权限；包含 app-local VC++ 运行库。
当前构建未使用正式代码签名证书，SmartScreen 可能提示未知发布者。已在当前机器
完成静默安装、启动、静默卸载和数据目录保留测试。

### MSIX

```powershell
cd client
dart run msix:create `
  --build-windows false `
  --certificate-path ..\signing\T5Plan-Test.pfx `
  --certificate-password t5msix2026 `
  --install-certificate false `
  --output-path ..
elease.0.0\windows
```

产物：`release/1.0.0/windows/t5_plan.msix`。应用身份：

- Identity：`com.t5plan.T5Plan`
- Publisher：`CN=T5Plan`
- Version：`1.0.0.0`
- 签名：自签名 **测试证书**，已做 SHA-256 时间戳，证书见 `signing/T5Plan-Test.cer`。

安装前需由管理员/用户把测试证书导入“受信任的根证书颁发机构”或使用企业签名证书重签：

```powershell
Import-Certificate -FilePath signing\T5Plan-Test.cer -CertStoreLocation Cert:\CurrentUser\Root
Add-AppxPackage dist\t5_plan.msix
```

本机已把测试证书导入 CurrentUser Root/TrustedPeople，`Get-AuthenticodeSignature` 对 MSIX 返回 Valid；但 `Add-AppxPackage` 仍返回 0x800B0109。机器级 MSIX 部署需要机器信任存储或 Developer Mode，本机无管理员权限，故真实安装被阻塞；这不是声称已通过。正式发布必须将 `publisher`、PFX 和签名流程替换为正式代码签名材料。

### 无 WebView/Chromium 检查

```powershell
Get-ChildItem client\build\windows\x64\runner\Release -Recurse |
  Where-Object { $_.Name -match 'webview|chromium|cef' }
```

本工程 Release 目录无 WebView2/Chromium/CEF 运行组件；主界面由 Flutter 引擎绘制。

## 3. Android Release

```powershell
$env:ANDROID_HOME='E:\Tools\android-sdk'
$env:JAVA_HOME='C:\Program Files\Microsoft\jdk-21.0.12.101-hotspot'
cd client
flutter build apk --release
```

本项目使用测试签名材料：

- Keystore：`client/android/signing/t5-release-test.jks`
- 测试密码：store/key 均为 `t5test2026`，alias `t5`
- 配置：`client/android/key.properties`（测试构建；示例见 `key.properties.example`）
- 密码仅用于测试包，不可用于正式发布。

正式签名：创建自己的 keystore，复制 `key.properties.example` 为 `key.properties`，替换路径与密码后重新构建；不要把正式密码提交到源码仓库。

APK 产物：`client/build/app/outputs/flutter-apk/app-release.apk`。本工作区实际构建成功：

- package `com.t5plan.app`，versionName `1.0.0`。
- minSdk 26（Android 8.0），targetSdk 36，compileSdk 37。
- ABI：arm64-v8a、armeabi-v7a、x86_64。
- v2 APK 签名校验通过，签名证书为测试证书 `CN=T5 Test Build`。
- Manifest 声明 `REQUEST_INSTALL_PACKAGES`，并通过 `FileProvider` 共享缓存目录中的已校验 APK。
- 应用内更新要求公告提供有效 SHA-256，检查通过后才调起系统安装器。
- 后续正式更新 APK 必须继续使用同一签名证书，否则 Android 会拒绝覆盖安装。

未连接 Android 真机时不能声称真机安装/升级通过。

## 4. 服务端

```bash
cd server
go test ./...
go build -trimpath -o ../release/1.0.0/server/t5d-linux-amd64 ./cmd/t5d   # Linux: GOOS=linux GOARCH=amd64
```

发布应用更新公告：

```bash
cd server
go run ./cmd/t5d publish-release   -platform windows -version 1.0.1   -url https://download.example.com/t5-setup-1.0.1-x64.exe   -notes "更新说明"
```

本工作区生成 Linux 二进制时使用：

```bash
cd server
GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -o ../release/1.0.0/server/t5d-linux-amd64 ./cmd/t5d
```

## 5. 环境限制

- 当前工作区未安装 Docker，因此 Compose 构建/启动未执行；Compose 文件和脚本已交付，MySQL 8.4 原生实例已完成实际服务端与备份恢复验证。
- 没有 Android 模拟器/真机连接，APK 只做构建验证。
- 没有真实模型凭证，只完成模拟 OpenAI 兼容服务测试；真实模型调用未执行。
