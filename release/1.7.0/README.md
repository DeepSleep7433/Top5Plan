# T5 1.7.0 交付产物

构建时间：2026-12-01（UTC）

## 本次变化

### 1. Windows 原生 OCR

- Windows runner 新增 `com.t5plan.app/ocr` MethodChannel。
- 直接调用系统 `Windows.Media.Ocr`，不打包 OCR 模型。
- Android 按要求只保留 sidecar：不引入 ML Kit，APK 不增加 OCR 依赖。
- OCR 接口强制 HTTPS。
- 识别结果仍可复制或存为问题箱条目。

### 2. 待办桌面化

- 右键待办行显示上下文菜单：编辑、完成、标记进行中、归档、移到回收站。
- 上下方向键在待办列表的焦点项之间移动。
- 批量归档/删除后显示顶部通知，可一键撤销。
- 保留行悬停删除、归档、更多操作。

### 3. 积分跨设备同步

- 积分、计数器、成就和 `updated_at` 写入 `account_settings.gamification`。
- 服务端 Settings 结构增加紧凑的 Gamification 字段并校验大小。
- 启动、恢复前台、5 分钟轮询拉取；本地变更 500ms 防抖推送。
- 冲突策略：last-write-wins，以 `updated_at` 比较。
- 不新增数据库表、不新增服务。

### 4. P1 收尾

- 复盘页新增「本周详情」：每日专注/完成/复盘节奏、专注最多的任务、未解决议程。
- 未解决问题可一键承接为今日决策，写入已有 decisions 表并保留 linkedIssueId。
- 专注统计「按任务」支持点击打开任务详情，补全专注记录与任务关联。

### 5. 资源优化

- 移除 `audioplayers` 插件，改为 Windows `PlaySoundW` / Android `MediaPlayer` 原生音效通道。
- Windows 常态 Private Bytes 从约 216 MiB 降到约 151 MiB。
- Windows Release 目录约 37 MiB。
- Android APK 约 73.4 MiB，未引入 ML Kit 或 OCR 模型。

## Windows

- 文件：`windows/t5-setup-1.7.0-x64.exe`
- FileVersion：`1.7.0+9`
- 已覆盖安装并启动，原有 SQLite、设备令牌、自定义流程、积分和 AI 配置保留。

## Android

- 文件：`android/t5-plan-android-release-test.apk`
- versionName `1.7.0`，versionCode `9`
- v2 签名校验通过
- OCR 需配置 HTTPS sidecar；Android 端不内置 OCR 引擎

## 验证

- `flutter test --no-pub`：32 项通过
- `go test ./...`：通过
- `go vet ./...`：通过
- Windows 覆盖安装 exit 0，启动正常
- Windows 原生 OCR 代码编译通过；Windows 系统 OCR 引擎已在本机截图 OCR 中验证
- 服务端 gamification settings 往返测试通过

## 已知边界

- 普通待办列表的跨筛选拖拽排序仍未落地；今日重点列表已支持拖动排序。
- Windows 原生 OCR 的入应用图片选择流程尚未做自动化端到端测试。
- Android OCR 只支持 sidecar，没有离线 OCR。
- 积分同步为 LWW，极端并发下后写入覆盖先写入。
- Windows/Android 仍为测试签名构建。
