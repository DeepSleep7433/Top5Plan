import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/gamification/gamification.dart';
import '../../core/models/domain.dart';
import '../../core/providers.dart';
import '../../core/workflow/workflow_step.dart';
import '../theme/app_theme.dart';
import '../theme/design_tokens.dart';
import '../widgets/common.dart';
import '../widgets/task_editor.dart';
import '../widgets/task_picker.dart';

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
    final clock = ref.watch(clockProvider);
    final date = ref.watch(todayProvider);
    final focusAsync = ref.watch(focusTasksProvider(date));
    final dueAsync = ref.watch(todayDueProvider(date));
    final seconds = ref.watch(todayFocusSecondsProvider).value ?? 0;
    final completed = ref.watch(todayCompletedProvider).value ?? 0;
    final decisions = ref.watch(decisionsProvider(date)).value ?? [];
    final openIssues = ref.watch(openIssueCountProvider).value ?? 0;
    final reviewDone = ref.watch(dailyReviewProvider(date)).value != null;
    final workflowSteps = ref.watch(workflowStepsProvider);

    return CustomScrollView(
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
                          Text('今日',
                              style: Theme.of(context).textTheme.headlineMedium),
                          const SizedBox(height: 2),
                          Text(
                            '${clock.now().month} 月 ${clock.now().day} 日 · ${clock.weekday(date)}',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    const SyncStatusChip(),
                  ],
                ),
                const SizedBox(height: 18),
                _QuickAdd(
                  controller: _quickAdd,
                  busy: _adding,
                  onAdd: _addQuick,
                  onIssue: _quickIssue,
                ),
                const SizedBox(height: 14),
                _WorkflowBar(
                  steps: workflowSteps,
                  focusCount: (focusAsync.value ?? []).length,
                  dueCount: (dueAsync.value ?? []).length,
                  openIssues: openIssues,
                  reviewDone: reviewDone,
                  focusSeconds: seconds,
                  showReviewNudge: clock.now().hour >= 20 && !reviewDone,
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
              final focusCard = _FocusCard(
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
                  ref.read(taskRepositoryProvider).reorderFocusTasksByTaskIds(date, ids);
                },
              );
              final dueCard = _DueCard(
                tasks: dueAsync.value ?? [],
                focusedIds: (focusAsync.value ?? []).map((e) => e.id).toSet(),
                onCompleted: (task) => completeTaskWithPrompt(context, ref, task),
                onOpen: (task) => openTaskEditor(context, ref, task: task),
                onCreate: () => openTaskEditor(context, ref, initialDueDate: date),
              );
              final side = Column(
                children: [
                  _ReviewEntry(
                    date: date,
                    filled: decisions.where((d) => d.decisionText.trim().isNotEmpty).length,
                    onOpen: () => widget.onNavigate(3),
                  ),
                  const SizedBox(height: 14),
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
                    child: Column(children: [focusCard, const SizedBox(height: AppSpacing.md), dueCard]),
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
      final unlocked = await ref
          .read(gamificationProvider.notifier)
          .record(GamificationEventType.focusAdded,
              businessDate: date, entityId: task.id);
      if (unlocked != null && mounted) {
        await showTopNotice(context, '成就解锁：${unlocked.title}  +${unlocked.bonusPoints} 积分');
      }
    } on StateError catch (e) {
      if (mounted) {
        await showNotice(context, e.message == 'today_focus_limit' ? '今日重点最多 5 项' : e.toString());
      }
    }
  }

  Future<void> _quickIssue() async {
    final title = TextEditingController();
    final contextText = TextEditingController();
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
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('保存')),
        ],
      ),
    );
    if (result == true && title.text.trim().isNotEmpty) {
      await ref.read(taskRepositoryProvider).createIssue(
            title: title.text.trim(),
            context: contextText.text.trim(),
          );
    }
    title.dispose();
    contextText.dispose();
  }
}

