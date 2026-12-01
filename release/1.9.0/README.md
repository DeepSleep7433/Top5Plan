# T5 1.9.0 交付产物

构建时间：2026-12-01（UTC）

## 本次变化

### 1. 待办手动排序云端同步

- 手动排序写入账号设置 `personalization.task_order`。
- 设置页新增「个性化 → 跨设备同步手动排序」。
- 支持关闭同步，关闭后仅本机保存。
- 冲突策略 last-write-wins，基于 `updated_at`。
- 服务端增加 Personalization 校验。
- 不新增数据库表。

### 2. Snipaste 风格区域截屏 OCR

- Windows 截图流程改为：
  - 隐藏 T5 窗口
  - 捕获桌面
  - 全屏显示截图
  - 拖动框选区域
  - 原生裁剪
  - OCR 识别
- 支持 Esc 取消，选择框带暗色遮罩和蓝色边框。
- 仍保留图片选择与拖拽图片识别。

### 3. OCR 上传框与测试

- 设置页新增 OCR 上传框，支持拖入图片、选择图片、区域截屏。
- 新增 OCR 上传框 widget 测试。
- 新增截图区域坐标映射测试。
- 新增 Windows OCR 冒烟脚本和原生截图/裁剪冒烟脚本，均通过。
- 测试数量：38 项通过。

### 4. Android OCR

- Android 新增 unbundled ML Kit（中文识别）作为本机 OCR。
- ML Kit 不可用时回退 HTTPS sidecar。
- APK 约 74.2 MiB，没有把 OCR 模型打进安装包。
- Elasticsearch 已评估：它不是 OCR 引擎，不能替代 OCR；只适合后续文本检索。

### 5. 日历拖拽

- 月视图和周视图任务卡片支持拖到日期格，直接改期。
- 重复任务的完整“单次例外”模型仍未完成。

### 6. 签名与更新

- Windows 与 Android 继续使用自签名构建。
- Android release key 已固定，1.8.0 以后可覆盖更新。
- 应用内更新代码保留 SHA-256 校验和 FileProvider。
- 无 Android 真机，覆盖安装未做真实设备验证。

## 资源

```text
Windows Private Bytes：约 155 MiB
Windows Release 目录：约 37 MiB
Android APK：约 74.2 MiB
```

## 验证

- `flutter test --no-pub`：38 项通过
- `go test ./...`：通过
- `go vet ./...`：通过
- Windows `1.9.0+11` 覆盖安装并启动
- Windows 安装包 signtool 自签名校验通过
- Android `1.9.0` versionCode 11，v2 签名通过
- `tools/windows-ocr-smoke.ps1`：OK
- `tools/windows-capture-smoke.ps1`：OK

## 已知边界

- Android ML Kit 首次使用需要 Play Services 下载模型；真机识别未验证。
- Android 应用内更新真实覆盖安装未验证。
- Windows 区域截图的原生捕获/裁剪已做冒烟测试；完整 UI 手势流程仍未自动化。
- 重复任务单次例外、Android 桌面小组件仍未完成。
- Windows 自签名证书不是受信任 CA。
