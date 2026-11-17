# 同步协议

## 1. 身份与配对

1. 运维执行 `t5d pair`，或由已配对设备请求 `POST /api/v1/devices/pairing-code`，按需生成 6 位一次性配对码；默认 30 秒有效，新码作废旧码，数据库只保存 SHA-256。
2. 客户端 `POST /api/v1/devices/pair` 使用 6 位配对码换取独立设备令牌；数据库只保存令牌哈希，用户无需手动管理长令牌。
3. 客户端把令牌放入操作系统安全存储，请求使用 `Authorization: Bearer <token>`。
4. 设备可列出和撤销；已撤销令牌立即失效。

没有公开注册。

## 2. 操作

```json
{
  "operation_id": "UUID",
  "entity_type": "task",
  "entity_id": "UUID",
  "base_version": 3,
  "deleted": false,
  "payload": { "...": "业务 JSON" }
}
```

- `operation_id` 不可变；同一 ID 重试必须返回第一次保存的结果。
- 同一个 ID 携带不同请求体返回 `409 operation_id_reuse`。
- `base_version` 是客户端最近确认的服务端版本；新建为 0。
- `deleted=true` 时不要求 payload，服务端写墓碑且保留实体行。

## 3. 服务端事务

每个操作在一个 MySQL 事务中完成：

1. 查询 `sync_operations` 幂等表；存在则校验请求哈希并返回保存结果。
2. `SELECT ... FOR UPDATE` 读取实体当前版本。
3. 版本不一致：保存冲突结果（包含当前服务端实体），返回 409 语义的 per-operation conflict。
4. 版本一致：
   - 锁定 `sync_sequence` 行，分配下一个 `change_seq`；
   - 写 `sync_entities`，version+1；
   - 写 `sync_changes`；
   - 写 `sync_operations` 幂等结果；
   - 同一事务提交。
5. 因为序号行锁持有到提交，可见变更的提交顺序与 `change_seq` 一致，不依赖自增 ID。

`/sync/bootstrap` 返回当前镜像分页和 `snapshot_seq`；客户端拉完快照后从该游标继续拉变更。

## 4. 客户端推送与编辑竞态

- 本地保存事务同时更新业务行、`entity_meta.local_revision`、dirty 标记和 outbox。
- 已发送（state=1）操作不原地修改；同步期间继续编辑只会增加本地修订号。
- 旧响应到达时：
  - 若本地修订号仍等于发送快照，才清除 dirty；
  - 若本地又变化，只更新 `serverVersion`，保留本地内容，并基于新版本创建后续操作。
- 网络失败时发送状态恢复为待发送，但 `operation_id` 保持不重复。

## 5. 拉取与游标

- 客户端按页拉取 `sync/changes?cursor=...`。
- 每页业务应用和游标推进在同一个 SQLite 事务中完成；中途崩溃不会跳过业务记录。
- 本地有脏数据且远端版本更新时，保留本地内容，生成冲突副本，停止自动推送该实体。
- 版本不高于本地已见版本的变更被忽略，避免旧设备复活删除记录。

## 6. 冲突

冲突副本保存：

- 本地 payload；
- 服务端当前版本、deleted 状态及 data；
- 服务端版本号。

解决方式：

- **保留本地**：以服务端最新版本为 base_version 重新提交本地内容。
- **保留云端**：应用服务端内容/墓碑并清除本地变更。
- **手动合并**：用户编辑合并 JSON，再以服务端最新版本为 base_version 提交。
- 回归测试覆盖“编辑 vs 删除”“设备时钟相差数小时”“长期离线设备上线”等场景。

## 7. 世代恢复

服务器从备份恢复或清空后，管理员执行：

```bash
t5d rotate-generation
```

客户端发现 `generation_mismatch` 时：

1. 不清空本地数据库；
2. 保留本地业务数据与待同步 outbox；
3. 重新 bootstrap 服务端当前镜像；
4. 对本地脏数据继续版本检查与冲突流程。

## 8. 触发与节流

- 启动、恢复前台、网络恢复、手动同步。
- 本地保存后约 2 秒防抖触发。
- 前台每 30 秒检查远端；窗口隐藏后切换为每 5 分钟检查。
- 失败使用指数退避 + 抖动，单设备同时只允许一个普通同步流程。
- 推送批量最多 100 个操作；拉取分页 500。

## 9. 重复任务

- 每个重复任务有 `series_id` 和 `occurrence_date`。
- 下一实例 UUID 使用确定性 v5：`t5:series:<series_id>:<YYYY-MM-DD>`。
- 月度规则在目标月份天数不足时取月末。
- 两台设备离线生成同一实例时得到相同 entity_id，服务端版本检查保证不会出现两条相同实例，第二台会进入用户可见冲突。
