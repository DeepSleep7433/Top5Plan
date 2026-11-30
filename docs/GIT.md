# 本地 Git 与云端仓库

本工作区已初始化为本地 Git 仓库，默认分支 `main`，并创建 `v1.0.0` 标签。

## 查看状态与提交

```bash
git status
git log --oneline --decorate -5
```

## 添加云端远端

提供仓库地址后执行：

```bash
git remote add origin git@github.com:<owner>/<repo>.git
git push -u origin main
git push origin v1.0.0
```

如果使用 HTTPS：

```bash
git remote add origin https://github.com/<owner>/<repo>.git
```

## 拉取云端更新

```bash
git pull --rebase origin main
```

出现冲突时保留双方修改，解决后：

```bash
git add <resolved-files>
git rebase --continue
```

## Release 产物与大文件

`build/`、Flutter/Gradle 中间产物和 `release/` 下的二进制安装包已被 `.gitignore`
忽略，避免把安装包提交进源码历史。`release/README.md`、`manifest.json`、`SHA256SUMS.txt`
仍可纳入版本控制；实际二进制通过 Release 附件、对象存储或独立分发渠道发布。

正式发布新版本时：

```bash
# 先修改版本、重新构建并测试
git add -A
git commit -m "release: v1.0.1"
git tag -a v1.0.1 -m "T5 v1.0.1"
git push origin main --tags
```

## 应用内“云端更新提示”

这与 Git 推送是两条独立通道：

1. 用 `t5d publish-release` 或 `POST /api/v1/app-updates` 发布应用版本公告；
2. 客户端启动、恢复前台、每 6 小时或用户点击“检查更新”时请求
   `/api/v1/app-updates/latest`；
3. 发现更高版本后显示应用内提示，并由用户打开下载 URL；
4. 不使用静默安装，也不会把 Git 仓库内容直接推送进客户端。

## HK 服务器自动同步

`main` 分支推送到私有 Gitea 后，HK 服务器上的 `t5-autodeploy.timer` 会在
约 2 分钟内发现新提交，执行数据库备份、Docker 构建、启动迁移、健康检查和失败回滚。
Git 推送只更新服务端；Windows/Android 安装包与更新公告需另用
`packaging/publish-hk.ps1` 发布。完整流程见 [HK_DEPLOYMENT.md](HK_DEPLOYMENT.md)。

## 双仓库同步（Gitea + GitHub）

T5 主工程同时维护两个远端：

- `origin`：私有 Gitea `gitea-hk:Miyu/Top5Plan.git`
- `github`：公开 GitHub `https://github.com/DeepSleep7433/Top5Plan.git`

`origin` 已配置两个 push URL，因此正常执行：

```bash
git push origin main
```

会同时推送到 Gitea 和 GitHub。建议每次推送后运行：

```powershell
powershell -ExecutionPolicy Bypass -File tools\sync-git.ps1 -Tags
```

脚本会推送当前 `main`、可选推送全部标签，并分别拉取 `origin/main` 与
`github/main` 校验三个提交哈希一致。以后所有提交、标签和发布相关代码都必须同时
同步两个仓库，不能只推 Gitea。

官网 `t5plan.com` 的 React/Vite 源码已纳入主工程的 `landing/` 目录；构建产物、
`node_modules`、Cloudflare Token 和包含生产 SSO 密钥的 `functions/login.js`
不进入仓库。
