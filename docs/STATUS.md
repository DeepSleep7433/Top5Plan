# 交付状态

更新时间：2026-12-08（UTC+8）

## v1.14.0 前端架构重构、性能与响应式优化（2026-12-08 代码已升版，安装包待发布）

- 主题系统改造为 `ThemeExtension<T5Palette>` 并缓存 `ThemeData`，移除全局可变色表，接入 `reduceMotion` 与平台自适应触控密度。
- 新增 `AccountSettingsSyncCoordinator`，将 4 路并发 `GET/PUT /api/v1/settings` 合并为单次拉取与串行合并写回。
- 新增跨零点定时刷新 `currentDayProvider`、状态栏整分钟叶子时钟、窗口隐藏/离页时暂停后台轮询；壁纸解码限制 `cacheWidth` 并清理孤儿文件；截图与 OCR 释放 `ui.Image` / 临时文件；365 天热力图重写为单 `CustomPaint`。
- 数据库流全面迁移至 Riverpod `autoDispose.family`，消除专注统计 N+1 查询并改用 `SQL COUNT(*)` 统计未解决问题数。
- 修复任务周/月历、看板列滚动、搜索防抖、决策/反思回填、问题箱槽位采纳、命令面板键盘导航与失效 context、设置页配对码重试风暴与 OCR 自动保存等交互问题；将 `today` / `tasks` / `review` / `settings` 拆分为子模块并完成 360px 窄屏与 1.5x 字体缩放适配。
- 移除 `cupertino_icons`，开启 Android R8 压缩与资源裁剪：ARM64 Release APK 构建体积从 74.51 MiB 降至 26.88 MiB；Windows Release 目录 36.59 MiB，WebView/Chromium/CEF 残留为 0。
- `t5plan.com` 官网（`landing/`）完成组件化拆分、首屏 SSR 静态预渲染、WCAG AA 对比度与无障碍精修、SVG favicon 与 `portal.html` 可见性降频，并已同步部署至 Cloudflare Pages（因 HK 尚未上传 1.14.0 安装包，线上下载直链保持指向 HK 当前可访问的 `v1.13.1` 产物，避免 404）。
- 已实测通过：`flutter test --no-pub` 51 项全部通过、`flutter analyze --no-pub` 修改文件 0 error/0 warning、Windows Release 与 Android ARM64 Release APK 构建、`landing` 构建预渲染与 `python tools/security-audit.py`。
- 未执行/待后续发布：Windows `1.14.0+17` Inno Setup 打包与覆盖安装/5 分钟 Private Bytes 实测、Android 真机安装与 R8 裁剪后 ML Kit/WorkManager 实测、HK `publish-hk.ps1` 上传与更新公告推送。

## v1.13.1 表单与图标比例统一（2026-12-01 实测）

- 输入框正文统一 14px，提示 12.5px，帮助文字 10.5px。
- 输入框内边距和图标区域统一为紧凑规格。
- IconButton 默认 18px 图标、32×32 触控区域。
- 待办搜索框调整为 220×36，搜索图标 16px。
- OCR 上传框图标调整为 24px。
- Windows `1.13.1+16` 覆盖安装并启动；Flutter 40 项测试通过。

## v1.13.0 复盘完成趋势柱状图（2026-12-01 实测）

- 趋势卡内柱状图表示每日完成数量，宽度限制 520px，并增加趋势线开关。
- 复盘详情改为 GitHub 风格 365 天完成热力图，悬停显示日期与数量。
- 叠加趋势折线和上升/平稳/下降标签。
- 柱子悬停显示日期、完成数量、专注时长。
- Windows `1.13.0+15` 覆盖安装并启动；Flutter 40 项测试通过。

## v1.12.0 外观同步与搜索框收紧（2026-12-01 实测）

- 待办搜索框收紧到 210×34，和工具栏其他控件统一。
- 昼夜模式、颜色方案、每页昼夜覆盖绑定账号同步。
- 同步按平台隔离：Windows→Windows，Android→Android。
- 服务端新增 appearances 字段和校验。
- Windows 标题栏继续跟随主题。
- Windows `1.12.0+14` 覆盖安装并启动；Flutter 40 项测试通过。

