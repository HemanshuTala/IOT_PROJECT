import 'dart:convert';

enum DeviceSafetyStatus {
  normal,
  fallDetected,
  sosTriggered,
  highImpact,
  offline,
}

class IoTTelemetry {
  final String deviceId;
  final String deviceName;
  final int batteryPercent; // 0 - 100
  final int heartRate; // BPM
  final double accelX;
  final double accelY;
  final double accelZ;
  final double totalAcceleration; // sqrt(x^2 + y^2 + z^2)
  final int steps;
  final bool isConnected;
  final DeviceSafetyStatus status;
  final DateTime lastUpdated;
  final String locationNote;

  IoTTelemetry({
    required this.deviceId,
    this.deviceName = 'Smart Guard ESP32 Goggles & Band',
    this.batteryPercent = 94,
    this.heartRate = 74,
    this.accelX = 0.05,
    this.accelY = 0.08,
    this.accelZ = 9.81,
    this.totalAcceleration = 9.81,
    this.steps = 3420,
    this.isConnected = true,
    this.status = DeviceSafetyStatus.normal,
    DateTime? lastUpdated,
    this.locationNote = 'Living Room (Wearable Connected)',
  }) : lastUpdated = lastUpdated ?? DateTime.now();

  IoTTelemetry copyWith({
    String? deviceId,
    String? deviceName,
    int? batteryPercent,
    int? heartRate,
    double? accelX,
    double? accelY,
    double? accelZ,
    double? totalAcceleration,
    int? steps,
    bool? isConnected,
    DeviceSafetyStatus? status,
    DateTime? lastUpdated,
    String? locationNote,
  }) {
    return IoTTelemetry(
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      heartRate: heartRate ?? this.heartRate,
      accelX: accelX ?? this.accelX,
      accelY: accelY ?? this.accelY,
      accelZ: accelZ ?? this.accelZ,
      totalAcceleration: totalAcceleration ?? this.totalAcceleration,
      steps: steps ?? this.steps,
      isConnected: isConnected ?? this.isConnected,
      status: status ?? this.status,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      locationNote: locationNote ?? this.locationNote,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'deviceId': deviceId,
      'deviceName': deviceName,
      'batteryPercent': batteryPercent,
      'heartRate': heartRate,
      'accelX': accelX,
      'accelY': accelY,
      'accelZ': accelZ,
      'totalAcceleration': totalAcceleration,
      'steps': steps,
      'isConnected': isConnected,
      'status': status.name,
      'lastUpdated': lastUpdated.toIso8601String(),
      'locationNote': locationNote,
    };
  }

  factory IoTTelemetry.fromMap(Map<String, dynamic> map) {
    return IoTTelemetry(
      deviceId: map['deviceId'] ?? 'ESP32_DEV_1',
      deviceName: map['deviceName'] ?? 'Smart Guard ESP32 Goggles & Band',
      batteryPercent: map['batteryPercent']?.toInt() ?? 90,
      heartRate: map['heartRate']?.toInt() ?? 72,
      accelX: (map['accelX'] ?? 0.0).toDouble(),
      accelY: (map['accelY'] ?? 0.0).toDouble(),
      accelZ: (map['accelZ'] ?? 9.8).toDouble(),
      totalAcceleration: (map['totalAcceleration'] ?? 9.8).toDouble(),
      steps: map['steps']?.toInt() ?? 0,
      isConnected: map['isConnected'] ?? true,
      status: DeviceSafetyStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => DeviceSafetyStatus.normal,
      ),
      lastUpdated: map['lastUpdated'] != null
          ? DateTime.parse(map['lastUpdated'])
          : DateTime.now(),
      locationNote: map['locationNote'] ?? 'Home',
    );
  }

  String toJson() => json.encode(toMap());

  factory IoTTelemetry.fromJson(String source) =>
      IoTTelemetry.fromMap(json.decode(source));
}
