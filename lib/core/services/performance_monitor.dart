
import 'dart:collection';
import 'package:flutter/scheduler.dart';
import '../models/health_data.dart';

class PerformanceMonitor {
  static const int _windowSize = 60;
  
  final Queue<double> _buildTimes = Queue();
  double _lastPaintTimeMs = 0;
  int _jankFrameCount = 0;
  int _frameCount = 0;
  DateTime _windowStart = DateTime.now();

  void recordBuildTime(double ms) {
    _buildTimes.addLast(ms);
    if (_buildTimes.length > _windowSize) {
      _buildTimes.removeFirst();
    }
    if (ms > 16.67) {
      // Frame took more than one refresh cycle → jank
      _jankFrameCount++;
    }
    _frameCount++;
  }

  void recordPaintTime(double ms) {
    _lastPaintTimeMs = ms;
  }

  PerformanceMetrics get metrics {
    final avgBuild = _buildTimes.isEmpty
        ? 0.0
        : _buildTimes.reduce((a, b) => a + b) / _buildTimes.length;

    final elapsed =
        DateTime.now().difference(_windowStart).inMilliseconds / 1000.0;
    final fps = elapsed > 0 ? _frameCount / elapsed : 60.0;

    return PerformanceMetrics(
      avgBuildTimeMs: avgBuild,
      lastPaintTimeMs: _lastPaintTimeMs,
      fpsEstimate: fps.clamp(0, 120),
      jankFrameCount: _jankFrameCount,
    );
  }

  void reset() {
    _buildTimes.clear();
    _lastPaintTimeMs = 0;
    _jankFrameCount = 0;
    _frameCount = 0;
    _windowStart = DateTime.now();
  }

  // Register with Flutter's SchedulerBinding for accurate frame timing
  void attachToScheduler() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void detachFromScheduler() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final buildMs =
          timing.buildDuration.inMicroseconds / 1000.0;
      final paintMs =
          timing.rasterDuration.inMicroseconds / 1000.0;
      recordBuildTime(buildMs);
      recordPaintTime(paintMs);
    }
  }
}
