# Android OCR 方案调研

更新时间：2026-12-01

## 结论

Android 可以接入 OCR，不一定需要新开长期分支。当前发布版采用 **HTTPS sidecar**，APK 体积最小。
如果以后要求 Android 离线 OCR，建议用 **Android flavor + ML Kit（unbundled）**，而不是把模型直接塞进默认 APK。

## 可选方案

| 方案 | 离线 | APK 增量 | 依赖 | 适用 |
| --- | --- | --- | --- | --- |
| HTTPS sidecar（当前） | 否 | 几乎为 0 | 网络、OCR 服务 | 体积优先、单用户自托管 |
| ML Kit unbundled | 首次下载后可用 | 较小 | Google Play Services | 需要离线但可接受 GMS |
| ML Kit bundled | 是 | 明显增大 | 无 GMS 要求 | 完全离线、可接受包体 |
| Tesseract4Android | 是 | 较大 | 语言 traineddata | 可控但集成复杂 |
| PaddleOCR mobile | 是 | 很大 | 原生库和模型 | 高精度、重资源场景 |

## 推荐路线

1. 默认 APK 保持 sidecar only，不加 OCR 模型。
2. 如果需要离线，新增 Android flavor：
   - `play`：ML Kit unbundled
   - `sidecar`：当前远程方案
3. 不把 OCR 模型打进 Windows/Android 默认包。
4. 如果 ML Kit flavor 的维护成本过高，再单独开 `android-ocr` 维护分支。

## 当前接口

`client/lib/core/ocr/ocr_service.dart`

- `WindowsOcrService`：Windows 系统 OCR
- `HttpOcrService`：HTTPS sidecar
- 两者共用 `OcrService` 接口，不修改任务/复盘/同步代码