## v1.11.0 夜间模式与每页主题（2026-12-01 实测）

- 修复无壁纸时根背景透明导致的纯黑底。
- 深色背景、卡片、输入框、侧栏、状态栏统一为主题表面色。
- 深色强调色自动提亮，浅蓝 soft 底改为主题感知颜色。
- 设置页新增全局昼夜模式和每页昼夜模式覆盖。
- 采用参考色板的 6 套昼夜色值，Windows 深色截图平均亮度约 74/255。
- Windows 原生标题栏跟随主题，深色表面实测 #1E2832。
- Windows `1.11.0+13` 覆盖安装并启动；Flutter 40 项测试通过。

## v1.10.0 外观、壁纸与复盘趋势（2026-12-01 实测）

- 拖拽把手增加纵向分隔线，卡片字号增大，图文间距拉开。
- 新增雾蓝/樱粉/暖琥珀 3 套颜色方案。
- 设置页新增按页面自定义壁纸，支持全部页面、今日、待办、问题箱、复盘、专注、设置。
- 复盘页改名并重构：详情支持近7天/近30天和起始日期，柱状图 hover 显示完成/专注。
- 详情新增用户画像、趋势总结和鼓励文案；新增每周激励提醒开关。
- Windows `1.10.0+12` 覆盖安装并启动；Flutter 40 项测试通过。
- Windows 截图/裁剪和 OCR 冒烟通过；Android `1.10.0` versionCode 12 已构建。

## v1.9.0 排序云同步、区域截屏与 Android ML Kit（2026-12-01 实测）

- 待办手动排序绑定账号，写入 `personalization.task_order`，设置页可开关同步，LWW。
- Windows 截图改为 Snipaste 风格：隐藏窗口、捕获桌面、全屏框选、原生裁剪、OCR。
- 设置页新增 OCR 上传框；OCR 上传框和截图坐标映射有 widget/单元测试。
- Android 接入 unbundled ML Kit（中文）并保留 HTTPS sidecar 回退；APK 约 74.2 MiB。
- 日历月/周视图任务卡片可拖到日期格改期。
- Windows `1.9.0+11` 覆盖安装并启动，Private Bytes 约 155 MiB。
- Flutter 38 项测试、Go 测试和 vet 通过；Windows OCR/截图裁剪冒烟通过。

## v1.8.0 跨筛选排序、OCR 图片流程与签名（2026-12-01 实测）

- 普通待办列表新增跨筛选本地手动拖拽排序；排序保存在本机，不进入同步实体。
- OCR 支持拖拽图片到 T5 窗口、Windows 全屏截屏识别、图片选择识别。
- Windows OCR 冒烟脚本通过；Android 仍为 HTTPS sidecar only。
- 新增 Ctrl+K 命令面板。
- Android 使用独立自签名 release keystore；Windows 使用自签名代码签名证书。
- Windows `1.8.0+10` 覆盖安装并启动，Private Bytes 约 154 MiB；APK 约 74.0 MiB。
- Flutter 35 项测试、Go 测试和 vet 通过。

## v1.7.0 原生 OCR、桌面交互与 P1 收尾（2026-12-01 实测）

- Windows 原生 OCR 通过 `Windows.Media.Ocr` 接入，不打包模型；Android 仅保留 HTTPS sidecar。
- 待办支持右键菜单、方向键导航、批量归档/删除顶部撤销。
- 积分/成就写入 account_settings.gamification，服务端校验并 last-write-wins 同步。
- 复盘页新增本周详情、未解决议程承接为今日决策。
- 专注统计按任务可点击打开任务详情。
- 移除 audioplayers，改用原生音效通道；Windows Private Bytes 约 151 MiB，Release 约 37 MiB，APK 约 73.4 MiB。
- Windows `1.7.0+9` 覆盖安装并启动；Flutter 32 项测试、Go 测试和 vet 通过。

## v1.6.0 交互、OCR 与激励层（2026-11-30 实测）

