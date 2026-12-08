import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/providers.dart';
import 'package:t5_plan/core/settings/preferences.dart';
import 'package:t5_plan/core/time/account_clock.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeClock extends AccountClock {
  _FakeClock(this._now) : super('Asia/Shanghai');

  tz.TZDateTime _now;

  void setNow(tz.TZDateTime value) => _now = value;

  @override
  tz.TZDateTime now() => _now;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tzdata.initializeTimeZones);

  test('CurrentDayNotifier updates todayProvider when date rolls over', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await AppPreferences.load();
    final shanghai = tz.getLocation('Asia/Shanghai');
    final fakeClock = _FakeClock(tz.TZDateTime(shanghai, 2026, 12, 7, 23, 59, 50));

    final container = ProviderContainer(
      overrides: [
        appPreferencesProvider.overrideWithValue(prefs),
        clockProvider.overrideWithValue(fakeClock),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(todayProvider), '2026-12-07');
    expect(fakeClock.timeUntilNextDay(), const Duration(seconds: 11));

    fakeClock.setNow(tz.TZDateTime(shanghai, 2026, 12, 8, 0, 0, 2));
    container.read(currentDayProvider.notifier).refreshIfChanged();
    expect(container.read(todayProvider), '2026-12-08');
  });
}
