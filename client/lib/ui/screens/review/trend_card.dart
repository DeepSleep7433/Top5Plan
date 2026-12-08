import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../core/db/repository.dart';
import '../../../core/models/domain.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class TrendCard extends StatefulWidget {
  const TrendCard({
    super.key,
    required this.summary,
    required this.loading,
    required this.days,
  });

  final WeeklySummary? summary;
  final bool loading;
  final List<WeeklyDayMetric> days;

  @override
  State<TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends State<TrendCard> {
  bool _showTrendLine = true;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final s = widget.summary;
    final trend = _trendLabel(widget.days);
    final trendColor = trend == '上升'
        ? palette.successFg
        : trend == '下降'
            ? palette.warningFg
            : palette.muted;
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
                Text('趋势线', style: TextStyle(fontSize: 10.5, color: palette.muted)),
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
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '柱高 = 每日完成数量',
                  style: TextStyle(fontSize: 10.5, color: palette.muted),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: trendColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '趋势 $trend',
                    style: TextStyle(
                      fontSize: 10,
                      color: trendColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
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
            style: TextStyle(fontSize: 10.5, color: context.palette.muted)),
      ],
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
    final palette = context.palette;
    final maxValue = days.fold<int>(1, (m, d) => math.max(m, d.completedTasks));
    final lineColor = palette.primary;
    final values = [for (final d in days) d.completedTasks];
    return SizedBox(
      height: 112,
      child: Stack(
        children: [
          if (showTrendLine)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CompletionTrendPainter(
                    values: values,
                    maxValue: maxValue,
                    color: lineColor,
                  ),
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
                              color: palette.primary.withValues(alpha: 0.78),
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
                            maxLines: 1,
                            style: TextStyle(fontSize: 8.5, color: palette.muted),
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
      oldDelegate.maxValue != maxValue ||
      oldDelegate.color != color ||
      !listEquals(oldDelegate.values, values);
}
