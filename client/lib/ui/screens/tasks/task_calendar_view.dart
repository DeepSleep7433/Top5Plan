import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';

class TaskCalendarView extends ConsumerWidget {
  const TaskCalendarView({
    super.key,
    required this.weekView,
    required this.anchorDate,
    required this.onViewChanged,
    required this.onAnchorChanged,
    required this.onOpen,
    required this.onReschedule,
  });

  final bool weekView;
  final DateTime anchorDate;
  final ValueChanged<bool> onViewChanged;
  final ValueChanged<DateTime> onAnchorChanged;
  final ValueChanged<Task> onOpen;
  final void Function(Task, String) onReschedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final clock = ref.watch(clockProvider);

    final DateTime rangeStart;
    final DateTime rangeEnd;
    final DateTime weekStart = _startOfWeek(anchorDate);
    if (weekView) {
      rangeStart = weekStart;
      rangeEnd = weekStart.add(const Duration(days: 6));
    } else {
      final first = DateTime(anchorDate.year, anchorDate.month, 1);
      rangeStart = first.subtract(Duration(days: first.weekday - 1));
      rangeEnd = rangeStart.add(const Duration(days: 41));
    }

    final tasksAsync = ref.watch(
      tasksInRangeProvider((
        startDate: businessDateOf(rangeStart),
        endDate: businessDateOf(rangeEnd),
      )),
    );

    final tasks = tasksAsync.value ?? const <Task>[];
    final byDay = <String, List<Task>>{};
    for (final t in tasks) {
      if (t.dueDate != null) byDay.putIfAbsent(t.dueDate!, () => []).add(t);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 2, 24, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: weekView ? '上一周' : '上一月',
                onPressed: () => onAnchorChanged(
                  weekView
                      ? weekStart.subtract(const Duration(days: 7))
                      : DateTime(anchorDate.year, anchorDate.month - 1, 1),
                ),
                icon: const Icon(Icons.chevron_left, size: 18),
              ),
              Flexible(
                child: Text(
                  weekView
                      ? '${weekStart.month}月${weekStart.day}日 – ${rangeEnd.month}月${rangeEnd.day}日'
                      : '${anchorDate.year} 年 ${anchorDate.month} 月',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: weekView ? '下一周' : '下一月',
                onPressed: () => onAnchorChanged(
                  weekView
                      ? weekStart.add(const Duration(days: 7))
                      : DateTime(anchorDate.year, anchorDate.month + 1, 1),
                ),
                icon: const Icon(Icons.chevron_right, size: 18),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  final now = clock.now();
                  onAnchorChanged(DateTime(now.year, now.month, now.day));
                },
                child: const Text('今天'),
              ),
              const Spacer(),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('月')),
                  ButtonSegment(value: true, label: Text('周')),
                ],
                selected: {weekView},
                showSelectedIcon: false,
                onSelectionChanged: (v) => onViewChanged(v.first),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: weekView
                ? _WeekGrid(
                    start: weekStart,
                    todayKey: today,
                    byDay: byDay,
                    onOpen: onOpen,
                    onReschedule: onReschedule,
                  )
                : _MonthGrid(
                    month: anchorDate,
                    gridStart: rangeStart,
                    todayKey: today,
                    byDay: byDay,
                    onOpen: onOpen,
                    onReschedule: onReschedule,
                  ),
          ),
        ),
      ],
    );
  }

  static DateTime _startOfWeek(DateTime d) {
    final local = DateTime(d.year, d.month, d.day);
    return local.subtract(Duration(days: local.weekday - 1));
  }
}

class _CalendarTaskChip extends StatelessWidget {
  const _CalendarTaskChip({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final done = task.status == TaskStatus.done.value;
    final color = done ? palette.muted : palette.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        task.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9.5,
          color: color,
          decoration: done ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.gridStart,
    required this.todayKey,
    required this.byDay,
    required this.onOpen,
    required this.onReschedule,
  });