class _QuickAdd extends StatelessWidget {
  const _QuickAdd({
    required this.controller,
    required this.busy,
    required this.onAdd,
    required this.onIssue,
  });
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onIssue;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 2, 6, 2),
      child: Row(
        children: [
          const Icon(Icons.add_circle_outline, size: 20, color: AppColors.blue),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onAdd(),
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: '快速记录一个待办，回车保存到本机',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          IconButton(
            onPressed: onIssue,
            tooltip: '记入问题箱',
            icon: const Icon(Icons.help_outline, size: 19),
          ),
          FilledButton(
            onPressed: busy ? null : onAdd,
            child: busy
                ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('添加'),
          ),
        ],
      ),
    );
  }
}

class _WorkflowBar extends StatelessWidget {
  const _WorkflowBar({
    required this.steps,
    required this.focusCount,
    required this.dueCount,
    required this.openIssues,
    required this.reviewDone,
    required this.focusSeconds,
    required this.showReviewNudge,
    required this.onInbox,
    required this.onFocus,
    required this.onTasks,
    required this.onReview,
    required this.onFocusTimer,
    required this.onEndToday,
    required this.onReorder,
    required this.onEdit,
  });

  final List<WorkflowStepConfig> steps;
  final int focusCount;
  final int dueCount;
  final int openIssues;
  final bool reviewDone;
  final int focusSeconds;
  final bool showReviewNudge;
  final VoidCallback onInbox;
  final VoidCallback onFocus;
  final VoidCallback onTasks;
  final VoidCallback onReview;
  final VoidCallback onFocusTimer;
  final VoidCallback onEndToday;
  final void Function(int oldIndex, int newIndex) onReorder;
  final VoidCallback onEdit;

  String _value(WorkflowStepConfig step) => switch (step.action) {
        WorkflowAction.inbox => openIssues == 0 ? '已清空' : '$openIssues 项待处理',
        WorkflowAction.focus => '$focusCount / 5',
        WorkflowAction.tasks => dueCount == 0 ? '无到期' : '$dueCount 项',
        WorkflowAction.review => reviewDone ? '已完成' : '未完成',
        WorkflowAction.focusTimer => formatDuration(focusSeconds),
        WorkflowAction.today => '今天',
      };

  bool _highlighted(WorkflowStepConfig step) => switch (step.action) {
        WorkflowAction.inbox => openIssues > 0,
        WorkflowAction.focus => focusCount < 5,
        WorkflowAction.tasks => dueCount > 0,
        WorkflowAction.review => !reviewDone,
        WorkflowAction.focusTimer => focusSeconds == 0,
        WorkflowAction.today => false,
      };

