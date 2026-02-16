// lib/presentation/painters/steps_chart_painter.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/models/health_data.dart';

class StepsChartPainter extends CustomPainter {
  final List<ChartDataPoint> data;
  final double scaleX;
  final double offsetX;
  final int? tooltipIndex;
  final Color primaryColor;
  final Color gridColor;
  final Color textColor;

  // Pre-allocated paint objects — no per-frame allocations
  final Paint _barPaint;
  final Paint _gridPaint;
  final Paint _tooltipBgPaint;
  final Paint _highlightPaint;

  StepsChartPainter({
    required this.data,
    this.scaleX = 1.0,
    this.offsetX = 0.0,
    this.tooltipIndex,
    required this.primaryColor,
    required this.gridColor,
    required this.textColor,
  })  : _barPaint = Paint()
          ..color = primaryColor
          ..style = PaintingStyle.fill,
        _gridPaint = Paint()
          ..color = gridColor
          ..strokeWidth = 0.5
          ..style = PaintingStyle.stroke,
        _tooltipBgPaint = Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
        _highlightPaint = Paint()
          ..color = Colors.white.withOpacity(0.3)
          ..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) {
      _drawEmptyState(canvas, size);
      return;
    }

    const double paddingLeft = 48;
    const double paddingRight = 16;
    const double paddingTop = 16;
    const double paddingBottom = 36;

    final chartRect = Rect.fromLTRB(
      paddingLeft,
      paddingTop,
      size.width - paddingRight,
      size.height - paddingBottom,
    );

    // Find max value
    double maxVal = data.map((d) => d.value).reduce(math.max);
    if (maxVal == 0) maxVal = 100;

    final int n = data.length;
    final double barAreaWidth = chartRect.width * scaleX;
    final double barWidth = (barAreaWidth / math.max(n, 1)).clamp(2.0, 40.0);

    // Clip to chart area
    canvas.save();
    canvas.clipRect(chartRect);

    // Draw grid lines (4 horizontal)
    for (int i = 0; i <= 4; i++) {
      final y = chartRect.bottom - (i / 4) * chartRect.height;
      canvas.drawLine(
          Offset(chartRect.left, y), Offset(chartRect.right, y), _gridPaint);
    }

    // Draw bars
    for (int i = 0; i < n; i++) {
      final x = chartRect.left +
          offsetX +
          i * (barAreaWidth / n);
      final barHeight =
          (data[i].value / maxVal) * chartRect.height;
      final rect = Rect.fromLTWH(
        x + 1,
        chartRect.bottom - barHeight,
        barWidth - 2,
        barHeight,
      );

      if (rect.right < chartRect.left || rect.left > chartRect.right) continue;

      // Gradient effect: slightly lighter at top
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [primaryColor.withOpacity(0.9), primaryColor],
      );
      _barPaint.shader = gradient.createShader(rect);

      // Rounded top corners via RRect
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(rrect, _barPaint);

      // Highlight for tooltip
      if (tooltipIndex == i) {
        canvas.drawRRect(rrect, _highlightPaint);
      }
    }

    canvas.restore();

    // Y-axis labels (drawn outside clip)
    final tp0 = _makeTextPainter('0', textColor, 10);
    final tpMax = _makeTextPainter(
        _formatSteps(maxVal.toInt()), textColor, 10);
    tp0.paint(canvas,
        Offset(paddingLeft - tp0.width - 4, chartRect.bottom - tp0.height));
    tpMax.paint(
        canvas, Offset(paddingLeft - tpMax.width - 4, chartRect.top));

    // X-axis time labels
    if (n > 0) {
      final first = data.first.time;
      final last = data.last.time;
      final firstLabel =
          _makeTextPainter(_formatTime(first), textColor, 9);
      final lastLabel =
          _makeTextPainter(_formatTime(last), textColor, 9);
      firstLabel.paint(
          canvas,
          Offset(chartRect.left + offsetX,
              chartRect.bottom + 4));
      lastLabel.paint(
          canvas,
          Offset(
              math.max(chartRect.left,
                  chartRect.right - lastLabel.width),
              chartRect.bottom + 4));
    }

    // Tooltip
    if (tooltipIndex != null && tooltipIndex! < n) {
      final i = tooltipIndex!;
      final x = chartRect.left + offsetX + i * (barAreaWidth / n);
      if (x >= chartRect.left && x <= chartRect.right) {
        _drawTooltip(canvas, size, x, data[i], chartRect);
      }
    }
  }

  void _drawTooltip(
    Canvas canvas,
    Size size,
    double x,
    ChartDataPoint point,
    Rect chartRect,
  ) {
    const double padding = 6;
    final timeStr = _formatTimeDetailed(point.time);
    final valueStr = '${point.value.toInt()} steps';

    final timeTp = _makeTextPainter(timeStr, Colors.white70, 10);
    final valueTp = _makeTextPainter(valueStr, Colors.white, 12);

    final tipW = math.max(timeTp.width, valueTp.width) + padding * 2;
    final tipH = timeTp.height + valueTp.height + padding * 3;

    var tipX = x - tipW / 2;
    var tipY = chartRect.top + padding;

    // Keep within bounds
    tipX = tipX.clamp(0.0, size.width - tipW);

    final bgRect =
        RRect.fromRectAndRadius(Rect.fromLTWH(tipX, tipY, tipW, tipH),
            const Radius.circular(6));
    canvas.drawRRect(bgRect, _tooltipBgPaint);

    timeTp.paint(canvas, Offset(tipX + padding, tipY + padding));
    valueTp.paint(
        canvas, Offset(tipX + padding, tipY + padding + timeTp.height + 2));
  }

  void _drawEmptyState(Canvas canvas, Size size) {
    final tp = _makeTextPainter('No data yet', textColor.withOpacity(0.4), 13);
    tp.paint(
        canvas,
        Offset(
            size.width / 2 - tp.width / 2, size.height / 2 - tp.height / 2));
  }

  TextPainter _makeTextPainter(String text, Color color, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
          text: text, style: TextStyle(color: color, fontSize: fontSize)),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    return tp;
  }

  String _formatSteps(int steps) {
    if (steps >= 1000) return '${(steps / 1000).toStringAsFixed(1)}k';
    return steps.toString();
  }

  String _formatTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _formatTimeDetailed(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';

  @override
  bool shouldRepaint(StepsChartPainter old) =>
      old.data != data ||
      old.scaleX != scaleX ||
      old.offsetX != offsetX ||
      old.tooltipIndex != tooltipIndex;
}