- 待办行支持鼠标悬停显示删除、归档、更多菜单；删除/归档后顶部通知可撤销。
- 新增 OCR 稳定接口、HTTP sidecar 适配器和设置页 OCR 入口；识别文本可复制或存为问题。
- 底部状态栏增加重点/到期/问题/专注/完成/积分信息。
- 流程拖动把手去掉中文“拖”，改为更克制的左侧纵向把手。
- 待办、问题箱、复盘、专注、设置页完成一轮紧凑间距和字号统一。
- 新增本地积分、成就和原创任务完成号角音效；成就音效可关闭。
- Windows `1.6.0+8` 覆盖安装并启动；Flutter 30 项测试通过；Android `1.6.0` versionCode 8 已构建。

## v1.5.0 紧凑专业 UI 试点（2026-11-30 实测）

- 新增统一设计令牌：间距、圆角、侧栏宽度、状态栏高度和动效时长。
- 主色切换为 macOS 系统蓝，主题跟随系统。
- Windows 侧栏压缩到 184px，选中态使用 180ms 过渡。
- 今日页重点卡片前置并突出；移除重复统计卡片，宽屏改为两栏。
- 流程拖动把手移到左侧纵向一列，增加抬起阴影和裁剪控制。
- 所有页面新增 32px 底部状态栏：页面名、同步状态、流程进度、专注/完成数和当前时间。
- Windows `1.5.0+7` 覆盖安装并启动；Flutter 28 项测试通过；Android `1.5.0` versionCode 7 已构建。

## v1.4.0 流程跨设备同步（2026-11-30 实测）

- 服务端账户设置新增 `workflow_steps`，保存步骤 ID、名称和目标动作。
- 客户端启动、恢复前台和每 5 分钟拉取一次；流程变更 300ms 后合并写回服务端设置。
- 本地 SharedPreferences 继续作为离线缓存，断网时流程仍可编辑。
- 服务端保留旧客户端未传 `workflow_steps` 时的已有配置，避免设置保存误清空。
- Go 集成测试新增 workflow_steps 写入/读取回环；Flutter 27 项回归通过。
- Windows `1.4.0+6` 覆盖安装并启动，SQLite、设备令牌和 AI 配置保留。
- 已验证服务端修改流程为“今日 → 待办 → 问题箱 → 复盘”后，重启 Windows 客户端会拉取为同一顺序；服务端 PUT/GET 回环测试通过。

## v1.3.0 可自定义流程（2026-11-30 实测）

- 今日流程条支持横向拖动排序。
- 新增“编辑流程”：添加、修改名称、修改目标页面、删除、恢复默认。
- 默认四步仍为问题箱、今日重点、今日到期、复盘；可选目标包括今日、问题箱、重点、待办、复盘、专注。
- 流程配置保存在本机 SharedPreferences，应用重启后保留；跨设备同步留到下一轮。
- Windows `1.3.0+5` 覆盖安装并启动，原有 SQLite、设备令牌和 AI 配置保留。
- Flutter 回归测试 27 项通过；Android `1.3.0` versionCode 5 已构建。

## v1.2.0 流程闭环（2026-11-30 实测）

- 今日页新增流程条：问题箱待处理数、今日重点 x/5、今日到期数、复盘状态；点击可进入问题箱、重点选择、待办或复盘。
- 今日页新增“结束今天”；20:00 后未复盘会显示温和提醒。
- 复盘完成后可从今日未完成重点/到期任务中选择最多 5 项生成明日候选。
- 问题箱每条问题支持一键转为待办、转为今日决策、归档、保留为未解问题。
- 复盘页新增本周趋势：完成任务、专注时间、复盘天数、关键决策数。
- 新增 `GamificationEvent` / `GamificationSink` 独立接口，默认不启用积分，避免侵入任务与同步语义。
- Windows `1.2.0+4` 覆盖安装并启动验证；原有 SQLite、设备令牌和 AI 配置保留。
- Flutter 回归测试 26 项通过；Android `1.2.0` versionCode 4 已构建。

## v1.1.1 启动空白修复（2026-11-30 实测）

