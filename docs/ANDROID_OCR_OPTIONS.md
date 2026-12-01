# Android OCR 方案调研与落地

更新时间：2026-12-01

## 结论

Android 可以接入 OCR，不需要长期单独维护分支。1.9.0 已采用：

1. **Android ML Kit unbundled**：按需模型，优先本机离线识别。
2. **HTTPS sidecar**：ML Kit 不可用时回退远程 OCR。
3. **Windows 原生 OCR**：Windows.Media.Ocr，不打包模型。

Elasticsearch **不是 OCR 引擎**。它只能存储和检索已经提取出来的文本，不能直接把图片识别成文字。Elasticsearch ingest attachment 处理器也不是通用图片 OCR，因此不能替代 Windows/Android 的 OCR 引擎。

## 可选方案对比

| 方案 | 离线 | APK 增量 | 依赖 | 适用 |
| --- | --- | --- | --- | --- |
| ML Kit unbundled（当前 Android） | 首次下载后可用 | 约 0.2 MB 客户端库 | Google Play Services | 体积优先、可接受 GMS |
| HTTPS sidecar（当前回退） | 否 | 几乎为 0 | 网络、OCR 服务 | 无 GMS 或模型不可用 |
| ML Kit bundled | 是 | 明显增大 | 无 GMS 要求 | 完全离线、可接受包体 |
| Tesseract4Android | 是 | 较大 | 语言 traineddata | 可控但集成复杂 |
| PaddleOCR mobile | 是 | 很大 | 原生库和模型 | 高精度、重资源场景 |
| Elasticsearch | 否 | 服务端资源 | 无 OCR 能力 | 只适合文本检索，不适合 OCR |

## 当前接口

`client/lib/core/ocr/ocr_service.dart`

- `WindowsOcrService`
- `AndroidOcrService`
- `HttpOcrService`

统一实现 `OcrService`，业务代码不需要知道底层 OCR 方案。

## 说明

ML Kit unbundled 首次使用可能需要 Google Play Services 下载模型。未安装 GMS 或模型下载失败时，客户端会继续尝试配置的 HTTPS sidecar。真机 OCR 识别尚未在当前环境验证。
