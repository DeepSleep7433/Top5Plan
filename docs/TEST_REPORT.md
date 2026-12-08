# 测试报告

> 图例：**通过** = 有命令/原始输出；**失败** = 实测未达目标；**阻塞** = 环境缺失；**未执行** = 未安排/未具备条件。
> 静态无 UI 的单元测试不能替代真机、真实模型或真实安装验证。

## 1. 服务端与 MySQL

环境：MySQL 8.4.6 portable，独立 datadir，127.0.0.1:3307。

```powershell
cd server
$env:T5_TEST_DSN='root@tcp(127.0.0.1:3307)/?parseTime=true&loc=UTC'
go test ./...
```

| 用例 | 结果 | 证据 |
| --- | --- | --- |
| 迁移、ready、同步序号初始化 | 通过 | `go-test2.log` |
| 6 位配对码格式、30 秒 TTL、单次消费、新码作废旧码、令牌撤销 | 通过 | `internal/integration/auth_test.go` |
| 已配对设备按需生成 6 位码并用于第二设备 | 通过 | `internal/integration/api_test.go` |
| 配对尝试限流 | 通过 | `TestPairingAttemptRateLimit` |
| 客户端 6 位码申请接口 | 通过 | `test/pairing_code_test.dart` |
| push 幂等重试不重复创建版本 | 通过 | `sync_test.go` |
| base_version 冲突返回服务端当前实体 | 通过 | `sync_test.go` |
| 删除 vs 离线编辑不复活 | 通过 | `sync_test.go` |
| change_seq 分页、无重复、generation mismatch | 通过 | `sync_test.go` |
| bootstrap 分页 | 通过 | `sync_test.go` |
| 客户端时钟 1999/2099 不决定覆盖顺序 | 通过 | `sync_test.go` |
| 共享计时 start/takeover/pause/resume/end | 通过 | `focus_test.go` |
| 旧控制设备/旧版本不能覆盖新状态 | 通过 | `focus_test.go` |
| 同时只能有一个活动共享会话 | 通过 | `focus_test.go` |
| 无 AI 配置返回明确 409 | 通过 | `api_test.go` |
| AI 启动恢复：running → uncertain，不自动重试 | 通过 | `api_test.go` |
| AES-GCM 密钥加解密/篡改检测 | 通过 | `ai/provider_test.go` |
| OpenAI 兼容请求头/模型/max_tokens/错误分类/超时不确定 | 通过（模拟 HTTP 供应商） | `ai/provider_test.go` |
| 服务端版本公告发布、最高版本选择、无更新/停用 | 通过 | `internal/integration/updates_test.go` |
| 客户端更新公告解析与按钮/自动检查 | 通过 | `test/update_service_test.dart` + 设置页 Widget 测试 |
| Android APK 下载与 SHA-256 校验（匹配/不匹配/缺失） | 通过（单元） | `test/android_apk_installer_test.dart` |
| Android 应用内调起系统安装器 | 未执行（代码/构建完成） | 需要 Android 真机/模拟器；`MainActivity.kt` + FileProvider + `REQUEST_INSTALL_PACKAGES` |
| 日报/周报时间计算与周周期 | 通过 | `ai/scheduler_test.go` |

## 2. 客户端本地

```powershell
cd client
flutter test
```

| 用例 | 结果 |
| --- | --- |
| 今日重点最多 5 项，不自动填满 | 通过 |
| 重叠专注记录保留原始时长并计算去重有效秒数 | 通过 |
| 重复任务月末 2/28、闰年 2/29、跨年与确定性 UUID | 通过 |
| 父子任务删除/恢复作为一组 | 通过 |
| JSON 导入创建新 ID、不覆盖现有数据 | 通过 |
| 离线保存生成 outbox，成功推送后清除 | 通过 |
| 同步期间继续编辑，旧响应不覆盖新内容 | 通过 |
| 版本冲突保留本地和服务端双方内容 | 通过 |
| 今日、待办、问题箱、复盘、专注、设置页面 Widget 冒烟挂载 | 通过 |
| 最终 `flutter test`（含更新检查与 APK 校验） | **24 项通过，0 失败**（见最终测试输出） |
| 最终 `flutter analyze` | **0 个编译错误**；64 条 info/warning（含弃用 API 提示与测试未用 import），见 `flutter-analyze.txt` |

