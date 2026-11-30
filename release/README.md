# Release

打包产物与源码归档集中放在此目录，构建中间产物仍保留在 `client/build/`、`server/` 等工程目录中。

## 当前版本：1.2.0

```
release/1.2.0/
├─ windows/
│  ├─ t5-setup-1.2.0-x64.exe          # Windows EXE 安装包（测试构建，推荐）
│  └─ t5-windows-release-portable.zip # Windows Release 便携包（备用）
├─ android/
│  └─ t5-plan-android-release-test.apk
├─ manifest.json
├─ README.md
└─ SHA256SUMS.txt
```

生产下载入口：`https://t5plan.com/download/`。客户端默认服务器为
`https://hmsmiyu.com/t5`，应用内更新公告由服务端发布。

校验：

```bash
cd release/1.2.0
sha256sum -c SHA256SUMS.txt
```

Windows PowerShell 可使用：

```powershell
Get-FileHash .\windows\t5-setup-1.2.0-x64.exe -Algorithm SHA256
```

本次产物重点是“今日 → 待办 → 问题箱 → 复盘”的流程闭环。详细说明见
[1.2.0/README.md](1.2.0/README.md)，HK 自动部署与更新推送见
[../docs/HK_DEPLOYMENT.md](../docs/HK_DEPLOYMENT.md)，完整验收状态见
[../docs/STATUS.md](../docs/STATUS.md)。
