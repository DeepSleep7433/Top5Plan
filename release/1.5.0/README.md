# T5 1.5.0 交付产物

构建时间：2026-11-30（UTC）
SHA-256 校验见同目录 `SHA256SUMS.txt`。

## 本次变化：紧凑专业 UI 试点

- 新增设计令牌：间距、圆角、状态栏高度、侧栏宽度和动效时长。
- 主色切换为 macOS 系统蓝，主题跟随系统。
- Windows 侧栏压缩到 184px，选中态加入 180ms 过渡。
- 今日页试点：
  - 「今日重点」作为主要视觉内容，使用浅蓝强调并提升标题层级。
  - 移除重复统计卡片，专注时间和完成数进入底部状态栏。
  - 收紧页头、快速记录、卡片内边距和宽屏间距。
  - 宽屏改为重点/到期 + 复盘/候选两栏。
- 流程拖动：
  - 拖动把手移到每个步骤最左侧，改为纵向一列。
  - 增加拖动抬起阴影和更明确的边框。
  - 增加裁剪控制，减少拖动时方框不准确的问题。
- 所有页面新增 32px 底部状态栏：
  - 当前页面
  - 同步状态
  - 流程完成进度
  - 今日专注时间
  - 今日完成数
  - 当前时间

## Windows

- 文件：`windows/t5-setup-1.5.0-x64.exe`
- FileVersion：`1.5.0+7`
- 已覆盖安装并启动，SQLite、设备令牌、流程配置和 AI 配置保留。
- 测试构建未使用正式代码签名证书，SmartScreen 可能提示未知发布者。

## Android

- 文件：`android/t5-plan-android-release-test.apk`
- Package `com.t5plan.app`，versionName `1.5.0`，versionCode `7`
- minSdk 26，targetSdk 36，compileSdk 37
- APK Signature Scheme v2 校验通过，测试证书 `CN=T5 Test Build`
- 真机安装/升级仍未验证

## 验证

- `flutter test --no-pub`：28 项通过
- 新增底部状态栏挂载和流程进度测试
- Windows 覆盖安装 exit 0，启动正常
- 服务端 `/readyz` 正常

## 说明

这是第一天 UI 试点。待办、问题箱、复盘和设置页暂未全面重做，下一步会按同一套令牌逐页推进。
