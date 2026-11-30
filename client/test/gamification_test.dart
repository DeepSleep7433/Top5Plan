import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/gamification/gamification.dart';
import 'package:t5_plan/core/providers.dart';
import 'package:t5_plan/core/settings/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('gamification records points and unlocks first task achievement', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await AppPreferences.load();
    prefs.gamificationSoundEnabled = false;
    final container = ProviderContainer(
      overrides: [appPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final unlocked = await container
        .read(gamificationProvider.notifier)
        .record(GamificationEventType.taskCompleted, entityId: 'task-1');
    expect(unlocked?.id, 'first_task');
    final state = container.read(gamificationProvider);
    expect(state.points, 30);
    expect(state.unlocked, contains('first_task'));
    expect(state.counter('taskCompleted'), 1);
    expect(container.read(appPreferencesProvider).gamificationPoints, 30);
  });
}