## 3. 真实 HTTP 客户端 ↔ 服务端

真实服务运行在 127.0.0.1:8088，MySQL 8.4.6；两个独立设备令牌：

```powershell
cd client
$env:T5_REAL_SERVER_URL='http://127.0.0.1:8088'
$env:T5_REAL_TOKEN='...'
$env:T5_REAL_TOKEN2='...'
flutter test test/real_server_sync_test.dart
```

| 用例 | 结果 |
| --- | --- |
| 离线创建任务经真实 HTTP 上传，bootstrap 能查到 | 通过 |
| 两台设备编辑同一任务，双方内容都保留 | 通过 |
| 用户选择保留本地后两台设备收敛 | 通过 |

## 4. AI（模拟供应商）

启动本地 OpenAI Chat Completions 兼容假服务（127.0.0.1:9099），验证完整服务端链路，**不把结果称为真实模型通过**：

- 配置写入后数据库密文长度 54，明文 `REAL-TEST-SECRET` 未命中。
- 列表 API 不返回密钥。
- 手动问题来源同步 → preview 350 字符 → 作业 queued → completed → token 用量 123/45。
- 日报调度生成新报告版本，保存来源、周期、数据截止、模型输出。
- 原始问题未被自动修改。
- 结果证明：适配器、加密、作业状态机、调度、报告分离可用。
- **真实 DeepSeek/其他模型调用：未执行（阻塞：无真实 API Key）**。

## 5. 备份与恢复

- 使用 MySQL 8.4.6 对开发库执行 `mysqldump --single-transaction`，gzip 后 SHA-256：`02d3d23b…a3c7`。
- 在独立数据库 `t5_restore` 恢复成功，实体 2、变更 2，原 generation 保留。
- 恢复库启动独立 t5d 服务，`/readyz` 通过。
- 执行 `rotate-generation` 后，用旧 generation 请求 `/sync/changes` 返回 HTTP 409 `generation_mismatch`；bootstrap 返回新 generation 和镜像。
- 这验证了恢复后的客户端重建流程，不等于生产 Docker/HTTPS 验证。

## 6. Windows 安装与运行

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| Publish Windows Release EXE | 通过 | `flutter build windows --release` |
| 主界面无 WebView/Chromium | 通过 | Release 依赖目录无 WebView2/Chromium/CEF；主界面为 Flutter 自绘 |
| 启动、中文 UI、本地 SQLite | 通过 | Release 进程 Responding；10,000 tasks 启动 P95 356.2ms（窗口出现代理）；数据库在 `%APPDATA%\com.t5plan\t5_plan` |
| X 关闭驻留托盘 | 通过 | Win32 WM_CLOSE 隐藏窗口，进程仍存活；托盘“彻底退出”走显式进程退出 |
| 全局快捷键 | 通过（测试配置） | `Ctrl+Alt+K` 20 次隐藏→显示 P95 118.6ms；默认 `Ctrl+Alt+T` 在本机被占用时明确失败，不崩溃 |
| MSIX 生成与测试签名 | 通过（测试证书） | `release/1.0.0/windows/t5_plan.msix`；`Get-AuthenticodeSignature` 在导入测试证书后返回 Valid，含 SHA-256 时间戳 |
| MSIX 真实安装 | 阻塞（EXE 安装包可替代验证安装路径） | 即使测试证书已进入 CurrentUser Root/TrustedPeople，`Add-AppxPackage` 仍返回 0x800B0109；本机无管理员权限写入机器信任存储或开启 Developer Mode |
| Portable ZIP 解压启动 | 通过 | `windows-portable-smoke.txt`：解压后 EXE alive/responding；不等同安装包 |
| EXE 安装包真实安装/启动 | 通过 | `windows-exe-installer.txt`：Inno Setup 静默安装 exit 0，安装后启动 alive/responding |
| EXE 安装包卸载与数据保留 | 通过 | 卸载 exit 0，程序目录删除，`%APPDATA%\com.t5plan` 保留 |
| Windows 10 实机 | 未执行 | 只有 Windows 11 环境 |
| 100%/150%/200% 缩放 | 未执行（代码未做固定像素假设） | 未用自动化 UI 逐档验证 |
| 屏幕阅读器语义 | 未执行 | 使用标准 Material 语义，但无 NVDA 脚本验证 |

