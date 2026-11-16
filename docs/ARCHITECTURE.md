# 架构说明

## 1. 总体结构

```text
Windows: Flutter native runner (C++) ─┐
                                      ├─ SQLite/Drift ←→ SyncEngine ←→ HTTPS /api/v1
Android: Flutter Android              ─┘         │
                                                  └─ OS secure storage（设备令牌）

Go t5d ── MySQL（实体镜像 + 变更日志 + 操作幂等 + 计时 + AI 作业）
   │
   └── 用户配置的 OpenAI Chat Completions 兼容模型接口
```

### Windows 独立应用

`client/windows/runner` 是 Flutter 官方工具生成的 C++ 原生入口，窗口由 Win32 创建，Flutter 使用自己的渲染引擎绘制。应用没有 WebView2/Chromium 依赖，也没有本地网站作为主界面。C++ runner 只额外处理托盘驻留所需的 `WM_CLOSE → ShowWindow(SW_HIDE)`；渲染器使用 Skia（本机测试中相比 Impeller 明显降低空闲私有内存）。

### Android

Android 的界面是基于触摸重新排布的 4 个主入口（今日、待办、问题箱、复盘），不是桌面三栏的缩小版。本地提醒使用系统通知调度；后台同步使用 WorkManager 周期任务，不依赖常驻前台服务。系统权限被拒绝时，本地功能仍可用。

## 2. 客户端分层

| 层 | 目录 | 责任 |
| --- | --- | --- |
| 数据 | `lib/core/db` | Drift schema、事务、查询、业务仓储 |
| 同步 | `lib/core/sync` | 本地 outbox、推送、游标拉取、冲突副本、世代重建、JSON codec |
| API | `lib/core/api` | 唯一网络入口，错误码与超时 |
| 服务 | `lib/core/focus`, `notifications`, `export` | 计时、提醒、导出导入 |
| 状态 | `lib/core/providers.dart` | Riverpod 精确订阅 |
| UI | `lib/ui` | 页面 / 组件 / 主题 |

数据库通过 `NativeDatabase.createInBackground` 在专用 isolate 中打开，WAL 模式，列表查询只读取当前筛选范围并按需构建。没有在 UI 线程遍历全库。

## 3. 本地数据实体

- `tasks`：清单、标签、标题、备注、状态、优先级、业务日期、可选具体时刻、提醒 UTC 时间、单层父子关系、重复规则、系列 ID、计划日期、墓碑、时间戳。
- `task_lists`, `tags`, `task_tags`。
- `daily_foci`：业务日期 + 任务引用 + 排序，最多 5 个由仓储事务校验。
- `decisions`：业务日期 + 槽位 1–3 + 决策 + 判断依据 + AI 参与标签 + 可选任务/问题关联 + 回看。
- `issues`：问题箱。
- `daily_reviews`：两个 AI 反思字段。
- `focus_records`：开始/结束 UTC、实际时长、去重后的有效秒数、重叠标记、任务/共享会话。
- `entity_meta`：每条业务实体的服务端版本、本地修订号、脏标记、冲突标记、墓碑。
- `sync_operations`：不可变 outbox 操作（operation_id、base_version、payload、state）。
- `conflict_copies`：双方内容、服务端版本、解决结果。
- `kv_entries`：同步世代与游标。

时间点全部按 UTC 存储；每日业务日期单独保存为 `YYYY-MM-DD`，不会因为时区变化自动迁移既有记录。

## 4. 同步不变量

1. 普通读写先完成本地 SQLite 事务，网络不是前置条件。
2. 每次本地修改产生新 `localRevision`；正在发送的操作不可修改。
3. 只有服务端版本检查通过才增大实体 `version`；客户端时间不参与覆盖顺序。
4. 每个被接受的变更与服务端单调 `change_seq`、幂等操作结果在同一数据库事务内提交。
5. 客户端业务行与同步游标在同一 SQLite 事务内推进。
6. 两端修改默认生成用户可处理的冲突副本，不静默覆盖。
7. 删除写入墓碑；第一版不自动清理墓碑与变更历史。
8. 世代不一致时保留本地数据和 outbox，重新 bootstrap 服务端镜像，不清空本地库。

详细协议见 [SYNC_PROTOCOL.md](SYNC_PROTOCOL.md)。

## 5. 聚焦计时

- 本机独立记录使用 `Stopwatch` 单调时钟，不按“每秒减一”累积。
- 共享会话由服务端单独保存 `focus_sessions`，包括控制设备、版本、运行/暂停、累计毫秒、计时起点、目标时长。
- 接管/暂停/继续/结束都检查 `expected_version` 和控制设备；旧设备不能覆盖新状态。
- 客户端仅在计时页面且存在活动会话时每 5 秒刷新；没有活动会话就停止轮询。
- 重叠独立记录保留完整原始时长，但以 `effective_seconds` 做区间去重统计。

## 6. AI

- 服务端调用 OpenAI Chat Completions 兼容接口，密钥 AES-256-GCM 加密，主密钥来自环境变量 `T5_MASTER_KEY`。
- 客户端只收到脱敏配置，不获得密钥。
- 手动作业保留来源、模型、生成时间、输入范围和 token 用量。
- 日报/周报由服务端持久化调度器按用户时区生成；原始记录与报告版本分表保存。
- 超时/服务重启等无法确认供应商是否处理的作业进入 `uncertain`，不自动重试。
- 模型输出只是待验证建议；采纳为任务/决策必须由用户显式操作。
