// lib/core/services/health_connect_service.dart
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:health/health.dart';
import '../models/health_data.dart';
import '../data/local_database.dart';

enum PermissionStatus { unknown, granted, denied, partiallyGranted }

class PermissionState {
  final PermissionStatus steps;
  final PermissionStatus heartRate;

  const PermissionState({
    this.steps = PermissionStatus.unknown,
    this.heartRate = PermissionStatus.unknown,
  });

  bool get allGranted =>
      steps == PermissionStatus.granted &&
      heartRate == PermissionStatus.granted;

  bool get anyGranted =>
      steps == PermissionStatus.granted ||
      heartRate == PermissionStatus.granted;
}

class HealthConnectService {
  static const _passiveChannel =
      EventChannel('com.archlelabs.healthdashboard/passive_health');
  static const _pollInterval = Duration(seconds: 5);

  final Health _health = Health();
  final LocalDatabase _db;
  final _stepsController = StreamController<StepsRecord>.broadcast();
  final _heartRateController = StreamController<HeartRateRecord>.broadcast();

  StreamSubscription<dynamic>? _passiveSubscription;
  Timer? _pollTimer;
  bool _usePassiveListener = false;
  String? _changesToken;

  Stream<StepsRecord> get stepsStream => _stepsController.stream;
  Stream<HeartRateRecord> get heartRateStream => _heartRateController.stream;

  HealthConnectService(this._db);

  static final List<HealthDataType> _types = [
    HealthDataType.STEPS,
    HealthDataType.HEART_RATE,
  ];

  Future<PermissionState> checkPermissions() async {
    try {
      final stepsGranted =
          await _health.hasPermissions([HealthDataType.STEPS]) ?? false;
      final hrGranted =
          await _health.hasPermissions([HealthDataType.HEART_RATE]) ?? false;
      return PermissionState(
        steps: stepsGranted
            ? PermissionStatus.granted
            : PermissionStatus.denied,
        heartRate: hrGranted
            ? PermissionStatus.granted
            : PermissionStatus.denied,
      );
    } catch (_) {
      return const PermissionState();
    }
  }

  Future<PermissionState> requestPermissions() async {
    try {
      await _health.configure();
      final granted = await _health.requestAuthorization(_types);
      if (granted) {
        return const PermissionState(
          steps: PermissionStatus.granted,
          heartRate: PermissionStatus.granted,
        );
      }
      return await checkPermissions();
    } catch (_) {
      return const PermissionState(
        steps: PermissionStatus.denied,
        heartRate: PermissionStatus.denied,
      );
    }
  }

  Future<void> startListening() async {
    final perms = await checkPermissions();
    if (!perms.anyGranted) return;

    // Try Passive Listener first
    try {
      _passiveSubscription = _passiveChannel.receiveBroadcastStream().listen(
        _handlePassiveEvent,
        onError: (_) => _startPolling(),
      );
      _usePassiveListener = true;
    } catch (_) {
      _startPolling();
    }

    await _fetchLatestData();
  }

  void _handlePassiveEvent(dynamic event) {
    if (event is Map) {
      final type = event['type'] as String?;
      if (type == 'steps') {
        final record = StepsRecord(
          id: event['id'] as String,
          startTime: DateTime.fromMillisecondsSinceEpoch(
              event['start_time'] as int),
          endTime:
              DateTime.fromMillisecondsSinceEpoch(event['end_time'] as int),
          count: event['count'] as int,
        );
        _stepsController.add(record);
        _db.insertStepsBatch([record]);
      } else if (type == 'heart_rate') {
        final record = HeartRateRecord(
          id: event['id'] as String,
          timestamp:
              DateTime.fromMillisecondsSinceEpoch(event['ts'] as int),
          bpm: event['bpm'] as int,
        );
        _heartRateController.add(record);
        _db.insertHeartRateBatch([record]);
      }
    }
  }

  void _startPolling() {
    _usePassiveListener = false;
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _fetchLatestData());
  }

  final Set<String> _seenStepIds = {};
  final Set<String> _seenHrIds = {};

  Future<void> _fetchLatestData() async {
    try {
      final now = DateTime.now();
      final since = now.subtract(const Duration(minutes: 2));

      final data = await _health.getHealthDataFromTypes(
        types: _types,
        startTime: since,
        endTime: now,
      );

      final newSteps = <StepsRecord>[];
      final newHr = <HeartRateRecord>[];

      for (final point in data) {
        if (point.type == HealthDataType.STEPS) {
          final id =
              '${point.dateFrom.millisecondsSinceEpoch}_${point.dateTo.millisecondsSinceEpoch}';
          if (!_seenStepIds.contains(id)) {
            _seenStepIds.add(id);
            final r = StepsRecord(
              id: id,
              startTime: point.dateFrom,
              endTime: point.dateTo,
              count: (point.value as NumericHealthValue).numericValue.toInt(),
            );
            newSteps.add(r);
            _stepsController.add(r);
          }
        } else if (point.type == HealthDataType.HEART_RATE) {
          final id =
              '${point.dateFrom.millisecondsSinceEpoch}_${point.dateTo.millisecondsSinceEpoch}';
          if (!_seenHrIds.contains(id)) {
            _seenHrIds.add(id);
            final r = HeartRateRecord(
              id: id,
              timestamp: point.dateFrom,
              bpm: (point.value as NumericHealthValue).numericValue.toInt(),
            );
            newHr.add(r);
            _heartRateController.add(r);
          }
        }
      }

      // Coalesce bursts: only write if there's new data
      if (newSteps.isNotEmpty) await _db.insertStepsBatch(newSteps);
      if (newHr.isNotEmpty) await _db.insertHeartRateBatch(newHr);

      // Limit seen ID sets to avoid unbounded growth
      if (_seenStepIds.length > 1000) _seenStepIds.clear();
      if (_seenHrIds.length > 1000) _seenHrIds.clear();
    } catch (_) {
 
    }
  }

  Future<void> stopListening() async {
    await _passiveSubscription?.cancel();
    _pollTimer?.cancel();
  }

  void dispose() {
    stopListening();
    _stepsController.close();
    _heartRateController.close();
  }
}