## 7. Android

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 签名 Release APK 构建 | 通过（测试签名） | `release/1.0.0/android/t5-plan-android-release-test.apk`，72.4MB |
| APK v2 签名校验 | 通过 | `apksigner verify` 输出，证书 `CN=T5 Test Build` |
| minSdk / targetSdk | 通过 | minSdk 26 (Android 8.0), targetSdk 36, compileSdk 37 |
| 包含 ABI | 通过 | arm64-v8a, armeabi-v7a, x86_64 |
| Android 8.0+ ARM64 真机 | 未执行 | 无真机 |
| 模拟器验证 | 未执行 | 无 AVD |
| 通知权限拒绝/省电/重启 | 未执行 | 受设备条件阻塞 |
| 后台同步系统调度 | 代码交付 | WorkManager 周期任务；未声称真机准点 |
| APK 安装、启动、升级保留数据 | 未执行 | 无设备 |

## 7.15 v1.14.0 前端架构、性能、响应式与官网优化（2026-12-08）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| Flutter 单元与组件回归 | 通过 | `flutter test --no-pub`：51 项通过（含新增 11 项：主题隔离、设置同步合并、跨零点刷新、周历/看板/回填/365天热力图/360px & 1.5x 字体缩放响应冒烟） |
| Flutter 静态分析 | 通过 | `flutter analyze --no-pub`：所有新增/修改文件 0 error、0 warning（仅余 Flutter 3.47+ 弃用提示及历史未修改文件既有提示） |
| Windows Release 构建 | 通过 | `client/build/windows/x64/runner/Release` 总大小 36.59 MiB（≤ 50 MiB 预算），WebView/Chromium/CEF 残留 0 |
| Android ARM64 APK 构建 | 通过（R8 压缩） | `--target-platform android-arm64` + R8 代码/资源裁剪，产物 26.88 MiB（对比 v1.13.1 多 ABI 74.51 MiB 缩减 63.9%） |
| 官网构建与预渲染 | 通过 | `landing/` `npm run build` 输出预渲染 `dist/index.html` 与 `dist/download/index.html`，`dist/` 无 `hmsmiyu` 暴露 |
| 安全审计 | 通过 | `python tools/security-audit.py` 通过 |
| `t5plan.com` 部署与可达性 | 通过 | Cloudflare Pages（`t5plan` 项目，保留既有 `functions/login.js`）已部署；`/` 与 `/download/` 实测返回预渲染 HTML 且无 `hmsmiyu` 暴露；`/downloads/t5-setup-1.13.1-x64.exe`、`/apk` 302 及 HK `1.13.1/SHA256SUMS.txt`、`/t5/readyz` 均返回正常 |
| Windows `1.14.0+17` 安装包与 5 分钟内存 | 未执行 | 本次仅代码升版与双仓同步，未打包 EXE 安装包及运行态 Private Bytes 复测 |
| Android 真机安装 / ML Kit / 应用内更新 | 未执行（阻塞） | 无已连接 Android 真机，R8 裁剪后的真机行为需真机复验 |
| HK `1.14.0` 安装包上传与更新公告 | 未执行 | 留待正式封包发布时执行 `packaging/publish-hk.ps1` |

