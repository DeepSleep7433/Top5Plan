import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/repository.dart';
import '../../../core/models/domain.dart';
import '../../../core/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'year_heatmap.dart';

class RangeDetailCard extends ConsumerWidget {
  const RangeDetailCard({
    super.key,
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
    final palette = context.palette;
    final today = ref.watch(todayProvider);
    final heatmap = ref.watch(completionHeatmapProvider(today));
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: detail.when(
        loading: () => const LinearProgressIndicator(minHeight: 3),
        error: (e, _) => Text(
          '详情加载失败：$e',
          style: TextStyle(fontSize: 11, color: palette.dangerFg),
        ),
        data: (data) {
          final focusDays = data.days.where((d) => d.focusSeconds > 0).length;
          final reviewDays = data.days.where((d) => d.reviewed).length;
          final profile = _profileText(data, days, focusDays, reviewDays);
          final encouragement = _encouragement(days, focusDays, reviewDays);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('详情', style: Theme.of(context).textTheme.titleMedium),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '每日节奏、专注任务与未解决议程',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: palette.muted),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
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
                      Text(
                        startDate.substring(5),
                        style: TextStyle(fontSize: 10.5, color: palette.muted),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              YearHeatmap(
                days: heatmap.value ?? const [],
                loading: heatmap.isLoading,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.primarySoft.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      encouragement,
                      style: TextStyle(fontSize: 10.5, color: palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '专注最多的任务',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              if (data.focusTasks.isEmpty)
                Text(
                  '这个范围还没有专注记录',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                )
              else
                for (final f in data.focusTasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(Icons.timer_outlined, size: 14, color: palette.muted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            f.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        Text(
                          formatDuration(f.seconds),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '未解决议程',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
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
                Text(
                  '没有未解决问题',
                  style: TextStyle(fontSize: 11, color: palette.muted),
                )
              else
                for (final issue in data.openIssues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(Icons.help_outline, size: 14, color: palette.warningFg),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            issue.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        Text(
                          IssueStatus.fromValue(issue.status).label,
                          style: TextStyle(fontSize: 9.5, color: palette.muted),
                        ),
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
    final today = ref.read(todayProvider);
    final count =
        await ref.read(taskRepositoryProvider).carryOverOpenIssuesToDate(today);
    ref.invalidate(rangeDetailProvider((startDate: startDate, days: days)));
    ref.invalidate(issuesProvider);
    if (context.mounted) {
      showTopNotice(
        context,
        count == 0 ? '今日决策槽已满，未承接新问题' : '已承接 $count 个未解决问题到今日决策',
      );
    }
  }
}