  VoidCallback _tap(WorkflowStepConfig step) => switch (step.action) {
        WorkflowAction.inbox => onInbox,
        WorkflowAction.focus => onFocus,
        WorkflowAction.tasks => onTasks,
        WorkflowAction.review => onReview,
        WorkflowAction.focusTimer => onFocusTimer,
        WorkflowAction.today => () {},
      };

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.route_outlined, size: 18, color: AppColors.blue),
              const SizedBox(width: 8),
              Text('今天的流程', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.tune, size: 17),
                tooltip: '编辑流程',
              ),
              TextButton.icon(
                onPressed: onEndToday,
                icon: const Icon(Icons.nights_stay_outlined, size: 16),
                label: const Text('结束今天'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 72,
            child: ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              buildDefaultDragHandles: false,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(vertical: 4),
              proxyDecorator: (child, index, animation) => AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final t = Curves.easeOutCubic.transform(animation.value);
                  return Material(
                    color: Colors.transparent,
                    elevation: 8 * t,
                    shadowColor: Colors.black.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: child,
                  );
                },
              ),
              itemCount: steps.length,
              onReorder: onReorder,
              itemBuilder: (context, index) {
                final step = steps[index];
                return SizedBox(
                  key: ValueKey(step.id),
                  width: 152,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FlowStep(
                      icon: step.action.icon,
                      label: step.title,
                      value: _value(step),
                      highlighted: _highlighted(step),
                      onTap: _tap(step),
                      dragIndex: index,
                    ),
                  ),
                );
              },
            ),
          ),
          if (showReviewNudge) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: onReview,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.bedtime_outlined, size: 16, color: AppColors.blue),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '今晚还没复盘。花 5 分钟收尾，再决定明天最重要的几件事。',
                        style: TextStyle(fontSize: 11.5, color: AppColors.blue),
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 17, color: AppColors.blue),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FlowStep extends StatelessWidget {
  const _FlowStep({
    required this.icon,
    required this.label,
    required this.value,
    required this.highlighted,
    required this.onTap,
    this.dragIndex,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlighted;
  final VoidCallback onTap;
  final int? dragIndex;

  @override
  Widget build(BuildContext context) {
    final fg = highlighted ? AppColors.blue : AppColors.muted;
    return Material(
      color: highlighted ? AppColors.blueSoft.withValues(alpha: 0.65) : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: highlighted
                  ? AppColors.blue.withValues(alpha: 0.22)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            children: [
              if (dragIndex != null)
                ReorderableDragStartListener(
                  index: dragIndex!,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Container(
                      width: 18,
                      height: 46,
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: highlighted
                                ? AppColors.blue.withValues(alpha: 0.18)
                                : Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.drag_indicator, size: 14, color: fg),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      Icon(icon, size: 16, color: fg),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11.5, fontWeight: FontWeight.w600)),
                            Text(value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10.5, color: fg)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusCard extends StatelessWidget {
  const _FocusCard({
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
    return SectionCard(
      color: AppColors.blueSoft.withValues(alpha: 0.26),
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
                  color: AppColors.blue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(Icons.center_focus_strong_outlined,
                    size: 18, color: AppColors.blue),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('今日重点',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            )),
                    Text('今天最重要的内容，最多 5 项；不自动占满',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              Text('${tasks.length} / 5',
                  style: const TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.blue)),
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
                  color: AppColors.blueSoft.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.filter_alt_outlined, color: AppColors.blue, size: 22),
                    SizedBox(height: 6),
                    Text('选择今天真正重要的 1–5 件事',
                        style: TextStyle(fontSize: 12.5, color: AppColors.blue)),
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
    final done = task.status == TaskStatus.done.value;
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.only(right: 0),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.55)),
        ),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Text('${index + 1}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w600)),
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
                    color: done ? AppColors.muted : null,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 15),
            tooltip: '移出今日重点',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard({
    required this.tasks,
    required this.focusedIds,
    required this.onCompleted,
    required this.onOpen,
    required this.onCreate,
  });
  final List<Task> tasks;
  final Set<String> focusedIds;
  final ValueChanged<Task> onCompleted;
  final ValueChanged<Task> onOpen;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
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
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text('今天没有额外的到期任务',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ),
            )
          else
            for (final task in remaining.take(8))
              _DueRow(
                task: task,
                onCompleted: () => onCompleted(task),
                onOpen: () => onOpen(task),
              ),
          if (remaining.length > 8)
            TextButton(
              onPressed: () {},
              child: Text('还有 ${remaining.length - 8} 项，前往待办查看'),
            ),
        ],
      ),
    );
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({required this.task, required this.onCompleted, required this.onOpen});
  final Task task;
  final VoidCallback onCompleted;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final overdue = task.dueDate != null && task.dueDate!.compareTo(todayBusinessDate()) < 0;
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
              child: Text(task.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5)),
            ),
          ),
        ),
        if (task.dueDate != null)
          Text(
            overdue ? '逾期' : (task.dueTime ?? '今天'),
            style: TextStyle(
              fontSize: 11,
              color: overdue ? AppColors.danger : AppColors.muted,
              fontWeight: overdue ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
      ],
    );
  }
}

