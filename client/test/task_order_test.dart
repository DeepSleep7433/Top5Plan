import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/providers.dart';
import 'package:t5_plan/core/settings/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('manual task order moves relative to a target across filters', () async {
    SharedPreferences.setMockInitialValues({
      'task_manual_order': ['a', 'b', 'c', 'd'],
    });
    final prefs = await AppPreferences.load();
    final container = ProviderContainer(
      overrides: [appPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final notifier = container.read(taskOrderProvider.notifier);
    notifier.move('d', 'b', after: false);
    expect(container.read(taskOrderProvider), ['a', 'd', 'b', 'c']);
    notifier.ensureIds(['e']);
    expect(container.read(taskOrderProvider), ['a', 'd', 'b', 'c', 'e']);
  });
}
