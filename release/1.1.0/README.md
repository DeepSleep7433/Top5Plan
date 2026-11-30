# T5 1.1.0 交付产物

构建时间：2026-11-30（UTC）
SHA-256 校验见同目录 `SHA256SUMS.txt`。

## 本次变化

- 客户端默认服务器地址改为生产 HK 服务器 `https://hmsmiyu.com/t5`，仍可在设置中覆盖。
- 修复 HK Caddy 的 `/t5/api/*` 路由，客户端 API 不再返回 404。
- 新增 HK 服务器每 2 分钟从私有 Gitea `main` 自动同步、构建、健康检查和失败回滚。
- 新增公开下载目录 `/t5/dl/` 与一键发布脚本，可上传 Windows/Android 安装包并发布应用内更新公告。
- 保持 6 位一次性绑定码、Android APK 下载后强制 SHA-256 校验、Windows 托盘、离线优先同步等功能。

## Windows EXE 安装包

文件：`windows/t5-setup-1.1.0-x64.exe`

- Inno Setup per-user 安装包，默认安装到 `%LOCALAPPDATA%\Programs\T5`。
- 不依赖 MSIX/AppX 信任链，不需要管理员权限。
- 本机已完成静默安装、启动 8 秒存活、静默卸载；FileVersion `1.1.0+2`。
- 包含 app-local VC++ 运行库和便携 ZIP。
- **未使用正式代码签名证书**，SmartScreen 可能提示未知发布者。

## Android APK

文件：`android/t5-plan-android-release-test.apk`

- Package `com.t5plan.app`，versionName `1.1.0`，versionCode `2`。
- minSdk 26（Android 8.0），targetSdk 36，compileSdk 37。
- ABI：arm64-v8a、armeabi-v7a、x86_64。
- APK Signature Scheme v2 校验通过；测试证书 `CN=T5 Test Build`。
- 应用内更新必须使用同一签名证书和新 versionCode 才能覆盖安装。
- **未在真机/模拟器验证安装、启动、升级、通知和后台调度。**

## 服务端与部署

- `server/t5d-linux-amd64`：Linux 静态二进制，版本 `1.1.0`。
- `server/t5d-windows-amd64.exe`：Windows 本地验证用服务端。
- `deploy/t5-deploy-1.1.0.tar.gz`：Compose、自动部署、Caddy 参考、备份脚本、文档。
- HK 生产服务：`https://hmsmiyu.com/t5`，健康检查 `https://hmsmiyu.com/t5/readyz`。
- 生产服务已由 Gitea `main` 自动部署，部署前自动备份 MySQL。

## 应用内更新

生产公告已发布：

- 服务端检查：`/t5/api/v1/app-updates/latest?platform=windows|android&current_version=1.0.0`
- 1.0.0 客户端返回 `update_available=true`；1.1.0 返回 `false`。
- 下载地址：`https://hmsmiyu.com/t5/dl/1.1.0/`。
- Android：HTTPS 下载 → SHA-256 强校验 → FileProvider → 系统安装器。
- Windows：打开外部下载地址，不静默安装。

## 已知缺口

- Windows EXE 和 Android APK 均为测试签名/未签名构建，正式分发前应替换为生产签名。
- Android 真机安装、升级、后台调度未执行。
- 真实 AI 模型调用未执行（无生产 API Key）。
- MSIX 测试证书在当前机器仍受信任链限制，1.1.0 未把 MSIX 作为推荐分发物。
- 自动部署回滚路径尚未人为制造健康失败实测。
- 60Hz 滚动、屏幕阅读器、DPI 三档、Windows 10 实机未执行。

详见 `docs/HK_DEPLOYMENT.md`、`docs/STATUS.md`、`docs/TEST_REPORT.md`。
