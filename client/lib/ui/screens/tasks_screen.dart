import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;

import '../../core/db/database.dart';
import '../../core/models/domain.dart';
import '../../core/providers.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/common.dart';
import '../widgets/task_editor.dart';
import '../widgets/task_picker.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});
  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  String _query = '';
  int _view = 0;
  int? _statusFilter;
  String? _listFilter;
  bool _trash = false;
  bool _selectionMode = false;
  Set<String> _selected = {};
  String? _detailId;
  int _limit = 120;
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _weekView = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(taskOrderProvider.notifier).ensureLoaded());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            openTaskEditor(context, ref),
        const SingleActivator(LogicalKeyboardKey.slash): () => _searchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            FocusScope.of(context).nextFocus(),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            FocusScope.of(context).previousFocus(),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_selectionMode) {
            setState(() {
              _selectionMode = false;
              _selected.clear();
            });
          } else {
            setState(() => _detailId = null);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            _header(context),
            _toolbar(context),
            if (_selectionMode) _batchBar(context),
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                final main = switch (_view) {
                  1 => _BoardView(
                      query: _query,
                      status: _statusFilter,
                      listId: _listFilter,
                      onOpen: (task) => _open(task),
                      onSelected: (task) => setState(() => _detailId = task.id),
                      onStatus: (task, status) => _changeStatus(task, status),
                    ),
                  2 => _CalendarView(
                      weekView: _weekView,
                      month: _calendarMonth,
                      onViewChanged: (week) => setState(() => _weekView = week),
                      onMonthChanged: (m) => setState(() => _calendarMonth = m),
                      onOpen: (task) => _open(task),
                      onReschedule: (task, date) =>
                          ref.read(taskRepositoryProvider).updateTask(
                                task.copyWith(
                                  dueDate: Value(date),
                                  occurrenceDate: Value(task.recurrence == null ? task.occurrenceDate : date),
                                ),
                              ),
                    ),
                  _ => _ListView(
                      query: _query,
                      status: _statusFilter,
                      listId: _listFilter,
                      trash: _trash,
                      limit: _limit,
                      selected: _selected,
                      selectionMode: _selectionMode,
                      selectedDetail: _detailId,
                      onToggle: (task) => _toggleSelect(task),
                      onOpen: (task) => _open(task),
                      onDetail: (task) => setState(() => _detailId = task.id),
                      onCompleted: (task) => completeTaskWithPrompt(context, ref, task),
                      onLoadMore: () => setState(() => _limit += 120),
                    ),
                };
                if (!wide || _detailId == null) return main;
                return Row(
                  children: [
                    Expanded(child: main),
                    const VerticalDivider(width: 1),
                    SizedBox(
                      width: 360,
                      child: TaskDetailPane(
                        taskId: _detailId!,
                        onClose: () => setState(() => _detailId = null),
                        onEdit: (task) => _open(task),
                        onCompleted: (task) => completeTaskWithPrompt(context, ref, task),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_trash ? '回收站' : '待办',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 3),
                Text(
                  _trash ? '删除的任务保留在原处，可恢复' : '列表、看板、日历共享同一批任务',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SyncStatusChip(),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => openTaskEditor(context, ref),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('新建待办'),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    final lists = ref.watch(listsProvider).value ?? [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 24, 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, icon: Icon(Icons.view_list_outlined, size: 17), label: Text('列表')),
              ButtonSegment(value: 1, icon: Icon(Icons.view_kanban_outlined, size: 17), label: Text('看板')),
              ButtonSegment(value: 2, icon: Icon(Icons.calendar_month_outlined, size: 17), label: Text('日历')),
            ],
            selected: {_view},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() {
              _view = v.first;
              _selectionMode = false;
              _selected.clear();
            }),
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12.5)),
            ),
          ),
          SizedBox(
            width: 210,
            height: 34,
            child: TextField(
              controller: _search,
              focusNode: _searchFocus,
              style: const TextStyle(fontSize: 12.5),
              textAlignVertical: TextAlignVertical.center,
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), () {
                  if (mounted) setState(() => _query = v);
                });
              },
              decoration: InputDecoration(
                hintText: '搜索标题或备注',
                hintStyle: const TextStyle(fontSize: 11.5),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                prefixIcon: const Icon(Icons.search, size: 15),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 30, minHeight: 30),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 28, minHeight: 28),
                        icon: const Icon(Icons.close, size: 14),
                      ),
                suffixIconConstraints:
                    const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
            ),
          ),
          DropdownButton<int?>(
            value: _statusFilter,
            hint: const Text('状态'),
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem<int?>(value: null, child: Text('全部状态')),
              DropdownMenuItem<int?>(value: 0, child: Text('未开始')),
              DropdownMenuItem<int?>(value: 1, child: Text('进行中')),
              DropdownMenuItem<int?>(value: 2, child: Text('已完成')),
            ],
            onChanged: (v) => setState(() => _statusFilter = v),
          ),
          DropdownButton<String?>(
            value: _listFilter,
            hint: const Text('清单'),
            underline: const SizedBox.shrink(),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('全部清单')),
              for (final l in lists) DropdownMenuItem<String?>(value: l.id, child: Text(l.name)),
            ],
            onChanged: (v) => setState(() => _listFilter = v),
          ),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _trash = !_trash;
              _view = 0;
              _detailId = null;
            }),
            icon: Icon(_trash ? Icons.arrow_back : Icons.delete_outline, size: 16),
            label: Text(_trash ? '返回' : '回收站'),
          ),
          if (!_trash)
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _selectionMode = !_selectionMode;
                _selected.clear();
              }),
              icon: const Icon(Icons.checklist, size: 16),
              label: const Text('批量'),
            ),
        ],
      ),
    );
  }

  Widget _batchBar(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.soft(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text('已选择 ${_selected.length} 项',
              style: TextStyle(fontSize: 12.5, color: AppColors.blue)),
          const Spacer(),
          TextButton(
            onPressed: () => setState(() => _selected.clear()),
            child: const Text('清空'),
          ),
          TextButton.icon(
            onPressed: _selected.isEmpty ? null : _batchComplete,
            icon: const Icon(Icons.check, size: 16),
            label: const Text('完成'),
          ),
          TextButton.icon(
            onPressed: _selected.isEmpty ? null : _batchArchive,
            icon: const Icon(Icons.archive_outlined, size: 16),
            label: const Text('归档'),
          ),
          TextButton.icon(
            onPressed: _selected.isEmpty ? null : _batchDelete,
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('删除'),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          ),
        ],
      ),
    );
  }

  Future<void> _open(Task task) async {
    setState(() => _detailId = task.id);
    await openTaskEditor(context, ref, task: task);
  }

  Future<void> _toggleSelect(Task task) async {
    setState(() {
      _selectionMode = true;
      if (_selected.contains(task.id)) {
        _selected.remove(task.id);
      } else {
        _selected.add(task.id);
      }
    });
  }

  Future<void> _changeStatus(Task task, TaskStatus status) async {
    if (status == TaskStatus.done && task.status != TaskStatus.done.value) {
      await completeTaskWithPrompt(context, ref, task);
    } else {
      await ref.read(taskRepositoryProvider).setTaskStatus(task.id, status);
    }
  }

  Future<void> _batchComplete() async {
    final tasks = await Future.wait(_selected.map(ref.read(taskRepositoryProvider).getTask));
    for (final task in tasks.whereType<Task>()) {
      if (await ref.read(taskRepositoryProvider).hasIncompleteSubtasks(task.id)) {
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('部分任务含有未完成子任务'),
            content: const Text('批量完成会同时完成所有子任务，是否继续？'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('继续')),
            ],
          ),
        );
        if (ok != true) return;
        break;
      }
    }
    await ref.read(taskRepositoryProvider).batchComplete(_selected.toList());
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
  }

  Future<void> _batchArchive() async {
    final ids = _selected.toList();
    final repo = ref.read(taskRepositoryProvider);
    await repo.archiveTasks(ids);
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
    if (!mounted) return;
    showTopNotice(
      context,
      '已归档 ${ids.length} 项',
      actionLabel: '撤销',
      onAction: () => repo.unarchiveTasks(ids),
    );
  }

  Future<void> _batchDelete() async {
    final ids = _selected.toList();
    final repo = ref.read(taskRepositoryProvider);
    for (final id in ids) {
      await repo.deleteTaskGroup(id);
    }
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
    if (!mounted) return;
    showTopNotice(
      context,
      '已移到回收站 ${ids.length} 项',
      actionLabel: '撤销',
      onAction: () {
        for (final id in ids) {
          repo.restoreTaskGroup(id);
        }
      },
    );
  }
}

