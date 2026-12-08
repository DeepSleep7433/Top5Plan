import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'task_row.dart';

class TaskDetailPane extends ConsumerWidget {
  const TaskDetailPane({
    super.key,
    required this.taskId,
    required this.onClose,
    required this.onEdit,
    required this.onCompleted,
  });

  final String taskId;
  final VoidCallback onClose;
  final ValueChanged<Task> onEdit;
  final ValueChanged<Task> onCompleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clock = ref.watch(clockProvider);
    final taskAsync = ref.watch(taskByIdProvider(taskId));
    return taskAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => EmptyState(
        icon: Icons.error_outline,
        title: '加载详情失败',
        message: e.toString(),
      ),
      data: (task) {
        if (task == null) {
          return const EmptyState(icon: Icons.task_alt, title: '任务不存在');
        }
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('任务详情',
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: '关闭详情',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(task.title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 10),
            if (task.notes.isNotEmpty)
              Text(task.notes, style: const TextStyle(fontSize: 13, height: 1.5)),
            const SizedBox(height: 16),
            _DetailLine(
              icon: Icons.circle_outlined,
              text: TaskStatus.fromValue(task.status).label,
            ),
            _DetailLine(
              icon: Icons.flag_outlined,
              text: '优先级：${TaskPriority.fromValue(task.priority).label}',
            ),
            _DetailLine(
              icon: Icons.event_outlined,
              text: task.dueDate == null
                  ? '无截止日期'
                  : '${friendlyDate(task.dueDate, withWeekday: true, clock: clock)}'
                      '${task.dueTime == null ? '' : ' ${task.dueTime}'}',
            ),
            if (task.recurrence != null)
              _DetailLine(
                icon: Icons.repeat,
                text: '重复：${recurrenceLabel(task.recurrence).isEmpty ? task.recurrence : recurrenceLabel(task.recurrence)}',
              ),
            if (task.reminderAt != null)
              _DetailLine(
                icon: Icons.notifications_none,
                text: '提醒：${clock.formatDateTime(task.reminderAt!)}',
              ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => onCompleted(task),
                    child: Text(task.status == 2 ? '重新打开' : '完成'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => onEdit(task),
                  child: const Text('编辑'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: context.palette.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}
