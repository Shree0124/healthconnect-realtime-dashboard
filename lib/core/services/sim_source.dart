// lib/core/services/sim_source.dart
import 'dart:async';
import 'dart:math';
import '../models/health_data.dart';

class SimSource {
  static bool get isEnabled {
    const bool isRelease = bool.fromEnvironment('dart.vm.product');
    return !isRelease;
  }

  final _stepsController = StreamController<StepsRecord>.broadcast();
  final _heartRateController = StreamController<HeartRateRecord>.broadcast();
  final _random = Random(42); 

  Timer? _stepsTimer;
  Timer? _heartRateTimer;
  bool _isRunning = false;
  int _simStepCount = 0;
  int _simHrBase = 72;
  int _simIndex = 0;

  Stream<StepsRecord> get stepsStream => _stepsController.stream;
  Stream<HeartRateRecord> get heartRateStream => _heartRateController.stream;

  bool get isRunning => _isRunning;

  void start() {
    if (!isEnabled || _isRunning) return;
    _isRunning = true;

    // Emit steps every 10 seconds
    _stepsTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      final steps = 5 + _random.nextInt(50);
      _simStepCount += steps;
      final now = DateTime.now();
      final record = StepsRecord(
        id: 'sim_steps_${_simIndex++}',
        startTime: now.subtract(const Duration(seconds: 10)),
        endTime: now,
        count: steps,
      );
      _stepsController.add(record);
    });

    // Emit HR every 5 seconds with realistic variation
    _heartRateTimer = Timer.periodic(const Duration(seconds: 5), (t) {
      // Sine wave + noise for realistic HR
      final phase = t.tick * 0.1;
      final variation = (_random.nextDouble() * 6 - 3).round();
      _simHrBase = (70 + (sin(phase) * 15).round() + variation).clamp(55, 180);
      final record = HeartRateRecord(
        id: 'sim_hr_${_simIndex++}',
        timestamp: DateTime.now(),
        bpm: _simHrBase,
      );
      _heartRateController.add(record);
    });
  }

  void stop() {
    _stepsTimer?.cancel();
    _heartRateTimer?.cancel();
    _isRunning = false;
  }

  void reset() {
    stop();
    _simStepCount = 0;
    _simHrBase = 72;
    _simIndex = 0;
  }

  void dispose() {
    stop();
    _stepsController.close();
    _heartRateController.close();
  }
}
