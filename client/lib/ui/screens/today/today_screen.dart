import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/gamification/gamification.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common.dart';
import '../../widgets/task_editor.dart';
import '../../widgets/task_picker.dart';
import 'due_card.dart';
import 'focus_card.dart';
import 'quick_add_bar.dart';
import 'workflow_bar.dart';
import 'workflow_editor_dialog.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({
    super.key,
    required this.onNavigate,
    this.embedded = false,
  });
  final ValueChanged<int> onNavigate;
  final bool embedded;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _quickAdd = TextEditingController();
  bool _adding = false;

  @override
  void dispose() {
    _quickAdd.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final clock = ref.watch(clockProvider);
    final date = ref.watch(todayProvider);
    final focusAsync = ref.watch(focusTasksProvider(date));
    final dueAsync = ref.watch(todayDueProvider(date));
    final seconds = ref.watch(todayFocusSecondsProvider).value ?? 0;
    final decisions = ref.watch(decisionsProvider(date)).value ?? [];
    final openIssues = ref.watch(openIssueCountProvider).value ?? 0;
    final reviewDone = ref.watch(dailyReviewProvider(date)).value != null;
    final workflowSteps = ref.watch(workflowStepsProvider);
    final now = clock.now();

    return PageMaxWidth(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '今日',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${now.month} 月 ${now.day} 日 · ${clock.weekday(date)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: palette.muted),
                            ),
                          ],
                        ),
                      ),
                      const SyncStatusChip(),
                    ],
                  ),
                  const SizedBox(height: 18),
                  QuickAddBar(
                    controller: _quickAdd,
                    busy: _adding,
                    onAdd: _addQuick,
                    onIssue: _quickIssue,
                  ),
                  const SizedBox(height: 14),
                  WorkflowBar(
                    steps: workflowSteps,
                    focusCount: (focusAsync.value ?? []).length,
                    dueCount: (dueAsync.value ?? []).length,
                    openIssues: openIssues,
                    reviewDone: reviewDone,
                    focusSeconds: seconds,
                    showReviewNudge: now.hour >= 20 && !reviewDone,
                    onInbox: () => widget.onNavigate(2),
                    onFocus: () => _pickFocus(date),
                    onTasks: () => widget.onNavigate(1),
                    onReview: () => widget.onNavigate(3),
                    onFocusTimer: () => widget.onNavigate(4),
                    onEndToday: () => widget.onNavigate(3),
                    onReorder: ref.read(workflowStepsProvider.notifier).reorder,
                    onEdit: () => _editWorkflow(context),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverToBoxAdapter(
              child: LayoutBuilder(builder: (context, constraints) {
                final wide = constraints.maxWidth >= 920;
                final focusCard = FocusCard(
                  date: date,
                  tasks: focusAsync.value ?? [],
                  loading: focusAsync.isLoading,
                  onPick: () => _pickFocus(date),
                  onCompleted: (task) => completeTaskWithPrompt(context, ref, task),
                  onRemove: (focusId) =>
                      ref.read(taskRepositoryProvider).removeFocusTask(focusId),
                  onOpen: (task) => openTaskEditor(context, ref, task: task),
                  onReorder: (oldIndex, newIndex) {
                    final ids = (focusAsync.value ?? []).map((e) => e.id).toList();
                    if (newIndex > oldIndex) newIndex -= 1;
                    final id = ids.removeAt(oldIndex);
                    ids.insert(newIndex, id);
                    ref
                        .read(taskRepositoryProvider)
                        .reorderFocusTasksByTaskIds(date, ids);
                  },
                );
                final dueCard = DueCard(
                  todayDate: date,
                  tasks: dueAsync.value ?? [],
                  focusedIds: (focusAsync.value ?? []).map((e) => e.id).toSet(),
                  onCompleted: (task) => completeTaskWithPrompt(context, ref, task),
                  onOpen: (task) => openTaskEditor(context, ref, task: task),
                  onCreate: () => openTaskEditor(context, ref, initialDueDate: date),
                  onViewAll: () => widget.onNavigate(1),
                );
                final side = Column(
                  children: [
                    _ReviewEntry(
                      filled: decisions
                          .where((d) => d.decisionText.trim().isNotEmpty)
                          .length,
                      onOpen: () => widget.onNavigate(3),
                    ),
                    _YesterdayCandidates(
                      date: date,
                      onAdd: (task) => _addFocus(date, task),
                    ),
                  ],
                );
                if (!wide) {
                  return Column(
                    children: [
                      focusCard,
                      const SizedBox(height: AppSpacing.md),
                      dueCard,
                      const SizedBox(height: AppSpacing.md),
                      side,
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        children: [
                          focusCard,
                          const SizedBox(height: AppSpacing.md),
                          dueCard,
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(flex: 2, child: side),
                  ],
                );
              }),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 30)),
        ],
      ),
    );
  }

  Future<void> _editWorkflow(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const WorkflowEditorDialog(),
    );
  }

  Future<void> _addQuick() async {
    final title = _quickAdd.text.trim();
    if (title.isEmpty) return;
    setState(() => _adding = true);
    try {
      final date = ref.read(todayProvider);
      await ref.read(taskRepositoryProvider).createTask(title: title, dueDate: date);
      _quickAdd.clear();
    } catch (e) {
      if (mounted) await showError(context, e);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _pickFocus(String date) async {
    final task = await showTaskPicker(context, ref, title: '加入今日重点');
    if (task == null) return;
    await _addFocus(date, task);
  }

  Future<void> _addFocus(String date, Task task) async {
    try {
      await ref.read(taskRepositoryProvider).addFocusTask(date, task.id);
      final unlocked = await ref.read(gamificationProvider.notifier).record(
            GamificationEventType.focusAdded,
            businessDate: date,
            entityId: task.id,
          );
      if (unlocked != null && mounted) {
        await showTopNotice(
          context,
          '成就解锁：${unlocked.title}  +${unlocked.bonusPoints} 积分',
        );
      }
    } on StateError catch (e) {
      if (mounted) {
        await showNotice(
          context,
          e.message == 'today_focus_limit' ? '今日重点最多 5 项' : e.toString(),
        );
      }
    }
  }

  Future<void> _quickIssue() async {
    final title = TextEditingController();
    final contextText = TextEditingController();
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('记下一个问题'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: '问题标题（只需这一项也可保存）'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contextText,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(hintText: '补充背景（可选）'),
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
              onPressed: () => Navigator.pop(context, true),
              child: const Text('保存'),
            ),
          ],
        ),
      );
      if (result == true && title.text.trim().isNotEmpty) {
        await ref.read(taskRepositoryProvider).createIssue(
              title: title.text.trim(),
              context: contextText.text.trim(),
            );
      }
    } finally {
      title.dispose();
      contextText.dispose();
    }
  }
}

class _ReviewEntry extends StatelessWidget {
  const _ReviewEntry({required this.filled, required this.onOpen});
  final int filled;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SectionCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.auto_awesome_outlined,
                  size: 18,
                  color: palette.onPrimarySoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('今日复盘', style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      '3 个关键决策 + 1 个未想清楚的问题',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: palette.muted),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: filled / 3,
              minHeight: 5,
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$filled / 3 个决策已记录',
            style: TextStyle(fontSize: 11, color: palette.muted),
          ),
        ],
      ),
    );
  }
}

class _YesterdayCandidates extends ConsumerWidget {
  const _YesterdayCandidates({required this.date, required this.onAdd});
  final String date;
  final ValueChanged<Task> onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yesterday = DateTime.parse(date).subtract(const Duration(days: 1));
    final yDate = businessDateOf(yesterday);
    final rows = (ref.watch(focusTasksProvider(yDate)).value ?? [])
        .where((t) => t.status != TaskStatus.done.value)
        .toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('昨天未完成重点', subtitle: '由你决定是否继续，不自动占位'),
            const SizedBox(height: 8),
            for (final task in rows)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => onAdd(task),
                    child: const Text('加入今天'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
