import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:t5_plan/ui/widgets/ocr_upload_box.dart';
import 'package:t5_plan/ui/widgets/screenshot_crop_dialog.dart';

void main() {
  testWidgets('OCR upload box exposes pick and region capture actions',
      (tester) async {
    var picked = 0;
    var captured = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: OcrUploadBox(
          onPick: () => picked++,
          onCapture: () => captured++,
          captureEnabled: true,
        ),
      ),
    ));
    await tester.tap(find.text('选择图片'));
    await tester.tap(find.text('区域截屏识别'));
    expect(picked, 1);
    expect(captured, 1);
  });

  test('screenshot selection maps from display space to image pixels', () {
    final display = screenshotDisplayRect(
      const Size(1000, 800),
      const Size(1920, 1080),
    );
    expect(display.width, closeTo(1000, 0.01));
    expect(display.height, closeTo(562.5, 0.01));
    final rect = screenshotSelectionToImage(
      Rect.fromLTWH(display.left + 100, display.top + 50, 200, 100),
      display,
      const Size(1920, 1080),
    );
    expect(rect.left, closeTo(192, 0.01));
    expect(rect.top, closeTo(96, 0.01));
    expect(rect.width, closeTo(384, 0.01));
    expect(rect.height, closeTo(192, 0.01));
  });
}
