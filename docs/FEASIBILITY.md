# 可行性、性能策略、实施阶段与验收边界

## 1. 环境检查结论

工作区 `E:\Human Intelligence Core\Top5Plan` 开始时为空，没有既有应用源码、数据库或配置需要迁移。

已确认可用：

- Windows 11 25H2 x64、Visual Studio 2026 18.8.2、Windows SDK 10.0.26100。
- Flutter 3.50.0 stable、Dart 3.14.0（本机安装在 `E:\Tools\flutter`）。
- Go 1.27.3、JDK 21、Android SDK（后补装 platform 36/37、build-tools、NDK、CMake）。
- MySQL 8.4.6 portable，在独立端口 3307 和数据目录中运行，未触碰机器上已有 MySQL 8.0 服务。
- 网络可访问 Flutter/GitHub/部分 Maven；Maven Central 存在 TLS 失败，最终通过镜像与本地 init 脚本完成 Android 依赖解析。

初始不可用/缺口：

- 没有 Docker；Compose 文件与脚本只能静态交付，无法在本机执行 Compose E2E。
- 没有 Android 真机或模拟器连接。
- 没有真实模型 API Key。
- 没有生产代码签名证书。
- Windows Developer Mode 未开启且无管理员权限，Flutter 插件 symlink 创建失败；本机构建使用本地工具链 junction 回退，不改变应用架构。

## 2. 可行性

| 项 | 结论 |
| --- | --- |
| Flutter Windows 独立原生窗口 | 可行，已构建 Release EXE；无 WebView/Chromium |
| Flutter Android APK | 工具链可行，正在完成签名构建；真机行为另需设备验证 |
| SQLite/Drift 离线优先 | 可行，已用 10k/5k/50k 数据测试 |
| Go+MySQL 同步/版本/墓碑/幂等 | 可行，MySQL 8.4.6 实际测试通过 |
| 跨设备冲突保留与收敛 | 可行，两台真实模拟设备通过真实 HTTP 服务验证 |
| 共享计时版本/控制权 | 可行，后端集成测试通过 |
| AI 兼容接口与调度 | 适配层与模拟供应商 E2E 通过；真实模型受凭证阻塞 |
| Windows 托盘/全局快捷键 | 托盘驻留与关闭隐藏已验证；全局快捷键将在最终构建复核 |
| MSIX 真实安装 | 包与测试签名已生成；受本机管理员/信任根证书限制，安装验证被阻塞 |

## 3. 性能策略

- UI 线程不做数据库查询、全量统计、JSON 解析和导出；Drift 在后台 isolate。
- 列表/看板/日历按显示范围查询，分页/按需构建；不把全库加载到 Riverpod 状态。
- 每条记录/页面精确订阅；修改单条任务不重建整个应用。
- 搜索 300ms 防抖，SQLite 查询；按中文单字、双字、长词、中英混合验收。
- 统计使用 SQL 聚合；专注重叠在写入时计算 `effective_seconds`，统计直接 SUM。
- 无活动计时器不创建全局每秒任务；共享会话只在页面存在活动会话时 5 秒刷新。
- 同步单流程串行，失败指数退避 + 抖动；AI 请求服务端单 worker 限制并发。
- 托盘隐藏时同步检查从 30 秒切到 5 分钟。
- Profile 构建用于性能分析；Release 用于启动/安装/资源结论。

## 4. 实施阶段

1. 桌面/Android/Go 工程与 SQLite 任务录入列表；验证原生打包、中文、滚动和资源。
2. 今日重点、完整待办、问题箱、决策、本地专注、搜索、回收站、圆角视觉。
3. MySQL、配对、增量同步、冲突、重复任务、备份恢复。
4. 看板、日历、通知、托盘、专注统计、跨设备计时。
5. AI 配置、手动协助、日报周报、限额、作业恢复、安装包与部署文档。

## 5. 验收边界

- 本机没有 Windows 10 物理机，Windows 10 兼容性未实测；代码兼容目标为 Win10/11 x64。
- Android 8.0 及以上 ARM64 未真机验证；模拟器也未安装/运行。
- AI 真实供应商未验证；模拟兼容接口测试不能写成“真实模型通过”。
- MSIX 测试签名安装需要可信证书；未把测试签名安装写成正式发布。
- 没有生产 HTTPS 域名，未进行公网 TLS 验证；Caddy 配置与 HTTP 服务已交付。
- 所有未执行/阻塞项见 [STATUS.md](STATUS.md) 与 [TEST_REPORT.md](TEST_REPORT.md)。
