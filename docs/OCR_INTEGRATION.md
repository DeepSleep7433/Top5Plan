# OCR 附加模块接口

更新时间：2026-11-30

## 目标

OCR 是附属模块，不进入任务、同步、复盘和 AI 的核心数据模型。识别结果由用户明确选择是否转为问题箱记录、待办或忽略。

## 客户端接口

实现文件：`client/lib/core/ocr/ocr_service.dart`

```dart
abstract interface class OcrService {
  bool get available;
  String get description;
  Future<OcrResult> recognizeImage(String path);
}
```

`OcrResult` 只包含：

- `text`
- `sourceName`
- `provider`

## 当前 HTTP sidecar 适配器

请求：

```http
POST <endpoint>
Content-Type: application/json

{
  "image_base64": "...",
  "filename": "scan.png"
}
```

响应：

```json
{
  "text": "识别出的文字",
  "provider": "optional-provider-name"
}
```

设置页提供：

- OCR 接口地址
- 选择图片并识别
- 复制识别结果
- 存为问题箱条目

## 后续可替换实现

- Windows 原生 `Windows.Media.Ocr`
- Android ML Kit Text Recognition
- 本机 Tesseract
- 远程 OCR sidecar / 多模态模型

替换实现时只需要提供新的 `OcrService`，不应修改任务/同步/复盘代码。

## 安全边界

- OCR 图片只在用户主动选择后发送。
- 不自动上传用户没有选择的图片。
- 接口地址由用户配置；生产环境应使用 HTTPS。
- OCR 结果不会自动修改已有任务或决策，必须由用户显式选择。
