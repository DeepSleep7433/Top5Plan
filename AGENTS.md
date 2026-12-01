# AGENTS.md

本文件是本仓库的 Agent 工作约定。所有自动化 Agent、协作者和后续维护者开始修改前
必须先阅读本文件，并遵守其中的硬性约束。

## 1. 项目定位

T5 决策与待办是单用户、多设备、离线优先的决策与待办系统：

- Windows：Flutter Windows 原生窗口，C++ runner，自绘 UI。
- Android：Flutter APK，支持应用内下载、SHA-256 校验和系统安装器。
- 服务端：Go 单体 REST 服务 + MySQL 8.4 LTS。
- 本地数据：SQLite + Drift，业务变更和待同步操作同事务保存。
- 生产部署：HK 服务器 Docker Compose + 自建 Caddy + 私有 Gitea。
- 官网/下载页：`t5plan.com`，Cloudflare Pages 静态站。

## 2. 不可违反的硬性要求

1. Windows 必须是真正的 Flutter Windows 原生应用，不允许 Electron、Tauri、
   WebView、PWA 或浏览器壳替代。
2. 数据库使用 MySQL 8.4 LTS；不要引入 SQLite 服务端、PostgreSQL 或 Redis 作为
   业务数据库替代。
3. Android 最低 Android 8.0（minSdk 26），必须支持 ARM64。
4. 生产流量必须走 HTTPS；客户端生产地址为 `https://hmsmiyu.com/t5`。
5. 本地写入不能因网络失败而丢失。同步必须保持操作 ID、base version、服务端
   `change_seq`、幂等结果、墓碑和冲突保留语义。
6. 不得把 mock、静态页面、单测通过或“编译成功”描述成真实生产验收完成。
7. 不得声称未执行的真实设备、真实模型、真实安装或真实回滚测试已经通过。
8. 不得提交任何生产密钥、数据库密码、主密钥、Cloudflare Token、SSO Secret、
   设备令牌或本机凭据。
9. 数据库迁移只允许向前追加，不能修改已经部署过的迁移文件。
10. 发布到客户的安装包必须保留 SHA-256；Android 应用内更新必须先校验 SHA-256，
    不允许绕过校验或静默安装。

## 3. 目录职责

```text
client/                 Flutter Windows + Android 客户端
server/                 Go 服务、迁移、OpenAPI
deploy/                 Compose、Caddy 参考、备份/恢复、自动部署脚本
landing/                t5plan.com 官网与下载页 React/Vite 源码
release/                发布元数据和校验文件；二进制默认不入 Git
docs/                   架构、同步协议、部署、测试、状态、Git 流程
packaging/              Windows 安装包、HK 发布脚本
tools/                  Git 双仓库同步等维护工具
signing/                测试签名材料；不是生产证书
artifacts/              测试与性能原始结果
```

常用文档：

- `docs/STATUS.md`：当前完成状态和已知缺口。
- `docs/TEST_REPORT.md`：测试证据。
- `docs/HK_DEPLOYMENT.md`：HK 部署、Caddy、自动部署和更新发布。
- `docs/GIT.md`：Git 双仓库同步。
- `docs/SYNC_PROTOCOL.md`：同步协议。
- `docs/BUILD.md`：构建工具链。

## 4. Git 双仓库硬性规则

本仓库必须同时同步到：

```text
origin  → Gitea:  gitea-hk:Miyu/Top5Plan.git
github  → GitHub: https://github.com/DeepSleep7433/Top5Plan.git
```

`origin` 已配置两个 push URL，正常执行：

```bash
git push origin main
```

会同时推送到 Gitea 和 GitHub。提交后必须运行：

```powershell
powershell -ExecutionPolicy Bypass -File tools\sync-git.ps1 -Tags
```

该脚本会：

1. 推送 `main` 到两个远端；
2. 可选推送全部标签；
3. 分别拉取 `origin/main` 和 `github/main`；
4. 校验本地、Gitea、GitHub 的提交哈希一致。

禁止只推送 Gitea 或只推送 GitHub。若一边失败，必须修复后重新同步并在最终报告中说明。

## 5. 构建与测试

### Go 服务端

```bash
cd server
go test ./...
go vet ./...
```

### Flutter 客户端

本机 Flutter SDK 在 `E:\Tools\flutter\bin`，Inno Setup 在
`E:\Tools\InnoSetup\ISCC.exe`，Android SDK 在 `E:\Tools\android-sdk`。

