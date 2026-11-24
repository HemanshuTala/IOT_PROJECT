import 'dart:async';
import 'dart:math';
import '../models/iot_telemetry.dart';

class IoTSensorService {
  static final IoTSensorService _instance = IoTSensorService._internal();
  factory IoTSensorService() => _instance;
  IoTSensorService._internal() {
    _startTelemetryLoop();
  }

  final _telemetryController = StreamController<IoTTelemetry>.broadcast();
  Stream<IoTTelemetry> get telemetryStream => _telemetryController.stream;

  Timer? _telemetryTimer;
  final Random _random = Random();

  IoTTelemetry _currentTelemetry = IoTTelemetry(
    deviceId: 'ESP32_GOGGLES_01',
    deviceName: 'ThirdEye Smart Goggles & Guard Band',
    batteryPercent: 92,
    heartRate: 74,
    accelX: 0.1,
    accelY: 0.2,
    accelZ: 9.8,
    totalAcceleration: 9.81,
    steps: 2840,
    isConnected: true,
    status: DeviceSafetyStatus.normal,
  );

  IoTTelemetry get currentTelemetry => _currentTelemetry;

  void _startTelemetryLoop() {
    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (_currentTelemetry.status == DeviceSafetyStatus.fallDetected ||
          _currentTelemetry.status == DeviceSafetyStatus.sosTriggered) {
        // Keep elevated state until reset
        return;
      }

      // Small natural drift in sensor readings (accelerometer around 1g = 9.8 m/s^2)
      final jitterX = (_random.nextDouble() - 0.5) * 0.4;
      final jitterY = (_random.nextDouble() - 0.5) * 0.4;
      final jitterZ = 9.8 + (_random.nextDouble() - 0.5) * 0.5;
      final totalA = sqrt(jitterX * jitterX + jitterY * jitterY + jitterZ * jitterZ);

      // Mild pulse fluctuation (68 - 85 bpm)
      final hrDrift = _random.nextInt(3) - 1;
      int newHr = (_currentTelemetry.heartRate + hrDrift).clamp(65, 95);

      _currentTelemetry = _currentTelemetry.copyWith(
        accelX: double.parse(jitterX.toStringAsFixed(2)),
        accelY: double.parse(jitterY.toStringAsFixed(2)),
        accelZ: double.parse(jitterZ.toStringAsFixed(2)),
        totalAcceleration: double.parse(totalA.toStringAsFixed(2)),
        heartRate: newHr,
        steps: _currentTelemetry.steps + (_random.nextBool() ? 1 : 0),
        lastUpdated: DateTime.now(),
      );

      _telemetryController.add(_currentTelemetry);
    });
  }

  /// Triggers a realistic fall pattern: Free fall (0.2g) -> Heavy impact (3.8g)
  void triggerSimulatedFall() {
    // High Impact reading
    _currentTelemetry = _currentTelemetry.copyWith(
      accelX: 18.5,
      accelY: 22.3,
      accelZ: 28.1,
      totalAcceleration: 38.6, // High G impact
      heartRate: 118, // elevated heart rate
      status: DeviceSafetyStatus.fallDetected,
      lastUpdated: DateTime.now(),
    );
    _telemetryController.add(_currentTelemetry);
  }

  /// Triggers an immediate SOS panic state
  void triggerSimulatedSOS() {
    _currentTelemetry = _currentTelemetry.copyWith(
      heartRate: 125,
      status: DeviceSafetyStatus.sosTriggered,
      lastUpdated: DateTime.now(),
    );
    _telemetryController.add(_currentTelemetry);
  }

  /// Cancels / Resets emergency state back to normal
  void resetToNormal() {
    _currentTelemetry = _currentTelemetry.copyWith(
      accelX: 0.1,
      accelY: 0.2,
      accelZ: 9.81,
      totalAcceleration: 9.81,
      heartRate: 75,
      status: DeviceSafetyStatus.normal,
      lastUpdated: DateTime.now(),
    );
    _telemetryController.add(_currentTelemetry);
  }

  /// Toggle hardware connection state (simulates device disconnecting/connecting)
  void setDeviceConnection(bool connected) {
    _currentTelemetry = _currentTelemetry.copyWith(
      isConnected: connected,
      status: connected ? DeviceSafetyStatus.normal : DeviceSafetyStatus.offline,
      lastUpdated: DateTime.now(),
    );
    _telemetryController.add(_currentTelemetry);
  }

  /// Entry point for real hardware: Call this when receiving MQTT / HTTP JSON from ESP32
  void ingestHardwarePayload(Map<String, dynamic> data) {
    final ax = (data['ax'] ?? 0.0).toDouble();
    final ay = (data['ay'] ?? 0.0).toDouble();
    final az = (data['az'] ?? 9.8).toDouble();
    final totalA = sqrt(ax * ax + ay * ay + az * az);
    final isFall = data['fall'] == 1 || data['fall'] == true;
    final isSos = data['sos'] == 1 || data['sos'] == true;

    DeviceSafetyStatus stat = DeviceSafetyStatus.normal;
    if (isSos) {
      stat = DeviceSafetyStatus.sosTriggered;
    } else if (isFall) {
      stat = DeviceSafetyStatus.fallDetected;
    }

    _currentTelemetry = _currentTelemetry.copyWith(
      deviceId: data['dev'] ?? _currentTelemetry.deviceId,
      accelX: ax,
      accelY: ay,
      accelZ: az,
      totalAcceleration: double.parse(totalA.toStringAsFixed(2)),
      heartRate: data['hr'] ?? _currentTelemetry.heartRate,
      batteryPercent: data['bat'] ?? _currentTelemetry.batteryPercent,
      status: stat,
      lastUpdated: DateTime.now(),
    );

    _telemetryController.add(_currentTelemetry);
  }

  void dispose() {
    _telemetryTimer?.cancel();
    _telemetryController.close();
  }
}
