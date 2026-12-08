import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/workflow/workflow_step.dart';
import '../../theme/app_theme.dart';

class WorkflowEditorDialog extends ConsumerStatefulWidget {
  const WorkflowEditorDialog({super.key});

  @override
  ConsumerState<WorkflowEditorDialog> createState() =>
      _WorkflowEditorDialogState();
}

class _WorkflowEditorDialogState extends ConsumerState<WorkflowEditorDialog> {
  Future<void> _editStep(WorkflowStepConfig? step) async {
    final title = TextEditingController(text: step?.title ?? '');
    var action = step?.action ?? WorkflowAction.tasks;
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            title: Text(step == null ? '添加流程步骤' : '修改流程步骤'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: '步骤名称'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<WorkflowAction>(
                    initialValue: action,
                    decoration: const InputDecoration(labelText: '点击后进入'),
                    items: [
                      for (final value in WorkflowAction.values)
                        DropdownMenuItem(value: value, child: Text(value.label)),
                    ],
                    onChanged: (value) => setLocal(() => action = value ?? action),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  if (title.text.trim().isEmpty) return;
                  Navigator.pop(context, true);
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      );
      if (result == true) {
        if (step == null) {
          ref.read(workflowStepsProvider.notifier).add(
                title: title.text,
                action: action,
              );
        } else {
          ref.read(workflowStepsProvider.notifier).update(
                step.id,
                title: title.text,
                action: action,
              );
        }
      }
    } finally {
      title.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final steps = ref.watch(workflowStepsProvider);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 10, 10),
              child: Row(
                children: [
                  Icon(Icons.route_outlined, size: 20, color: palette.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('自定义今日流程',
                            style: Theme.of(context).textTheme.titleLarge),
                        Text(
                          '拖动排序，添加、修改或删除步骤；至少保留一步',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: palette.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 19),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.all(16),
                buildDefaultDragHandles: false,
                itemCount: steps.length,
                onReorder: ref.read(workflowStepsProvider.notifier).reorder,
                itemBuilder: (context, index) {
                  final step = steps[index];
                  return Card(
                    key: ValueKey(step.id),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(step.title),
                      subtitle: Text('点击后进入：${step.action.label}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _editStep(step),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            tooltip: '修改',
                          ),
                          IconButton(
                            onPressed: steps.length <= 1
                                ? null
                                : () => ref
                                    .read(workflowStepsProvider.notifier)
                                    .remove(step.id),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            tooltip: steps.length <= 1 ? '至少保留一个步骤' : '删除',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        ref.read(workflowStepsProvider.notifier).resetDefaults(),
                    icon: const Icon(Icons.restore, size: 17),
                    label: const Text('恢复默认'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => _editStep(null),
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('添加步骤'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
