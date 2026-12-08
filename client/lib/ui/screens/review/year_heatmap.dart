import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../core/db/repository.dart';
import '../../../core/models/domain.dart';
import '../../theme/app_theme.dart';

class _HeatCellData {
  const _HeatCellData({required this.dateKey, required this.count});
  final String dateKey;
  final int count;
}

class YearHeatmap extends StatefulWidget {
  const YearHeatmap({super.key, required this.days, required this.loading});

  final List<WeeklyDayMetric> days;
  final bool loading;

  @override
  State<YearHeatmap> createState() => _YearHeatmapState();
}

class _YearHeatmapState extends State<YearHeatmap> {
  static const double _cellSize = 10;
  static const double _cellGap = 2;
  static const double _pitch = _cellSize + _cellGap;

  int _weekCount = 0;
  List<_HeatCellData> _cells = const [];
  int? _hoveredIndex;

  @override
  void initState() {
    super.initState();
    _rebuildGrid();
  }

  @override
  void didUpdateWidget(covariant YearHeatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.days, widget.days) &&
        !listEquals(oldWidget.days, widget.days)) {
      _rebuildGrid();
    }
  }

  void _rebuildGrid() {
    if (widget.days.isEmpty) {
      _weekCount = 0;
      _cells = const [];
      _hoveredIndex = null;
      return;
    }
    final counts = {for (final d in widget.days) d.date: d.completedTasks};
    final start = DateTime.parse(widget.days.first.date);
    final end = DateTime.parse(widget.days.last.date);
    final gridStart = start.subtract(Duration(days: start.weekday - 1));
    final gridEnd = end.add(Duration(days: 7 - end.weekday));
    _weekCount = gridEnd.difference(gridStart).inDays ~/ 7 + 1;
    final total = _weekCount * 7;
    _cells = List<_HeatCellData>.generate(total, (i) {
      final key = businessDateOf(gridStart.add(Duration(days: i)));
      return _HeatCellData(dateKey: key, count: counts[key] ?? 0);
    }, growable: false);
    if (_hoveredIndex != null && _hoveredIndex! >= _cells.length) {
      _hoveredIndex = null;
    }
  }

  void _updateHover(Offset localPosition) {
    final week = (localPosition.dx / _pitch).floor();
    final weekday = (localPosition.dy / _pitch).floor();
    if (week < 0 || week >= _weekCount || weekday < 0 || weekday >= 7) {
      if (_hoveredIndex != null) setState(() => _hoveredIndex = null);
      return;
    }
    final idx = week * 7 + weekday;
    if (idx != _hoveredIndex && idx >= 0 && idx < _cells.length) {
      setState(() => _hoveredIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (widget.loading && widget.days.isEmpty) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (_cells.isEmpty) return const SizedBox.shrink();

    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    final green = palette.successFg;
    Color levelColor(int level) {
      if (level <= 0) return base;
      return Color.alphaBlend(green.withValues(alpha: 0.16 + level * 0.16), base);
    }

    final levelColors = [
      levelColor(0),
      levelColor(1),
      levelColor(2),
      levelColor(3),
      levelColor(4),
    ];

    final hovered = _hoveredIndex == null ? null : _cells[_hoveredIndex!];
    final gridWidth = _weekCount * _pitch;
    const gridHeight = 7 * _pitch;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                const Text(
                  '过去365天完成热力',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                if (hovered != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.primarySoft,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '${hovered.dateKey} · 完成 ${hovered.count} 项',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: palette.onPrimarySoft,
                      ),
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('少', style: TextStyle(fontSize: 9.5, color: palette.muted)),
                const SizedBox(width: 4),
                for (var i = 0; i < 5; i++)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: levelColors[i],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                Text('多', style: TextStyle(fontSize: 9.5, color: palette.muted)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: RepaintBoundary(
            child: MouseRegion(
              onHover: (e) => _updateHover(e.localPosition),
              onExit: (_) {
                if (_hoveredIndex != null) setState(() => _hoveredIndex = null);
              },
              child: GestureDetector(
                onTapDown: (d) => _updateHover(d.localPosition),
                child: CustomPaint(
                  size: Size(gridWidth, gridHeight),
                  painter: _YearHeatmapPainter(
                    cells: _cells,
                    weekCount: _weekCount,
                    levelColors: levelColors,
                    hoveredIndex: _hoveredIndex,
                    highlightBorder: palette.primary,
                    cellSize: _cellSize,
                    pitch: _pitch,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _YearHeatmapPainter extends CustomPainter {
  const _YearHeatmapPainter({
    required this.cells,
    required this.weekCount,
    required this.levelColors,
    required this.hoveredIndex,
    required this.highlightBorder,
    required this.cellSize,
    required this.pitch,
  });

  final List<_HeatCellData> cells;
  final int weekCount;
  final List<Color> levelColors;
  final int? hoveredIndex;
  final Color highlightBorder;
  final double cellSize;
  final double pitch;

  static int _levelFor(int count) {
    if (count <= 0) return 0;
    if (count <= 1) return 1;
    if (count <= 3) return 2;
    if (count <= 5) return 3;
    return 4;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paints = [for (final c in levelColors) Paint()..color = c];
    const radius = Radius.circular(2);
    for (var week = 0; week < weekCount; week++) {
      final x = week * pitch + 1;
      for (var weekday = 0; weekday < 7; weekday++) {
        final idx = week * 7 + weekday;
        if (idx >= cells.length) continue;
        final y = weekday * pitch + 1;
        final rect = Rect.fromLTWH(x, y, cellSize, cellSize);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, radius),
          paints[_levelFor(cells[idx].count)],
        );
      }
    }
    if (hoveredIndex != null && hoveredIndex! < cells.length) {
      final week = hoveredIndex! ~/ 7;
      final weekday = hoveredIndex! % 7;
      final rect = Rect.fromLTWH(
        week * pitch + 1,
        weekday * pitch + 1,
        cellSize,
        cellSize,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, radius),
        Paint()
          ..color = highlightBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _YearHeatmapPainter oldDelegate) =>
      !identical(oldDelegate.cells, cells) ||
      oldDelegate.hoveredIndex != hoveredIndex ||
      oldDelegate.highlightBorder != highlightBorder ||
      !listEquals(oldDelegate.levelColors, levelColors);
}
