# 部署与备份恢复

## 1. 前置条件

- Linux x86_64 服务器，Docker Engine + Compose v2。
- 一个域名（生产 HTTPS）与可用 80/443 端口。
- 已有 MySQL 8.4 LTS 时可直接连接；否则使用 Compose 的 `bundled-db` profile。
- 生成 32 字节主密钥：`openssl rand -base64 32`。

## 2. 配置

```bash
cd deploy
cp .env.example .env
```

`.env` 至少修改：

```dotenv
T5_DB_DSN=t5:数据库密码@tcp(mysql:3306)/t5?parseTime=true&loc=UTC&charset=utf8mb4&multiStatements=true
T5_MASTER_KEY=上一步生成的base64
MYSQL_PASSWORD=同一个数据库密码
MYSQL_ROOT_PASSWORD=独立强密码
T5_DOMAIN=t5.example.com
```

使用已有 MySQL 时，把 `T5_DB_DSN` 指向实际地址，并保证从 t5d 容器网络可达；MySQL 不需要暴露公网端口。

## 3. 启动

仅 Go 服务 + 已有 MySQL：

```bash
docker compose up -d --build
```

Go + Compose 内置 MySQL 8.4：

```bash
docker compose --profile bundled-db up -d --build
```

Go + 内置 MySQL + Caddy HTTPS：

```bash
docker compose --profile bundled-db --profile https up -d --build
```

观察：

```bash
docker compose ps
docker compose logs -f t5d
curl https://t5.example.com/readyz
```

## 4. 首次配对

```bash
docker compose exec t5d /app/t5d pair
```

该命令生成 6 位、默认 30 秒有效的一次性绑定码。也可由已配对设备调用
`POST /api/v1/devices/pairing-code` 按需生成，设备设置页有“生成 30 秒绑定码”入口。
新码会作废旧码，码只能消费一次，配对尝试有限流。客户端内部令牌可撤销：

```bash
docker compose exec t5d /app/t5d devices
docker compose exec t5d /app/t5d revoke -id <device-uuid>
```

## 5. 升级

1. 先做备份并按第 6 节验证恢复。
2. 拉取新镜像/源码后执行 `docker compose build --pull && docker compose up -d`。
3. t5d 启动时自动执行有序迁移；`/readyz` 在数据库可用且迁移完成后才返回 ready。
4. 不要删除 MySQL volume。若更换/恢复数据库，执行代次轮换：

```bash
docker compose exec t5d /app/t5d rotate-generation
```

## 6. 发布应用更新公告

使用服务端 CLI 发布版本公告（客户端通过 `/api/v1/app-updates/latest` 拉取）：

```bash
docker compose exec t5d /app/t5d publish-release   -platform windows   -version 1.0.1   -url https://download.example.com/t5-setup-1.0.1-x64.exe   -sha256 <installer-sha256>   -notes "修复同步问题并新增更新入口"   -channel stable
```

Android 使用 `-platform android` 并指向 APK。下载地址必须为 HTTPS；Android 应用内更新强制要求有效 `sha256`，否则客户端拒绝安装。
也可以由已配对设备调用 `POST /api/v1/app-updates` 发布，或 `GET /api/v1/app-updates` 查看。
回滚公告可调用 `DELETE /api/v1/app-updates/{id}` 将其停用。

## 7. MySQL 一致性备份

在 `deploy/` 下：

```bash
./scripts/backup.sh
```

脚本使用 `mysqldump --single-transaction`，生成 `.sql.gz`、SHA-256 与 manifest。备份文件应复制到独立存储。

独立环境恢复：

```bash
MYSQL_HOST=127.0.0.1 \
MYSQL_PORT=3306 \
MYSQL_USER=restore_user \
MYSQL_PASSWORD=... \
MYSQL_DATABASE=t5_restore \
./scripts/restore.sh backups/t5-YYYY...sql.gz
```

恢复验证至少检查：

- `sync_entities` / `sync_changes` 行数；
- `accounts.sync_generation`；
- `t5d rotate-generation` 后客户端收到 `generation_mismatch` 并完成 bootstrap；
- 旧客户端令牌能按预期工作或被撤销；
- 恢复环境 AI 配置不可解密时，服务器返回明确配置错误，而不是崩溃。

本工程在本地 MySQL 8.4.6 上实际执行了备份→独立数据库恢复→启动恢复服务→代次轮换→客户端 bootstrap 验证，结果见 [TEST_REPORT.md](TEST_REPORT.md)。

## 8. 客户端 SQLite 安全备份

第一版不实现应用内 SQLite 热备。用户在应用内使用：

- 完整 JSON 导出；
- Markdown 记录导出；
- 恢复导入使用新 ID，先展示预览。

操作系统层面的冷备份应在应用彻底退出后复制应用支持目录中的 `t5_plan.sqlite`、`-wal`、`-shm` 文件，并妥善保护文件系统权限。不要对正在运行的数据库只复制主文件而遗漏 WAL。

第一版只使用操作系统文件权限，不声称端到端加密或本地数据库全盘加密。

## 9. 故障与限制

- 没有 Docker 或 MySQL 时不能验证 Compose 生产链路；本工作区未安装 Docker，实际验证使用原生 MySQL 8.4.6。
- 生产必须使用 HTTPS；Android Release 网络安全配置只对模拟器 loopback 放行明文。
- 不引入 Redis/队列/Kubernetes；单实例服务与 MySQL 事务是设计边界。
