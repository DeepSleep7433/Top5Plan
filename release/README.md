# Release

打包产物与源码归档集中放在此目录，构建中间产物仍保留在 `client/build/`、`server/` 等工程目录中。

## 当前版本：1.6.0

```
release/1.6.0/
├─ windows/
│  ├─ t5-setup-1.6.0-x64.exe          # Windows EXE 安装包（测试构建，推荐）
│  └─ t5-windows-release-portable.zip # Windows Release 便携包（备用）
├─ android/
│  └─ t5-plan-android-release-test.apk
├─ manifest.json
├─ README.md
└─ SHA256SUMS.txt
```

生产下载入口：`https://t5plan.com/download/`。

本次重点：待办悬停操作与顶部撤销、OCR 模块接口、更多底部状态栏内容、流程拖动把手简化、剩余页面紧凑优化，以及本地积分/成就/原创任务完成音效。
详细说明见 [1.6.0/README.md](1.6.0/README.md)，设计规范见
[../docs/UI_GUIDELINES.md](../docs/UI_GUIDELINES.md)。
