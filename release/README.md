# Release

打包产物与源码归档集中放在此目录，构建中间产物仍保留在 `client/build/`、`server/` 等工程目录中。

## 当前版本：1.4.0

```
release/1.4.0/
├─ windows/
│  ├─ t5-setup-1.4.0-x64.exe          # Windows EXE 安装包（测试构建，推荐）
│  └─ t5-windows-release-portable.zip # Windows Release 便携包（备用）
├─ android/
│  └─ t5-plan-android-release-test.apk
├─ manifest.json
├─ README.md
└─ SHA256SUMS.txt
```

生产下载入口：`https://t5plan.com/download/`。客户端默认服务器为
`https://hmsmiyu.com/t5`，应用内更新公告由服务端发布。

本次重点：自定义流程通过账户设置跨设备同步，Windows 与 Android 共享同一套
步骤顺序和名称。详细说明见 [1.4.0/README.md](1.4.0/README.md)，路线图见
[../docs/ROADMAP.md](../docs/ROADMAP.md)，完整验收状态见
[../docs/STATUS.md](../docs/STATUS.md)。
