import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/task_editor.dart';
import '../../widgets/task_picker.dart';
import 'task_board_view.dart';
import 'task_calendar_view.dart';
import 'task_detail_pane.dart';
import 'task_list_view.dart';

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
  final Set<String> _selected = {};
  String? _detailId;
  int _limit = 120;
  late DateTime _calendarAnchor;
  bool _weekView = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider).now();
    _calendarAnchor = DateTime(now.year, now.month, now.day);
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
        const SingleActivator(LogicalKeyboardKey.slash): () {
          if (!_searchFocus.hasFocus) _searchFocus.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          if (!_searchFocus.hasFocus) FocusScope.of(context).nextFocus();
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          if (!_searchFocus.hasFocus) FocusScope.of(context).previousFocus();
        },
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
                  1 => TaskBoardView(
                      query: _query,
                      listId: _listFilter,
                      wide: wide,
                      onOpen: _open,
                      onSelected: (task) => setState(() => _detailId = task.id),
                      onStatus: _changeStatus,
                    ),
                  2 => TaskCalendarView(
                      weekView: _weekView,
                      anchorDate: _calendarAnchor,
                      onViewChanged: (week) => setState(() => _weekView = week),
                      onAnchorChanged: (d) => setState(() => _calendarAnchor = d),
                      onOpen: _open,
                      onReschedule: (task, date) =>
                          ref.read(taskRepositoryProvider).updateTask(
                                task.copyWith(
                                  dueDate: Value(date),
                                  occurrenceDate: Value(
                                    task.recurrence == null
                                        ? task.occurrenceDate
                                        : date,
                                  ),
                                ),
                              ),
                    ),
                  _ => TaskListView(
                      query: _query,
                      status: _statusFilter,
                      listId: _listFilter,
                      trash: _trash,
                      limit: _limit,
                      wide: wide,
                      selected: _selected,
                      selectionMode: _selectionMode,
                      selectedDetail: _detailId,
                      onToggle: _toggleSelect,
                      onOpen: _open,
                      onDetail: (task) => setState(() => _detailId = task.id),
                      onCompleted: (task) =>
                          completeTaskWithPrompt(context, ref, task),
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
                        onEdit: _open,
                        onCompleted: (task) =>
                            completeTaskWithPrompt(context, ref, task),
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
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _trash ? '回收站' : '待办',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 3),
                Text(
                  _trash ? '删除的任务保留在原处，可恢复' : '列表、看板、日历共享同一批任务',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: palette.muted),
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
    final safeListFilter =
        _listFilter != null && lists.any((l) => l.id == _listFilter)
            ? _listFilter
            : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 24, 8),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.view_list_outlined, size: 17),
                label: Text('列表'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.view_kanban_outlined, size: 17),
                label: Text('看板'),
              ),
              ButtonSegment(
                value: 2,
                icon: Icon(Icons.calendar_month_outlined, size: 17),
                label: Text('日历'),
              ),
            ],
            selected: {_view},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() {
              _view = v.first;
              _selectionMode = false;
              _selected.clear();
              if (_view != 0) _trash = false;
            }),
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12.5)),
            ),
          ),
          if (_view != 2)
            SizedBox(
              width: 220,
              height: 36,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _search,
                builder: (context, value, _) => TextField(
                  controller: _search,
                  focusNode: _searchFocus,
                  style: const TextStyle(fontSize: 13),
                  textAlignVertical: TextAlignVertical.center,
                  onChanged: (v) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 300), () {
                      if (mounted) setState(() => _query = v);
                    });
                  },
                  decoration: InputDecoration(
                    hintText: '搜索标题或备注',
                    hintStyle: const TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    prefixIcon: const Icon(Icons.search, size: 16),
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                    suffixIcon: value.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _debounce?.cancel();
                              _search.clear();
                              setState(() => _query = '');
                            },
                            padding: EdgeInsets.zero,
                            constraints:
                                const BoxConstraints(minWidth: 28, minHeight: 28),
                            icon: const Icon(Icons.close, size: 14),
                            tooltip: '清空',
                          ),
                    suffixIconConstraints:
                        const BoxConstraints(minWidth: 28, minHeight: 28),
                  ),
                ),
              ),
            ),
          if (_view == 0 && !_trash)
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
          if (_view != 2)
            DropdownButton<String?>(
              value: safeListFilter,
              hint: const Text('清单'),
              underline: const SizedBox.shrink(),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('全部清单')),
                for (final l in lists)
                  DropdownMenuItem<String?>(value: l.id, child: Text(l.name)),
              ],
              onChanged: (v) => setState(() => _listFilter = v),
            ),
          if (_view == 0)
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _trash = !_trash;
                _detailId = null;
                _selectionMode = false;
                _selected.clear();
              }),
              icon: Icon(_trash ? Icons.arrow_back : Icons.delete_outline, size: 16),
              label: Text(_trash ? '返回' : '回收站'),
            ),
          if (_view == 0 && !_trash)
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
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: palette.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text(
            '已选择 ${_selected.length} 项',
            style: TextStyle(fontSize: 12.5, color: palette.onPrimarySoft),
          ),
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
            style: TextButton.styleFrom(foregroundColor: palette.dangerFg),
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
    final tasks = await Future.wait(
      _selected.map(ref.read(taskRepositoryProvider).getTask),
    );
    for (final task in tasks.whereType<Task>()) {
      if (await ref.read(taskRepositoryProvider).hasIncompleteSubtasks(task.id)) {
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('部分任务含有未完成子任务'),
            content: const Text('批量完成会同时完成所有子任务，是否继续？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('继续'),
              ),
            ],
          ),
        );
        if (ok != true) return;
        break;
      }
    }
    await ref.read(taskRepositoryProvider).batchComplete(_selected.toList());
    ref.invalidate(rangeDetailProvider);
    ref.invalidate(completionHeatmapProvider);
    if (!mounted) return;
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
  }

  Future<void> _batchArchive() async {
    final ids = _selected.toList();
    final repo = ref.read(taskRepositoryProvider);
    await repo.archiveTasks(ids);
    if (!mounted) return;
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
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
    if (!mounted) return;
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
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
