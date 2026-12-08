import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common.dart';

String recurrenceLabel(String? r) => switch (r) {
      'daily' => '每天',
      'weekly' => '每周',
      'monthly' => '每月',
      _ => '',
    };

class TaskRow extends ConsumerStatefulWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.selected,
    required this.checked,
    required this.selectionMode,
    required this.trash,
    required this.wide,
    this.dragIndex,
    required this.onToggle,
    required this.onOpen,
    required this.onDetail,
    required this.onCompleted,
    required this.onRestore,
  });

  final Task task;
  final bool selected;
  final bool checked;
  final bool selectionMode;
  final bool trash;
  final bool wide;
  final int? dragIndex;
  final VoidCallback onToggle;
  final VoidCallback onOpen;
  final VoidCallback onDetail;
  final VoidCallback onCompleted;
  final VoidCallback onRestore;

  @override
  ConsumerState<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends ConsumerState<TaskRow> {
  bool _hovered = false;

  Future<void> _delete() async {
    final repo = ref.read(taskRepositoryProvider);
    await repo.deleteTaskGroup(widget.task.id);
    if (!mounted) return;
    showTopNotice(
      context,
      '已移到回收站：${widget.task.title}',
      actionLabel: '撤销',
      onAction: () => repo.restoreTaskGroup(widget.task.id),
    );
  }

  Future<void> _archive() async {
    final repo = ref.read(taskRepositoryProvider);
    await repo.archiveTasks([widget.task.id]);
    if (!mounted) return;
    showTopNotice(
      context,
      '已归档：${widget.task.title}',
      actionLabel: '撤销',
      onAction: () => repo.unarchiveTasks([widget.task.id]),
    );
  }

  Future<void> _handleMenuAction(String value) async {
    switch (value) {
      case 'edit':
        widget.onOpen();
      case 'complete':
        widget.onCompleted();
      case 'doing':
        await ref
            .read(taskRepositoryProvider)
            .setTaskStatus(widget.task.id, TaskStatus.doing);
      case 'archive':
        await _archive();
      case 'delete':
        await _delete();
    }
  }

  Future<void> _showContextMenu(Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        const PopupMenuItem(value: 'edit', child: Text('编辑')),
        if (widget.task.status != TaskStatus.done.value)
          const PopupMenuItem(value: 'complete', child: Text('完成')),
        if (widget.task.status == TaskStatus.todo.value)
          const PopupMenuItem(value: 'doing', child: Text('标记进行中')),
        const PopupMenuItem(value: 'archive', child: Text('归档')),
        const PopupMenuItem(value: 'delete', child: Text('移到回收站')),
      ],
    );
    if (selected == null || !mounted) return;
    await _handleMenuAction(selected);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final clock = ref.watch(clockProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final touch = isTouchPlatform() || !widget.wide;
    final task = widget.task;
    final status = TaskStatus.fromValue(task.status);
    final done = status == TaskStatus.done;
    final selected = widget.selected && widget.wide;
    final hover = !touch && _hovered && !widget.selectionMode && !widget.trash;
    final animDuration = reduceMotion ? Duration.zero : AppDurations.fast;

    return MouseRegion(
      onEnter: touch ? null : (_) => setState(() => _hovered = true),
      onExit: touch ? null : (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onSecondaryTapDown:
            touch ? null : (details) => _showContextMenu(details.globalPosition),
        child: AnimatedContainer(
          duration: animDuration,
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: selected
                ? palette.primarySoft.withValues(alpha: 0.65)
                : hover
                    ? palette.hover.withValues(alpha: 0.65)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: InkWell(
            onTap: widget.selectionMode
                ? widget.onToggle
                : (widget.wide ? widget.onDetail : widget.onOpen),
            onDoubleTap: widget.wide ? widget.onOpen : null,
            onLongPress: !widget.trash && !widget.selectionMode
                ? widget.onToggle
                : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 7,
                vertical: touch ? 5 : 2,
              ),
              child: Row(
                children: [
                  if (widget.dragIndex != null &&
                      !widget.trash &&
                      !widget.selectionMode)
                    ReorderableDragStartListener(
                      index: widget.dragIndex!,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Container(
                          width: touch ? 28 : 22,
                          height: touch ? 36 : 30,
                          margin: const EdgeInsets.only(right: 5),
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant
                                    .withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                          child: Icon(
                            Icons.drag_indicator,
                            size: 15,
                            color: palette.muted.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    ),
                  if (widget.selectionMode)
                    Checkbox(
                      value: widget.checked,
                      onChanged: (_) => widget.onToggle(),
                      visualDensity:
                          touch ? VisualDensity.standard : VisualDensity.compact,
                    )
                  else if (!widget.trash)
                    TaskCheck(done: done, onChanged: (_) => widget.onCompleted())
                  else
                    const SizedBox(width: 30),
                  PriorityDot(TaskPriority.fromValue(task.priority)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            decoration: done ? TextDecoration.lineThrough : null,
                            color: done ? palette.muted : null,
                          ),
                        ),
                        if (task.dueDate != null ||
                            task.recurrence != null ||
                            task.notes.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Text(
                              [
                                if (task.dueDate != null)
                                  '${friendlyDate(task.dueDate, clock: clock)}'
                                      '${task.dueTime == null ? '' : ' ${task.dueTime}'}',
                                if (task.recurrence != null)
                                  recurrenceLabel(task.recurrence),
                                if (task.notes.isNotEmpty)
                                  task.notes.replaceAll('\n', ' '),
                              ].where((s) => s.isNotEmpty).join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: palette.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (status == TaskStatus.doing)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: StatusPill(label: '进行中', color: palette.primary),
                    ),
                  if (widget.trash)
                    TextButton(
                      onPressed: widget.onRestore,
                      child: const Text('恢复'),
                    )
                  else if (widget.selectionMode)
                    const SizedBox(width: 4)
                  else if (touch)
                    PopupMenuButton<String>(
                      tooltip: '更多操作',
                      icon: const Icon(Icons.more_vert, size: 18),
                      onSelected: _handleMenuAction,
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'edit', child: Text('编辑')),
                        if (!done)
                          const PopupMenuItem(value: 'complete', child: Text('完成')),
                        if (status == TaskStatus.todo)
                          const PopupMenuItem(
                            value: 'doing',
                            child: Text('标记进行中'),
                          ),
                        const PopupMenuItem(value: 'archive', child: Text('归档')),
                        const PopupMenuItem(value: 'delete', child: Text('移到回收站')),
                      ],
                    )
                  else
                    SizedBox(
                      width: 86,
                      child: AnimatedOpacity(
                        opacity: hover ? 1 : 0,
                        duration: animDuration,
                        child: IgnorePointer(
                          ignoring: !hover,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _RowIconButton(
                                icon: Icons.delete_outline,
                                tooltip: '移到回收站',
                                color: palette.dangerFg,
                                onPressed: _delete,
                              ),
                              _RowIconButton(
                                icon: Icons.archive_outlined,
                                tooltip: '归档',
                                onPressed: _archive,
                              ),
                              PopupMenuButton<String>(
                                tooltip: '更多操作',
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.more_horiz, size: 18),
                                onSelected: _handleMenuAction,
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('编辑'),
                                  ),
                                  if (!done)
                                    const PopupMenuItem(
                                      value: 'complete',
                                      child: Text('完成'),
                                    ),
                                  if (status == TaskStatus.todo)
                                    const PopupMenuItem(
                                      value: 'doing',
                                      child: Text('标记进行中'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RowIconButton extends StatelessWidget {
  const _RowIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      tooltip: tooltip,
      color: color,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      visualDensity: VisualDensity.compact,
    );
  }
}
