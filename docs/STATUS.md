# 交付状态

更新时间：2026-11-16（UTC+8）

## 已完成并验证

- Flutter Windows Release 原生窗口构建、启动、SQLite 本地库、10,000 任务启动代理测量。
- Windows X 关闭隐藏到托盘、Ctrl+Alt+K 自定义全局快捷键复核（默认 Ctrl+Alt+T 在本机被占用，设置项会提示；应用未崩溃）。
- 使用 Skia 替代 Impeller 后最终 5 分钟稳定 Private Bytes 191.0 MiB，低于 200 MiB 目标；Working Set 174.9 MiB；峰值分别 200.7/183.5 MiB。
- Windows Release 有 10,000 条本地任务时 20 次启动代理 P95 356.2ms；托盘/热键恢复 P95 118.6ms。
- Flutter 最终 19 项测试全部通过；真实服务端两设备同步测试另外带环境变量执行通过。
- 真实 Go 服务 + MySQL 8.4.6 的配对、同步、冲突、计时、AI 模拟、备份恢复通过。
- 两台真实 HTTP 客户端设备冲突保留并收敛。
- 应用内更新入口、启动/恢复/6 小时间隔检查、服务端版本公告 API、CLI 发布与无更新/有更新判断已实现并测试；最终 Windows 客户端实际发出 `/api/v1/app-updates/latest` 请求并收到 200。
- Android 应用内更新：APK 流式下载、SHA-256 强制校验、FileProvider + 系统安装器 Kotlin 通道和未知来源设置跳转已实现；下载/校验单测通过，真机安装未执行。
- 本地 Git 仓库已初始化，包含源码、测试、文档、安装脚本和发布元数据；二进制产物由 `.gitignore` 排除。
- 手机端/桌面端 6 位一次性绑定码：服务端按需生成、30 秒有效、新码作废旧码、单次消费、配对限流和客户端轮换弹窗已实现并测试。
- 服务端 AI 键盘字段加密、OpenAI 兼容模拟供应商、手动作业、日报调度、报告版本重生成通过。
- Linux/Windows t5d 二进制、Dockerfile、Compose、Caddy、迁移、OpenAPI、备份脚本已交付。
- 签名 Windows MSIX（测试证书）与根证书 `.cer` 已生成。
- Android Release APK 构建：**通过**，测试签名，minSdk 26，包含 arm64-v8a/armeabi-v7a/x86_64。

## 部分完成

- 全局快捷键：功能路径已验证（20 次 P95 116ms）；默认组合在本机被其他程序占用，这是环境相关行为，已在设置中处理失败提示。
- Windows EXE 安装包：已生成并实际完成安装、安装后启动、卸载和数据保留验证。
- Windows MSIX：包和测试签名已生成且签名验证 Valid；但 `Add-AppxPackage` 仍返回 0x800B0109（需要管理员/机器信任存储或 Developer Mode），没有“真实安装成功”结论。
- 同步/备份：服务端与真实 HTTP 客户端已验证；未在所有 Android/Windows 真机上做断网 UI E2E。
- Windows EXE 安装包的跨版本升级：未执行；已完成同包安装/启动/卸载及数据目录保留验证。
- Windows MSIX 升级保留数据：未执行（依赖 MSIX 安装成功）。
- Android 后台调度：代码与 manifest 已交付，APK 已构建；系统调度行为未真机验证。

## 阻塞

- 真实模型调用：无 DeepSeek/OpenAI 等真实 API Key。
- Android 真机/模拟器：没有连接设备，无法验证通知权限、厂商省电、重启、滚动和耗电。
- Docker Compose 实际启动：本机没有 Docker；用原生 MySQL 8.4.6 完成等价后端验证。
- 生产 HTTPS：无域名/证书/公网服务器。
- MSIX 安装与升级：CurrentUser 证书信任已导入、签名验证 Valid，但机器级 MSIX 部署仍拒绝测试根证书；无管理员权限完成机器信任/Developer Mode。

## 明确未执行

- 60Hz 连续滚动帧预算。
- 真实中文输入法、NVDA/屏幕阅读器、100%/150%/200% DPI 自动化。
- Windows 10 实机。
- Android 真机安装/启动/升级保留数据。
- 真实模型 401/429/超时/空结果的网络级验收（仅模拟供应商与单元分类测试）。
- 长时间离线设备在真实移动网络下的多轮重试。

## 源码与产物

- 源码：`client/`、`server/`、`deploy/`
- 测试原始输出：`artifacts/test-results/`
- 性能原始数据：`artifacts/performance/`
- 安装包与二进制：`release/`（含 EXE 安装包、MSIX、APK、便携包和服务端二进制）
- 签名测试材料：`signing/`

## 不应被误读的声明

- 没有把 Release 编译成功、窗口出现、模拟 AI 或本地单测称为完整交付。
- 没有声称已经通过真实模型、Android 真机、Windows 10 或 MSIX 安装。
- 没有声称实现了端到端加密。
