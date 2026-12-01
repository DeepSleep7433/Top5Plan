# T5 决策与待办

个人使用、单人多设备、离线优先的决策与待办应用。

- **Windows 客户端**：Flutter Windows Release 原生窗口（C++ runner，自绘 UI，不使用 Electron/Tauri/WebView/PWA）。
- **Android 客户端**：Flutter Android APK，触屏布局，本地提醒与系统后台任务。
- **服务端**：Go 单体 REST 服务，MySQL 8.4 LTS，Docker Compose 部署。
- **本地数据**：SQLite + Drift，业务变化与待同步操作同事务保存。
- **核心循环**：快速记录 → 今日最多 5 项重点 → 固定时间集中处理 → 记录关键决策 → 回顾判断与 AI 使用方式。

> 当前工作区是从零建立的交付工程。完整状态、已通过与未执行项见 [docs/STATUS.md](docs/STATUS.md)。未把静态页面、模拟同步、模拟 AI 或“仅编译成功”当作完整交付。
>
> 自动化 Agent 和维护者必须先阅读 [AGENTS.md](AGENTS.md)（入口 [Agent.md](Agent.md)），尤其是双 Git 同步、密钥禁止提交和 HK 部署硬性约束。

## 目录

```
client/                 Flutter Windows + Android 客户端
server/                 Go 服务、迁移、OpenAPI
deploy/                 Docker Compose、Caddy、备份脚本、.env.example
landing/                t5plan.com 官网与下载页 React/Vite 源码
docs/                   可行性、架构、同步协议、部署、使用、测试、性能、状态
release/                打包产物（Windows EXE/MSIX/便携包、Android APK、服务端二进制）
signing/                MSIX 测试证书（非生产证书）
artifacts/              测试与性能原始结果
```

## 快速开始

### 1. 服务端

```bash
cd deploy
cp .env.example .env
# 生成主密钥并填写 .env
openssl rand -base64 32
# 使用已有 MySQL：设置 T5_DB_DSN
# 或使用自带 MySQL 8.4：
docker compose --profile bundled-db up -d --build
# 生产 HTTPS：
#   设置 T5_DOMAIN 后
docker compose --profile https up -d --build
```

检查：

```bash
curl http://127.0.0.1:8080/readyz
curl http://127.0.0.1:8080/api/v1/openapi.yaml
```

生成 6 位一次性配对码（默认 30 秒有效）：

```bash
docker compose exec t5d /app/t5d pair
```

### 2. Windows / Android 客户端

1. 打开设置，填写服务器地址（生产必须 HTTPS）。
2. 输入 6 位一次性配对码完成配对。已配对设备可在设置页“生成 30 秒绑定码”按需申请，码每 30 秒轮换。
3. 本地增删改立即落 SQLite；约 2 秒后合并推送，前台每 30 秒检查远端。
4. 关闭 Windows 主窗口默认驻留托盘；托盘菜单可打开、快速记录、暂停同步、彻底退出。

构建说明见 [docs/BUILD.md](docs/BUILD.md)。Windows 可安装 EXE：`release/1.11.0/windows/t5-setup-1.11.0-x64.exe`；Android/Windows 更新公告与下载页见 `https://t5plan.com/download/`。

## 功能范围

- 今日重点最多 5 项，支持选择、排序、完成、移出；昨天未完成重点只作为候选。
- 完整待办：清单、标签、状态、优先级、日期/时间/提醒、单层子任务、日/周/月重复、搜索、筛选、排序、批量完成、归档、回收站。
- 列表 / 看板 / 日历三视图共用同一批任务数据；日历改期直接更新原任务。
- 问题箱：随手记录、状态、初步判断、批量生成可复制提问、应用内 AI、结果显式采纳为任务或决策。
- 每日复盘：3 个决策位 + 1 个未解问题、AI 参与标签、后续回看、两个 AI 反思字段。
- 本地番茄钟（默认 25/5/15，4 次长休息）与跨设备共享计时接力。
- 服务端 AI：OpenAI Chat Completions 兼容接口、真实连接测试、加密密钥、手动作业、日报/周报调度、限额、旧版本保留。
- 同步：客户端操作 ID、base version、服务端单调 change_seq、事务内版本检查/写入/变更日志/幂等结果、墓碑、冲突保留、世代恢复。
- 数据：完整 JSON 导出、Markdown 导出、新 ID 恢复导入预览、MySQL 一致性备份与独立恢复脚本。
- 应用更新：服务端发布版本公告，客户端设置页可手动检查，并在启动/恢复前台/每 6 小时接收更新提示；Android 支持应用内下载 APK、强制 SHA-256 校验并调起系统安装器，Windows 打开外部下载页。

## 明确的非目标

第一版不交付 macOS/Linux 桌面客户端或 Web 客户端；不做多人协作、任务依赖、甘特图、积分/游戏化；不引入 Redis、消息队列、Kubernetes、CRDT 或独立搜索服务；不声称实现端到端加密或本地数据库全盘加密。

## Git 仓库

本地 Git 仓库已初始化并打 `v1.0.0` 标签；云端远端配置、拉取/推送和 Release 管理见 [docs/GIT.md](docs/GIT.md)。

生产部署已完成在 HK 服务器：客户端默认服务器为 `https://hmsmiyu.com/t5`，服务端每 2 分钟从私有 Gitea 的 `main` 分支自动同步、构建、健康检查并支持失败回滚。发布客户端更新时使用一条命令上传安装包并推送应用内更新公告。详见 [docs/HK_DEPLOYMENT.md](docs/HK_DEPLOYMENT.md)。

## 参考

- [Flutter Desktop](https://flutter.dev/development/desktop)
- [Drift platforms](https://drift.simonbinder.eu/platforms/)
- [Android background work](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work)
- [DeepSeek API](https://api-docs.deepseek.com/)
- 视觉参考站点 [winc.si](https://winc.si/zh-cn/)：规划阶段未能成功核验页面，本工程未声称精确复现。
