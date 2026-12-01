# HK 服务器部署与持续更新

更新时间：2026-11-30（UTC）

本文记录 T5 在现有 HK 服务器上的实际部署方式。服务器通用运维信息仍以
`E:\Maintainess\HK-103.145.60.107\运维文档.md` 为准；本文只记录 T5 专属配置，
不保存密码、数据库 DSN 或主密钥。

## 1. 生产入口

| 用途 | 地址 |
| --- | --- |
| 客户端服务器地址 | `https://hmsmiyu.com/t5` |
| 健康检查（公开） | `https://hmsmiyu.com/t5/readyz` |
| API（设备令牌，公开路由） | `https://hmsmiyu.com/t5/api/v1/*` |
| 客户端下载（公开只读） | `https://hmsmiyu.com/t5/dl/` |
| 下载落地页 | `https://hmsmiyu.com/t5/dl/` |
| 应用更新检查 | `GET /t5/api/v1/app-updates/latest?platform=android&current_version=1.1.0` |

T5 不经过 `t5-auth` 的路径只有：

- `/t5/api/*`：由 T5 自己的设备 Bearer Token 校验；
- `/t5/readyz`：健康检查；
- `/t5/dl/*`：安装包只读下载。

其余 `/t5/*` 仍受门户登录保护。

## 2. 服务器目录

```text
/opt/t5/app                 Git 部署镜像（跟踪 Gitea origin/main）
/opt/t5/app/deploy          Compose/迁移/自动部署脚本
/opt/t5/backups             每次版本变化前的 MySQL 一致性备份
/opt/t5/logs                自动部署日志
/opt/t5/state.json          最近一次部署状态
/opt/t5/updates.json        已上传版本的应用更新公告清单
/opt/t5/current_commit      当前健康提交
/etc/t5/t5.env              运行配置（root 600，不在 Git 中）
/etc/t5/deploy_key          Gitea 只读部署密钥（root 600）
/var/www/t5/downloads       公开安装包与校验文件
```

Compose 项目名仍为 `t5`，因此沿用原有 `t5_mysql_data` 卷。升级不会重建或清空数据库。

## 3. 首次部署结构

```text
Cloudflare HTTPS
  └─ hmsmiyu.com /t5/*
       ├─ /t5/api/*  → Caddy 去掉 /t5 → 127.0.0.1:8080 (Go t5d)
       ├─ /t5/readyz → Caddy 去掉 /t5 → 127.0.0.1:8080
       ├─ /t5/dl/*   → Caddy 去掉 /t5/dl → /var/www/t5/downloads
       └─ 其他        → t5-auth 门户登录

Docker Compose project t5
  ├─ t5-t5d-1   127.0.0.1:8080，只读根文件系统
  └─ t5-mysql-1 仅 Compose 内网，无宿主机端口
```

Caddy 的关键修复：不能使用 `handle_path /t5/api/*`，因为它会把 `/t5/api`
整个删掉，Go 服务收到的是 `/v1/...` 而不是 `/api/v1/...`。正确写法是先只去掉
`/t5`：

```caddyfile
handle /t5/api/* {
    uri strip_prefix /t5
    reverse_proxy 127.0.0.1:8080
}

handle /t5/dl/* {
    uri strip_prefix /t5/dl
    root * /var/www/t5/downloads
    file_server
    header Cache-Control "public, max-age=300"
}
```

修改后必须执行：

```bash
caddy validate --config /etc/caddy/Caddyfile
systemctl reload caddy
```

## 4. 自动同步服务器版本

`t5-autodeploy.timer` 每 2 分钟执行一次：

```text
Gitea origin/main
  → git fetch
  → 检测新提交
  → mysqldump 一致性备份（保留最近 7 份）
  → docker compose build t5d
  → docker compose up -d --no-build --no-deps t5d
  → 等待 /readyz 与容器 healthy
  → 成功：写入 state.json / current_commit
  → 失败：切回上一镜像与上一提交，写入 rolled_back
```

安装或刷新：

```bash
cd /opt/t5/app
bash deploy/scripts/install-autodeploy.sh
```

systemd 使用 `/bin/bash` 调用脚本，不依赖 Git 检出文件的可执行位；脚本在 Git
索引中也已标记为 `100755`。修改 unit 后必须 `systemctl daemon-reload`。

查看状态：

```bash
systemctl status t5-autodeploy.timer
systemctl list-timers t5-autodeploy.timer
cat /opt/t5/state.json
tail -n 100 /opt/t5/logs/deploy-*.log
cd /opt/t5/app/deploy
T5_ENV_FILE=/etc/t5/t5.env \
  docker compose --env-file /etc/t5/t5.env --profile bundled-db ps
```

手动立即检查：

```bash
systemctl start t5-autodeploy.service
```

注意：

- 只自动部署 `main` 分支；普通功能开发应先在本地测试后合入 `main`。
- 自动部署只更新服务端，不会修改用户已安装的 Windows/Android 客户端。
- 每次 Git 推送不会自动发布客户端更新公告；客户端公告必须由 `publish-hk.ps1`
  在安装包实际上传并校验后发布。
- 迁移只允许向前追加；若新版本启动失败，脚本会回滚镜像，但已执行的数据库迁移
  不会自动回退。此时应先用 `/opt/t5/backups` 中部署前备份恢复到独立库验证，
  再决定数据库恢复，不能直接覆盖生产库。

## 5. 发布客户端版本并推送更新提示

三个版本号必须一致：

- `VERSION`
- `client/pubspec.yaml` 的 `version: x.y.z+n`
- `client/lib/core/app_info.dart` 的 `appVersion` / `appBuildNumber`

