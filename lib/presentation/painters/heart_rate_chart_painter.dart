// lib/presentation/painters/heart_rate_chart_painter.dart
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/models/health_data.dart';

class HeartRateChartPainter extends CustomPainter {
  final List<ChartDataPoint> data;
  final double scaleX;
  final double offsetX;
  final int? tooltipIndex;
  final bool showSmoothed;
  final Color lineColor;
  final Color fillColor;
  final Color gridColor;
  final Color textColor;

  // Pre-allocated, no per-frame allocations
  final Paint _linePaint;
  final Paint _fillPaint;
  final Paint _gridPaint;
  final Paint _dotPaint;
  final Paint _tooltipBgPaint;
  final Paint _heartZonePaint;

  HeartRateChartPainter({
    required this.data,
    this.scaleX = 1.0,
    this.offsetX = 0.0,
    this.tooltipIndex,
    this.showSmoothed = false,
    required this.lineColor,
    required this.fillColor,
    required this.gridColor,
    required this.textColor,
  })  : _linePaint = Paint()
          ..color = lineColor
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
        _fillPaint = Paint()
          ..style = PaintingStyle.fill,
        _gridPaint = Paint()
          ..color = gridColor
          ..strokeWidth = 0.5,
        _dotPaint = Paint()
          ..color = lineColor
          ..style = PaintingStyle.fill,
        _tooltipBgPaint = Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
        _heartZonePaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) {
      _drawEmptyState(canvas, size);
      return;
    }

    const double paddingLeft = 48;
    const double paddingRight = 16;
    const double paddingTop = 24;
    const double paddingBottom = 36;

    final chartRect = Rect.fromLTRB(
      paddingLeft, paddingTop,
      size.width - paddingRight, size.height - paddingBottom,
    );

    // HR range with some padding
    double minVal =
        data.map((d) => d.value).reduce(math.min) - 5;
    double maxVal =
        data.map((d) => d.value).reduce(math.max) + 5;
    minVal = minVal.clamp(40, 200);
    maxVal = maxVal.clamp(50, 220);
    if (maxVal - minVal < 20) {
      minVal -= 10;
      maxVal += 10;
    }

    double valueToY(double v) {
      return chartRect.bottom -
          ((v - minVal) / (maxVal - minVal)) * chartRect.height;
    }

    double indexToX(int i) {
      return chartRect.left +
          offsetX +
          (i / math.max(data.length - 1, 1)) * chartRect.width * scaleX;
    }

    canvas.save();
    canvas.clipRect(chartRect);

    // Heart rate zone bands (Zone 2: 60–70% max HR ~108-126; Zone 3: 126-144)
    _drawZoneBands(canvas, chartRect, minVal, maxVal, valueToY);

    // Grid lines
    for (int i = 0; i <= 4; i++) {
      final y = chartRect.bottom - (i / 4) * chartRect.height;
      canvas.drawLine(
          Offset(chartRect.left, y), Offset(chartRect.right, y), _gridPaint);
    }

    // Build path for line
    final path = Path();
    final fillPath = Path();
    bool first = true;

    for (int i = 0; i < data.length; i++) {
      final x = indexToX(i);
      final y = valueToY(data[i].value);
      if (x < chartRect.left - 10 || x > chartRect.right + 10) continue;

      if (first) {
        path.moveTo(x, y);
        fillPath.moveTo(x, chartRect.bottom);
        fillPath.lineTo(x, y);
        first = false;
      } else {
        // Catmull-Rom to cubic Bezier for smooth curve
        if (i > 0 && i < data.length - 1) {
          final x0 = indexToX(i - 1);
          final y0 = valueToY(data[i - 1].value);
          final x2 = indexToX(i + 1);
          final y2 = valueToY(data[i + 1].value);
          final cp1x = x0 + (x - x0) * 0.5;
          final cp1y = y0 + (y - y0) * 0.0;
          final cp2x = x - (x2 - x) * 0.3;
          final cp2y = y;
          path.cubicTo(cp1x, cp1y, cp2x, cp2y, x, y);
          fillPath.cubicTo(cp1x, cp1y, cp2x, cp2y, x, y);
        } else {
          path.lineTo(x, y);
          fillPath.lineTo(x, y);
        }
      }
    }

    // Fill gradient under line
    if (!first) {
      final lastX = indexToX(data.length - 1);
      fillPath.lineTo(lastX, chartRect.bottom);
      fillPath.close();

      _fillPaint.shader = ui.Gradient.linear(
        Offset(0, chartRect.top),
        Offset(0, chartRect.bottom),
        [fillColor.withOpacity(0.4), fillColor.withOpacity(0.0)],
      );
      canvas.drawPath(fillPath, _fillPaint);
      canvas.drawPath(path, _linePaint);
    }

    // Tooltip dot
    if (tooltipIndex != null && tooltipIndex! < data.length) {
      final i = tooltipIndex!;
      final x = indexToX(i);
      if (x >= chartRect.left && x <= chartRect.right) {
        canvas.drawCircle(
            Offset(x, valueToY(data[i].value)), 5, _dotPaint);
        final innerDot = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
            Offset(x, valueToY(data[i].value)), 3, innerDot);
      }
    }

    canvas.restore();

    // Y-axis labels
    for (int i = 0; i <= 4; i++) {
      final v = minVal + (i / 4) * (maxVal - minVal);
      final y = valueToY(v);
      final tp = _makeTextPainter('${v.round()}', textColor, 9);
      tp.paint(canvas, Offset(paddingLeft - tp.width - 4, y - tp.height / 2));
    }

    // X-axis labels
    if (data.length > 1) {
      final firstTp = _makeTextPainter(_formatTime(data.first.time), textColor, 9);
      final lastTp = _makeTextPainter(_formatTime(data.last.time), textColor, 9);
      firstTp.paint(canvas,
          Offset(chartRect.left + offsetX, chartRect.bottom + 4));
      lastTp.paint(
          canvas,
          Offset(
              math.max(chartRect.left, chartRect.right - lastTp.width),
              chartRect.bottom + 4));
    }

    // Tooltip
    if (tooltipIndex != null && tooltipIndex! < data.length) {
      final i = tooltipIndex!;
      final x = indexToX(i);
      if (x >= chartRect.left && x <= chartRect.right) {
        _drawTooltip(canvas, size, x, data[i], chartRect);
      }
    }

    // BPM label
    if (data.isNotEmpty) {
      final lastBpm = data.last.value.toInt();
      final bpmTp = _makeTextPainter(
        '$lastBpm BPM',
        lineColor,
        12,
        bold: true,
      );
      bpmTp.paint(canvas, Offset(chartRect.right - bpmTp.width, paddingTop - 18));
    }
  }

  void _drawZoneBands(Canvas canvas, Rect chartRect, double minVal,
      double maxVal, double Function(double) valueToY) {
    // Zone 2: 108-126 bpm — green tint
    _heartZonePaint.color = Colors.green.withOpacity(0.06);
    final zone2Top = valueToY(126).clamp(chartRect.top, chartRect.bottom);
    final zone2Bottom = valueToY(108).clamp(chartRect.top, chartRect.bottom);
    if (zone2Bottom > zone2Top) {
      canvas.drawRect(
        Rect.fromLTRB(chartRect.left, zone2Top, chartRect.right, zone2Bottom),
        _heartZonePaint,
      );
    }

    // Zone 3: 126-144 bpm — yellow tint
    _heartZonePaint.color = Colors.amber.withOpacity(0.06);
    final zone3Top = valueToY(144).clamp(chartRect.top, chartRect.bottom);
    final zone3Bottom = valueToY(126).clamp(chartRect.top, chartRect.bottom);
    if (zone3Bottom > zone3Top) {
      canvas.drawRect(
        Rect.fromLTRB(chartRect.left, zone3Top, chartRect.right, zone3Bottom),
        _heartZonePaint,
      );
    }
  }

  void _drawTooltip(
      Canvas canvas, Size size, double x, ChartDataPoint point, Rect chartRect) {
    const double padding = 6;
    final timeStr = _formatTimeDetailed(point.time);
    final valueStr = '${point.value.toInt()} bpm';

    final timeTp = _makeTextPainter(timeStr, Colors.white70, 10);
    final valueTp = _makeTextPainter(valueStr, Colors.white, 12, bold: true);

    final tipW = math.max(timeTp.width, valueTp.width) + padding * 2;
    final tipH = timeTp.height + valueTp.height + padding * 3;

    var tipX = x - tipW / 2;
    const double tipY = 4;
    tipX = tipX.clamp(0.0, size.width - tipW);

    final bgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(tipX, tipY, tipW, tipH), const Radius.circular(6));
    canvas.drawRRect(bgRect, _tooltipBgPaint);
    timeTp.paint(canvas, Offset(tipX + padding, tipY + padding));
    valueTp.paint(
        canvas, Offset(tipX + padding, tipY + padding + timeTp.height + 2));
  }

  void _drawEmptyState(Canvas canvas, Size size) {
    final tp =
        _makeTextPainter('No heart rate data', textColor.withOpacity(0.4), 13);
    tp.paint(
        canvas,
        Offset(size.width / 2 - tp.width / 2,
            size.height / 2 - tp.height / 2));
  }

  TextPainter _makeTextPainter(String text, Color color, double fontSize,
      {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    return tp;
  }

  String _formatTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _formatTimeDetailed(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';

  @override
  bool shouldRepaint(HeartRateChartPainter old) =>
      old.data != data ||
      old.scaleX != scaleX ||
      old.offsetX != offsetX ||
      old.tooltipIndex != tooltipIndex ||
      old.showSmoothed != showSmoothed;
}
