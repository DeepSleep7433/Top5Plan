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
  ui.Image? _image;
  Size? _imageSize;
  Offset? _start;
  Offset? _current;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
    _loadImage();
  }

  Future<void> _loadImage() async {
    ui.Codec? codec;
    try {
      final bytes = await File(widget.path).readAsBytes();
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _image = frame.image;
        _imageSize = Size(
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        );
      });
    } catch (_) {
      if (mounted) Navigator.pop(context);
    } finally {
      codec?.dispose();
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    _image = null;
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.palette.primary;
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
              child: _image == null || _imageSize == null
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final imageSize = _imageSize!;
                        final display =
                            screenshotDisplayRect(constraints.biggest, imageSize);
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
                                child: RawImage(
                                  image: _image,
                                  fit: BoxFit.fill,
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _CropOverlayPainter(
                                    selection: selection,
                                    accent: accent,
                                  ),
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
  const _CropOverlayPainter({
    required this.selection,
    required this.accent,
  });
  final Rect? selection;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Paint()..color = Colors.black.withValues(alpha: 0.48);
    final rect = selection;
    if (rect == null || rect.width < 1 || rect.height < 1) {
      canvas.drawRect(Offset.zero & size, overlay);
      return;
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, rect.top), overlay);
    canvas.drawRect(
      Rect.fromLTWH(0, rect.bottom, size.width, size.height - rect.bottom),
      overlay,
    );
    canvas.drawRect(Rect.fromLTWH(0, rect.top, rect.left, rect.height), overlay);
    canvas.drawRect(
      Rect.fromLTWH(rect.right, rect.top, size.width - rect.right, rect.height),
      overlay,
    );
    final border = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(rect, border);
    final handle = Paint()..color = accent;
    for (final p in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      canvas.drawCircle(p, 3.5, handle);
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.selection != selection || oldDelegate.accent != accent;
}
