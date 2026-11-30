import 'package:flutter/material.dart';

/// Shared compact-professional design tokens. Roll out page by page rather
/// than rewriting every screen at once.
class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 10;
  static const double xl = 12;
}

class AppDurations {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration medium = Duration(milliseconds: 180);
  static const Duration page = Duration(milliseconds: 220);
}

class AppSizes {
  static const double sidebarWidth = 184;
  static const double statusBarHeight = 32;
  static const double listRowHeight = 36;
  static const double desktopContentMaxWidth = 1180;
}
