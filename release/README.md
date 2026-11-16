# Release

打包产物与源码归档集中放在此目录，构建中间产物仍保留在 `client/build/`、`server/` 等工程目录中。

## 当前版本：1.0.0

```
release/1.0.0/
├─ windows/
│  ├─ t5-setup-1.0.0-x64.exe          # Windows EXE 安装包（测试构建，推荐）
│  ├─ t5_plan.msix                    # Windows MSIX（测试签名）
│  └─ t5-windows-release-portable.zip # Windows Release 便携包（备用）
├─ android/
│  └─ t5-plan-android-release-test.apk
├─ server/
│  ├─ t5d-linux-amd64
│  └─ t5d-windows-amd64.exe
├─ source/
│  └─ t5-source-1.0.0.zip
├─ deploy/
│  └─ t5-deploy-1.0.0.tar.gz
├─ manifest.json
├─ README.md
└─ SHA256SUMS.txt
```

校验：

```bash
cd release/1.0.0
sha256sum -c SHA256SUMS.txt
```

Windows PowerShell 可使用：

```powershell
Get-FileHash .\windows\t5_plan.msix -Algorithm SHA256
```

各产物的安装、签名与已知缺口见 [1.0.0/README.md](1.0.0/README.md)，完整验收状态见 [../docs/STATUS.md](../docs/STATUS.md)。
