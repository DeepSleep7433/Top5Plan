import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:t5_plan/core/ocr/ocr_service.dart';

void main() {
  windowsOcrAdapterTest();

  test('HTTP OCR adapter posts image and parses text', () async {
    final dir = await Directory.systemTemp.createTemp('t5_ocr_test_');
    addTearDown(() async => dir.delete(recursive: true));
    final image = File('${dir.path}/sample.png')..writeAsBytesSync([1, 2, 3, 4]);
    final service = HttpOcrService(
      'https://ocr.example.test/ocr',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['filename'], 'sample.png');
        expect(body['image_base64'], base64Encode([1, 2, 3, 4]));
        return http.Response.bytes(
          utf8.encode(jsonEncode({'text': '识别出的文本', 'provider': 'test'})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final result = await service.recognizeImage(image.path);
    expect(result.text, '识别出的文本');
    expect(result.sourceName, 'sample.png');
    expect(result.provider, 'test');
  });
}

void windowsOcrAdapterTest() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Windows OCR adapter invokes native method channel', () async {
    const channel = MethodChannel('com.t5plan.app/ocr');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'recognizeImage');
      expect((call.arguments as Map)['path'], r'C:\tmp\sample.png');
      return {'text': 'Windows 识别文本'};
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    final result = await WindowsOcrService().recognizeImage(r'C:\tmp\sample.png');
    expect(result.text, 'Windows 识别文本');
    expect(result.provider, 'Windows.Media.Ocr');
  });
}
