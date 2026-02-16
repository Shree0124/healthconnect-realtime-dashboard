import 'dart:convert';

class StepsRecord {
  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final int count;

  const StepsRecord({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.count,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'start_time': startTime.millisecondsSinceEpoch,
        'end_time': endTime.millisecondsSinceEpoch,
        'count': count,
      };

  factory StepsRecord.fromMap(Map<String, dynamic> map) => StepsRecord(
        id: map['id'] as String,
        startTime:
            DateTime.fromMillisecondsSinceEpoch(map['start_time'] as int),
        endTime: DateTime.fromMillisecondsSinceEpoch(map['end_time'] as int),
        count: map['count'] as int,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StepsRecord &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class HeartRateRecord {
  final String id;
  final DateTime timestamp;
  final int bpm;

  const HeartRateRecord({
    required this.id,
    required this.timestamp,
    required this.bpm,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'bpm': bpm,
      };

  factory HeartRateRecord.fromMap(Map<String, dynamic> map) => HeartRateRecord(
        id: map['id'] as String,
        timestamp:
            DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
        bpm: map['bpm'] as int,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HeartRateRecord &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class ChartDataPoint {
  final DateTime time;
  final double value;

  const ChartDataPoint({required this.time, required this.value});
}

class DashboardState {
  final int totalStepsToday;
  final int? currentHeartRate;
  final DateTime? lastHeartRateTime;
  final List<ChartDataPoint> stepsChartData;
  final List<ChartDataPoint> heartRateChartData;
  final bool isLoading;
  final String? error;
  final int updateCount;

  const DashboardState({
    this.totalStepsToday = 0,
    this.currentHeartRate,
    this.lastHeartRateTime,
    this.stepsChartData = const [],
    this.heartRateChartData = const [],
    this.isLoading = false,
    this.error,
    this.updateCount = 0,
  });

  DashboardState copyWith({
    int? totalStepsToday,
    int? currentHeartRate,
    DateTime? lastHeartRateTime,
    List<ChartDataPoint>? stepsChartData,
    List<ChartDataPoint>? heartRateChartData,
    bool? isLoading,
    String? error,
    int? updateCount,
  }) {
    return DashboardState(
      totalStepsToday: totalStepsToday ?? this.totalStepsToday,
      currentHeartRate: currentHeartRate ?? this.currentHeartRate,
      lastHeartRateTime: lastHeartRateTime ?? this.lastHeartRateTime,
      stepsChartData: stepsChartData ?? this.stepsChartData,
      heartRateChartData: heartRateChartData ?? this.heartRateChartData,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      updateCount: updateCount ?? this.updateCount,
    );
  }
}

class PerformanceMetrics {
  final double avgBuildTimeMs;
  final double lastPaintTimeMs;
  final double fpsEstimate;
  final int jankFrameCount;

  const PerformanceMetrics({
    this.avgBuildTimeMs = 0,
    this.lastPaintTimeMs = 0,
    this.fpsEstimate = 60,
    this.jankFrameCount = 0,
  });

  bool get meetsTargets => avgBuildTimeMs <= 8.0 && jankFrameCount == 0;
}
