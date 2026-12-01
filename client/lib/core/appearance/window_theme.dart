import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'appearance.dart';

class WindowThemeService {
  static const _channel = MethodChannel('com.t5plan.app/window');
  static String? _lastKey;

  static Future<void> apply(Brightness brightness, AppColorPreset preset) async {
    if (!Platform.isWindows) return;
    final key = '${brightness.name}:${preset.name}';
    if (_lastKey == key) return;
    final palette = preset.paletteFor(brightness);
    try {
      await _channel.invokeMethod<void>('setTitleBarColor', {
        'color': palette.surface.toARGB32(),
        'textColor': palette.text.toARGB32(),
        'borderColor': palette.border.toARGB32(),
        'dark': brightness == Brightness.dark,
      });
      _lastKey = key;
    } catch (_) {
      _lastKey = null;
    }
  }
}