class _ListView extends ConsumerWidget {
  const _ListView({
    required this.query,
    required this.status,
    required this.listId,
    required this.trash,
    required this.limit,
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
  final Set<String> selected;
  final bool selectionMode;
  final String? selectedDetail;
  final ValueChanged<Task> onToggle;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onDetail;
  final ValueChanged<Task> onCompleted;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(taskRepositoryProvider).watchAllTasks(
          search: query,
          status: status?.toString(),
          listId: listId,
          limit: limit,
          trash: trash,
        );
    return StreamBuilder<List<Task>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        final tasks = snapshot.data ?? [];
        if (tasks.isEmpty) {
          return EmptyState(
            icon: trash ? Icons.delete_outline : Icons.task_alt,
            title: trash ? '回收站为空' : (query.isEmpty ? '还没有待办' : '没有匹配的任务'),
            message: query.isEmpty && !trash ? '用顶部快速添加，或按 Ctrl+N 新建' : null,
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
        final missing = tasks.where((t) => !rank.containsKey(t.id)).map((t) => t.id).toList();
        if (missing.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(taskOrderProvider.notifier).ensureIds(missing);
          });
        }
        Widget row(Task t, int i, {int? dragIndex}) => _TaskRow(
              key: ValueKey(t.id),
              task: t,
              selected: selectedDetail == t.id,
              checked: selected.contains(t.id),
              selectionMode: selectionMode,
              trash: trash,
              dragIndex: dragIndex,
              onToggle: () => onToggle(t),
              onOpen: () => onOpen(t),
              onDetail: () => onDetail(t),
              onCompleted: () => onCompleted(t),
              onRestore: () => ref.read(taskRepositoryProvider).restoreTaskGroup(t.id),
            );
        final canReorder = !trash && !selectionMode;
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 300 && visible.length >= limit) onLoadMore();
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
                        );
                  },
                  itemBuilder: (context, i) => row(visible[i], i, dragIndex: i),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                  itemCount: visible.length,
                  itemBuilder: (context, i) => row(visible[i], i),
                ),
        );
      },
    );
  }
}

