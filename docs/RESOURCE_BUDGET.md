# 资源预算与轻量化约束

更新时间：2026-12-08

## 目标

在继续做 OCR、桌面交互、积分同步和 P1/P2 功能时，优先保证：

- 启动快
- 滚动稳
- 内存低
- 安装包/APK 不无谓膨胀
- 不引入常驻重型后台服务
- 不为功能强行增加大模型或大依赖

## 当前基线（1.14.0 本地构建）

| 项目 | 当前值 | 目标 |
| --- | --- | --- |
| Windows 安装目录 | 约 47 MiB（1.13.1 实测；1.14.0 安装包待生成） | 不超过 60 MiB |
| Windows Release 目录 | 36.59 MiB（1.14.0 实测，无 WebView/Chromium/CEF） | 不超过 50 MiB |
| Windows 常态 Private Bytes | 约 155–220 MiB（1.13.1 实测；1.14.0 运行态待复测） | 不超过 200 MiB |
| Android APK | 26.88 MiB（1.14.0 ARM64 + R8 构建；1.13.1 多 ABI 为 74.51 MiB） | 不超过 80 MiB |
| 有 10k 任务的启动代理 | 历史 P95 356ms | 不超过 500ms |
| 启动/恢复/6 小时更新检查 | 已有 | 不增加高频轮询 |

## 新功能预算

- 单个新功能造成的安装包增量原则上不超过 5 MiB。
- 单个新功能造成的内存增量原则上不超过 10 MiB。
- 不引入新的常驻后台进程、系统服务或高频定时器。
- 动画只允许 120–220ms 的轻量透明度/位移/尺寸变化。
- 列表继续分页/懒加载，不一次性加载全部任务。
- 优先复用现有 SQLite、settings、sync 表，不为小功能新增大表。
- 不把 OCR 模型、AI 模型或大词典直接打进 Windows/Android 包。

## 各模块策略

### OCR

- 默认保留 sidecar 作为可选方案。
- Windows 优先用系统 `Windows.Media.Ocr`，不打包模型。
- Android 优先用 Play Services 的 unbundled ML Kit；模型按需下载，不打进 APK。
- OCR 作为可选模块，权限和调用都由用户显式触发。

### 待办桌面化

- 使用 Flutter 自带的 `Shortcuts` / `Actions` / `FocusTraversalPolicy` / `PopupMenuButton`。
- 不引入大型桌面 UI 框架。
- 右键菜单、键盘导航和 hover 操作复用同一套任务行数据与回调。

### 积分同步

- 复用 `account_settings` JSON 存储紧凑积分/成就状态。
- 不新增独立微服务，不新增 Redis。
- 当前为 last-write-wins；后续需要时再加 revision。

### P1

- 周报趋势使用现有任务、专注、复盘表查询。
- 未解决问题承接使用现有 issue 表。
- 专注记录已含 task_id，只补展示和关联入口，不新增记录表。

### P2

- Android 小组件不依赖常驻前台服务；使用系统支持的轻量更新机制。
- 全局搜索优先使用现有索引/LIKE；数据量明显增长后再评估 FTS。
- 备份状态复用现有备份脚本和 manifest，不新增常驻监控。

## 每轮验收

1. 运行 `flutter test --no-pub`。
2. 运行 `go test ./...`（如果涉及服务端）。
3. 生成 Windows/Android 包并比较体积。
4. 检查 Windows Private Bytes。
5. 检查启动与列表滚动是否出现明显卡顿。
6. 记录新增依赖和体积/内存变化。
