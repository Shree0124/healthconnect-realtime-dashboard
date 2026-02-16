// test/golden/chart_golden_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_connect_dashboard/core/models/health_data.dart';
import 'package:health_connect_dashboard/presentation/painters/steps_chart_painter.dart';
import 'package:health_connect_dashboard/presentation/painters/heart_rate_chart_painter.dart';
import 'package:health_connect_dashboard/presentation/widgets/interactive_chart.dart';

/// Deterministic synthetic dataset for golden tests.
/// All timestamps and values are fixed.
List<ChartDataPoint> _fixedStepsData() {
  final base = DateTime(2025, 1, 15, 10, 0, 0);
  return List.generate(
    60,
    (i) => ChartDataPoint(
      time: base.add(Duration(minutes: i)),
      value: (50 + (i % 20) * 10).toDouble(),
    ),
  );
}

List<ChartDataPoint> _fixedHeartRateData() {
  final base = DateTime(2025, 1, 15, 10, 0, 0);
  return List.generate(
    120,
    (i) => ChartDataPoint(
      time: base.add(Duration(seconds: i * 30)),
      value: (72 + (i % 15) * 2).toDouble(),
    ),
  );
}

void main() {
  group('Steps chart golden tests', () {
    testWidgets('renders with synthetic data', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 200));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 200,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: StepsChartPainter(
                    data: _fixedStepsData(),
                    primaryColor: const Color(0xFF4CAF50),
                    gridColor: Colors.white12,
                    textColor: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('goldens/steps_chart.png'),
      );
    });

    testWidgets('renders empty state', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 200));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 200,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: StepsChartPainter(
                    data: const [],
                    primaryColor: const Color(0xFF4CAF50),
                    gridColor: Colors.white12,
                    textColor: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('goldens/steps_chart_empty.png'),
      );
    });
  });

  group('Heart rate chart golden tests', () {
    testWidgets('renders with synthetic data', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 200));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 200,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: HeartRateChartPainter(
                    data: _fixedHeartRateData(),
                    lineColor: const Color(0xFFE53935),
                    fillColor: const Color(0xFFE53935),
                    gridColor: Colors.white12,
                    textColor: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('goldens/hr_chart.png'),
      );
    });

    testWidgets('renders with smoothing enabled', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 200));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 200,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: HeartRateChartPainter(
                    data: _fixedHeartRateData(),
                    showSmoothed: true,
                    lineColor: const Color(0xFFE53935),
                    fillColor: const Color(0xFFE53935),
                    gridColor: Colors.white12,
                    textColor: Colors.white54,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('goldens/hr_chart_smoothed.png'),
      );
    });
  });

  group('InteractiveChart widget', () {
    testWidgets('builds without errors', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 200,
              child: InteractiveChart(
                type: ChartType.steps,
                data: _fixedStepsData(),
                primaryColor: const Color(0xFF4CAF50),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(InteractiveChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HR chart builds without errors', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 200,
              child: InteractiveChart(
                type: ChartType.heartRate,
                data: _fixedHeartRateData(),
                primaryColor: const Color(0xFFE53935),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(InteractiveChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