## 7.14 v1.13.1 表单与图标比例统一（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 表单字号 | 通过（编译） | 正文 14、提示 12.5、帮助 10.5 |
| 输入框密度 | 通过 | 内边距和图标区域统一 |
| 图标尺寸 | 通过 | IconButton 默认 18px |
| 搜索框 | 通过 | 220×36，图标 16px |
| OCR 上传图标 | 通过 | 28 → 24px |
| Flutter 回归 | 通过 | 40 项测试 |
| Windows 安装 | 通过 | `1.13.1+16` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.13.1` versionCode 16，v2 签名 |

## 7.13 v1.13.0 复盘完成趋势柱状图（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 完成数量柱状图 | 通过（编译） | 柱高表示每日完成数，宽度上限 520px |
| 趋势线开关 | 通过（编译） | 趋势卡内可开关折线 |
| 365天热力图 | 通过（编译） | GitHub 风格，悬停显示日期与数量 |
| 趋势折线 | 通过（编译） | 叠加在柱状图上 |
| 趋势标签 | 通过（编译） | 上升/平稳/下降 |
| 悬停提示 | 通过 | 日期、完成数、专注时长 |
| Flutter 回归 | 通过 | 40 项测试 |
| Windows 安装 | 通过 | `1.13.0+15` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.13.0` versionCode 15，v2 签名 |

## 7.12 v1.12.0 外观同步与搜索框收紧（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 搜索框尺寸 | 通过（编译） | 210×34，紧凑图标/字号 |
| 平台隔离外观同步 | 通过（服务端往返） | appearances.windows / appearances.android |
| 主题/颜色/每页模式同步 | 通过 | account_settings 持久化 |
| 冲突策略 | 通过 | last-write-wins |
| Windows 标题栏 | 通过 | 跟随全局主题 |
| Flutter 回归 | 通过 | 40 项测试 |
| Go | 通过 | `go test ./...`、`go vet ./...` |
| Windows 安装 | 通过 | `1.12.0+14` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.12.0` versionCode 14，v2 签名 |

## 7.11 v1.11.0 夜间模式与每页主题（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 夜间底色 | 通过（截图） | 平均亮度约 74/255，不再是纯黑底 |
| Windows 标题栏 | 通过（截图） | 深色标题栏实测 #1E2832 |
| 参考色板 | 通过 | 6 套昼夜色值写入主题 |
| 卡片/输入/侧栏/状态栏 | 通过（编译） | 使用主题表面色 |
| 全局昼夜模式 | 通过 | 跟随系统/浅色/深色 |
| 每页昼夜覆盖 | 通过（编译） | 今日/待办/问题箱/复盘/专注/设置 |
| 壁纸底色 | 通过 | 无壁纸时仍绘制主题底色 |
| Flutter 回归 | 通过 | 40 项测试 |
| Windows 安装 | 通过 | `1.11.0+13` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.11.0` versionCode 13，v2 签名 |

## 7.10 v1.10.0 外观、壁纸与复盘趋势（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 拖拽把手 | 通过（编译） | 纵向分隔线、字号和间距调整 |
| 3 套颜色方案 | 通过（编译） | 雾蓝/樱粉/暖琥珀 |
| 自定义壁纸 | 通过（编译） | 全局/按页，复制到应用数据目录 |
| 复盘范围 | 通过（单元） | 近7天/近30天、自定义起始日期 |
| 柱状图 Tooltip | 通过（编译） | 显示日期、完成数、专注时长 |
| 用户画像/鼓励 | 通过（编译） | 本地规则统计 |
| 每周激励开关 | 通过（编译） | 本机偏好，启动时每周最多一次 |
| Flutter 回归 | 通过 | 40 项测试 |
| Go | 通过 | `go test ./...`、`go vet ./...` |
| Windows 安装 | 通过 | `1.10.0+12` 覆盖安装并启动 |
| Windows 冒烟 | 通过 | OCR + 截图裁剪 |
| Android 构建 | 通过 | `1.10.0` versionCode 12，v2 签名 |

