import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

class OcrResult {
  const OcrResult({required this.text, this.sourceName, this.provider});

  final String text;
  final String? sourceName;
  final String? provider;
}

class OcrException implements Exception {
  OcrException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Stable attachment point for OCR engines.
///
/// The app only depends on this interface. A future local engine (Windows OCR,
/// Android ML Kit, Tesseract) or a remote OCR service can be injected without
/// changing task, issue, review or sync code.
abstract interface class OcrService {
  bool get available;
  String get description;

  /// Recognize text from an image path. Implementations must never mutate
  /// T5 business data; callers decide whether to turn text into an issue/task.
  Future<OcrResult> recognizeImage(String path);
}

class UnavailableOcrService implements OcrService {
  const UnavailableOcrService([this.description = 'OCR 引擎尚未配置']);

  @override
  final String description;

  @override
  bool get available => false;

  @override
  Future<OcrResult> recognizeImage(String path) async {
    throw OcrException(description);
  }
}

/// Minimal HTTP adapter for a future OCR sidecar.
///
/// Request:  POST <endpoint> {"image_base64": "...", "filename": "..."}
/// Response: {"text": "...", "provider": "optional"}
class HttpOcrService implements OcrService {
  HttpOcrService(this.endpoint, {http.Client? client}) : _client = client ?? http.Client();

  final String endpoint;
  final http.Client _client;

  @override
  bool get available => endpoint.trim().isNotEmpty;

  @override
  String get description => available ? '远程 OCR：$endpoint' : 'OCR 接口地址未配置';

  @override
  Future<OcrResult> recognizeImage(String path) async {
    if (!available) throw OcrException('OCR 接口地址未配置');
    final uri = Uri.tryParse(endpoint);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw OcrException('OCR 接口必须使用 HTTPS');
    }
    final bytes = await File(path).readAsBytes();
    final response = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'image_base64': base64Encode(bytes),
        'filename': p.basename(path),
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OcrException('OCR 服务返回 HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map || decoded['text'] is! String) {
      throw OcrException('OCR 服务响应缺少 text 字段');
    }
    return OcrResult(
      text: (decoded['text'] as String).trim(),
      sourceName: p.basename(path),
      provider: decoded['provider']?.toString(),
    );
  }
}


/// Windows system OCR via the native runner MethodChannel.
///
/// This uses Windows.Media.Ocr and does not bundle a model or extra runtime.
class WindowsOcrService implements OcrService {
  static const _channel = MethodChannel('com.t5plan.app/ocr');

  @override
  bool get available => Platform.isWindows;

  @override
  String get description => 'Windows 系统 OCR';

  @override
  Future<OcrResult> recognizeImage(String path) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'recognizeImage',
      {'path': path},
    );
    final text = result?['text']?.toString().trim() ?? '';
    if (text.isEmpty) throw OcrException('Windows OCR 未识别到文字');
    return OcrResult(text: text, sourceName: p.basename(path), provider: 'Windows.Media.Ocr');
  }
}


/// Android on-device OCR using unbundled Google ML Kit.
///
/// The model is provided by Google Play Services on first use. If Play
/// Services/model download is unavailable, callers fall back to the HTTPS
/// sidecar.
class AndroidOcrService implements OcrService {
  static const _channel = MethodChannel('com.t5plan.app/ocr');

  @override
  bool get available => Platform.isAndroid;

  @override
  String get description => 'Android ML Kit（按需模型）';

  @override
  Future<OcrResult> recognizeImage(String path) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'recognizeImage',
      {'path': path},
    );
    final text = result?['text']?.toString().trim() ?? '';
    if (text.isEmpty) throw OcrException('ML Kit 未识别到文字');
    return OcrResult(text: text, sourceName: p.basename(path), provider: 'ML Kit');
  }
}
