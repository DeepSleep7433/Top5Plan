# T5 1.1.1 交付产物

构建时间：2026-11-30（UTC）
SHA-256 校验见同目录 `SHA256SUMS.txt`。

## 本次变化

- 修复 Windows/Android 首次进入应用时主内容区空白、切换页面后才显示的问题。
  原因：`AppShell` 的 `IndexedStack` 初次构建时所有页面缓存都是空占位，当前选中页
  没有在第一次 build 时 hydrate；现已改为首次 build 自动创建当前页。
- Windows `1.1.1+3` 已覆盖安装到本机并使用 OCR 验证首屏出现“今日 / 快速记录 /
  已同步”等内容，无需刷新或切换导航。
- 原有 SQLite 任务、设备配对令牌和 AI 配置在覆盖安装后保留。
- Android `1.1.1`（versionCode 3）同步构建，仍要求 SHA-256 校验后安装。

## Windows

- 文件：`windows/t5-setup-1.1.1-x64.exe`
- FileVersion：`1.1.1+3`
- 已测试覆盖安装、启动、首屏内容显示和卸载兼容性。
- 测试构建未使用正式代码签名证书，SmartScreen 可能提示未知发布者。
- 便携包：`windows/t5-windows-release-portable.zip`

## Android

- 文件：`android/t5-plan-android-release-test.apk`
- Package `com.t5plan.app`，versionName `1.1.1`，versionCode `3`
- minSdk 26，targetSdk 36，compileSdk 37
- APK Signature Scheme v2 校验通过，测试证书 `CN=T5 Test Build`
- 真机安装/升级仍未验证

## 服务端与下载

- 服务端代码/版本继续为 `1.1.0`；客户端版本通过更新公告推送。
- 下载页：`https://t5plan.com/download/`
- HK 文件源：`https://hmsmiyu.com/t5/dl/1.1.1/`
- 更新检查：`https://hmsmiyu.com/t5/api/v1/app-updates/latest?platform=windows|android&current_version=1.1.0`

## 已知缺口

- Windows/Android 仍为测试签名构建。
- Android 真机安装、升级、后台调度未执行。
- 真实 AI 依赖 CommandCode 渠道的可用 Key；Key 失效会导致 AI 不可用。
- MSIX 测试证书链限制仍未解决。
- 自动部署健康失败回滚路径尚未人为演练。
- 60Hz 滚动、屏幕阅读器、DPI 三档、Windows 10 实机未执行。
