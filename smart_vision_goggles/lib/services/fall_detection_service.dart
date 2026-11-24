import 'dart:async';
import 'dart:math';
import 'package:sensors_plus/sensors_plus.dart';

enum FallDetectionState { normal, freeFall, impactDetected }

typedef FallCallback = void Function(double accelMag, double pitch, double roll);

class FallDetectionService {
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;

  double _latestPitch = 0.0;
  double _latestRoll = 0.0;
  double _currentAccelMag = 1.0;

  FallDetectionState _state = FallDetectionState.normal;
  DateTime _stateChangeTime = DateTime.now();
  DateTime _lastFallTriggerTime = DateTime.fromMillisecondsSinceEpoch(0);

  final double freeFallThreshold;
  final double impactThreshold;
  final Duration fallCooldown;
  final FallCallback onFallDetected;

  bool _isListening = false;
  bool get isListening => _isListening;
  double get currentAccelMagnitude => _currentAccelMag;

  FallDetectionService({
    this.freeFallThreshold = 0.5,
    this.impactThreshold = 2.8,
    this.fallCooldown = const Duration(seconds: 15),
    required this.onFallDetected,
  });

  void start() {
    if (_isListening) return;
    _isListening = true;

    try {
      _gyroSub = gyroscopeEventStream().listen((GyroscopeEvent event) {
        _latestPitch = event.y;
        _latestRoll = event.x;
      }, onError: (err) {
        print("Gyroscope stream notice: $err");
      });

      _accelSub = accelerometerEventStream().listen((AccelerometerEvent event) {
        _processAccelerometerEvent(event);
      }, onError: (err) {
        print("Accelerometer stream notice: $err");
      });
    } catch (e) {
      print("Sensors not available on this platform/emulator: $e");
    }
  }

  void _processAccelerometerEvent(AccelerometerEvent event) {
    // Convert to G-force (1g = 9.80665 m/s^2)
    final double rawMag = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
    _currentAccelMag = rawMag / 9.80665;

    final now = DateTime.now();

    // Prevent re-triggering during cooldown
    if (now.difference(_lastFallTriggerTime) < fallCooldown) {
      return;
    }

    switch (_state) {
      case FallDetectionState.normal:
        if (_currentAccelMag < freeFallThreshold) {
          _state = FallDetectionState.freeFall;
          _stateChangeTime = now;
        }
        break;

      case FallDetectionState.freeFall:
        if (_currentAccelMag > impactThreshold) {
          _state = FallDetectionState.impactDetected;
          _stateChangeTime = now;
        } else if (now.difference(_stateChangeTime).inMilliseconds > 500) {
          // Timeout without impact -> reset
          _state = FallDetectionState.normal;
        }
        break;

      case FallDetectionState.impactDetected:
        // Wait 800ms post-impact to confirm orientation change / stillness
        if (now.difference(_stateChangeTime).inMilliseconds > 800) {
          _lastFallTriggerTime = now;
          _state = FallDetectionState.normal;
          onFallDetected(_currentAccelMag, _latestPitch, _latestRoll);
        }
        break;
    }
  }

  /// Manually simulates a fall trigger (useful for testing on emulator or in app UI)
  void simulateFall() {
    _lastFallTriggerTime = DateTime.now();
    onFallDetected(3.45, 78.5, 12.0);
  }

  void stop() {
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _accelSub = null;
    _gyroSub = null;
    _isListening = false;
  }
}
