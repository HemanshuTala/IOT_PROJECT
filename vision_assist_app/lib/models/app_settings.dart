import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

enum HfEndpointMode {
  localLfm25Vl,
  moondreamSpace,
  inferenceApi,
  customSpaceJson,
  backendMoondream,
}

class AppSettings {
  final String backendUrl;
  final String esp32WsUrl;
  final String hfUrl;
  final String hfToken;
  final HfEndpointMode hfMode;
  final bool autoDescribe;
  final int autoDescribeIntervalSec;
  final bool speakAutomatically;
  final double speechRate;
  final String emergencyPhone;

  const AppSettings({
    this.backendUrl = 'https://iot-project-2uzu.onrender.com',
    this.esp32WsUrl = 'ws://192.168.4.1:81',
    this.hfUrl = 'https://vikhyatk-moondream1.hf.space',
    this.hfToken = '',
    this.hfMode = HfEndpointMode.localLfm25Vl,
    this.autoDescribe = true,
    this.autoDescribeIntervalSec = 5,
    this.speakAutomatically = true,
    this.speechRate = 0.62,
    this.emergencyPhone = '',
  });

  AppSettings copyWith({
    String? backendUrl,
    String? esp32WsUrl,
    String? hfUrl,
    String? hfToken,
    HfEndpointMode? hfMode,
    bool? autoDescribe,
    int? autoDescribeIntervalSec,
    bool? speakAutomatically,
    double? speechRate,
    String? emergencyPhone,
  }) {
    return AppSettings(
      backendUrl: backendUrl ?? this.backendUrl,
      esp32WsUrl: esp32WsUrl ?? this.esp32WsUrl,
      hfUrl: hfUrl ?? this.hfUrl,
      hfToken: hfToken ?? this.hfToken,
      hfMode: hfMode ?? this.hfMode,
      autoDescribe: autoDescribe ?? this.autoDescribe,
      autoDescribeIntervalSec:
          autoDescribeIntervalSec ?? this.autoDescribeIntervalSec,
      speakAutomatically: speakAutomatically ?? this.speakAutomatically,
      speechRate: speechRate ?? this.speechRate,
      emergencyPhone: emergencyPhone ?? this.emergencyPhone,
    );
  }

  Map<String, dynamic> toJson() => {
        'backendUrl': backendUrl,
        'esp32WsUrl': esp32WsUrl,
        'hfUrl': hfUrl,
        'hfToken': hfToken,
        'hfMode': hfMode.index,
        'autoDescribe': autoDescribe,
        'autoDescribeIntervalSec': autoDescribeIntervalSec,
        'speakAutomatically': speakAutomatically,
        'speechRate': speechRate,
        'emergencyPhone': emergencyPhone,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final modeIdx =
        (json['hfMode'] as int?) ?? HfEndpointMode.localLfm25Vl.index;
    return AppSettings(
      backendUrl:
          (json['backendUrl'] as String?) ?? 'https://iot-project-2uzu.onrender.com',
      esp32WsUrl: (json['esp32WsUrl'] as String?) ?? 'ws://192.168.4.1:81',
      hfUrl:
          (json['hfUrl'] as String?) ?? 'https://vikhyatk-moondream1.hf.space',
      hfToken: (json['hfToken'] as String?) ?? '',
      hfMode: HfEndpointMode
          .values[modeIdx.clamp(0, HfEndpointMode.values.length - 1)],
      autoDescribe: (json['autoDescribe'] as bool?) ?? true,
      autoDescribeIntervalSec: (json['autoDescribeIntervalSec'] as int?) ?? 5,
      speakAutomatically: (json['speakAutomatically'] as bool?) ?? true,
      speechRate: ((json['speechRate'] as num?) ?? 0.62).toDouble(),
      emergencyPhone: (json['emergencyPhone'] as String?) ?? '',
    );
  }

  static const _prefsKey = 'vision_assist_unified_settings_v8';

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(toJson()));
  }
}
