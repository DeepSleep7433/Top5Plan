import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:t5_plan/core/appearance/appearance.dart';
import 'package:t5_plan/ui/theme/app_theme.dart';

void main() {
  test('buildAppTheme caches ThemeData per configuration', () {
    final a = buildAppTheme(
      Brightness.light,
      preset: AppColorPreset.mist,
      reduceMotion: false,
      touchFriendly: false,
    );
    final b = buildAppTheme(
      Brightness.light,
      preset: AppColorPreset.mist,
      reduceMotion: false,
      touchFriendly: false,
    );
    final dark = buildAppTheme(
      Brightness.dark,
      preset: AppColorPreset.mist,
      reduceMotion: false,
      touchFriendly: false,
    );
    expect(identical(a, b), isTrue);
    expect(identical(a, dark), isFalse);
  });

  test('touch-friendly theme uses larger hit targets than desktop theme', () {
    final desktop = buildAppTheme(Brightness.light, touchFriendly: false);
    final touch = buildAppTheme(Brightness.light, touchFriendly: true);

    expect(desktop.visualDensity, VisualDensity.compact);
    expect(touch.visualDensity, VisualDensity.standard);
    expect(
      desktop.iconButtonTheme.style?.minimumSize?.resolve({}),
      const Size(32, 32),
    );
    expect(
      touch.iconButtonTheme.style?.minimumSize?.resolve({}),
      const Size(44, 44),
    );
  });

  testWidgets('per-page light and dark themes remain isolated in one tree',
      (tester) async {
    Color? lightPrimary;
    Color? darkPrimary;
    Color? lightSurface;
    Color? darkSurface;

    final lightTheme = buildAppTheme(
      Brightness.light,
      preset: AppColorPreset.mist,
      touchFriendly: false,
    );
    final darkTheme = buildAppTheme(
      Brightness.dark,
      preset: AppColorPreset.sakura,
      touchFriendly: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        darkTheme: darkTheme,
        home: Row(
          children: [
            Theme(
              data: lightTheme,
              child: Builder(builder: (context) {
                lightPrimary = context.palette.primary;
                lightSurface = context.palette.surface;
                return const SizedBox.shrink();
              }),
            ),
            Theme(
              data: darkTheme,
              child: Builder(builder: (context) {
                darkPrimary = context.palette.primary;
                darkSurface = context.palette.surface;
                return const SizedBox.shrink();
              }),
            ),
          ],
        ),
      ),
    );

    expect(lightPrimary, AppColorPreset.mist.light.primary);
    expect(lightSurface, AppColorPreset.mist.light.surface);
    expect(darkPrimary, AppColorPreset.sakura.dark.primary);
    expect(darkSurface, AppColorPreset.sakura.dark.surface);
  });
}
