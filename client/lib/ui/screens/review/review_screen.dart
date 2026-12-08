import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'decision_card.dart';
import 'open_question_card.dart';
import 'range_detail_card.dart';
import 'reflection_card.dart';
import 'trend_card.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, this.onNavigate});
  final ValueChanged<int>? onNavigate;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late String _date;
  int _rangeDays = 7;
  late String _rangeStart;

  @override
  void initState() {
    super.initState();
    _date = ref.read(todayProvider);
    _rangeStart = businessDateOf(
      DateTime.parse(_date).subtract(const Duration(days: 6)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final today = ref.watch(todayProvider);
    final decisions = ref.watch(decisionsProvider(_date)).value ?? [];
    final review = ref.watch(dailyReviewProvider(_date)).value;
    final rangeDetail = ref.watch(
      rangeDetailProvider((startDate: _rangeStart, days: _rangeDays)),
    );
    final filled =
        decisions.where((d) => d.decisionText.trim().isNotEmpty).length;
    final horizontalPadding = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 24.0;
    return PageMaxWidth(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              18,
              horizontalPadding,
              10,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('复盘',
                              style: Theme.of(context).textTheme.headlineMedium),
                          const SizedBox(height: 3),
                          Text(
                            '用约 5 分钟记录关键判断，不追求凑满',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: palette.muted),
                          ),
                        ],
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 2,
                        runSpacing: 4,
                        children: [
                          IconButton(
                            onPressed: () => _changeDate(-1),
                            icon: const Icon(Icons.chevron_left),
                            tooltip: '选择前一天',
                          ),
                          TextButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.event_outlined, size: 17),
                            label: Text(
                              '每日 · ${_date.substring(5, 7)} 月 ${_date.substring(8, 10)} 日',
                            ),
                          ),
                          IconButton(
                            onPressed:
                                _date == today ? null : () => _changeDate(1),
                            icon: const Icon(Icons.chevron_right),
                            tooltip: '选择后一天',
                          ),
                          if (_date != today)
                            TextButton(
                              onPressed: () => setState(() => _date = today),
                              child: const Text('回到今天'),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _ReviewSummary(filled: filled, review: review),
                  const SizedBox(height: 10),
                  TrendCard(
                    summary: rangeDetail.value?.summary,
                    loading: rangeDetail.isLoading,
                    days: rangeDetail.value?.days ?? const [],
                  ),
                  const SizedBox(height: 10),
                  RangeDetailCard(
                    detail: rangeDetail,
                    startDate: _rangeStart,
                    days: _rangeDays,
                    onDaysChanged: (days) => setState(() {
                      _rangeDays = days;
                      _rangeStart = businessDateOf(
                        DateTime.parse(today).subtract(Duration(days: days - 1)),
                      );
                    }),
                    onPickStart: _pickRangeStart,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            sliver: SliverList.list(
              children: [
                for (var slot = 1; slot <= 3; slot++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DecisionCard(
                      key: ValueKey('$_date-$slot'),
                      date: _date,
                      slot: slot,
                      initial:
                          decisions.where((d) => d.slot == slot).firstOrNull,
                    ),
                  ),
                OpenQuestionCard(
                  key: ValueKey('question-$_date'),
                  date: _date,
                  onOpenIssues: widget.onNavigate == null
                      ? null
                      : () => widget.onNavigate!(2),
                ),
                const SizedBox(height: 12),
                ReflectionCard(
                  key: ValueKey('reflection-$_date'),
                  date: _date,
                  initial: review,
                ),
                if (review != null) ...[
                  const SizedBox(height: 12),
                  _TomorrowCandidatesCard(
                    onGenerate: _generateTomorrowCandidates,
                  ),
                ],
                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _changeDate(int days) async {
    setState(() =>
        _date = businessDateOf(DateTime.parse(_date).add(Duration(days: days))));
  }

  Future<void> _pickRangeStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_rangeStart),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: '选择趋势起始日期',
    );
    if (d != null && mounted) {
      setState(() => _rangeStart = businessDateOf(d));
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_date),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null && mounted) setState(() => _date = businessDateOf(d));
  }

  Future<void> _generateTomorrowCandidates() async {
    final repo = ref.read(taskRepositoryProvider);
    final tomorrow = businessDateOf(
      DateTime.parse(_date).add(const Duration(days: 1)),
    );
    final candidates = await repo.tomorrowCandidates(_date);
    if (!mounted) return;
    if (candidates.isEmpty) {
      await showNotice(context, '没有可带入明天的未完成任务');
      return;
    }
    final selected = <String>{};
    final chosen = await showDialog<List<Task>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('生成明日候选'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '从今天的未完成重点和到期任务中选择，最多带入 5 项。',
                    style: TextStyle(fontSize: 12.5, color: context.palette.muted),
                  ),
                  const SizedBox(height: 8),
                  for (final task in candidates)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(task.id),
                      onChanged: (value) => setLocal(() {
                        if (value == true) {
                          selected.add(task.id);
                        } else {
                          selected.remove(task.id);
                        }
                      }),
                      title: Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: task.dueDate == null
                          ? null
                          : Text('到期 ${task.dueDate}',
                              style: const TextStyle(fontSize: 10.5)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                candidates.where((t) => selected.contains(t.id)).toList(),
              ),
              child: Text('加入明日（${selected.length.clamp(0, 5)}）'),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || chosen.isEmpty || !mounted) return;
    var added = 0;
    for (final task in chosen.take(5)) {
      try {
        await repo.addFocusTask(tomorrow, task.id);
        added++;
      } on StateError {
        break;
      }
    }
    if (!mounted) return;
    await showNotice(
      context,
      added == 0 ? '明日重点已满 5 项' : '已加入明日候选 $added 项',
    );
  }
}

class _TomorrowCandidatesCard extends StatelessWidget {
  const _TomorrowCandidatesCard({required this.onGenerate});
  final Future<void> Function() onGenerate;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SectionCard(
      color: palette.primarySoft.withValues(alpha: 0.45),
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Row(
        children: [
          Icon(Icons.wb_twilight_outlined, size: 20, color: palette.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '今天已收尾',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
                Text(
                  '把今天未完成的重点或到期任务带到明天。',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              ],
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: onGenerate,
            icon: const Icon(Icons.playlist_add, size: 16),
            label: const Text('生成明日候选'),
          ),
        ],
      ),
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({required this.filled, required this.review});
  final int filled;
  final DailyReview? review;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SectionCard(
      color: palette.primarySoft.withValues(alpha: 0.5),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline, size: 20, color: palette.onPrimarySoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              filled == 0
                  ? '今天可以记录 1–3 个真正影响行动的判断；留空也完全没问题。'
                  : '已记录 $filled 个关键决策${review == null ? '' : '，并写下今日 AI 反思'}。',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
