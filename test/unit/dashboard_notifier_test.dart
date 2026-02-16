// test/unit/dashboard_notifier_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:health_connect_dashboard/core/models/health_data.dart';
import 'package:health_connect_dashboard/core/utils/decimation.dart';

void main() {
  group('ChartDataPoint model', () {
    test('creates correctly', () {
      final now = DateTime.now();
      final point = ChartDataPoint(time: now, value: 42.0);
      expect(point.value, 42.0);
      expect(point.time, now);
    });
  });

  group('StepsRecord deduplication', () {
    test('equal IDs are considered duplicates', () {
      final a = StepsRecord(
        id: 'abc123',
        startTime: DateTime(2025),
        endTime: DateTime(2025, 1, 1, 0, 1),
        count: 100,
      );
      final b = StepsRecord(
        id: 'abc123',
        startTime: DateTime(2025),
        endTime: DateTime(2025, 1, 1, 0, 1),
        count: 200,
      );
      expect(a, equals(b));
      final set = <StepsRecord>{a, b};
      expect(set.length, 1);
    });

    test('different IDs are distinct', () {
      final a = StepsRecord(
        id: 'id_a',
        startTime: DateTime(2025),
        endTime: DateTime(2025, 1, 1, 0, 1),
        count: 50,
      );
      final b = StepsRecord(
        id: 'id_b',
        startTime: DateTime(2025),
        endTime: DateTime(2025, 1, 1, 0, 1),
        count: 50,
      );
      expect(a, isNot(equals(b)));
    });
  });

  group('HeartRateRecord deduplication', () {
    test('equal IDs deduplicate in sets', () {
      final a = HeartRateRecord(
        id: 'hr_1',
        timestamp: DateTime(2025),
        bpm: 72,
      );
      final b = HeartRateRecord(
        id: 'hr_1',
        timestamp: DateTime(2025),
        bpm: 80,
      );
      final set = <HeartRateRecord>{a, b};
      expect(set.length, 1);
    });
  });

  group('DashboardState coalescing', () {
    test('copyWith merges only changed fields', () {
      const initial = DashboardState(totalStepsToday: 100);
      final updated = initial.copyWith(totalStepsToday: 200);
      expect(updated.totalStepsToday, 200);
      expect(updated.currentHeartRate, null);
    });

    test('error field can be nulled', () {
      const s = DashboardState(error: 'oops');
      final s2 = s.copyWith(error: null);
      expect(s2.error, null);
    });

    test('updateCount increments correctly', () {
      const s = DashboardState(updateCount: 5);
      final s2 = s.copyWith(updateCount: s.updateCount + 1);
      expect(s2.updateCount, 6);
    });
  });

  group('LTTB decimation', () {
    List<ChartDataPoint> makePoints(int n) {
      final now = DateTime.now();
      return List.generate(
        n,
        (i) => ChartDataPoint(
          time: now.add(Duration(seconds: i)),
          value: (i % 30).toDouble() + 60,
        ),
      );
    }

    test('returns original if data <= threshold', () {
      final pts = makePoints(10);
      final result = decimateLTTB(pts, 20);
      expect(result.length, 10);
    });

    test('decimates to threshold count', () {
      final pts = makePoints(1000);
      final result = decimateLTTB(pts, 100);
      expect(result.length, 100);
    });

    test('always keeps first and last point', () {
      final pts = makePoints(500);
      final result = decimateLTTB(pts, 50);
      expect(result.first.time, pts.first.time);
      expect(result.last.time, pts.last.time);
    });

    test('handles exactly threshold size', () {
      final pts = makePoints(50);
      final result = decimateLTTB(pts, 50);
      expect(result.length, 50);
    });
  });

  group('Moving average smoothing', () {
    test('window 1 returns same values', () {
      final pts = [
        ChartDataPoint(time: DateTime(2025), value: 10),
        ChartDataPoint(time: DateTime(2025, 1, 1, 0, 0, 1), value: 20),
        ChartDataPoint(time: DateTime(2025, 1, 1, 0, 0, 2), value: 30),
      ];
      final smoothed = movingAverage(pts, 1);
      expect(smoothed[0].value, closeTo(10, 0.001));
      expect(smoothed[1].value, closeTo(20, 0.001));
      expect(smoothed[2].value, closeTo(30, 0.001));
    });

    test('window 3 averages correctly', () {
      final now = DateTime(2025);
      final pts = List.generate(
        5,
        (i) => ChartDataPoint(
          time: now.add(Duration(seconds: i)),
          value: (i + 1).toDouble(), // 1, 2, 3, 4, 5
        ),
      );
      final smoothed = movingAverage(pts, 3);
      // Index 2: avg(1,2,3) = 2.0
      expect(smoothed[2].value, closeTo(2.0, 0.001));
      // Index 4: avg(3,4,5) = 4.0
      expect(smoothed[4].value, closeTo(4.0, 0.001));
    });

    test('preserves timestamps', () {
      final now = DateTime(2025);
      final pts = List.generate(
        3,
        (i) => ChartDataPoint(
          time: now.add(Duration(seconds: i)),
          value: i.toDouble(),
        ),
      );
      final smoothed = movingAverage(pts, 2);
      expect(smoothed[0].time, pts[0].time);
      expect(smoothed[1].time, pts[1].time);
    });
  });

  group('PerformanceMetrics', () {
    test('meetsTargets is true when under 8ms build, 0 jank', () {
      const m = PerformanceMetrics(
        avgBuildTimeMs: 4.5,
        jankFrameCount: 0,
        fpsEstimate: 60,
      );
      expect(m.meetsTargets, true);
    });

    test('meetsTargets is false when over 8ms build', () {
      const m = PerformanceMetrics(
        avgBuildTimeMs: 9.0,
        jankFrameCount: 0,
        fpsEstimate: 60,
      );
      expect(m.meetsTargets, false);
    });

    test('meetsTargets is false when jank > 0', () {
      const m = PerformanceMetrics(
        avgBuildTimeMs: 3.0,
        jankFrameCount: 1,
        fpsEstimate: 60,
      );
      expect(m.meetsTargets, false);
    });
  });
}
