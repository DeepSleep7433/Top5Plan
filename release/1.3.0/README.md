# T5 1.3.0 交付产物

构建时间：2026-11-30（UTC）
SHA-256 校验见同目录 `SHA256SUMS.txt`。

## 本次变化：可拖动、可自定义的今日流程

- 今日流程条改为横向可拖动排序，长按步骤即可拖动。
- 新增“编辑流程”入口：
  - 添加流程步骤
  - 修改步骤名称
  - 修改点击后进入的页面
  - 删除步骤
  - 恢复默认四步
- 默认流程仍为：问题箱 → 今日重点 → 今日到期 → 复盘。
- 可选步骤目标：今日、问题箱、今日重点、待办/到期、复盘、专注。
- 流程配置保存在本机 SharedPreferences，应用重启后保留。
- 当前流程配置暂不跨设备同步；后续可接入账户设置同步。
- 保留 P0 的结束今天、明日候选、问题箱分流、本周趋势和游戏化接口。

## Windows

- 文件：`windows/t5-setup-1.3.0-x64.exe`
- FileVersion：`1.3.0+5`
- 已覆盖安装并启动，原有 SQLite、设备令牌和 AI 配置保留。
- 测试构建未使用正式代码签名证书，SmartScreen 可能提示未知发布者。

## Android

- 文件：`android/t5-plan-android-release-test.apk`
- Package `com.t5plan.app`，versionName `1.3.0`，versionCode `5`
- minSdk 26，targetSdk 36，compileSdk 37
- APK Signature Scheme v2 校验通过，测试证书 `CN=T5 Test Build`
- 真机安装/升级仍未验证

## 验证

- `flutter test --no-pub`：27 项通过
- 新增流程配置测试：默认步骤、添加、修改、拖动重排、删除、持久化、恢复默认
- Windows 覆盖安装 exit 0，启动正常
- 服务端 `/readyz` 正常

## 后续

- 将流程配置纳入账户设置同步。
- P1 的完整周复盘、未解决问题承接、专注记录与任务关联展示。
- P2 的 Windows 快捷入口、Android 小组件、全局搜索、备份状态和日历增强。
