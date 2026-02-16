// lib/presentation/widgets/interactive_chart.dart
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../core/models/health_data.dart';
import '../painters/steps_chart_painter.dart';
import '../painters/heart_rate_chart_painter.dart';

enum ChartType { steps, heartRate }

class InteractiveChart extends StatefulWidget {
  final ChartType type;
  final List<ChartDataPoint> data;
  final bool showSmoothed;
  final Color primaryColor;

  const InteractiveChart({
    super.key,
    required this.type,
    required this.data,
    this.showSmoothed = false,
    required this.primaryColor,
  });

  @override
  State<InteractiveChart> createState() => _InteractiveChartState();
}

class _InteractiveChartState extends State<InteractiveChart> {
  double _scaleX = 1.0;
  double _offsetX = 0.0;
  int? _tooltipIndex;

  double _prevScaleX = 1.0;
  double _prevOffsetX = 0.0;

  int? _findNearestPoint(Offset localPos, Size size) {
    if (widget.data.isEmpty) return null;
    const paddingLeft = 48.0;
    const paddingRight = 16.0;
    final chartWidth = size.width - paddingLeft - paddingRight;
    final n = widget.data.length;
    final barAreaWidth = chartWidth * _scaleX;

    final relX = localPos.dx - paddingLeft - _offsetX;
    final idx = ((relX / barAreaWidth) * n).round().clamp(0, n - 1);
    return idx;
  }

  void _clampOffset(double chartWidth) {
    final maxOffset = 0.0;
    final minOffset = -(chartWidth * (_scaleX - 1));
    _offsetX = _offsetX.clamp(minOffset, maxOffset);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final gridColor = colorScheme.onSurface.withOpacity(0.1);
    final textColor = colorScheme.onSurface.withOpacity(0.6);

    return LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);

      return GestureDetector(
        onScaleStart: (details) {
          _prevScaleX = _scaleX;
          _prevOffsetX = _offsetX;
        },
        onScaleUpdate: (details) {
          setState(() {
            if (details.pointerCount >= 2) {
              // Pinch zoom
              _scaleX = (_prevScaleX * details.scale).clamp(0.5, 10.0);
            }
            // Pan
            _offsetX = _prevOffsetX + details.focalPointDelta.dx;
            _clampOffset(size.width - 64);
          });
        },
        onTapDown: (details) {
          setState(() {
            _tooltipIndex =
                _findNearestPoint(details.localPosition, size);
          });
        },
        onTapUp: (_) {
          setState(() => _tooltipIndex = null);
        },
        onLongPressMoveUpdate: (details) {
          setState(() {
            _tooltipIndex =
                _findNearestPoint(details.localPosition, size);
          });
        },
        onLongPressEnd: (_) {
          setState(() => _tooltipIndex = null);
        },
        child: RepaintBoundary(
          child: CustomPaint(
            size: size,
            painter: widget.type == ChartType.steps
                ? StepsChartPainter(
                    data: widget.data,
                    scaleX: _scaleX,
                    offsetX: _offsetX,
                    tooltipIndex: _tooltipIndex,
                    primaryColor: widget.primaryColor,
                    gridColor: gridColor,
                    textColor: textColor,
                  )
                : HeartRateChartPainter(
                    data: widget.data,
                    scaleX: _scaleX,
                    offsetX: _offsetX,
                    tooltipIndex: _tooltipIndex,
                    showSmoothed: widget.showSmoothed,
                    lineColor: widget.primaryColor,
                    fillColor: widget.primaryColor,
                    gridColor: gridColor,
                    textColor: textColor,
                  ),
          ),
        ),
      );
    });
  }
}
