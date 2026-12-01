import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/db/database.dart';
import '../../core/db/repository.dart';
import '../../core/gamification/gamification.dart';
import '../../core/models/domain.dart';
import '../../core/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/task_picker.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});
  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late String _date = ref.read(todayProvider);
  int _rangeDays = 7;
  late String _rangeStart =
      businessDateOf(DateTime.now().subtract(const Duration(days: 6)));

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(clockProvider);
    final decisions = ref.watch(decisionsProvider(_date)).value ?? [];
    final review = ref.watch(dailyReviewProvider(_date)).value;
    final rangeDetail = ref.watch(
      rangeDetailProvider((startDate: _rangeStart, days: _rangeDays)),
    );
    final filled = decisions.where((d) => d.decisionText.trim().isNotEmpty).length;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 10),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('复盘', style: Theme.of(context).textTheme.headlineMedium),
                          const SizedBox(height: 3),
                          Text('用约 5 分钟记录关键判断，不追求凑满',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _changeDate(-1),
                      icon: const Icon(Icons.chevron_left),
                      tooltip: '选择前一天',
                    ),
                    TextButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.event_outlined, size: 17),
                      label: Text('每日 · ${_date.substring(5, 7)} 月 ${_date.substring(8, 10)} 日'),
                    ),
                    IconButton(
                      onPressed: _date == clock.today() ? null : () => _changeDate(1),
                      icon: const Icon(Icons.chevron_right),
                      tooltip: '选择后一天',
                    ),
                    if (_date != clock.today())
                      TextButton(
                        onPressed: () => setState(() => _date = clock.today()),
                        child: const Text('回到今天'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _ReviewSummary(filled: filled, review: review),
                const SizedBox(height: 10),
                _TrendCard(
                  summary: rangeDetail.value?.summary,
                  loading: rangeDetail.isLoading,
                  days: rangeDetail.value?.days ?? const [],
                ),
                const SizedBox(height: 10),
                _RangeDetailCard(
                  detail: rangeDetail,
                  startDate: _rangeStart,
                  days: _rangeDays,
                  onDaysChanged: (days) => setState(() {
                    _rangeDays = days;
                    _rangeStart = businessDateOf(
                      DateTime.now().subtract(Duration(days: days - 1)),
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
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverList.list(
            children: [
              for (var slot = 1; slot <= 3; slot++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _DecisionCard(
                    key: ValueKey('$_date-$slot'),
                    date: _date,
                    slot: slot,
                    initial: decisions.where((d) => d.slot == slot).firstOrNull,
                  ),
                ),
              _OpenQuestionCard(key: ValueKey('question-$_date'), date: _date),
              const SizedBox(height: 12),
              _ReflectionCard(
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
    );
  }

  Future<void> _changeDate(int days) async {
    setState(() => _date = businessDateOf(DateTime.parse(_date).add(Duration(days: days))));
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
    if (d != null) setState(() => _date = businessDateOf(d));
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
                  const Text(
                    '从今天的未完成重点和到期任务中选择，最多带入 5 项。',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted),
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
                      title: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: task.dueDate == null
                          ? null
                          : Text('到期 ${task.dueDate}', style: const TextStyle(fontSize: 10.5)),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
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
    return SectionCard(
      color: AppColors.soft(context).withValues(alpha: 0.45),
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Row(
        children: [
          Icon(Icons.wb_twilight_outlined, size: 20, color: AppColors.blue),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('今天已收尾', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                Text(
                  '把今天未完成的重点或到期任务带到明天。',
                  style: TextStyle(fontSize: 11, color: AppColors.muted),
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
    return SectionCard(
      color: AppColors.soft(context).withValues(alpha: 0.5),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline, size: 20, color: AppColors.blue),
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

class _TrendCard extends StatefulWidget {
  const _TrendCard({
    required this.summary,
    required this.loading,
    required this.days,
  });
  final WeeklySummary? summary;
  final bool loading;
  final List<WeeklyDayMetric> days;

  @override
  State<_TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends State<_TrendCard> {
  bool _showTrendLine = true;

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    final trend = _trendLabel(widget.days);
    final trendColor = trend == '上升'
        ? AppColors.success
        : trend == '下降'
            ? AppColors.warning
            : AppColors.muted;
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '趋势',
            subtitle: '统计当前选择范围内的记录',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('趋势线',
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
                Switch.adaptive(
                  value: _showTrendLine,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (v) => setState(() => _showTrendLine = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (widget.loading && s == null)
            const LinearProgressIndicator(minHeight: 3)
          else
            Wrap(
              spacing: 22,
              runSpacing: 10,
              children: [
                _WeekMetric(label: '完成任务', value: '${s?.completedTasks ?? 0}'),
                _WeekMetric(
                  label: '专注时间',
                  value: formatDuration(s?.focusSeconds ?? 0),
                ),
                _WeekMetric(label: '复盘天数', value: '${s?.reviewDays ?? 0}'),
                _WeekMetric(label: '关键决策', value: '${s?.decisions ?? 0}'),
              ],
            ),
          if (widget.days.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('柱高 = 每日完成数量',
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: trendColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text('趋势 $trend',
                      style: TextStyle(
                          fontSize: 10,
                          color: trendColor,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _CompletionBarChart(
                  days: widget.days,
                  showEveryLabel: widget.days.length <= 7,
                  showTrendLine: _showTrendLine,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _trendLabel(List<WeeklyDayMetric> days) {
    if (days.isEmpty) return '平稳';
    final mid = days.length ~/ 2;
    final first = days.take(mid).fold<int>(0, (sum, d) => sum + d.completedTasks);
    final second = days.skip(mid).fold<int>(0, (sum, d) => sum + d.completedTasks);
    if (first == 0 && second == 0) return '平稳';
    if (second > first * 1.2) return '上升';
    if (second < first * 0.8) return '下降';
    return '平稳';
  }
}

class _WeekMetric extends StatelessWidget {
  const _WeekMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(label,
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
      ],
    );
  }
}

class _RangeDetailCard extends ConsumerWidget {
  const _RangeDetailCard({
    required this.detail,
    required this.startDate,
    required this.days,
    required this.onDaysChanged,
    required this.onPickStart,
  });

  final AsyncValue<WeeklyDetail> detail;
  final String startDate;
  final int days;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onPickStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heatmap = ref.watch(
      completionHeatmapProvider(businessDateOf(DateTime.now())),
    );
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: detail.when(
        loading: () => const LinearProgressIndicator(minHeight: 3),
        error: (e, _) => Text('详情加载失败：$e',
            style: const TextStyle(fontSize: 11, color: AppColors.danger)),
        data: (data) {
          final focusDays = data.days.where((d) => d.focusSeconds > 0).length;
          final reviewDays = data.days.where((d) => d.reviewed).length;
          final profile = _profileText(data, days, focusDays, reviewDays);
          final encouragement = _encouragement(days, focusDays, reviewDays);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                '详情',
                subtitle: '每日节奏、专注任务与未解决议程',
                trailing: Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 7, label: Text('近7天')),
                        ButtonSegment(value: 30, label: Text('近30天')),
                      ],
                      selected: {days},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => onDaysChanged(v.first),
                    ),
                    IconButton(
                      onPressed: onPickStart,
                      icon: const Icon(Icons.event_outlined, size: 18),
                      tooltip: '选择起始日期',
                    ),
                    Text(startDate.substring(5),
                        style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _YearHeatmap(
                days: heatmap.value ?? const [],
                loading: heatmap.isLoading,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.soft(context).withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(encouragement,
                        style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text('专注最多的任务', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              if (data.focusTasks.isEmpty)
                const Text('这个范围还没有专注记录', style: TextStyle(fontSize: 11, color: AppColors.muted))
              else
                for (final f in data.focusTasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 14, color: AppColors.muted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(f.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5)),
                        ),
                        Text(formatDuration(f.seconds),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text('未解决议程',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                  if (data.openIssues.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _carry(context, ref),
                      icon: const Icon(Icons.arrow_forward, size: 15),
                      label: const Text('承接为今日决策'),
                    ),
                ],
              ),
              if (data.openIssues.isEmpty)
                const Text('没有未解决问题', style: TextStyle(fontSize: 11, color: AppColors.muted))
              else
                for (final issue in data.openIssues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.help_outline, size: 14, color: AppColors.warning),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(issue.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5)),
                        ),
                        Text(IssueStatus.fromValue(issue.status).label,
                            style: const TextStyle(fontSize: 9.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  static String _profileText(
    WeeklyDetail data,
    int days,
    int focusDays,
    int reviewDays,
  ) {
    final type = focusDays >= days * 0.6
        ? '稳定推进型'
        : data.summary.completedTasks > 0
            ? '阶段冲刺型'
            : '恢复整理型';
    return '近$days天画像：$type · $focusDays 天有专注 · $reviewDays 天完成复盘 · '
        '完成 ${data.summary.completedTasks} 项 · 专注 ${formatDuration(data.summary.focusSeconds)}';
  }

  static String _encouragement(int days, int focusDays, int reviewDays) {
    if (reviewDays == 0) {
      return '今天花 3 分钟写一句复盘，给这一段时间一个清晰的收尾。';
    }
    if (focusDays >= days * 0.6) {
      return '你的专注节奏很稳定，继续保持；稳定比一次冲刺更重要。';
    }
    if (focusDays == 0) {
      return '不需要一次做很多，先完成一个最小动作，节奏会慢慢回来。';
    }
    return '已经有一些推进了。下一步只选一件最重要的事，做完再扩展。';
  }

  Future<void> _carry(BuildContext context, WidgetRef ref) async {
    final today = businessDateOf(DateTime.now());
    final count = await ref.read(taskRepositoryProvider).carryOverOpenIssuesToDate(today);
    ref.invalidate(rangeDetailProvider((startDate: startDate, days: days)));
    ref.invalidate(issuesProvider);
    if (context.mounted) {
      showTopNotice(context,
          count == 0 ? '今日决策槽已满，未承接新问题' : '已承接 $count 个未解决问题到今日决策');
    }
  }
}

class _YearHeatmap extends StatelessWidget {
  const _YearHeatmap({required this.days, required this.loading});
  final List<WeeklyDayMetric> days;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading && days.isEmpty) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (days.isEmpty) return const SizedBox.shrink();
    final counts = {for (final d in days) d.date: d.completedTasks};
    final start = DateTime.parse(days.first.date);
    final end = DateTime.parse(days.last.date);
    final gridStart = start.subtract(Duration(days: start.weekday - 1));
    final gridEnd = end.add(Duration(days: 7 - end.weekday));
    final weekCount = gridEnd.difference(gridStart).inDays ~/ 7 + 1;
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    final green = AppColors.success;
    Color cellColor(int count) {
      if (count <= 0) return base;
      final level = count <= 1 ? 1 : count <= 3 ? 2 : count <= 5 ? 3 : 4;
      return Color.alphaBlend(green.withValues(alpha: 0.16 + level * 0.16), base);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('过去365天完成热力',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const Spacer(),
            const Text('少', style: TextStyle(fontSize: 9.5, color: AppColors.muted)),
            const SizedBox(width: 4),
            for (var i = 0; i < 5; i++)
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: cellColor(i),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const Text('多', style: TextStyle(fontSize: 9.5, color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var week = 0; week < weekCount; week++)
                Column(
                  children: [
                    for (var weekday = 0; weekday < 7; weekday++)
                      _HeatCell(
                        date: gridStart.add(Duration(days: week * 7 + weekday)),
                        count: counts[businessDateOf(
                              gridStart.add(Duration(days: week * 7 + weekday)),
                            )] ??
                            0,
                        color: cellColor(counts[businessDateOf(
                              gridStart.add(Duration(days: week * 7 + weekday)),
                            )] ??
                            0),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({required this.date, required this.count, required this.color});
  final DateTime date;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final key = businessDateOf(date);
    return Tooltip(
      message: '$key\n完成 $count 项',
      waitDuration: const Duration(milliseconds: 250),
      child: Container(
        width: 10,
        height: 10,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _CompletionBarChart extends StatelessWidget {
  const _CompletionBarChart({
    required this.days,
    required this.showEveryLabel,
    this.showTrendLine = true,
  });
  final List<WeeklyDayMetric> days;
  final bool showEveryLabel;
  final bool showTrendLine;

  @override
  Widget build(BuildContext context) {
    final maxValue = days.fold<int>(1, (m, d) => math.max(m, d.completedTasks));
    final lineColor = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 108,
      child: Stack(
        children: [
          if (showTrendLine)
            Positioned.fill(
              child: CustomPaint(
                painter: _CompletionTrendPainter(
                  values: [for (final d in days) d.completedTasks],
                  maxValue: maxValue,
                  color: lineColor,
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < days.length; index++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: days.length > 7 ? 1 : 3),
                    child: Tooltip(
                      message: '${days[index].date}\n'
                          '完成 ${days[index].completedTasks} 项\n'
                          '专注 ${formatDuration(days[index].focusSeconds)}',
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: 8 + 64 * (days[index].completedTasks / maxValue),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            showEveryLabel ||
                                    index % 5 == 0 ||
                                    index == days.length - 1
                                ? days[index].date.substring(5)
                                : '',
                            style: const TextStyle(fontSize: 8.5, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompletionTrendPainter extends CustomPainter {
  const _CompletionTrendPainter({
    required this.values,
    required this.maxValue,
    required this.color,
  });

  final List<int> values;
  final int maxValue;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final baseline = size.height - 22;
    const barMax = 64.0;
    const barMin = 8.0;
    final slot = size.width / values.length;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = slot * (i + 0.5);
      final height = barMin + barMax * (values[i] / maxValue);
      final y = baseline - height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);
    final dotPaint = Paint()..color = color;
    for (var i = 0; i < values.length; i++) {
      final x = slot * (i + 0.5);
      final height = barMin + barMax * (values[i] / maxValue);
      canvas.drawCircle(Offset(x, baseline - height), 2.2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CompletionTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _DecisionCard extends ConsumerStatefulWidget {
  const _DecisionCard({
    super.key,
    required this.date,
    required this.slot,
    this.initial,
  });
  final String date;
  final int slot;
  final Decision? initial;

  @override
  ConsumerState<_DecisionCard> createState() => _DecisionCardState();
}

class _DecisionCardState extends ConsumerState<_DecisionCard> {
  late final TextEditingController _decision;
  late final TextEditingController _rationale;
  late final TextEditingController _reflection;
  late AiParticipation _participation;
  String? _taskId;
  String? _issueId;
  bool _saving = false;
  bool _showReflection = false;

  @override
  void initState() {
    super.initState();
    _decision = TextEditingController(text: widget.initial?.decisionText ?? '');
    _rationale = TextEditingController(text: widget.initial?.rationale ?? '');
    _reflection = TextEditingController(text: widget.initial?.outcomeReflection ?? '');
    _participation = AiParticipation.fromValue(widget.initial?.aiParticipation ?? 0);
    _taskId = widget.initial?.linkedTaskId;
    _issueId = widget.initial?.linkedIssueId;
  }

  @override
  void dispose() {
    _decision.dispose();
    _rationale.dispose();
    _reflection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = _decision.text.trim().isNotEmpty;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: filled ? AppColors.blue : Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text('${widget.slot}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: filled ? Colors.white : AppColors.muted)),
              ),
              const SizedBox(width: 9),
              Text('关键决策 ${widget.slot}', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              if (widget.initial != null)
                TextButton(
                  onPressed: () => setState(() => _showReflection = !_showReflection),
                  child: Text(_showReflection ? '收起回看' : '补充结果/反思'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _decision,
            minLines: 1,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '我做出了什么决定',
              hintText: '可以留空；只记真正关键的决定',
            ),
          ),
          const SizedBox(height: 9),
          TextField(
            controller: _rationale,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: '我当时为什么这样判断',
              hintText: '当时的依据、权衡、担忧或直觉',
            ),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<AiParticipation>(
                  initialValue: _participation,
                  decoration: const InputDecoration(labelText: 'AI 是否参与'),
                  items: [
                    for (final v in AiParticipation.values)
                      DropdownMenuItem(value: v, child: Text(v.label)),
                  ],
                  onChanged: (v) => setState(() => _participation = v ?? AiParticipation.none),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _pickTask,
                icon: const Icon(Icons.link, size: 15),
                label: Text(_taskId == null ? '关联任务' : '已关联任务'),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: _pickIssue,
                icon: const Icon(Icons.help_outline, size: 15),
                label: Text(_issueId == null ? '关联问题' : '已关联问题'),
              ),
            ],
          ),
          if (_showReflection) ...[
            const SizedBox(height: 9),
            TextField(
              controller: _reflection,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: '后续回看：结果与反思',
                hintText: '过一段时间再补充，不必现在填',
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if ((_taskId != null || _issueId != null) && !_showReflection)
                TextButton(
                  onPressed: () => setState(() {
                    _taskId = null;
                    _issueId = null;
                  }),
                  child: const Text('清除关联'),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(widget.initial == null ? '保存此决策' : '保存修改'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickTask() async {
    final t = await showTaskPicker(context, ref, title: '关联任务');
    if (t != null) setState(() => _taskId = t.id);
  }

  Future<void> _pickIssue() async {
    final issues = await ref.read(taskRepositoryProvider).watchIssues().first;
    if (!mounted) return;
    final picked = await showDialog<Issue>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('关联问题'),
        children: [
          for (final i in issues)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, i),
              child: Text(i.title),
            ),
        ],
      ),
    );
    if (picked != null) setState(() => _issueId = picked.id);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(taskRepositoryProvider).saveDecision(
            date: widget.date,
            slot: widget.slot,
            decisionText: _decision.text.trim(),
            rationale: _rationale.text.trim(),
            participation: _participation,
            linkedTaskId: _taskId,
            linkedIssueId: _issueId,
            outcomeReflection: _reflection.text.trim(),
          );
      if (mounted) await showNotice(context, '决策已保存到本机');
    } catch (e) {
      if (mounted) await showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _OpenQuestionCard extends ConsumerStatefulWidget {
  const _OpenQuestionCard({super.key, required this.date});
  final String date;

  @override
  ConsumerState<_OpenQuestionCard> createState() => _OpenQuestionCardState();
}

class _OpenQuestionCardState extends ConsumerState<_OpenQuestionCard> {
  final _title = TextEditingController();
  final _judgment = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  String get _id => const Uuid().v5(Namespace.url.value, 't5:daily-question:${widget.date}');

  @override
  void dispose() {
    _title.dispose();
    _judgment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Issue?>(
      stream: ref.watch(taskRepositoryProvider).watchIssue(_id),
      builder: (context, snapshot) {
        final issue = snapshot.data;
        if (!_loaded && issue != null) {
          _title.text = issue.title;
          _judgment.text = issue.initialJudgment;
          _loaded = true;
        }
        return SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle(
                '一个还没想清楚的问题',
                subtitle: '记录它，不必现在调用 AI；之后去问题箱集中处理',
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: '问题',
                  hintText: '例如：这个项目继续投入的判断标准是什么？',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _judgment,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: '我的初步判断（可选）',
                  hintText: '先写下自己的直觉和依据',
                ),
              ),
              const SizedBox(height: 9),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      final id = _id;
                      final issue = await ref.read(taskRepositoryProvider).getIssue(id);
                      if (issue != null && context.mounted) {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('问题详情')),
                            body: Center(child: Text(issue.title)),
                          ),
                        ));
                      }
                    },
                    child: const Text('查看问题箱'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('保存问题'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      await showNotice(context, '先写下问题，哪怕只有一句');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(taskRepositoryProvider).saveDailyOpenQuestion(
            date: widget.date,
            title: _title.text,
            initialJudgment: _judgment.text,
          );
      if (mounted) await showNotice(context, '已保存到问题箱');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _ReflectionCard extends ConsumerStatefulWidget {
  const _ReflectionCard({super.key, required this.date, this.initial});
  final String date;
  final DailyReview? initial;

  @override
  ConsumerState<_ReflectionCard> createState() => _ReflectionCardState();
}

class _ReflectionCardState extends ConsumerState<_ReflectionCard> {
  late final TextEditingController _helped;
  late final TextEditingController _overreliance;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _helped = TextEditingController(text: widget.initial?.aiHelped ?? '');
    _overreliance = TextEditingController(text: widget.initial?.aiOverreliance ?? '');
  }

  @override
  void dispose() {
    _helped.dispose();
    _overreliance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('每日 AI 反思', subtitle: '由你自己记录，不根据调用次数推断依赖程度'),
          const SizedBox(height: 10),
          TextField(
            controller: _helped,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: '今天 AI 帮我完成了什么？',
              hintText: '具体到任务或判断，不必评价好坏',
            ),
          ),
          const SizedBox(height: 9),
          TextField(
            controller: _overreliance,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: '今天哪些地方，我把本应自己完成的思考交给了 AI？',
              hintText: '如果没有，可以留空',
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('保存反思'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(taskRepositoryProvider).saveDailyReview(
            date: widget.date,
            aiHelped: _helped.text.trim(),
            aiOverreliance: _overreliance.text.trim(),
          );
      final unlocked = await ref
          .read(gamificationProvider.notifier)
          .record(GamificationEventType.reviewCompleted, businessDate: widget.date);
      if (mounted) {
        await showNotice(context, '反思已保存到本机');
        if (unlocked != null) {
          await showTopNotice(context, '成就解锁：${unlocked.title}  +${unlocked.bonusPoints} 积分');
        }
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