  final DateTime month;
  final DateTime gridStart;
  final String todayKey;
  final Map<String, List<Task>> byDay;
  final ValueChanged<Task> onOpen;
  final void Function(Task, String) onReschedule;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return Column(
      children: [
        Row(
          children: [
            for (final w in weekdays)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    w,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: palette.muted),
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 5,
              mainAxisSpacing: 5,
              childAspectRatio: 1.15,
            ),
            itemCount: 42,
            itemBuilder: (context, i) {
              final date = gridStart.add(Duration(days: i));
              final key = businessDateOf(date);
              final tasks = byDay[key] ?? const [];
              final inMonth =
                  date.month == month.month && date.year == month.year;
              final isToday = key == todayKey;
              return DragTarget<Task>(
                onAcceptWithDetails: (d) => onReschedule(d.data, key),
                builder: (context, candidate, rejected) => Container(
                  decoration: BoxDecoration(
                    color: isToday
                        ? palette.primarySoft
                        : inMonth
                            ? Theme.of(context).colorScheme.surface
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: candidate.isNotEmpty || isToday
                          ? palette.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: LayoutBuilder(
                    builder: (context, cellConstraints) {
                      final availableForChips = cellConstraints.maxHeight - 20;
                      final maxChips = availableForChips <= 14
                          ? 0
                          : ((availableForChips - 12) / 17).floor().clamp(1, 3);
                      final shown = tasks.take(maxChips).toList();
                      final overflowCount = tasks.length - shown.length;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${date.day}',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  isToday ? FontWeight.w700 : FontWeight.w500,
                              color: isToday
                                  ? palette.onPrimarySoft
                                  : inMonth
                                      ? null
                                      : palette.muted.withValues(alpha: 0.55),
                            ),
                          ),
                          const SizedBox(height: 1),
                          for (final t in shown)
                            Draggable<Task>(
                              data: t,
                              feedback: Material(
                                color: Colors.transparent,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: palette.primary,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    t.title,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: palette.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: _CalendarTaskChip(task: t),
                              ),
                              child: GestureDetector(
                                onTap: () => onOpen(t),
                                child: _CalendarTaskChip(task: t),
                              ),
                            ),
                          if (overflowCount > 0 && availableForChips >= 12)
                            Text(
                              '+$overflowCount',
                              maxLines: 1,
                              style: TextStyle(fontSize: 9, color: palette.muted),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    required this.start,
    required this.todayKey,
    required this.byDay,
    required this.onOpen,
    required this.onReschedule,
  });

  final DateTime start;
  final String todayKey;
  final Map<String, List<Task>> byDay;
  final ValueChanged<Task> onOpen;
  final void Function(Task, String) onReschedule;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 720;

        Widget dayColumn(int i) {
          final date = start.add(Duration(days: i));
          final key = businessDateOf(date);
          final isToday = key == todayKey;
          final tasks = byDay[key] ?? const [];
          return DragTarget<Task>(
            onAcceptWithDetails: (d) => onReschedule(d.data, key),
            builder: (context, candidate, rejected) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: candidate.isNotEmpty
                    ? palette.primarySoft
                    : Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isToday
                      ? palette.primary
                      : Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${weekdays[i]} ${date.month}/${date.day}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isToday ? palette.primary : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: tasks.length,
                      itemBuilder: (context, idx) {
                        final t = tasks[idx];
                        return Draggable<Task>(
                          data: t,
                          feedback: Material(
                            color: Colors.transparent,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(t.title,
                                    style: const TextStyle(fontSize: 11)),
                              ),
                            ),
                          ),
                          childWhenDragging: Opacity(
                            opacity: 0.35,
                            child: Card(
                              margin: const EdgeInsets.only(bottom: 5),
                              child: Padding(
                                padding: const EdgeInsets.all(7),
                                child: Text(
                                  t.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                          child: Card(
                            margin: const EdgeInsets.only(bottom: 5),
                            child: InkWell(
                              onTap: () => onOpen(t),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.all(7),
                                child: Text(
                                  t.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (narrow) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 7; i++)
                  SizedBox(width: 152, child: dayColumn(i)),
              ],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < 7; i++) Expanded(child: dayColumn(i)),
          ],
        );
      },
    );
  }
}
