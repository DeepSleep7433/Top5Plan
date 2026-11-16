# 性能报告

> 结果来自实际运行，不是目标值。所有测试配置、命令和原始输出保留在 `artifacts/performance-client-db.json`、`windows-startup.json`、`windows-idle.json`（生成后更新本文件）。

## 1. 测试环境

| 项 | 值 |
| --- | --- |
| 操作系统 | Windows 11 25H2 (10.0.26200) |
| CPU | 24 逻辑处理器（Get-CimInstance 记录） |
| 内存 | 见下方进程内存数据 |
| 磁盘 | SSD（系统盘） |
| Flutter | 3.50.0 stable / Dart 3.14.0 |
| 构建 | Release（Windows native runner，Skia） |
| 数据库 | SQLite WAL，Drift 后台 isolate |
| 数据集 | 10,000 tasks / 5,000 decisions / 50,000 focus records |

## 2. 数据库读写与搜索

命令：

```powershell
cd client
$env:T5_PERF='1'
flutter test test/performance_db_test.dart
```

实际结果（数据库层，21 次查询取 P95）：

| 指标 | 目标 | 实测 | 结论 |
| --- | --- | --- | --- |
| 数据生成 10k+5k+50k | 仅用于测试 | 1006 ms | — |
| 今日到期查询 P95 | 无单独目标 | 6 ms | 通过 |
| 任务分页 200 P95 | — | 0 ms | 通过 |
| 中文单字搜索 + 300ms 防抖 P95 | ≤400ms | 300 ms | 通过 |
| 中文双字搜索 + 防抖 P95 | ≤400ms | 300 ms | 通过 |
| 长中文短语搜索 + 防抖 P95 | ≤400ms | 300 ms | 通过 |
| 中英混合搜索 + 防抖 P95 | ≤400ms | 300 ms | 通过 |
| 专注 30 天聚合 | 数据库聚合 | 7 ms | 通过 |
| SQLite 文件大小 | — | 6,156,288 bytes | — |

说明：搜索数值为 0–1ms 量级，表格按 300ms 防抖后取整数；原始 JSON 中保留了毫秒值。

## 3. Windows 启动

命令与脚本：`artifacts/performance/windows-startup.json`。数据集为本地 10,000 条任务，Release EXE，20 次冷进程启动：

| 指标 | 目标 | 实测 | 结论 |
| --- | --- | --- | --- |
| 进程启动至主窗口出现且 Responding，P95 | ≤2000ms | **356.2ms** | 通过（代理指标） |
| P50 | — | 231.8ms | — |
| 最小/最大 | — | 187.2 / 400.2ms | — |

说明：这是进程启动到窗口可响应的代理指标，不是“首页可输入”探针；后者未执行。

## 4. 内存与空闲 CPU

Release，Skia，10,000 tasks，启动后 5 分钟采样：

| 指标 | 目标 | 实测 | 结论 |
| --- | --- | --- | --- |
| Windows Private Bytes（稳定末端） | ≤200 MiB | **191.0 MiB** | 通过 |
| Private Bytes 峰值 | 报告 | **200.7 MiB** | 边界，略高于 200 MiB |
| Working Set（末端） | 报告 | **174.9 MiB** | — |
| Working Set 峰值 | 报告 | **183.5 MiB** | — |
| 空闲 CPU 5 分钟平均（整机 24 逻辑核） | ≤0.5% | **0.0152%**（进程 CPU 1.094s / 300.5s） | 通过 |
| 托盘/热键 showWindow 恢复 P95 | ≤500ms | **118.6ms**（20 次，WM_CLOSE 隐藏→全局热键显示路径） | 通过（代理路径） |
| 启动后 10 秒 Private Bytes | — | 约 153 MiB | — |

说明：最终构建稳定末端 191.0 MiB，低于 200 MiB；采样峰值 200.7 MiB，边界项应继续观察。恢复测量使用全局热键，与托盘“打开”共用 `DesktopController.showWindow` 路径，不是实际鼠标点击托盘菜单。原始数据：`windows-idle-final.json`。

禁用 Impeller 是实际优化：同一构建在 Impeller OpenGLESDF 下启动后 Private Bytes 约 257 MiB，超过目标；切换到 Skia 后同一测量约 153 MiB。这是实际瓶颈与优化记录，不是验收标准变更。

## 5. 未完成/未执行

- 60Hz 连续滚动帧预算：未建立 Release UI 逐帧采集；未执行。
- 10k 任务下的实际滚动：未执行；仅有数据库查询测试。
- Windows 10 硬件：未执行。
- Android 真机操作/滚动/耗电：未执行（无真机）。
- 启动至“可操作”而非窗口出现：未执行精确输入就绪探针；当前报告为窗口出现代理指标。
