import 'package:flutter/material.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class DueCard extends StatelessWidget {
  const DueCard({
    super.key,
    required this.todayDate,
    required this.tasks,
    required this.focusedIds,
    required this.onCompleted,
    required this.onOpen,
    required this.onCreate,
    required this.onViewAll,
  });

  final String todayDate;
  final List<Task> tasks;
  final Set<String> focusedIds;
  final ValueChanged<Task> onCompleted;
  final ValueChanged<Task> onOpen;
  final VoidCallback onCreate;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final remaining = tasks.where((t) => !focusedIds.contains(t.id)).toList();
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '到期与逾期',
            subtitle: '${remaining.length} 项未完成',
            trailing: IconButton(
              onPressed: onCreate,
              icon: const Icon(Icons.add, size: 19),
              tooltip: '新建待办',
            ),
          ),
          const SizedBox(height: 6),
          if (remaining.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  '今天没有额外的到期任务',
                  style: TextStyle(fontSize: 12.5, color: palette.muted),
                ),
              ),
            )
          else
            for (final task in remaining.take(8))
              _DueRow(
                todayDate: todayDate,
                task: task,
                onCompleted: () => onCompleted(task),
                onOpen: () => onOpen(task),
              ),
          if (remaining.length > 8)
            TextButton(
              onPressed: onViewAll,
              child: Text('还有 ${remaining.length - 8} 项，前往待办查看'),
            ),
        ],
      ),
    );
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({
    required this.todayDate,
    required this.task,
    required this.onCompleted,
    required this.onOpen,
  });

  final String todayDate;
  final Task task;
  final VoidCallback onCompleted;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final overdue =
        task.dueDate != null && task.dueDate!.compareTo(todayDate) < 0;
    return Row(
      children: [
        TaskCheck(done: false, onChanged: (_) => onCompleted()),
        PriorityDot(TaskPriority.fromValue(task.priority)),
        const SizedBox(width: 6),
        Expanded(
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
          ),
        ),
        if (task.dueDate != null)
          Text(
            overdue ? '逾期' : (task.dueTime ?? '今天'),
            style: TextStyle(
              fontSize: 11,
              color: overdue ? palette.dangerFg : palette.muted,
              fontWeight: overdue ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
      ],
    );
  }
}