class _ReviewEntry extends StatelessWidget {
  const _ReviewEntry({required this.date, required this.filled, required this.onOpen});
  final String date;
  final int filled;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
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
                  color: AppColors.blueSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.auto_awesome_outlined, size: 18, color: AppColors.blue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('今日复盘', style: Theme.of(context).textTheme.titleMedium),
                    Text('3 个关键决策 + 1 个未想清楚的问题',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: filled / 3,
              minHeight: 5,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 6),
          Text('$filled / 3 个决策已记录',
              style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _YesterdayCandidates extends StatelessWidget {
  const _YesterdayCandidates({required this.date, required this.onAdd});
  final String date;
  final ValueChanged<Task> onAdd;

  @override
  Widget build(BuildContext context) {
    final yesterday = DateTime.parse(date).subtract(const Duration(days: 1));
    final yDate = businessDateOf(yesterday);
    return Consumer(builder: (context, ref, _) {
      return StreamBuilder<List<Task>>(
        stream: ref.watch(taskRepositoryProvider).watchFocusTasks(yDate),
        builder: (context, snapshot) {
          final rows = (snapshot.data ?? [])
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
                          child: Text(task.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5)),
                        ),
                        TextButton(onPressed: () => onAdd(task), child: const Text('加入今天')),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      );
    });
  }
}


class WorkflowEditorDialog extends ConsumerStatefulWidget {
  const WorkflowEditorDialog({super.key});

  @override
  ConsumerState<WorkflowEditorDialog> createState() => _WorkflowEditorDialogState();
}

class _WorkflowEditorDialogState extends ConsumerState<WorkflowEditorDialog> {
  Future<void> _editStep(WorkflowStepConfig? step) async {
    final title = TextEditingController(text: step?.title ?? '');
    var action = step?.action ?? WorkflowAction.tasks;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(step == null ? '添加流程步骤' : '修改流程步骤'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: '步骤名称'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<WorkflowAction>(
                  initialValue: action,
                  decoration: const InputDecoration(labelText: '点击后进入'),
                  items: [
                    for (final value in WorkflowAction.values)
                      DropdownMenuItem(value: value, child: Text(value.label)),
                  ],
                  onChanged: (value) => setLocal(() => action = value ?? action),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
            FilledButton(
              onPressed: () {
                if (title.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      if (step == null) {
        ref.read(workflowStepsProvider.notifier).add(
              title: title.text,
              action: action,
            );
      } else {
        ref.read(workflowStepsProvider.notifier).update(
              step.id,
              title: title.text,
              action: action,
            );
      }
    }
    title.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = ref.watch(workflowStepsProvider);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 10, 10),
              child: Row(
                children: [
                  const Icon(Icons.route_outlined, size: 20, color: AppColors.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('自定义今日流程', style: Theme.of(context).textTheme.titleLarge),
                        Text('拖动排序，添加、修改或删除步骤；至少保留一步',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 19),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ReorderableListView.builder(
                padding: const EdgeInsets.all(16),
                buildDefaultDragHandles: false,
                itemCount: steps.length,
                onReorder: ref.read(workflowStepsProvider.notifier).reorder,
                itemBuilder: (context, index) {
                  final step = steps[index];
                  return Card(
                    key: ValueKey(step.id),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(step.title),
                      subtitle: Text('点击后进入：${step.action.label}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _editStep(step),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            tooltip: '修改',
                          ),
                          IconButton(
                            onPressed: steps.length <= 1
                                ? null
                                : () => ref
                                    .read(workflowStepsProvider.notifier)
                                    .remove(step.id),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            tooltip: steps.length <= 1 ? '至少保留一个步骤' : '删除',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () => ref.read(workflowStepsProvider.notifier).resetDefaults(),
                    icon: const Icon(Icons.restore, size: 17),
                    label: const Text('恢复默认'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => _editStep(null),
                    icon: const Icon(Icons.add, size: 17),
                    label: const Text('添加步骤'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
