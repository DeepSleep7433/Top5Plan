import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/appearance/appearance.dart';

export '../../core/appearance/appearance.dart' show T5Palette, T5PaletteContext;

/// Whether the current platform should use touch-friendly hit targets.
bool isTouchPlatform() => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

final Map<(Brightness, AppColorPreset, bool, bool), ThemeData> _themeCache = {};

ThemeData buildAppTheme(
  Brightness brightness, {
  bool reduceMotion = false,
  AppColorPreset preset = AppColorPreset.mist,
  bool? touchFriendly,
}) {
  final touch = touchFriendly ?? isTouchPlatform();
  final key = (brightness, preset, reduceMotion, touch);
  return _themeCache.putIfAbsent(
    key,
    () => _createAppTheme(
      brightness,
      reduceMotion: reduceMotion,
      preset: preset,
      touch: touch,
    ),
  );
}

ThemeData _createAppTheme(
  Brightness brightness, {
  required bool reduceMotion,
  required AppColorPreset preset,
  required bool touch,
}) {
  final palette = preset.paletteFor(brightness);
  final scheme = ColorScheme(
    brightness: brightness,
    primary: palette.primary,
    onPrimary: palette.onPrimary,
    primaryContainer: palette.primarySoft,
    onPrimaryContainer: palette.onPrimarySoft,
    secondary: palette.secondary,
    onSecondary: palette.surface,
    secondaryContainer: palette.sunken,
    onSecondaryContainer: palette.text,
    tertiary: palette.warningFg,
    onTertiary: palette.surface,
    tertiaryContainer: palette.warningBg,
    onTertiaryContainer: palette.text,
    error: palette.dangerFg,
    onError: palette.surface,
    errorContainer: palette.dangerBg,
    onErrorContainer: palette.text,
    surface: palette.surface,
    onSurface: palette.text,
    surfaceContainerHighest: palette.sunken,
    surfaceContainerHigh: palette.elevated,
    surfaceContainer: palette.surface,
    onSurfaceVariant: palette.muted,
    outline: palette.border,
    outlineVariant: palette.border.withValues(alpha: 0.72),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: palette.text,
    onInverseSurface: palette.surface,
    inversePrimary: palette.primarySoft,
  );
  final isWindows = !kIsWeb && Platform.isWindows;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.canvas,
    canvasColor: palette.canvas,
    cardColor: palette.surface,
    dividerColor: palette.border,
    fontFamily: isWindows ? 'Microsoft YaHei UI' : null,
    fontFamilyFallback: const [
      'Microsoft YaHei',
      'PingFang SC',
      'Noto Sans CJK SC',
      'Noto Sans SC',
      'Segoe UI',
      'Roboto',
      'sans-serif',
    ],
    visualDensity: touch ? VisualDensity.standard : VisualDensity.compact,
    splashFactory: InkSparkle.splashFactory,
    extensions: <ThemeExtension<dynamic>>[palette],
  );
  final text = base.textTheme
      .apply(bodyColor: palette.text, displayColor: palette.text)
      .copyWith(
        headlineLarge: base.textTheme.headlineLarge?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: palette.text,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: palette.text,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          fontSize: 14,
          height: 1.45,
          color: palette.text,
        ),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          height: 1.35,
          color: palette.muted,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          fontSize: 14,
          height: 1.4,
          color: palette.text,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: palette.text,
        ),
      );
  final buttonMinHeight = touch ? 44.0 : 38.0;
  final iconButtonSize = touch ? 44.0 : 32.0;
  return base.copyWith(
    textTheme: text,
    iconTheme: IconThemeData(color: palette.secondary),
    listTileTheme: ListTileThemeData(
      iconColor: palette.secondary,
      textColor: palette.text,
      selectedColor: palette.onPrimarySoft,
      selectedTileColor: palette.primarySoft,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        iconSize: WidgetStatePropertyAll(touch ? 20 : 18),
        minimumSize: WidgetStatePropertyAll(Size(iconButtonSize, iconButtonSize)),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        tapTargetSize: touch
            ? MaterialTapTargetSize.padded
            : MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.surface,
      foregroundColor: palette.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerTheme: DividerThemeData(
      color: palette.border,
      thickness: 1,
      space: 1,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: palette.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.elevated,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: palette.elevated,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(color: palette.text, fontSize: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: palette.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.elevated,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.inputBg,
      isDense: !touch,
      contentPadding: EdgeInsets.symmetric(
        horizontal: touch ? 12 : 10,
        vertical: touch ? 12 : 9,
      ),
      prefixIconConstraints: BoxConstraints(
        minWidth: touch ? 40 : 32,
        minHeight: touch ? 40 : 32,
      ),
      suffixIconConstraints: BoxConstraints(
        minWidth: touch ? 40 : 32,
        minHeight: touch ? 40 : 32,
      ),
      labelStyle: TextStyle(color: palette.muted, fontSize: 12.5),
      floatingLabelStyle: TextStyle(color: palette.primary, fontSize: 12),
      helperStyle: TextStyle(color: palette.muted, fontSize: 10.5),
      errorStyle: TextStyle(color: palette.dangerFg, fontSize: 10.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: palette.control),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: palette.control.withValues(alpha: 0.78)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: palette.primary, width: 1.5),
      ),
      hintStyle: TextStyle(color: palette.muted, fontSize: 12.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(0, buttonMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
        disabledBackgroundColor: palette.sunken,
        disabledForegroundColor: palette.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(0, buttonMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        foregroundColor: palette.text,
        side: BorderSide(color: palette.control),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: touch ? const Size(44, 44) : null,
        foregroundColor: palette.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: palette.surface,
      selectedColor: palette.primarySoft,
      secondarySelectedColor: palette.primarySoft,
      labelStyle: TextStyle(color: palette.text, fontSize: 12),
      secondaryLabelStyle: TextStyle(color: palette.onPrimarySoft, fontSize: 12),
      side: BorderSide(color: palette.border),
      padding: EdgeInsets.symmetric(horizontal: touch ? 10 : 8, vertical: touch ? 6 : 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onPrimary
            : palette.surface,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.primary
            : palette.control,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.primary
            : palette.surface,
      ),
      checkColor: WidgetStatePropertyAll(palette.onPrimary),
      side: BorderSide(color: palette.control),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.primary,
      linearTrackColor: palette.sunken,
      circularTrackColor: palette.sunken,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(palette.control),
      trackColor: WidgetStatePropertyAll(palette.sunken),
      radius: const Radius.circular(6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface,
      indicatorColor: palette.navSelectedBg,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: palette.navSelectedFg, fontSize: 11),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? palette.navSelectedFg
              : palette.secondary,
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: palette.text,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: TextStyle(color: palette.surface, fontSize: 11),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: palette.elevated,
      contentTextStyle: TextStyle(color: palette.text),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    pageTransitionsTheme: reduceMotion
        ? const PageTransitionsTheme(builders: {
            TargetPlatform.windows: _NoTransitionsBuilder(),
            TargetPlatform.android: _NoTransitionsBuilder(),
          })
        : const PageTransitionsTheme(builders: {
            TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
            TargetPlatform.android: ZoomPageTransitionsBuilder(),
          }),
  );
}

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      child;
}
