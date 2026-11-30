# T5 1.4.0 交付产物

构建时间：2026-11-30（UTC）
SHA-256 校验见同目录 `SHA256SUMS.txt`。

## 本次变化：流程配置跨设备同步

- 服务端账户设置新增 `workflow_steps`，每条包含步骤 ID、名称和目标动作。
- 客户端启动、恢复前台和每 5 分钟从服务端拉取流程配置。
- 添加、修改、删除、拖动重排后，300ms 防抖合并写回服务端。
- 本地 SharedPreferences 继续作为离线缓存；断网时仍可编辑流程。
- 旧客户端未传 `workflow_steps` 时，服务端保留已有配置，避免误清空。
- 当前已在本机验证：服务端流程为“今日 → 待办 → 问题箱 → 复盘”，重启后本地配置与服务端一致。

## Windows

- 文件：`windows/t5-setup-1.4.0-x64.exe`
- FileVersion：`1.4.0+6`
- 已覆盖安装并启动，原有 SQLite、设备令牌和 AI 配置保留。
- 测试构建未使用正式代码签名证书，SmartScreen 可能提示未知发布者。

## Android

- 文件：`android/t5-plan-android-release-test.apk`
- Package `com.t5plan.app`，versionName `1.4.0`，versionCode `6`
- minSdk 26，targetSdk 36，compileSdk 37
- APK Signature Scheme v2 校验通过，测试证书 `CN=T5 Test Build`
- 真机安装/升级仍未验证

## 验证

- `flutter test --no-pub`：27 项通过
- Go 测试：全部通过，新增 workflow_steps 服务端写入/读取回环测试
- 服务端到客户端拉取验证：修改服务端流程后重启 Windows 客户端，本地流程同步为同一顺序
- Windows 覆盖安装 exit 0，启动正常

## 后续

- P1 完整周复盘、未解决问题承接、专注记录与任务关联展示。
- P2 Windows 快捷入口、Android 小组件、全局搜索、备份状态和日历增强。
- 游戏化继续作为独立 `GamificationSink` 激励层。
