import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common.dart';

class TaskBoardView extends ConsumerWidget {
  const TaskBoardView({
    super.key,
    required this.query,
    required this.listId,
    required this.wide,
    required this.onOpen,
    required this.onSelected,
    required this.onStatus,
  });

  final String query;
  final String? listId;
  final bool wide;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onSelected;
  final void Function(Task, TaskStatus) onStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(
      tasksQueryProvider((
        search: query,
        status: null,
        listId: listId,
        limit: 500,
        includeDone: true,
        trash: false,
      )),
    );
    return tasksAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => EmptyState(
        icon: Icons.error_outline,
        title: '看板加载失败',
        message: e.toString(),
      ),
      data: (tasks) => LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 850;
          final colWidth = compact ? 280.0 : (constraints.maxWidth - 72) / 3;
          final colHeight = (constraints.maxHeight - 24).clamp(200.0, double.infinity);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < TaskStatus.values.length; i++) ...[
                  SizedBox(
                    width: colWidth,
                    height: colHeight,
                    child: _BoardColumn(
                      status: TaskStatus.values[i],
                      tasks: tasks
                          .where((t) => t.status == TaskStatus.values[i].value)
                          .toList(),
                      compact: compact,
                      wide: wide,
                      onOpen: onOpen,
                      onSelected: onSelected,
                      onStatus: onStatus,
                    ),
                  ),
                  if (i < TaskStatus.values.length - 1) const SizedBox(width: 12),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BoardColumn extends StatelessWidget {
  const _BoardColumn({
    required this.status,
    required this.tasks,
    required this.compact,
    required this.wide,
    required this.onOpen,
    required this.onSelected,
    required this.onStatus,
  });

  final TaskStatus status;
  final List<Task> tasks;
  final bool compact;
  final bool wide;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onSelected;
  final void Function(Task, TaskStatus) onStatus;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return DragTarget<Task>(
      onAcceptWithDetails: (details) => onStatus(details.data, status),
      builder: (context, candidate, rejected) {
        return AnimatedContainer(
          duration: reduceMotion ? Duration.zero : AppDurations.fast,
          decoration: BoxDecoration(
            color: candidate.isNotEmpty
                ? palette.primarySoft.withValues(alpha: 0.6)
                : Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: candidate.isNotEmpty
                  ? palette.primary.withValues(alpha: 0.5)
                  : Colors.transparent,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    switch (status) {
                      TaskStatus.todo => Icons.radio_button_unchecked,
                      TaskStatus.doing => Icons.timelapse,
                      TaskStatus.done => Icons.check_circle_outline,
                    },
                    size: 16,
                    color: status == TaskStatus.doing
                        ? palette.primary
                        : palette.muted,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    status.label,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const Spacer(),
                  Text(
                    '${tasks.length}',
                    style: TextStyle(fontSize: 11, color: palette.muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: tasks.isEmpty
                    ? Center(
                        child: Text(
                          '拖动任务到这里',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: palette.muted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          final task = tasks[index];
                          final card = _BoardCard(
                            task: task,
                            wide: wide,
                            onOpen: onOpen,
                            onSelected: onSelected,
                          );
                          return Draggable<Task>(
                            data: task,
                            feedback: Material(
                              elevation: 8,
                              borderRadius: BorderRadius.circular(9),
                              child: Container(
                                width: compact ? 250 : 300,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  task.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            childWhenDragging: Opacity(opacity: 0.35, child: card),
                            child: card,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BoardCard extends ConsumerWidget {
  const _BoardCard({
    required this.task,
    required this.wide,
    required this.onOpen,
    required this.onSelected,
  });

  final Task task;
  final bool wide;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final clock = ref.watch(clockProvider);
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        onTap: () => wide ? onSelected(task) : onOpen(task),
        onDoubleTap: wide ? () => onOpen(task) : null,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  PriorityDot(TaskPriority.fromValue(task.priority)),
                  if (task.dueDate != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      friendlyDate(task.dueDate, clock: clock),
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
                    ),
                  ],
                  const Spacer(),
                  if (task.recurrence != null)
                    Icon(Icons.repeat, size: 13, color: palette.muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
