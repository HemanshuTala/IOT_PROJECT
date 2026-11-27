import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

enum HfEndpointMode {
  backendMoondream,
  inferenceApi,
  customSpaceJson,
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

  const AppSettings({
    this.backendUrl = 'http://localhost:5000',
    this.esp32WsUrl = 'ws://192.168.4.1:81',
    this.hfUrl =
        'https://router.huggingface.co/hf-inference/models/vikhyatk/moondream1',
    this.hfToken = '',
    this.hfMode = HfEndpointMode.backendMoondream,
    this.autoDescribe = false,
    this.autoDescribeIntervalSec = 5,
    this.speakAutomatically = true,
    this.speechRate = 0.5,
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
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final modeIdx = (json['hfMode'] as int?) ?? 0;
    return AppSettings(
      backendUrl: (json['backendUrl'] as String?) ?? 'http://localhost:5000',
      esp32WsUrl: (json['esp32WsUrl'] as String?) ?? 'ws://192.168.4.1:81',
      hfUrl: (json['hfUrl'] as String?) ??
          'https://router.huggingface.co/hf-inference/models/vikhyatk/moondream1',
      hfToken: (json['hfToken'] as String?) ?? '',
      hfMode: HfEndpointMode
          .values[modeIdx.clamp(0, HfEndpointMode.values.length - 1)],
      autoDescribe: (json['autoDescribe'] as bool?) ?? false,
      autoDescribeIntervalSec: (json['autoDescribeIntervalSec'] as int?) ?? 5,
      speakAutomatically: (json['speakAutomatically'] as bool?) ?? true,
      speechRate: ((json['speechRate'] as num?) ?? 0.5).toDouble(),
    );
  }

  static const _prefsKey = 'vision_assist_unified_settings_v1';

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
