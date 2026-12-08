import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/domain.dart';
import '../../../core/workflow/workflow_step.dart';
import '../../theme/app_theme.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/common.dart';

class WorkflowBar extends StatelessWidget {
  const WorkflowBar({
    super.key,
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
    final palette = context.palette;
    final scaledTextHeight =
        MediaQuery.textScalerOf(context).scale(12.5 + 11.5) * 1.45;
    final barHeight = math.max(72.0, scaledTextHeight + 28.0);
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.route_outlined, size: 18, color: palette.primary),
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
            height: barHeight,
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
                  color: palette.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bedtime_outlined,
                        size: 16, color: palette.onPrimarySoft),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '今晚还没复盘。花 5 分钟收尾，再决定明天最重要的几件事。',
                        style: TextStyle(
                            fontSize: 11.5, color: palette.onPrimarySoft),
                      ),
                    ),
                    Icon(Icons.chevron_right,
                        size: 17, color: palette.onPrimarySoft),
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
    final palette = context.palette;
    final fg = highlighted ? palette.onPrimarySoft : palette.muted;
    return Material(
      color: highlighted
          ? palette.primarySoft.withValues(alpha: 0.65)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: highlighted
                  ? palette.primary.withValues(alpha: 0.28)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (dragIndex != null)
                ReorderableDragStartListener(
                  index: dragIndex!,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Container(
                      width: 22,
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: highlighted
                                ? palette.primary.withValues(alpha: 0.2)
                                : Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.drag_indicator, size: 15, color: fg),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  child: Row(
                    children: [
                      Icon(icon, size: 16, color: fg),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: fg),
                            ),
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
