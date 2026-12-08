import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/legacy.dart';

import '../../core/ocr/ocr_service.dart';
import '../../core/providers.dart';
import 'common.dart';
import 'screenshot_crop_dialog.dart';

const _imageExtensions = {'.png', '.jpg', '.jpeg', '.webp', '.bmp', '.gif'};

bool isSupportedOcrImage(String path) {
  final lower = path.toLowerCase();
  return _imageExtensions.any(lower.endsWith);
}

Future<void> pickAndRecognize(BuildContext context, WidgetRef ref) async {
  final picked = await FilePicker.platform.pickFiles(type: FileType.image);
  final path = picked?.files.single.path;
  if (path != null && context.mounted) {
    await recognizeImagePath(context, ref, path);
  }
}

Future<void> captureAndRecognize(BuildContext context, WidgetRef ref) async {
  if (!Platform.isWindows) {
    await showNotice(context, '区域截屏识别目前仅支持 Windows');
    return;
  }
  const channel = MethodChannel('com.t5plan.app/capture');
  final wasFullScreen = await windowManager.isFullScreen();
  final oldSize = await windowManager.getSize();
  final oldPosition = await windowManager.getPosition();
  String? screenPath;
  String? croppedPath;
  try {
    // Hide T5 before capturing so the selected region contains the desktop,
    // not the T5 window itself.
    await windowManager.hide();
    await Future<void>.delayed(const Duration(milliseconds: 280));
    screenPath = await channel.invokeMethod<String>('captureScreen');
    await windowManager.show();
    await windowManager.setFullScreen(true);
    await windowManager.focus();
    if (screenPath == null || screenPath.isEmpty) {
      throw OcrException('屏幕截图失败');
    }
    if (!context.mounted) return;
    final rect = await showScreenshotCropDialog(context, screenPath);
    if (!context.mounted) return;
    await windowManager.setFullScreen(wasFullScreen);
    if (!wasFullScreen) {
      await windowManager.setSize(oldSize);
      await windowManager.setPosition(oldPosition);
    }
    if (rect == null) return;
    croppedPath = await channel.invokeMethod<String>('cropImage', {
      'path': screenPath,
      'x': rect.left.round(),
      'y': rect.top.round(),
      'width': rect.width.round(),
      'height': rect.height.round(),
    });
    if (croppedPath == null || croppedPath.isEmpty) {
      throw OcrException('截取区域失败');
    }
    if (!context.mounted) return;
    await recognizeImagePath(context, ref, croppedPath);
  } catch (e) {
    try {
      await windowManager.show();
      await windowManager.setFullScreen(wasFullScreen);
      if (!wasFullScreen) {
        await windowManager.setSize(oldSize);
        await windowManager.setPosition(oldPosition);
      }
    } catch (_) {}
    if (context.mounted) await showError(context, e);
  } finally {
    for (final temp in [screenPath, croppedPath]) {
      if (temp != null && temp.isNotEmpty) {
        try {
          final file = File(temp);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }
}

Future<void> recognizeImagePath(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  if (!isSupportedOcrImage(path)) {
    await showNotice(context, '请选择 PNG、JPG、WEBP、BMP 或 GIF 图片');
    return;
  }
  final prefs = ref.read(appPreferencesProvider);
  final endpoint = prefs.ocrEndpoint.trim();
  final services = <OcrService>[
    if (Platform.isWindows) WindowsOcrService(),
    if (Platform.isAndroid) AndroidOcrService(),
    if (endpoint.isNotEmpty) HttpOcrService(endpoint),
  ];
  if (services.isEmpty) {
    await showNotice(context, 'OCR 尚未配置：Android 请在设置中填写 HTTPS OCR sidecar；Windows 会优先使用系统 OCR');
    return;
  }
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  );
  try {
    OcrResult? result;
    Object? lastError;
    for (final service in services) {
      try {
        result = await service.recognizeImage(path);
        break;
      } catch (e) {
        lastError = e;
      }
    }
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (result == null) throw lastError ?? OcrException('OCR 识别失败');
    await _showResult(context, ref, result);
  } catch (e) {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    if (context.mounted) await showError(context, e);
  }
}

Future<void> _showResult(
  BuildContext context,
  WidgetRef ref,
  OcrResult result,
) async {
  final textController = TextEditingController(text: result.text);
  final action = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('OCR 识别结果'),
      content: SizedBox(
        width: 640,
        child: TextField(
          controller: textController,
          minLines: 8,
          maxLines: 16,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭')),
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: textController.text));
            if (context.mounted) await showNotice(context, '已复制识别文本');
          },
          child: const Text('复制'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, 'issue'),
          child: const Text('存为问题'),
        ),
      ],
    ),
  );
  final text = textController.text;
  textController.dispose();
  if (action == 'issue' && context.mounted) {
    final lines = text.split('\n').where((e) => e.trim().isNotEmpty).toList();
    await ref.read(taskRepositoryProvider).createIssue(
          title: lines.isEmpty ? 'OCR 识别记录' : lines.first,
          context: text,
        );
    if (context.mounted) await showTopNotice(context, '已从 OCR 结果创建问题');
  }
}
