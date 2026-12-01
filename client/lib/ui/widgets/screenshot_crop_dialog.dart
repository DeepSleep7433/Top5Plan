import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

Rect screenshotDisplayRect(Size widget, Size image) {
  final scale = math.min(widget.width / image.width, widget.height / image.height);
  final width = image.width * scale;
  final height = image.height * scale;
  return Rect.fromLTWH(
    (widget.width - width) / 2,
    (widget.height - height) / 2,
    width,
    height,
  );
}

Rect screenshotSelectionToImage(Rect selection, Rect display, Size image) {
  final scaleX = image.width / display.width;
  final scaleY = image.height / display.height;
  final left = ((selection.left - display.left) * scaleX).clamp(0.0, image.width).toDouble();
  final top = ((selection.top - display.top) * scaleY).clamp(0.0, image.height).toDouble();
  final right = ((selection.right - display.left) * scaleX).clamp(0.0, image.width).toDouble();
  final bottom = ((selection.bottom - display.top) * scaleY).clamp(0.0, image.height).toDouble();
  return Rect.fromLTRB(left, top, right, bottom);
}

Future<Rect?> showScreenshotCropDialog(BuildContext context, String path) {
  return showGeneralDialog<Rect>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (_, _, _) => ScreenshotCropDialog(path: path),
    transitionBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

class ScreenshotCropDialog extends StatefulWidget {
  const ScreenshotCropDialog({super.key, required this.path});
  final String path;

  @override
  State<ScreenshotCropDialog> createState() => _ScreenshotCropDialogState();
}

class _ScreenshotCropDialogState extends State<ScreenshotCropDialog> {
  final _focusNode = FocusNode();
  Size? _imageSize;
  Offset? _start;
  Offset? _current;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNode.requestFocus());
    _loadSize();
  }

  Future<void> _loadSize() async {
    final bytes = await File(widget.path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    if (mounted) {
      setState(() => _imageSize = Size(
            frame.image.width.toDouble(),
            frame.image.height.toDouble(),
          ));
      frame.image.dispose();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: KeyboardListener(
        focusNode: _focusNode,
        onKeyEvent: (event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            Navigator.pop(context);
          }
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: _imageSize == null
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final imageSize = _imageSize!;
                        final display = screenshotDisplayRect(constraints.biggest, imageSize);
                        final selection = _selectionRect();
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (d) => setState(() {
                            _start = d.localPosition;
                            _current = d.localPosition;
                          }),
                          onPanUpdate: (d) => setState(() => _current = d.localPosition),
                          onPanEnd: (_) {
                            final local = _selectionRect();
                            if (local == null || local.width < 8 || local.height < 8) {
                              setState(() {
                                _start = null;
                                _current = null;
                              });
                              return;
                            }
                            Navigator.pop(
                              context,
                              screenshotSelectionToImage(local, display, imageSize),
                            );
                          },
                          child: Stack(
                            children: [
                              Positioned.fromRect(
                                rect: display,
                                child: Image.file(File(widget.path), fit: BoxFit.fill),
                              ),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _CropOverlayPainter(selection: selection),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 18,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Text(
                    '拖动鼠标选择识别区域 · Esc 取消',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Rect? _selectionRect() {
    final a = _start;
    final b = _current;
    if (a == null || b == null) return null;
    return Rect.fromLTRB(
      math.min(a.dx, b.dx),
      math.min(a.dy, b.dy),
      math.max(a.dx, b.dx),
      math.max(a.dy, b.dy),
    );
  }

}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter({required this.selection});
  final Rect? selection;

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Paint()..color = Colors.black.withValues(alpha: 0.48);
    final rect = selection;
    if (rect == null || rect.width < 1 || rect.height < 1) {
      canvas.drawRect(Offset.zero & size, overlay);
      return;
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, rect.top), overlay);
    canvas.drawRect(Rect.fromLTWH(0, rect.bottom, size.width, size.height - rect.bottom), overlay);
    canvas.drawRect(Rect.fromLTWH(0, rect.top, rect.left, rect.height), overlay);
    canvas.drawRect(Rect.fromLTWH(rect.right, rect.top, size.width - rect.right, rect.height), overlay);
    final border = Paint()
      ..color = AppColors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(rect, border);
    final handle = Paint()..color = AppColors.blue;
    for (final p in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      canvas.drawCircle(p, 3.5, handle);
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.selection != selection;
}