```powershell
cd client
flutter test --no-pub
flutter build windows --release --no-pub
flutter build apk --release --no-pub
```

如果本机 `pwsh` 别名返回 `Access is denied`，使用 PowerShell/cmd 并从 PATH 中移除
`WindowsApps` 后再调用 `flutter.bat`，不要删除 Flutter 缓存或修改应用代码来规避。

### 安全检查

```bash
python tools/security-audit.py
```

该检查失败时不得提交或推送。PFX/JKS/keystore、`key.properties`、生产 `.env`、
设备令牌、配对码、Cloudflare/GitHub/OpenAI Token 都不能进入 Git。

部署到 HK 后运行：

```bash
sudo bash /opt/t5/app/deploy/scripts/server-security-check.sh
```

### Windows 安装包

```powershell
powershell -ExecutionPolicy Bypass -File packaging\windows\stage-release.ps1
```

### 发布到 HK 并推送应用更新公告

```powershell
powershell -ExecutionPolicy Bypass -File packaging\publish-hk.ps1
```

发布前必须确认 `VERSION`、`client/pubspec.yaml`、`client/lib/core/app_info.dart`
三处版本一致，并且 Android 使用同一签名密钥和新 versionCode。

## 6. 版本号规则

客户端发布版本必须同时修改：

```text
VERSION
client/pubspec.yaml
client/lib/core/app_info.dart
```

### 禁止自行升级到 2.0

- 未经用户明确批准，不得创建、发布或推送 `2.0.0` 及任何 2.x 版本。
- 2.x 只能由用户明确发起；在此之前所有迭代继续使用 1.x 版本号。
- 小功能修复使用 `1.x.y`，新增功能可提升 `1.x` 的 minor，但不得跨越到 2.0。
- Agent 不得把“架构重构”“大版本”作为自行升级 2.0 的理由。

例如：

```text
VERSION=1.1.0
version: 1.1.0+2
appVersion='1.1.0'; appBuildNumber=2
```

版本号更新后检查：

- Windows FileVersion / ProductVersion；
- Android versionName / versionCode；
- 更新公告中的版本、URL 和 SHA-256；
- 1.0.0 客户端能收到更新，当前版本客户端不再提示更新。

## 6.1 资源预算硬性要求

- Windows 安装目录目标 ≤ 60 MiB；Windows Release 目录目标 ≤ 50 MiB。
- Windows 常态 Private Bytes 目标 ≤ 200 MiB。
- Android APK 目标 ≤ 80 MiB。
- 单个新功能安装包增量原则上 ≤ 5 MiB，内存增量 ≤ 10 MiB。
- 禁止为了 OCR/AI 把大模型或大词典直接打进 APK/EXE。
- 禁止引入新的常驻后台进程或高频轮询；动画限制在 120–220ms 的轻量效果。
- 新功能优先复用现有 SQLite/settings/sync 表；不为小功能新增重型服务。
- 详细预算见 `docs/RESOURCE_BUDGET.md`。

## 7. HK 部署要求

生产目录：

```text
/opt/t5/app                  Git 部署镜像
/opt/t5/logs                 自动部署日志
/opt/t5/backups              部署前 MySQL 备份
/opt/t5/state.json           最近部署状态
/opt/t5/updates.json         应用更新公告清单
/etc/t5/t5.env               运行配置，root 600，不入 Git
/etc/t5/deploy_key           Gitea 只读部署密钥
/var/www/t5/downloads        公开安装包目录
```

自动部署：

```text
t5-autodeploy.timer 每 2 分钟
→ git fetch origin main
→ MySQL 备份
→ docker compose build
→ 重建 t5d
→ 健康检查
→ 失败回滚镜像与提交
```

必须使用 `/bin/bash` 调用脚本，不依赖 Windows 检出后的可执行位。

### Caddy 路由硬性约束

正确写法：

```caddyfile
handle /t5/api/* {
    uri strip_prefix /t5
    reverse_proxy 127.0.0.1:8080
}
```

禁止改回：

```caddyfile
handle_path /t5/api/*
```

因为后者会把 `/t5/api` 整体删掉，导致 Go 服务收到 `/v1/...` 而不是 `/api/v1/...`。

修改 Caddy 后必须：

```bash
caddy validate --config /etc/caddy/Caddyfile
systemctl reload caddy
curl -fsS https://hmsmiyu.com/t5/readyz
```

## 8. 官网和下载页约束

`t5plan.com` 当前由 Cloudflare Pages 项目 `t5plan` 托管，不是 HK Caddy 站点。