## 7.9 v1.9.0 排序云同步、区域截屏与 Android ML Kit（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 手动排序云同步 | 通过（服务端往返+单元） | personalization.task_order，LWW |
| 个性化开关 | 通过（编译） | 设置页可关闭同步 |
| Snipaste 风格区域截屏 | 通过（编译） | 隐藏窗口、桌面捕获、框选、裁剪 |
| OCR 上传框 | 通过 | widget 测试点击选择/截屏 |
| 截图坐标映射 | 通过 | 单元测试 |
| Windows OCR 冒烟 | 通过 | `T5 OCR SMOKE 12345` |
| Windows 截图/裁剪冒烟 | 通过 | 原生 captureScreen + cropImage 输出非空 PNG |
| Android ML Kit | 通过（构建） | unbundled 中文模型 + sidecar 回退 |
| 日历拖拽改期 | 通过（编译） | 月/周任务卡片可拖到日期格 |
| Flutter 回归 | 通过 | 38 项测试 |
| Go | 通过 | `go test ./...`、`go vet ./...` |
| Windows 安装 | 通过 | `1.9.0+11` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.9.0` versionCode 11，v2 签名 |
| 资源 | 通过 | Windows Private ~155 MiB；APK ~74.2 MiB |

## 7.8 v1.8.0 跨筛选排序、OCR 图片流程与签名（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 跨筛选拖拽排序 | 通过（单元/编译） | 本地手动顺序，支持筛选视图 |
| OCR 拖拽 | 通过（编译） | AppShell DropTarget + 投放提示 |
| Windows 截屏识别 | 通过（编译） | GDI+ 全屏截图 + Windows OCR |
| Windows OCR 冒烟 | 通过 | `tools/windows-ocr-smoke.ps1` 输出 T5 OCR SMOKE 12345 |
| Ctrl+K 命令面板 | 通过（编译） | 页面跳转、新建待办、图片 OCR |
| Windows 签名 | 通过（自签名） | signtool verify /pa |
| Android 签名 | 通过（自签名） | CN=T5Plan Release，v2 |
| Flutter 回归 | 通过 | 35 项测试 |
| Go | 通过 | `go test ./...`、`go vet ./...` |
| Windows 安装 | 通过 | `1.8.0+10` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.8.0` versionCode 10 |
| 资源 | 通过 | Windows Private ~154 MiB；APK ~74.0 MiB |

## 7.7 v1.7.0 原生 OCR、桌面交互与 P1 收尾（2026-12-01）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| Windows 原生 OCR | 通过（编译+适配器测试） | C++/WinRT 调用 Windows.Media.Ocr；未做图片选择的端到端自动化 |
| Android OCR | 通过（接口） | 仅 sidecar，未引入 ML Kit |
| OCR HTTPS 校验 | 通过 | HTTP 地址拒绝 |
| 待办右键菜单 | 通过 | 编辑/完成/进行中/归档/删除 |
| 方向键导航 | 通过 | 任务页上下焦点移动 |
| 批量撤销 | 通过 | 归档/删除后顶部通知 |
| 积分同步 | 通过 | 服务端 settings 往返测试，LWW updated_at |
| 本周详情 | 通过 | 每日节奏、任务专注、未解决议程 |
| 问题承接 | 通过 | 未解决问题写入今日决策槽并保留 linkedIssueId |
| 专注任务关联 | 通过 | 按任务行点击打开任务详情 |
| 资源优化 | 通过 | 移除 audioplayers；Windows Private ~151 MiB；APK ~73.4 MiB |
| Flutter 回归 | 通过 | 32 项测试 |
| Go | 通过 | `go test ./...`、`go vet ./...` |
| Windows 安装 | 通过 | `1.7.0+9` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.7.0` versionCode 9，v2 签名 |

## 7.6 v1.6.0 交互、OCR 与激励层（2026-11-30）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 待办悬停操作 | 通过 | 删除、归档、更多菜单；顶部通知支持撤销 |
| OCR 接口 | 通过 | HTTP sidecar 适配器测试通过；设置页可配置接口 |
| OCR 未配置提示 | 通过 | 不静默失败，明确提示接口预留 |
| 全局状态栏 | 通过 | 页面/同步/进度/重点/到期/问题/专注/完成/积分/时间 |
| 流程拖动把手 | 通过 | 左侧纵向把手，无中文“拖”字样 |
| 其余页面紧凑优化 | 通过 | 待办、问题箱、复盘、专注、设置统一间距和字号 |
| 游戏积分/成就 | 通过 | 积分事件、成就定义、本地持久化测试通过 |
| 成就音效资源 | 通过 | 原创 WAV 已打包进 Windows Release |
| Flutter 回归 | 通过 | `flutter test --no-pub`：30 项通过 |
| Windows 安装 | 通过 | `1.6.0+8` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.6.0` versionCode 8，v2 签名通过 |