构建：

```powershell
cd client
flutter build windows --release
cd ..
powershell -ExecutionPolicy Bypass -File packaging\windows\stage-release.ps1

cd client
flutter build apk --release
```

上传并发布更新公告：

```powershell
powershell -ExecutionPolicy Bypass -File packaging\publish-hk.ps1
```

脚本会：

1. 上传 Windows EXE 和 Android APK 到 `/var/www/t5/downloads/<version>/`；
2. 生成并上传 `SHA256SUMS.txt`；
3. 生成并更新公开下载首页 `/t5/dl/`；
4. 写入 `/opt/t5/updates.json`；
5. 调用 `t5d publish-release` 写入 Windows 和 Android 公告。

客户端在以下时机检查公告：

- 应用启动；
- 从后台恢复前台；
- 每 6 小时；
- 用户点击「检查更新」。

Android 下载后必须通过 SHA-256 校验才会交给系统安装器；校验失败会删除临时文件。
Windows 只打开外部下载地址，不静默安装。

发布后核验：

```bash
curl -fsS 'https://hmsmiyu.com/t5/api/v1/app-updates/latest?platform=android&current_version=1.0.0'
curl -fsS 'https://hmsmiyu.com/t5/api/v1/app-updates/latest?platform=windows&current_version=1.0.0'
curl -fsS https://hmsmiyu.com/t5/dl/1.13.0/SHA256SUMS.txt
```

## 6. 配对与设备

首次或新增设备：

```bash
cd /opt/t5/app/deploy
T5_ENV_FILE=/etc/t5/t5.env \
  docker compose --env-file /etc/t5/t5.env --profile bundled-db \
  exec -T t5d /app/t5d pair
```

已配对设备可在设置页「生成 30 秒绑定码」按需生成，不需要在服务器长期保存明文令牌。

设备管理：

```bash
docker compose --env-file /etc/t5/t5.env --profile bundled-db exec -T t5d /app/t5d devices
docker compose --env-file /etc/t5/t5.env --profile bundled-db exec -T t5d /app/t5d revoke -id <device-id>
```

## 7. 备份与恢复

自动部署在每次版本变化前备份：

```text
/opt/t5/backups/t5-pre-deploy-<UTC>.sql.gz
/opt/t5/backups/t5-pre-deploy-<UTC>.sql.gz.sha256
```

手工备份：

```bash
cd /opt/t5/app/deploy
ENV_FILE=/etc/t5/t5.env \
MYSQL_HOST=127.0.0.1 \
./scripts/backup.sh
```

恢复必须先恢复到独立数据库，完成行数、generation 和客户端 bootstrap 验证后才能
替换生产卷。T5 不提供就地覆盖恢复的自动化脚本。

## 8. t5plan.com 官网与下载页

`t5plan.com` 不是 HK 源站 Caddy 的站点，而是 Cloudflare Pages 项目 `t5plan` 的静态站。
HK 服务器负责运行 T5 API/数据库，并提供安装包直链：

```text
t5plan.com /download/        Cloudflare Pages 静态下载页
        │ 点击下载
        ▼
hmsmiyu.com/t5/dl/1.13.0/     HK 服务器 Caddy 公共只读下载目录
```

这样可以避开 Cloudflare Pages 单文件大小限制，Android APK 不再需要拆分为
`part1..part4`。旧的 `/apk` 入口已通过 `_redirects` 和静态页跳到 HK 直链。

更新官网源码与部署：

```powershell
cd E:\Maintainness\camouflage-site
npm run build
$env:CLOUDFLARE_API_TOKEN = Get-Content E:\Maintainness\cf_pages_token.txt -Raw
$env:CLOUDFLARE_ACCOUNT_ID = '114f9602cd5db1fa2616f7fa95c769f9'
npx wrangler pages deploy dist --project-name t5plan --branch main
```

部署后核验：

```bash
curl -fsS https://t5plan.com/download/ | grep -o 'assets/index-[^"]*'
curl -I https://t5plan.com/apk
curl -I https://hmsmiyu.com/t5/dl/1.13.0/t5-plan-android-release-test.apk
```

当前下载页已指向 `1.13.0`：Windows EXE、Windows 便携 ZIP、Android APK 均从 HK
服务器 HTTPS 直链下载，SHA-256 校验文件也在同一目录。

## 9. 故障排查

| 现象 | 检查 |
| --- | --- |
| 客户端 404 | `curl https://hmsmiyu.com/t5/api/v1/app-updates/latest?...`；确认 Caddy 只 strip `/t5` |
| 更新检查一直无更新 | 比对 `appVersion` 与公告版本；确认 channel 为 `stable` |
| Android 更新下载失败 | 公告 URL 必须 HTTPS；SHA-256 必须存在且匹配 |
| 部署后 unhealthy | `cat /opt/t5/state.json`；`tail -n 200 /opt/t5/logs/deploy-*.log` |
| 自动部署不触发 | `systemctl list-timers`、`systemctl status t5-autodeploy`，确认部署密钥可读 |
| MySQL 未启动 | `docker compose ... ps`；自动部署不会删除 `t5_mysql_data` |
| 下载 403/404 | 文件权限应为 `caddy:caddy 644`，路径在 `/var/www/t5/downloads` 下 |

## 10. 当前限制

- Windows EXE 与 Android APK 仍为测试签名/未签名构建，正式分发前应替换为生产签名。
- Android 应用内安装的系统安装器交互尚未在真实手机验证。
- 真实 AI 模型调用仍需要用户提供生产 API Key。
- 自动部署是单机 Docker Compose 方案，不提供多副本或零停机切换。
