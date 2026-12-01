# T5 1.8.0 交付产物

构建时间：2026-12-01（UTC）

## 本次变化

### 1. 普通待办跨筛选拖拽排序

- 新增本地手动任务顺序：`task_manual_order`。
- 在任务列表任意搜索/状态/清单筛选下都可以拖动排序。
- 拖动结果会映射到全局任务顺序，不会把当前筛选结果简单搬到列表顶部。
- 排序目前只保存在本机，不进入同步实体，避免一次拖动产生大量同步操作。
- 今日重点列表原有拖动排序保留。

### 2. OCR 图片流程

- 设置页新增「截屏识别」（Windows）。
- 支持把图片直接拖入 T5 窗口识别，拖入时显示明确的投放提示。
- 支持 PNG / JPG / JPEG / WEBP / BMP / GIF。
- Windows 使用 `Windows.Media.Ocr`，不打包模型。
- Android 继续仅使用 HTTPS sidecar。
- OCR 结果支持复制、存为问题箱条目。
- 新增 Windows OCR 冒烟脚本 `tools/windows-ocr-smoke.ps1`，本机实测通过。

### 3. P2 部分

- 新增 `Ctrl+K` 命令面板：
  - 页面跳转
  - 新建待办
  - 图片 OCR
- Windows 快捷记录入口继续复用现有托盘/快捷键。
- 本地 JSON 导出/导入入口继续保留在设置页。

### 4. 签名尝试

- Android：生成独立自签名 release keystore，1.8.0 APK 已使用 `CN=T5Plan Release` 签名。
- Windows：生成自签名代码签名证书，EXE 和安装包已签名。
- Windows 自签名证书不是受信任 CA，SmartScreen 仍会提示未知发布者；免费可信 Windows 代码签名证书不存在。
- 私钥、PFX、JKS、密码均不进入 Git。

## Windows

- 文件：`windows/t5-setup-1.8.0-x64.exe`
- FileVersion：`1.8.0+10`
- 已覆盖安装并启动，原有数据保留。
- 常态 Private Bytes 约 154 MiB。

## Android

- 文件：`android/t5-plan-android-release-test.apk`
- versionName `1.8.0`，versionCode `10`
- 签名证书：`CN=T5Plan Release, O=T5Plan, C=CN`
- v2 签名校验通过
- **注意**：1.8.0 更换了 release 签名密钥。之前安装 test 签名 APK 的设备不能直接覆盖升级，需要先卸载旧版；卸载会清除本地数据。

## 验证

- `flutter test --no-pub`：35 项通过
- `go test ./...`：通过
- `go vet ./...`：通过
- Windows 安装包 signtool 校验通过（自签名）
- Android apksigner 校验通过
- Windows OCR 冒烟脚本通过
- 页面命令面板、拖拽排序、OCR 处理流程已编译进入 Release

## 已知边界

- 任务手动顺序当前仅本机保存，不跨设备同步。
- Android OCR 需要 HTTPS sidecar；无离线 OCR。
- Windows 截屏识别目前是全屏截图，不是区域框选。
- Windows 自签名证书需要用户手动信任才可能减少本地证书告警，仍不一定消除 SmartScreen 提示。
- Android 更换签名后旧 test APK 需要卸载才能升级。
- Android 桌面小组件、日历拖拽和重复任务例外处理未在本轮实现。
