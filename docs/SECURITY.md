# 安全与隐私边界

## 已实现

- 无公开注册；6 位一次性按需绑定码（默认 30 秒有效）+ 可撤销独立设备令牌。
- 服务端只保存配对码与设备令牌的 SHA-256 哈希；新码生成会作废旧码，配对尝试按客户端频率限制（每分钟最多 6 次）。
- 客户端将设备令牌保存到操作系统安全存储（Windows Credential Manager / Android Keystore-backed storage）。
- AI API Key 只在服务端使用 AES-256-GCM 加密保存；主密钥来自环境变量 `T5_MASTER_KEY`，至少 32 字节。
- 客户端 AI 配置 API 不返回密钥；测试连接也不回显密钥。
- 请求日志不记录 Authorization、请求体、私人记录或 AI Key。
- 生产客户端默认要求 HTTPS（Android 网络安全配置只对模拟器 loopback 放行明文）。
- MySQL 不默认暴露公网端口；Compose 的 t5d 只绑定 127.0.0.1，HTTPS 由 Caddy 提供。
- JSON 恢复导入使用新 ID，预览后才执行，不覆盖现有数据。

## 未实现/明确不声称

- 没有端到端加密：服务器能够读取同步记录和 AI 请求内容。
- 没有本地 SQLite 全盘加密；第一版依赖操作系统文件权限。
- Android 应用内更新只接受 HTTPS 下载地址，并强制校验云端公告中的 SHA-256；缺失或校验失败即删除文件并拒绝安装。
- Android 使用 FileProvider 暴露缓存中的 APK，不把任意文件路径交给安装器；安装仍需用户授权“安装未知应用”并在系统安装器中确认。
- 没有对管理员/服务器主机被攻破的防护承诺。
- 没有 WebView，但 Flutter 引擎和第三方依赖仍应持续做供应链审计与锁定。
- 测试签名证书不是生产信任链。

## 生产检查表

1. 使用正式 HTTPS 证书和域名。
2. 更换 `.env.example` 中所有 `CHANGE_ME`。
3. 主密钥离线备份并限制文件权限；丢失后既有 AI 密钥不可解密。
4. 使用正式代码签名证书重签 MSIX，妥善保护 PFX。
5. MySQL 仅私网访问，最小权限账号，定期验证恢复。
6. 服务器日志接入私有日志系统，确认无敏感字段。
7. 定期轮换/撤销丢失设备令牌。

## 凭据与签名材料管理

- 生产运行必需的数据库/主密钥/第三方密码只允许保存在服务器 root 600 的配置或
  Docker Compose `.env` 中，不能写入代码、文档、Git、日志或 Web 目录。
- 禁止在服务器上保留 `*-credentials.txt`、旧 `.env` 备份、旧 Caddy/Gitea 配置备份
  和测试设备令牌。
- 测试签名 PFX/JKS 不进入公开 Git；本机构建所需材料保留在受控本地目录。
- 新机器/新环境必须重新生成本地 `client/android/key.properties`，并保证后续 APK
  使用同一签名密钥。
- 在仓库根目录执行：

```bash
python tools/security-audit.py
```

该脚本扫描 Git 跟踪文件中的私钥、Cloudflare/GitHub/OpenAI 令牌、带密码的 URL、
非占位符的密码/密钥赋值和 PFX/JKS 文件；失败时只输出文件与行号，不输出密钥值。

服务器侧巡检：

```bash
sudo bash /opt/t5/app/deploy/scripts/server-security-check.sh
```

检查范围包括 root 下遗留账号记录、旧备份、部署目录中的 PFX/JKS、运行凭据权限，
以及 `/opt`、`/etc`、`/srv`、`/root` 下 world-readable 的 `.env`/凭据文件。

## 服务器清理记录（2026-11-30）

- 已删除服务器 root 下的 1Panel/运维账号明文记录、旧备份、旧 Gitea/Caddy 配置备份、
  旧 SSH 私钥和测试设备/配对码产物。
- 已删除 Uptime Kuma 一次性 setup 脚本和 npm/pnpm 缓存；这些文件含明文登录参数或
  第三方测试凭据样例。
- Palworld、Palworld Dashboard 和 Palworld 控制面板的密码已从 world-readable
  Compose/systemd 配置移入 root-only `.env` / `EnvironmentFile`；RCON、Minecraft
  和 PalWorldSettings 配置文件已收紧为 600。
- 必需的运行凭据继续保留在 root-only 配置中；没有删除运行中的数据库/服务密码。
- T5 部署目录不包含 PFX/JKS、SQLite 备份、测试令牌或本机签名密码。
