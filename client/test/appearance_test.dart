import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/appearance/appearance.dart';
import 'package:t5_plan/core/settings/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('appearance preferences persist color preset and page wallpaper', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await AppPreferences.load();
    prefs.colorPreset = 'sakura';
    prefs.wallpaperGlobal = r'C:\walls\default.png';
    prefs.setWallpaperForPage('tasks', r'C:\walls\tasks.png');
    prefs.setPageThemeMode('today', 'dark');
    prefs.setPageThemeMode('tasks', 'system');
    expect(prefs.colorPreset, 'sakura');
    expect(prefs.wallpaperForPage('tasks'), r'C:\walls\tasks.png');
    expect(prefs.wallpaperForPage('today'), r'C:\walls\default.png');
    expect(prefs.pageThemeModes['today'], 'dark');
    expect(prefs.pageThemeModes['tasks'], 'system');
    expect(AppColorPreset.fromName('sakura'), AppColorPreset.sakura);
    expect(AppColorPreset.fromName('unknown'), AppColorPreset.mist);
  });
}
