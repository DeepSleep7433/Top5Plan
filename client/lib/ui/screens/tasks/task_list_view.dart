import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/providers.dart';
import '../../widgets/common.dart';
import 'task_row.dart';

class TaskListView extends ConsumerStatefulWidget {
  const TaskListView({
    super.key,
    required this.query,
    required this.status,
    required this.listId,
    required this.trash,
    required this.limit,
    required this.wide,
    required this.selected,
    required this.selectionMode,
    required this.selectedDetail,
    required this.onToggle,
    required this.onOpen,
    required this.onDetail,
    required this.onCompleted,
    required this.onLoadMore,
  });

  final String query;
  final int? status;
  final String? listId;
  final bool trash;
  final int limit;
  final bool wide;
  final Set<String> selected;
  final bool selectionMode;
  final String? selectedDetail;
  final ValueChanged<Task> onToggle;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onDetail;
  final ValueChanged<Task> onCompleted;
  final VoidCallback onLoadMore;

  @override
  ConsumerState<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends ConsumerState<TaskListView> {
  int _requestedForLimit = 0;

  @override
  void didUpdateWidget(covariant TaskListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query ||
        oldWidget.status != widget.status ||
        oldWidget.listId != widget.listId ||
        oldWidget.trash != widget.trash) {
      _requestedForLimit = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(
      tasksQueryProvider((
        search: widget.query,
        status: widget.status?.toString(),
        listId: widget.listId,
        limit: widget.limit,
        includeDone: true,
        trash: widget.trash,
      )),
    );
    return tasksAsync.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      error: (e, _) => EmptyState(
        icon: Icons.error_outline,
        title: '加载待办失败',
        message: e.toString(),
      ),
      data: (tasks) {
        if (tasks.isEmpty) {
          return EmptyState(
            icon: widget.trash ? Icons.delete_outline : Icons.task_alt,
            title: widget.trash
                ? '回收站为空'
                : (widget.query.isEmpty ? '还没有待办' : '没有匹配的任务'),
            message:
                widget.query.isEmpty && !widget.trash ? '用顶部快速添加，或按 Ctrl+N 新建' : null,
          );
        }
        final order = ref.watch(taskOrderProvider);
        final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
        final visible = [...tasks]..sort((a, b) {
            final ai = rank[a.id];
            final bi = rank[b.id];
            if (ai == null && bi == null) return 0;
            if (ai == null) return 1;
            if (bi == null) return -1;
            return ai.compareTo(bi);
          });

        Widget buildRow(Task t, int i, {int? dragIndex}) => TaskRow(
              key: ValueKey(t.id),
              task: t,
              selected: widget.selectedDetail == t.id,
              checked: widget.selected.contains(t.id),
              selectionMode: widget.selectionMode,
              trash: widget.trash,
              wide: widget.wide,
              dragIndex: dragIndex,
              onToggle: () => widget.onToggle(t),
              onOpen: () => widget.onOpen(t),
              onDetail: () => widget.onDetail(t),
              onCompleted: () => widget.onCompleted(t),
              onRestore: () =>
                  ref.read(taskRepositoryProvider).restoreTaskGroup(t.id),
            );

        final canReorder = !widget.trash && !widget.selectionMode;
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 300 &&
                visible.length >= widget.limit &&
                _requestedForLimit != widget.limit) {
              _requestedForLimit = widget.limit;
              widget.onLoadMore();
            }
            return false;
          },
          child: canReorder
              ? ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                  buildDefaultDragHandles: false,
                  itemCount: visible.length,
                  proxyDecorator: (child, index, animation) => AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) => Material(
                      color: Colors.transparent,
                      elevation: 7 * animation.value,
                      borderRadius: BorderRadius.circular(8),
                      child: child,
                    ),
                  ),
                  onReorder: (oldIndex, newIndex) {
                    final movingDown = newIndex > oldIndex;
                    if (movingDown) newIndex -= 1;
                    if (newIndex < 0 || newIndex >= visible.length) return;
                    final targetIndex = movingDown ? newIndex - 1 : newIndex;
                    if (targetIndex < 0 || targetIndex >= visible.length) return;
                    final active = visible[oldIndex];
                    final target = visible[targetIndex];
                    ref.read(taskOrderProvider.notifier).move(
                          active.id,
                          target.id,
                          after: movingDown,
                          visibleIds: visible.map((t) => t.id),
                        );
                  },
                  itemBuilder: (context, i) => buildRow(visible[i], i, dragIndex: i),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                  itemCount: visible.length,
                  itemBuilder: (context, i) => buildRow(visible[i], i),
                ),
        );
      },
    );
  }
}