- 原因：`AppShell` 的 `IndexedStack` 页面缓存初始全部是 `SizedBox.shrink()`，首次进入没有 hydrate 当前页，导致主内容区空白，切换导航后才出现。
- 修复：新增 `_pageAt()`，首次 build 时自动创建当前选中页，其他页面仍保持懒加载。
- Windows `1.1.1+3` 已覆盖安装到本机，保留原 SQLite 数据和已配对令牌；启动后 OCR 可读到“今日”“快速记录”“已同步”等首屏内容，无需刷新。
- Android `1.1.1` 同步构建；服务端版本仍为 `1.1.0`，客户端更新公告在发布完成后更新。
- `flutter test --no-pub`：24 项通过。

## HK 生产部署（2026-11-30 实测）

- 服务端已在 HK 服务器以 Docker Compose 运行，提交 `3095192c79fa7a312e6e23691a70382f9eded8a6`，版本 `1.1.0`，`/readyz` 返回 `database=ok/migrations=current/status=ready`。
- 公网客户端地址为 `https://hmsmiyu.com/t5`；修复了原 Caddy `handle_path /t5/api/*` 错误剥离成 `/v1/...` 导致客户端 404 的问题。
- `t5plan.com` 官网确认为 Cloudflare Pages 项目 `t5plan`，不是 HK 源站；下载页已更新到 1.1.0，安装包直链指向 HK 服务器 `/t5/dl/1.1.0/`，旧 `/apk` 已 302 到完整 APK。
- 生产 API 已用一次性 6 位码实测：配对成功、设备列表鉴权成功、`/sync/push` 空操作返回 `{"results":[]}`、设置读取成功；测试设备随后已撤销。
- 自动部署已部署为 `t5-autodeploy.timer`，每 2 分钟从私有 Gitea `main` 拉取、备份数据库、构建、健康检查、失败回滚；已在真实推送 `3095192` 上自动触发并成功。
- Windows v1.1.0 安装包已构建并在隔离目录静默安装、启动、卸载验证；文件版本 `1.1.0+2`。
- Android v1.1.0 APK 已构建，`versionCode=2`、`versionName=1.1.0`、minSdk 26、targetSdk 36，v2 签名校验通过；真机安装仍未执行。
- Windows/Android 更新公告已发布到生产 API，1.0.0 客户端检查返回 `update_available=true`，1.1.0 返回 false；下载地址与 SHA-256 可从公网访问并已复核。
- 自动部署、Caddy 路由、发布流程和故障处理见 [HK_DEPLOYMENT.md](HK_DEPLOYMENT.md)。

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
- Windows EXE 安装包：已生成并实际完成安装、安装后启动、卸载和数据保留验证；v1.1.0 同包安装/启动/卸载也已复验。
- 生产部署：HK 服务器上的 Docker Compose、HTTPS、自动部署和公网下载链路已验证；本机仍没有 Docker，不能在本机复现 Compose。
- Windows MSIX：包和测试签名已生成且签名验证 Valid；但 `Add-AppxPackage` 仍返回 0x800B0109（需要管理员/机器信任存储或 Developer Mode），没有“真实安装成功”结论。
- 同步/备份：生产 API 的配对、鉴权、空同步推送和设置读取已验证；未在所有 Android/Windows 真机上做断网 UI E2E。
- Windows EXE 安装包的跨版本升级：v1.0.0 → v1.1.0 的图形化升级未单独执行；已完成 v1.1.0 同包安装/启动/卸载及数据目录保留验证。
- Windows MSIX 升级保留数据：未执行（依赖 MSIX 安装成功）。
- Android 后台调度：代码与 manifest 已交付，APK 已构建；系统调度行为未真机验证。
- 自动部署回滚：脚本已实现镜像/提交回退并在健康失败时写状态；尚未人为制造一次生产健康失败来实测回滚路径。

## 阻塞

- 真实模型调用：无 DeepSeek/OpenAI 等真实 API Key。
- Android 真机/模拟器：没有连接设备，无法验证通知权限、厂商省电、重启、滚动和耗电。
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