下载页规则：

- 页面主域名使用 `https://t5plan.com/`。
- 下载按钮使用同域 `/downloads/...` 地址，不在页面 UI/JS 中暴露
  `hmsmiyu.com`。
- `landing/public/_redirects` 负责把 `/downloads/*` 302 到 HK 的
  `https://hmsmiyu.com/t5/dl/<version>/*`。
- `landing/` 是官网源码的唯一版本化副本；修改官网后要同步更新本目录。
- `landing/functions/login.js` 包含生产 SSO Secret/密码哈希，禁止提交；保留在本地
  部署环境或改用环境变量后再纳入。
- `node_modules/`、`dist/`、`.wrangler/`、Cloudflare Token 不进入仓库。
- 旧 `/apk` 入口必须继续跳转到完整 APK；不要再恢复 Cloudflare Pages 分片 APK 方案。

官网部署：

```powershell
cd landing
npm ci --include=dev
npm run build
$env:CLOUDFLARE_API_TOKEN = Get-Content E:\Maintainness\cf_pages_token.txt -Raw
$env:CLOUDFLARE_ACCOUNT_ID = '114f9602cd5db1fa2616f7fa95c769f9'
npx wrangler pages deploy dist --project-name t5plan --branch main
```

部署后验证：

```bash
curl -fsS https://t5plan.com/download/
curl -sS -I https://t5plan.com/downloads/t5-setup-1.1.0-x64.exe
curl -sS -I https://hmsmiyu.com/t5/dl/1.1.0/SHA256SUMS.txt
```

## 9. 应用更新推送

客户端在以下时机检查服务端公告：

- 应用启动；
- 从后台恢复前台；
- 每 6 小时；
- 用户点击“检查更新”。

发布公告使用 `t5d publish-release`，或通过 `packaging/publish-hk.ps1`。
公告必须包含：

- platform：`windows` / `android`
- 版本号
- HTTPS 下载 URL
- SHA-256
- 发布说明
- channel=`stable`

Android 下载后必须：

```text
HTTPS 下载 → .part 文件 → 流式 SHA-256 → 匹配后 FileProvider → 系统安装器
```

校验失败必须删除临时文件，不能继续安装。

## 10. 数据安全与不可回退项

- `/etc/t5/t5.env` 只保存在服务器 root 600，不得读取后输出到日志或提交。
- `T5_MASTER_KEY` 丢失后已加密的 AI Key 无法恢复；不要轮换它来“清理配置”。
- 部署前备份位于 `/opt/t5/backups`；恢复必须先在独立数据库验证。
- 不暴露 MySQL、MinIO、Redis 或内部管理端口到公网。
- 不使用 `git reset --hard` 覆盖生产服务器上的人工修改；服务器目录是只读部署镜像。
- 不在生产环境直接 `docker volume rm` 或删除 `t5_mysql_data`。

## 11. Definition of Done

任何功能或修复完成前必须逐项确认：

1. 代码已实现，硬性约束未被破坏。
2. 相关测试通过；未执行项明确写入 `docs/STATUS.md` / `docs/TEST_REPORT.md`。
3. 涉及客户端版本时，三处版本号一致。
4. 涉及发布时，Windows/Android 构建成功并生成 SHA-256。
5. `t5plan.com` 下载页和 HK `/t5/dl/` 链接可访问。
6. 应用更新公告 API 返回正确。
7. 部署相关改动更新 `docs/HK_DEPLOYMENT.md`。
8. Git 提交同时推送到 Gitea 和 GitHub，并运行 `tools/sync-git.ps1 -Tags` 校验。
9. HK `state.json` 为 `healthy`，`/t5/readyz` 正常。
10. 最终答复必须区分“已实测通过”和“未执行/受环境阻塞”。

## 12. 禁止事项

- 禁止把 `hmsmiyu.com` 作为 `t5plan.com` 下载页的可见下载域名。
- 禁止恢复 Linux/macOS 占位下载卡片，除非真的发布对应平台安装包。
- 禁止提交 Cloudflare Token、SSO Secret、真实设备令牌、生产数据库密码、PFX/JKS 签名材料。
- 禁止修改已发布迁移或绕过 SHA-256。
- 禁止只推一个 Git 仓库。
- 禁止把未验证的真机安装、真实 AI 调用、MSIX 安装或自动回滚描述为已通过。
- 禁止用静态页面、mock 响应或“编译成功”替代生产验收。
