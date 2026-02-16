import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/local_database.dart';
import '../models/health_data.dart';
import '../services/health_connect_service.dart';
import '../services/performance_monitor.dart';
import '../services/sim_source.dart';
import '../utils/decimation.dart';


final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  return LocalDatabase();
});

final healthConnectServiceProvider =
    Provider<HealthConnectService>((ref) {
  final db = ref.watch(localDatabaseProvider);
  final svc = HealthConnectService(db);
  ref.onDispose(svc.dispose);
  return svc;
});

final simSourceProvider = Provider<SimSource>((ref) {
  final sim = SimSource();
  ref.onDispose(sim.dispose);
  return sim;
});

final performanceMonitorProvider = Provider<PerformanceMonitor>((ref) {
  final monitor = PerformanceMonitor();
  monitor.attachToScheduler();
  ref.onDispose(monitor.detachFromScheduler);
  return monitor;
});

// ---- Permission state ----

final permissionStateProvider =
    StateNotifierProvider<PermissionNotifier, PermissionState>((ref) {
  return PermissionNotifier(ref.watch(healthConnectServiceProvider));
});

class PermissionNotifier extends StateNotifier<PermissionState> {
  final HealthConnectService _service;

  PermissionNotifier(this._service) : super(const PermissionState()) {
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    state = await _service.checkPermissions();
  }

  Future<void> requestPermissions() async {
    state = await _service.requestPermissions();
  }
}

// ---- SimSource toggle ----

final simEnabledProvider = StateProvider<bool>((ref) => false);

// ---- Dashboard state ----

final dashboardProvider =
    StateNotifierProvider<DashboardNotifier, DashboardState>((ref) {
  final db = ref.watch(localDatabaseProvider);
  final healthSvc = ref.watch(healthConnectServiceProvider);
  final simSrc = ref.watch(simSourceProvider);
  final simEnabled = ref.watch(simEnabledProvider);

  return DashboardNotifier(
    db: db,
    healthService: healthSvc,
    simSource: simSrc,
    simEnabled: simEnabled,
  );
});

class DashboardNotifier extends StateNotifier<DashboardState> {
  final LocalDatabase db;
  final HealthConnectService healthService;
  final SimSource simSource;
  final bool simEnabled;

  StreamSubscription? _stepsSub;
  StreamSubscription? _hrSub;
  Timer? _refreshTimer;
  int _stepsWindowMinutes = 60;

  DashboardNotifier({
    required this.db,
    required this.healthService,
    required this.simSource,
    required this.simEnabled,
  }) : super(const DashboardState()) {
    _init();
  }

  Future<void> _init() async {
    state = state.copyWith(isLoading: true);

    if (simEnabled) {
      _subscribeToSim();
    } else {
      await healthService.startListening();
      _subscribeToHealth();
    }

    await _refreshCharts();
    state = state.copyWith(isLoading: false);

    // Refresh UI every 5s to update chart windows
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _refreshCharts(),
    );
  }

  void _subscribeToHealth() {
    _stepsSub = healthService.stepsStream.listen((record) async {
      await db.insertStepsBatch([record]);
      await _refreshCharts();
    });
    _hrSub = healthService.heartRateStream.listen((record) async {
      await db.insertHeartRateBatch([record]);
      await _refreshCharts();
    });
  }

  void _subscribeToSim() {
    simSource.start();
    _stepsSub = simSource.stepsStream.listen((record) async {
      await db.insertStepsBatch([record]);
      await _refreshCharts();
    });
    _hrSub = simSource.heartRateStream.listen((record) async {
      await db.insertHeartRateBatch([record]);
      await _refreshCharts();
    });
  }

  Future<void> _refreshCharts() async {
    final totalSteps = await db.getTotalStepsToday();
    final latestHr = await db.getLatestHeartRate();
    final stepsData = await db.getStepsLastNMinutes(_stepsWindowMinutes);
    final hrData = await db.getHeartRateLastNMinutes(60);

    // Decimate HR data (LTTB, max 200 points)
    final decimatedHr = decimateLTTB(hrData, 200);

    if (mounted) {
      state = state.copyWith(
        totalStepsToday: totalSteps,
        currentHeartRate: latestHr?.bpm,
        lastHeartRateTime: latestHr?.timestamp,
        stepsChartData: stepsData,
        heartRateChartData: decimatedHr,
        updateCount: state.updateCount + 1,
      );
    }
  }

  void setStepsWindow(int minutes) {
    _stepsWindowMinutes = minutes;
    _refreshCharts();
  }

  @override
  void dispose() {
    _stepsSub?.cancel();
    _hrSub?.cancel();
    _refreshTimer?.cancel();
    if (simEnabled) simSource.stop();
    super.dispose();
  }
}

// ---- Performance metrics ----

final performanceMetricsProvider = Provider<PerformanceMetrics>((ref) {
  final monitor = ref.watch(performanceMonitorProvider);
  return monitor.metrics;
});

// ---- HR smoothing toggle ----
final hrSmoothingProvider = StateProvider<bool>((ref) => false);