class _TaskRow extends StatefulWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.selected,
    required this.checked,
    required this.selectionMode,
    required this.trash,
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
  final int? dragIndex;
  final VoidCallback onToggle;
  final VoidCallback onOpen;
  final VoidCallback onDetail;
  final VoidCallback onCompleted;
  final VoidCallback onRestore;

  @override
  State<_TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<_TaskRow> {
  bool _hovered = false;

  Future<void> _delete() async {
    final container = ProviderScope.containerOf(context);
    final repo = container.read(taskRepositoryProvider);
    await repo.deleteTaskGroup(widget.task.id);
    if (!mounted) return;
    showTopNotice(
      context,
      '已移到回收站：${widget.task.title}',
      actionLabel: '撤销',
      onAction: () {
        repo.restoreTaskGroup(widget.task.id);
      },
    );
  }

  Future<void> _archive() async {
    final container = ProviderScope.containerOf(context);
    final repo = container.read(taskRepositoryProvider);
    await repo.archiveTasks([widget.task.id]);
    if (!mounted) return;
    showTopNotice(
      context,
      '已归档：${widget.task.title}',
      actionLabel: '撤销',
      onAction: () {
        repo.unarchiveTasks([widget.task.id]);
      },
    );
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
    switch (selected) {
      case 'edit':
        widget.onOpen();
        break;
      case 'complete':
        widget.onCompleted();
        break;
      case 'doing':
        await ProviderScope.containerOf(context)
            .read(taskRepositoryProvider)
            .setTaskStatus(widget.task.id, TaskStatus.doing);
        break;
      case 'archive':
        await _archive();
        break;
      case 'delete':
        await _delete();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final status = TaskStatus.fromValue(task.status);
    final done = status == TaskStatus.done;
    final selected = widget.selected;
    final hover = _hovered && !widget.selectionMode && !widget.trash;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onSecondaryTapDown: (details) => _showContextMenu(details.globalPosition),
        child: AnimatedContainer(
        duration: AppDurations.fast,
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.soft(context).withValues(alpha: 0.65)
              : hover
                  ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: InkWell(
          onTap: widget.selectionMode ? widget.onToggle : widget.onDetail,
          onDoubleTap: widget.onOpen,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            child: Row(
              children: [
                if (widget.dragIndex != null && !widget.trash && !widget.selectionMode)
                  ReorderableDragStartListener(
                    index: widget.dragIndex!,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Container(
                        width: 22,
                        height: 30,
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
                        child: Icon(Icons.drag_indicator,
                            size: 15, color: AppColors.muted.withValues(alpha: 0.8)),
                      ),
                    ),
                  ),
                if (widget.selectionMode)
                  Checkbox(
                    value: widget.checked,
                    onChanged: (_) => widget.onToggle(),
                    visualDensity: VisualDensity.compact,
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
                          color: done ? AppColors.muted : null,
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
                                '${friendlyDate(task.dueDate)}${task.dueTime == null ? '' : ' ${task.dueTime}'}',
                              if (task.recurrence != null) _recurrenceLabel(task.recurrence),
                              if (task.notes.isNotEmpty) task.notes.replaceAll('\n', ' '),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                if (status == TaskStatus.doing)
                  StatusPill(label: '进行中', color: AppColors.blue),
                if (widget.trash)
                  TextButton(onPressed: widget.onRestore, child: const Text('恢复'))
                else if (widget.selectionMode)
                  const SizedBox(width: 4)
                else
                  SizedBox(
                    width: 86,
                    child: AnimatedOpacity(
                      opacity: hover ? 1 : 0,
                      duration: AppDurations.fast,
                      child: IgnorePointer(
                        ignoring: !hover,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _RowIconButton(
                              icon: Icons.delete_outline,
                              tooltip: '移到回收站',
                              color: AppColors.danger,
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
                              onSelected: (value) async {
                                if (value == 'edit') widget.onOpen();
                                if (value == 'complete') widget.onCompleted();
                                if (value == 'doing') {
                                  final container = ProviderScope.containerOf(context);
                                  await container
                                      .read(taskRepositoryProvider)
                                      .setTaskStatus(task.id, TaskStatus.doing);
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(value: 'edit', child: Text('编辑')),
                                if (!done) const PopupMenuItem(value: 'complete', child: Text('完成')),
                                if (status == TaskStatus.todo)
                                  const PopupMenuItem(value: 'doing', child: Text('标记进行中')),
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

  static String _recurrenceLabel(String? r) => switch (r) {
        'daily' => '每天',
        'weekly' => '每周',
        'monthly' => '每月',
        _ => '',
      };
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

class _BoardView extends ConsumerWidget {
  const _BoardView({
    required this.query,
    required this.status,
    required this.listId,
    required this.onOpen,
    required this.onSelected,
    required this.onStatus,
  });
  final String query;
  final int? status;
  final String? listId;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onSelected;
  final void Function(Task, TaskStatus) onStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = ref.watch(taskRepositoryProvider).watchAllTasks(
          search: query,
          listId: listId,
          limit: 500,
        );
    return StreamBuilder<List<Task>>(
      stream: stream,
      builder: (context, snapshot) {
        final tasks = snapshot.data ?? [];
        return LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 850;
          final columns = TaskStatus.values.map((s) {
            final items = tasks.where((t) => t.status == s.value).toList();
            return _BoardColumn(
              status: s,
              tasks: items,
              compact: compact,
              onOpen: onOpen,
              onSelected: onSelected,
              onStatus: onStatus,
            );
          }).toList();
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in columns) ...[
                  SizedBox(width: compact ? 280 : (constraints.maxWidth - 80) / 3, child: c),
                  if (c != columns.last) const SizedBox(width: 12),
                ],
              ],
            ),
          );
        });
      },
    );
  }
}

class _BoardColumn extends StatelessWidget {
  const _BoardColumn({
    required this.status,
    required this.tasks,
    required this.compact,
    required this.onOpen,
    required this.onSelected,
    required this.onStatus,
  });
  final TaskStatus status;
  final List<Task> tasks;
  final bool compact;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onSelected;
  final void Function(Task, TaskStatus) onStatus;

  @override
  Widget build(BuildContext context) {
    return DragTarget<Task>(
      onAcceptWithDetails: (details) => onStatus(details.data, status),
      builder: (context, candidate, rejected) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: candidate.isNotEmpty
                ? AppColors.soft(context).withValues(alpha: 0.6)
                : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: candidate.isNotEmpty
                  ? AppColors.blue.withValues(alpha: 0.5)
                  : Colors.transparent,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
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
                    color: status == TaskStatus.doing ? AppColors.blue : AppColors.muted,
                  ),
                  const SizedBox(width: 7),
                  Text(status.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  Text('${tasks.length}', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                ],
              ),
              const SizedBox(height: 8),
              if (tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('拖动任务到这里',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: AppColors.muted)),
                )
              else
                for (final task in tasks)
                  Draggable<Task>(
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
                        child: Text(task.title, maxLines: 2),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: 0.35, child: _BoardCard(task: task, onOpen: onOpen, onSelected: onSelected)),
                    child: _BoardCard(task: task, onOpen: onOpen, onSelected: onSelected),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.task, required this.onOpen, required this.onSelected});
  final Task task;
  final ValueChanged<Task> onOpen;
  final ValueChanged<Task> onSelected;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        onTap: () => onSelected(task),
        onDoubleTap: () => onOpen(task),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(task.title, maxLines: 3, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 7),
              Row(
                children: [
                  PriorityDot(TaskPriority.fromValue(task.priority)),
                  if (task.dueDate != null) ...[
                    const SizedBox(width: 4),
                    Text(friendlyDate(task.dueDate),
                        style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                  ],
                  const Spacer(),
                  if (task.recurrence != null)
                    const Icon(Icons.repeat, size: 13, color: AppColors.muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarView extends ConsumerWidget {
  const _CalendarView({
    required this.weekView,
    required this.month,
    required this.onViewChanged,
    required this.onMonthChanged,
    required this.onOpen,
    required this.onReschedule,
  });
  final bool weekView;
  final DateTime month;
  final ValueChanged<bool> onViewChanged;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<Task> onOpen;
  final void Function(Task, String) onReschedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = weekView ? _startOfWeek(DateTime.now()) : DateTime(month.year, month.month, 1);
    final end = weekView ? start.add(const Duration(days: 6)) : DateTime(month.year, month.month + 1, 0);
    final stream = ref
        .watch(taskRepositoryProvider)
        .watchTasksInRange(businessDateOf(start), businessDateOf(end));
    return StreamBuilder<List<Task>>(
      stream: stream,
      builder: (context, snapshot) {
        final tasks = snapshot.data ?? [];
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
                    onPressed: () => onMonthChanged(
                        weekView ? start.subtract(const Duration(days: 7)) : DateTime(month.year, month.month - 1)),
                    icon: const Icon(Icons.chevron_left, size: 18),
                  ),
                  Text(
                    weekView
                        ? '${start.month}月${start.day}日 – ${end.month}月${end.day}日'
                        : '${month.year} 年 ${month.month} 月',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  IconButton(
                    onPressed: () => onMonthChanged(
                        weekView ? start.add(const Duration(days: 7)) : DateTime(month.year, month.month + 1)),
                    icon: const Icon(Icons.chevron_right, size: 18),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => onMonthChanged(DateTime.now()),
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
                    ? _WeekGrid(start: start, byDay: byDay, onOpen: onOpen, onReschedule: onReschedule)
                    : _MonthGrid(month: month, byDay: byDay, onOpen: onOpen, onReschedule: onReschedule),
              ),
            ),
          ],
        );
      },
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
    final done = task.status == TaskStatus.done.value;
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: (done ? AppColors.muted : AppColors.blue).withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(task.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 9.5,
            color: done ? AppColors.muted : AppColors.blue,
            decoration: done ? TextDecoration.lineThrough : null,
          )),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.byDay,
    required this.onOpen,
    required this.onReschedule,
  });
  final DateTime month;
  final Map<String, List<Task>> byDay;
  final ValueChanged<Task> onOpen;
  final void Function(Task, String) onReschedule;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final gridStart = first.subtract(Duration(days: first.weekday - 1));
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    return Column(
      children: [
        Row(
          children: [
            for (final w in weekdays)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(w,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: AppColors.muted)),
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
              final tasks = byDay[key] ?? [];
              final inMonth = date.month == month.month;
              return DragTarget<Task>(
                onAcceptWithDetails: (d) => onReschedule(d.data, key),
                builder: (context, candidate, rejected) => Container(
                  decoration: BoxDecoration(
                    color: !inMonth
                        ? Colors.transparent
                        : date.day == DateTime.now().day && date.month == DateTime.now().month
                            ? AppColors.soft(context)
                            : Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: candidate.isNotEmpty
                          ? AppColors.blue
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  padding: const EdgeInsets.all(5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${date.day}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: date.day == DateTime.now().day ? FontWeight.w700 : FontWeight.w500,
                            color: inMonth ? null : AppColors.muted.withValues(alpha: 0.5),
                          )),
                      const SizedBox(height: 2),
                      for (final t in tasks.take(3))
                        Draggable<Task>(
                          data: t,
                          feedback: Material(
                            color: Colors.transparent,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.blue,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(t.title,
                                  style: const TextStyle(fontSize: 10, color: Colors.white)),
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
                      if (tasks.length > 3)
                        Text('+${tasks.length - 3}',
                            style: const TextStyle(fontSize: 9, color: AppColors.muted)),
                    ],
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
    required this.byDay,
    required this.onOpen,
    required this.onReschedule,
  });
  final DateTime start;
  final Map<String, List<Task>> byDay;
  final ValueChanged<Task> onOpen;
  final void Function(Task, String) onReschedule;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 7; i++) ...[
          Expanded(
            child: DragTarget<Task>(
              onAcceptWithDetails: (d) => onReschedule(d.data, businessDateOf(start.add(Duration(days: i)))),
              builder: (context, candidate, rejected) {
                final date = start.add(Duration(days: i));
                final key = businessDateOf(date);
                final tasks = byDay[key] ?? [];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: candidate.isNotEmpty
                        ? AppColors.soft(context)
                        : Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('${weekdays[i]} ${date.month}/${date.day}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView(
                          children: [
                            for (final t in tasks)
                              Draggable<Task>(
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
                                      child: Text(t.title,
                                          maxLines: 3,
                                          style: const TextStyle(fontSize: 11)),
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
                                      child: Text(t.title,
                                          maxLines: 3,
                                          style: const TextStyle(fontSize: 11)),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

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
    return StreamBuilder<Task?>(
      stream: ref.watch(taskRepositoryProvider).watchTask(taskId),
      builder: (context, snapshot) {
        final task = snapshot.data;
        if (task == null) {
          return const EmptyState(icon: Icons.task_alt, title: '任务不存在');
        }
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('任务详情', style: Theme.of(context).textTheme.titleMedium),
                ),
                IconButton(onPressed: onClose, icon: const Icon(Icons.close, size: 18)),
              ],
            ),
            const SizedBox(height: 12),
            Text(task.title, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 10),
            if (task.notes.isNotEmpty)
              Text(task.notes, style: const TextStyle(fontSize: 13, height: 1.5)),
            const SizedBox(height: 16),
            _DetailLine(icon: Icons.circle_outlined, text: TaskStatus.fromValue(task.status).label),
            _DetailLine(icon: Icons.flag_outlined, text: '优先级：${TaskPriority.fromValue(task.priority).label}'),
            _DetailLine(
              icon: Icons.event_outlined,
              text: task.dueDate == null
                  ? '无截止日期'
                  : '${friendlyDate(task.dueDate, withWeekday: true)}${task.dueTime == null ? '' : ' ${task.dueTime}'}',
            ),
            if (task.recurrence != null)
              _DetailLine(icon: Icons.repeat, text: '重复：${task.recurrence}'),
            if (task.reminderAt != null)
              _DetailLine(
                  icon: Icons.notifications_none,
                  text: '提醒：${ref.watch(clockProvider).formatDateTime(task.reminderAt!)}'),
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
          Icon(icon, size: 16, color: AppColors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ],
      ),
    );
  }
}
