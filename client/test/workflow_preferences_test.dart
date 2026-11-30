import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:t5_plan/core/providers.dart';
import 'package:t5_plan/core/settings/preferences.dart';
import 'package:t5_plan/core/workflow/workflow_step.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('workflow steps persist, reorder and reset to defaults', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await AppPreferences.load();
    final container = ProviderContainer(
      overrides: [appPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(workflowStepsProvider), hasLength(4));
    final notifier = container.read(workflowStepsProvider.notifier);
    notifier.add(title: '专注', action: WorkflowAction.focusTimer);
    expect(container.read(workflowStepsProvider).last.title, '专注');

    final added = container.read(workflowStepsProvider).last;
    notifier.update(added.id, title: '深度工作', action: WorkflowAction.focusTimer);
    expect(container.read(workflowStepsProvider).last.title, '深度工作');

    notifier.reorder(3, 0);
    expect(container.read(workflowStepsProvider).first.title, '复盘');

    notifier.remove(added.id);
    expect(container.read(workflowStepsProvider), hasLength(4));

    final reloaded = await AppPreferences.load();
    expect(reloaded.workflowSteps.first.title, '复盘');
    expect(reloaded.workflowSteps, hasLength(4));

    notifier.resetDefaults();
    expect(container.read(workflowStepsProvider).first.title, '问题箱');
    expect(container.read(workflowStepsProvider), hasLength(4));
  });
}
