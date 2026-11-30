# Release

打包产物与源码归档集中放在此目录，构建中间产物仍保留在 `client/build/`、`server/` 等工程目录中。

## 当前版本：1.5.0

```
release/1.5.0/
├─ windows/
│  ├─ t5-setup-1.5.0-x64.exe          # Windows EXE 安装包（测试构建，推荐）
│  └─ t5-windows-release-portable.zip # Windows Release 便携包（备用）
├─ android/
│  └─ t5-plan-android-release-test.apk
├─ manifest.json
├─ README.md
└─ SHA256SUMS.txt
```

生产下载入口：`https://t5plan.com/download/`。客户端默认服务器为
`https://hmsmiyu.com/t5`，应用内更新公告由服务端发布。

本次重点：紧凑专业设计令牌、今日页试点、紧凑侧栏、流程拖动把手优化和全局底部状态栏。
详细说明见 [1.5.0/README.md](1.5.0/README.md)，设计规范见
[../docs/UI_GUIDELINES.md](../docs/UI_GUIDELINES.md)，完整验收状态见
[../docs/STATUS.md](../docs/STATUS.md)。
