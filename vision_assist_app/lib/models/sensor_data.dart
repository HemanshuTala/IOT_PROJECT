import 'dart:math';
import 'dart:typed_data';

class SensorData {
  final double ax;
  final double ay;
  final double az;
  final double gx;
  final double gy;
  final double gz;
  final bool btn;

  const SensorData({
    this.ax = 0.0,
    this.ay = 0.0,
    this.az = 0.0,
    this.gx = 0.0,
    this.gy = 0.0,
    this.gz = 0.0,
    this.btn = false,
  });

  factory SensorData.fromJson(Map<String, dynamic> json) {
    return SensorData(
      ax: ((json['ax'] as num?) ?? 0).toDouble(),
      ay: ((json['ay'] as num?) ?? 0).toDouble(),
      az: ((json['az'] as num?) ?? 0).toDouble(),
      gx: ((json['gx'] as num?) ?? 0).toDouble(),
      gy: ((json['gy'] as num?) ?? 0).toDouble(),
      gz: ((json['gz'] as num?) ?? 0).toDouble(),
      btn: json['btn'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'ax': ax,
        'ay': ay,
        'az': az,
        'gx': gx,
        'gy': gy,
        'gz': gz,
        'btn': btn,
      };

  double get accelMagnitude => sqrt(ax * ax + ay * ay + az * az);

  double get gyroMagnitude => sqrt(gx * gx + gy * gy + gz * gz);

  /// Detects a fall or sudden impact using both gyroscope and accelerometer:
  /// - High impact acceleration (> 22 m/s², ~2.2g)
  /// - Sudden gyroscopic rotation (> 3.5 rad/s) paired with impact or free-fall
  /// - Extreme gyroscopic tumble (> 6.0 rad/s)
  bool get isFallDetected =>
      accelMagnitude > 22.0 ||
      gyroMagnitude > 6.0 ||
      (gyroMagnitude > 3.5 && (accelMagnitude > 14.0 || accelMagnitude < 4.5));

  bool get isPossibleImpact => isFallDetected;
}

class AlertEntry {
  final DateTime time;
  final String message;
  final String? mapsUrl;
  final List<Uint8List> images;

  const AlertEntry({
    required this.time,
    required this.message,
    this.mapsUrl,
    this.images = const [],
  });
}
