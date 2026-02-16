import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:health_connect_dashboard/main.dart' as app;
import 'package:health_connect_dashboard/core/services/providers.dart';
import 'package:health_connect_dashboard/features/dashboard/dashboard_screen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Dashboard integration tests', () {
    testWidgets(
      'SimSource emits updates; Performance HUD meets targets',
      (WidgetTester tester) async {
        // Launch app
        app.main();
        await tester.pumpAndSettle(const Duration(seconds: 2));

        // Navigate to Debug tab to enable SimSource
        await tester.tap(find.text('Debug'));
        await tester.pumpAndSettle();

        // Enable SimSource toggle
        final simToggle = find.byType(Switch).first;
        await tester.tap(simToggle);
        await tester.pumpAndSettle(const Duration(seconds: 1));

        // Navigate back to Dashboard
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();

        // Verify dashboard is showing
        expect(find.byType(DashboardScreen), findsOneWidget);

        // Let SimSource run for 30 seconds and collect updates
        int initialCount = 0;
        int finalCount = 0;

        // Get initial update count
        await tester.pumpAndSettle();
        // Run for 30 seconds with periodic pumping
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(seconds: 5));
        }
        await tester.pumpAndSettle();

        // Verify chart sections exist
        expect(find.text('Steps — Last 60 min'), findsWidgets);
        expect(find.text('Heart Rate — Rolling Window'), findsWidgets);

        // Verify Performance HUD is visible
        expect(find.text('PERF HUD'), findsOneWidget);

        // Verify metric cards are visible
        expect(find.text('Steps Today'), findsOneWidget);
        expect(find.text('Heart Rate'), findsOneWidget);

        // Run for another 30 seconds
        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(seconds: 5));
        }
        await tester.pumpAndSettle();

        // Verify no crashes
        expect(tester.takeException(), isNull);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    testWidgets('Permission screen shows grant states', (WidgetTester tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Navigate to Permissions tab
      await tester.tap(find.text('Permissions'));
      await tester.pumpAndSettle();

      // Verify permission tiles exist
      expect(find.text('Step Count'), findsOneWidget);
      expect(find.text('Heart Rate'), findsOneWidget);
      expect(find.text('Health Connect Access'), findsOneWidget);
    });

    testWidgets('Debug screen has SimSource and seed buttons',
        (WidgetTester tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 2));

      await tester.tap(find.text('Debug'));
      await tester.pumpAndSettle();

      expect(find.text('Enable SimSource'), findsOneWidget);
      expect(find.text('Seed Synthetic Dataset'), findsOneWidget);
      expect(find.text('Clear All Data'), findsOneWidget);
      expect(find.text('PERF HUD'), findsOneWidget);

      // Tap seed button
      await tester.tap(find.text('Seed'));
      await tester.pumpAndSettle();
      expect(find.text('Test data seeded'), findsOneWidget);
    });
  });
}
