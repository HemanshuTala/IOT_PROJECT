import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class SensorSnapshot {
  final double ax;
  final double ay;
  final double az;
  final double gx;
  final double gy;
  final double gz;
  final bool btn;

  const SensorSnapshot({
    this.ax = 0.0,
    this.ay = 0.0,
    this.az = 0.0,
    this.gx = 0.0,
    this.gy = 0.0,
    this.gz = 0.0,
    this.btn = false,
  });

  factory SensorSnapshot.fromJson(Map<String, dynamic> json) {
    return SensorSnapshot(
      ax: ((json['ax'] as num?) ?? 0).toDouble(),
      ay: ((json['ay'] as num?) ?? 0).toDouble(),
      az: ((json['az'] as num?) ?? 0).toDouble(),
      gx: ((json['gx'] as num?) ?? 0).toDouble(),
      gy: ((json['gy'] as num?) ?? 0).toDouble(),
      gz: ((json['gz'] as num?) ?? 0).toDouble(),
      btn: json['btn'] == true,
    );
  }

  double get accelMagnitude => sqrt(ax * ax + ay * ay + az * az);
}

class AlertEntry {
  final DateTime time;
  final String message;

  const AlertEntry({required this.time, required this.message});
}

class ParentPrefs {
  static const _wsUrlKey = 'parent_user_ws_url_v1';

  static Future<String> loadWsUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_wsUrlKey) ?? 'ws://192.168.4.2:8080';
  }

  static Future<void> saveWsUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_wsUrlKey, url.trim());
  }
}
