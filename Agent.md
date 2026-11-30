# Agent 工作入口

本仓库的权威 Agent 约定文件是 [AGENTS.md](AGENTS.md)。

任何自动化 Agent、协作者或后续维护者开始修改前，必须完整阅读 `AGENTS.md`，重点遵守：

- Windows 必须是 Flutter 原生应用，禁止 Electron/Tauri/WebView/PWA。
- 本地写入不能丢数据；同步必须保留操作 ID、版本、幂等、墓碑和冲突语义。
- Git 必须同时推送到 Gitea `origin` 和 GitHub `github`
  （`git push origin main` 已配置双推送，随后运行
  `powershell -ExecutionPolicy Bypass -File tools\sync-git.ps1 -Tags` 校验）。
- 禁止提交生产密钥、数据库密码、Cloudflare Token、SSO Secret、设备令牌。
- 客户端发布必须同步更新 `VERSION`、`client/pubspec.yaml`、
  `client/lib/core/app_info.dart`，并保留 Android SHA-256 校验。
- HK 部署必须保持 Caddy `/t5/api/*` 只 strip `/t5`，不能改回
  `handle_path /t5/api/*`。
- `t5plan.com` 下载页使用同域 `/downloads/*` 和 `_redirects` 跳转到 HK
  文件源；页面不展示 `hmsmiyu.com`。
- 最终答复必须区分“已实测通过”和“未执行/受环境阻塞”，禁止用 mock 或编译成功
  代替真实验收。