## 7.5 v1.5.0 紧凑专业 UI 试点（2026-11-30）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 设计令牌 | 通过 | 间距、圆角、侧栏/状态栏尺寸和动效时长集中管理 |
| 今日页重点突出 | 通过 | 重点卡片前置、浅蓝强调、移除重复统计 |
| 紧凑侧栏 | 通过 | Windows 侧栏 184px，选中态动画 |
| 流程拖动把手 | 通过 | 左侧纵向一列，代理阴影和裁剪控制 |
| 全局底部状态栏 | 通过 | 页面/同步/流程进度/专注/完成/时间 |
| Flutter 回归 | 通过 | `flutter test --no-pub`：28 项通过 |
| Windows 安装 | 通过 | `1.5.0+7` 覆盖安装并启动 |
| Android 构建 | 通过 | `1.5.0` versionCode 7，v2 签名通过 |

## 7.4 v1.4.0 流程跨设备同步（2026-11-30）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 服务端 workflow_steps 字段 | 通过 | 账户设置 JSON 保存步骤 ID、标题、动作 |
| 服务端回环测试 | 通过 | PUT 三步流程后 GET 返回相同的标题/动作 |
| 客户端启动拉取 | 通过 | 服务端改为“今日→待办→问题箱→复盘”后重启 Windows，客户端本地配置一致 |
| 客户端变更推送 | 已实现 | 添加/修改/删除/重排后 300ms 合并保存 |
| 旧客户端保护 | 通过 | 未传字段时服务端保留已有流程 |
| Flutter 回归 | 通过 | `flutter test --no-pub`：27 项通过 |
| Windows 安装 | 通过 | `1.4.0+6` 覆盖安装并启动，数据保留 |

## 7.3 v1.3.0 可自定义流程（2026-11-30）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 流程拖动排序 | 通过 | 今日流程条使用横向 ReorderableListView |
| 添加/修改/删除步骤 | 通过 | 编辑弹窗支持名称和目标页面 |
| 恢复默认 | 通过 | 一键恢复问题箱/今日重点/今日到期/复盘 |
| 配置持久化 | 通过 | SharedPreferences 重启后保留 |
| 流程配置测试 | 通过 | 覆盖添加、修改、重排、删除、持久化、恢复默认 |
| Flutter 回归 | 通过 | `flutter test --no-pub`：27 项通过 |
| Windows 安装 | 通过 | `1.3.0+5` 覆盖安装并启动 |

