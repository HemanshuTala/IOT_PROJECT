import 'dart:math';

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

  bool get isPossibleImpact => accelMagnitude > 25.0;
}

class AlertEntry {
  final DateTime time;
  final String message;

  const AlertEntry({required this.time, required this.message});
}
