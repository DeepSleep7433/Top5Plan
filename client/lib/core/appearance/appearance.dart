import 'package:flutter/material.dart';

enum AppColorPreset {
  mist(
    label: '雾蓝',
    accent: Color(0xFF0A84FF),
    soft: Color(0xFFEAF4FF),
    lightBg: Color(0xFFF3F4F6),
    lightSurface: Color(0xFFFFFFFF),
    darkBg: Color(0xFF181B22),
    darkSurface: Color(0xFF222731),
  ),
  sakura(
    label: '樱粉',
    accent: Color(0xFFD96C93),
    soft: Color(0xFFFBEAF0),
    lightBg: Color(0xFFFAF4F5),
    lightSurface: Color(0xFFFFF9FA),
    darkBg: Color(0xFF211A1F),
    darkSurface: Color(0xFF2C2329),
  ),
  amber(
    label: '暖琥珀',
    accent: Color(0xFFB7791F),
    soft: Color(0xFFFFF4DC),
    lightBg: Color(0xFFF7F3EA),
    lightSurface: Color(0xFFFFFCF5),
    darkBg: Color(0xFF211C17),
    darkSurface: Color(0xFF2C251D),
  );

  const AppColorPreset({
    required this.label,
    required this.accent,
    required this.soft,
    required this.lightBg,
    required this.lightSurface,
    required this.darkBg,
    required this.darkSurface,
  });

  final String label;
  final Color accent;
  final Color soft;
  final Color lightBg;
  final Color lightSurface;
  final Color darkBg;
  final Color darkSurface;

  static AppColorPreset fromName(String? name) => values.firstWhere(
        (e) => e.name == name,
        orElse: () => AppColorPreset.mist,
      );
}