## 7.2 v1.2.0 流程闭环（2026-11-30）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 今日流程条 | 通过 | 显示问题箱、今日重点、今日到期、复盘状态，点击可导航/选择重点 |
| 结束今天 | 通过 | 今日页提供入口，20:00 后未复盘显示温和提醒 |
| 明日候选 | 通过 | 复盘完成后从今日未完成重点/到期任务选择最多 5 项加入明日 |
| 问题箱分流 | 通过 | 转为待办、转为今日决策、归档、保留未解 |
| 本周趋势 | 通过 | 完成任务、专注时间、复盘天数、关键决策数 |
| 游戏化接口 | 已建立 | `GamificationEvent` / `GamificationSink`，默认 no-op |
| Flutter 回归 | 通过 | `flutter test --no-pub`：26 项通过 |
| Windows 安装 | 通过 | `1.2.0+4` 覆盖安装，首屏 OCR 出现流程条和复盘入口 |

## 7.1 v1.1.1 启动首屏修复（2026-11-30）

| 项目 | 结果 | 说明 |
| --- | --- | --- |
| 首屏空白原因定位 | 通过 | `AppShell` 的 `IndexedStack` 缓存未初始化当前页，只渲染 `SizedBox.shrink()` |
| 修复后 Windows 启动 | 通过 | `1.1.1+3` 覆盖安装后启动，OCR 读取到“今日/快速记录/已同步”等内容 |
| 数据与配对保留 | 通过 | 覆盖安装后 SQLite 任务数据、设备令牌和 AI 配置均保留 |
| Flutter 回归测试 | 通过 | `flutter test --no-pub`：24 项通过 |

## 8. HK 生产部署与更新（2026-11-30）

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| Caddy 公网 API 路由 | 通过 | `GET /t5/api/v1/app-updates/latest?...` 返回 200；修复前为 404 |
| 生产 `/readyz` | 通过 | `{"database":"ok","migrations":"current","status":"ready"}` |
| 一次性 6 位码配对 | 通过 | 生产 HTTPS 配对返回 43 字符设备令牌；测试设备已撤销 |
| 设备鉴权 | 通过 | `GET /api/v1/devices` 返回设备列表 |
| 同步接口鉴权 | 通过 | `POST /api/v1/sync/push` 空操作返回 `{"results":[]}` |
| 设置接口 | 通过 | `GET /api/v1/settings` 返回时区与设置 JSON |
| Gitea 自动部署 | 通过 | `main` 推送 `3095192` 后 timer 自动构建、迁移、healthy，`state.json` 记录该提交 |
| Windows v1.1.0 构建与安装 | 通过 | 静默安装 exit 0、启动存活 8 秒、卸载 exit 0、目录清理；FileVersion `1.1.0+2` |
| Android v1.1.0 构建 | 通过（测试签名） | 72.9MB，versionCode 2，v2 签名 Valid，minSdk 26/targetSdk 36 |
| 公网 Windows 安装包 | 通过 | 下载 13,451,438 字节，SHA-256 与公告一致 |
| 更新公告 | 通过 | 1.0.0 查询返回 `update_available=true`，1.1.0 查询返回 false；Windows/Android 均有 HTTPS URL 与 SHA-256 |
| 公开下载页 | 通过 | `https://hmsmiyu.com/t5/dl/` 返回 200 并列出 v1.1.0 安装包 |
| t5plan.com 下载页 | 通过 | Cloudflare Pages 项目 `t5plan` 已部署 1.1.0 页面；安装包直链指向 HK；旧 `/apk` 返回 302 到完整 APK |

## 9. 未通过的工程目标

- MSIX 在本机无法真实安装（阻塞，非应用逻辑失败）；EXE 安装包已实际安装/启动/卸载。
- EXE 安装包的图形化跨版本升级未单独执行；v1.1.0 同包安装/启动/卸载已验证。
- Windows 真实模型调用无法验证（阻塞，无凭证）。
- Android 真机与模拟器验证无法执行（阻塞，无设备）。
- 自动部署回滚路径尚未人为制造健康失败实测。
- 60Hz 滚动预算、实际输入就绪探针、Windows 10 和 DPI 三档验证未执行。
- 详见 [STATUS.md](STATUS.md)。
