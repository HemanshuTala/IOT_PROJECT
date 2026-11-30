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

  static bool _parseBoolFlag(dynamic val) {
    if (val is bool) return val;
    if (val is num) return val != 0;
    if (val is String) {
      final s = val.trim().toLowerCase();
      return s == 'true' || s == '1' || s == 'pressed' || s == 'on' || s == 'high';
    }
    return false;
  }

  factory SensorData.fromJson(Map<String, dynamic> json) {
    final rawBtn = json['btn'] ??
        json['sos'] ??
        json['button'] ??
        json['gpio13'] ??
        json['SOS'];
    return SensorData(
      ax: ((json['ax'] as num?) ?? 0).toDouble(),
      ay: ((json['ay'] as num?) ?? 0).toDouble(),
      az: ((json['az'] as num?) ?? 0).toDouble(),
      gx: ((json['gx'] as num?) ?? 0).toDouble(),
      gy: ((json['gy'] as num?) ?? 0).toDouble(),
      gz: ((json['gz'] as num?) ?? 0).toDouble(),
      btn: _parseBoolFlag(rawBtn),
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

  /// Detects a real fall, drop, or sudden impact without false alarms from
  /// smooth head turns or normal walking:
  /// - Impact (> 19.5 m/s², ~2G) or free-fall (< 3.5 m/s²)
  /// - Rapid rotational fall (> 4.5 rad/s, ~258 deg/s)
  /// - Combined rotation (> 2.5 rad/s) with strong accel shift (> 15.0 or < 5.0 m/s²)
  bool get isFallDetected =>
      accelMagnitude > 19.5 ||
      accelMagnitude < 3.5 ||
      gyroMagnitude > 4.5 ||
      (gyroMagnitude > 2.5 && (accelMagnitude > 15.0 || accelMagnitude < 5.0));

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
