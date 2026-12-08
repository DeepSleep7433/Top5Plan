import 'package:flutter/material.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../theme/app_theme.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common.dart';

class FocusCard extends StatelessWidget {
  const FocusCard({
    super.key,
    required this.date,
    required this.tasks,
    required this.loading,
    required this.onPick,
    required this.onCompleted,
    required this.onRemove,
    required this.onOpen,
    required this.onReorder,
  });

  final String date;
  final List<Task> tasks;
  final bool loading;
  final VoidCallback onPick;
  final ValueChanged<Task> onCompleted;
  final ValueChanged<String> onRemove;
  final ValueChanged<Task> onOpen;
  final ReorderCallback onReorder;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SectionCard(
      color: palette.primarySoft.withValues(alpha: 0.28),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Icons.center_focus_strong_outlined,
                  size: 18,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今日重点',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      '今天最重要的内容，最多 5 项；不自动占满',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              Text(
                '${tasks.length} / 5',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: tasks.length >= 5 ? null : onPick,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('选择'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (tasks.isEmpty)
            InkWell(
              onTap: onPick,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: palette.primarySoft.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Icon(Icons.filter_alt_outlined,
                        color: palette.onPrimarySoft, size: 22),
                    const SizedBox(height: 6),
                    Text(
                      '选择今天真正重要的 1–5 件事',
                      style: TextStyle(
                          fontSize: 12.5, color: palette.onPrimarySoft),
                    ),
                  ],
                ),
              ),
            )
          else
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: true,
              onReorder: onReorder,
              children: [
                for (var i = 0; i < tasks.length; i++)
                  _FocusRow(
                    key: ValueKey(tasks[i].id),
                    index: i,
                    task: tasks[i],
                    onCompleted: () => onCompleted(tasks[i]),
                    onRemove: () => onRemove(tasks[i].id),
                    onOpen: () => onOpen(tasks[i]),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _FocusRow extends StatelessWidget {
  const _FocusRow({
    super.key,
    required this.index,
    required this.task,
    required this.onCompleted,
    required this.onRemove,
    required this.onOpen,
  });

  final int index;
  final Task task;
  final VoidCallback onCompleted;
  final VoidCallback onRemove;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final done = task.status == TaskStatus.done.value;
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color:
                Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 11,
                color: palette.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TaskCheck(done: done, onChanged: (_) => onCompleted()),
          PriorityDot(TaskPriority.fromValue(task.priority)),
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    decoration: done ? TextDecoration.lineThrough : null,
                    color: done ? palette.muted : null,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 15),
            tooltip: '移出今日重点',
          ),
        ],
      ),
    );
  }
}
