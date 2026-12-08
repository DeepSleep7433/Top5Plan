import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class OcrUploadBox extends StatelessWidget {
  const OcrUploadBox({
    super.key,
    required this.onPick,
    required this.onCapture,
    this.captureEnabled = false,
  });

  final VoidCallback onPick;
  final VoidCallback onCapture;
  final bool captureEnabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: palette.primarySoft.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: palette.primary.withValues(alpha: 0.28),
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_upload_outlined, size: 24, color: palette.primary),
          const SizedBox(height: 6),
          const Text(
            '拖入图片到 T5 窗口',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '或使用下面的按钮选择图片 / 区域截屏',
            style: TextStyle(fontSize: 10.5, color: palette.muted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.image_search_outlined, size: 16),
                label: const Text('选择图片'),
              ),
              if (captureEnabled)
                OutlinedButton.icon(
                  onPressed: onCapture,
                  icon: const Icon(Icons.screenshot_outlined, size: 16),
                  label: const Text('区域截屏识别'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
