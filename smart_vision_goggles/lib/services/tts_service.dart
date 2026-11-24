import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      await _flutterTts.setLanguage("en-US");
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);
      _isInitialized = true;
    } catch (e) {
      // In web or environments without native TTS engine, fail gracefully
      print("TTS init notice: $e");
    }
  }

  Future<void> speak(String text, {bool interrupt = true}) async {
    await init();
    try {
      if (interrupt) {
        await _flutterTts.stop();
      }
      await _flutterTts.speak(text);
    } catch (e) {
      print("TTS speak error: $e");
    }
  }

  Future<void> speakWarning(String text) async {
    await init();
    try {
      await _flutterTts.stop();
      await _flutterTts.setPitch(1.2);
      await _flutterTts.setSpeechRate(0.55);
      await _flutterTts.speak("Warning! $text");
      await _flutterTts.setPitch(1.0);
    } catch (e) {
      print("TTS warning error: $e");
    }
  }

  Future<void> speakCountdown(int number) async {
    await init();
    try {
      await _flutterTts.stop();
      await _flutterTts.speak("$number");
    } catch (e) {
      print("TTS countdown error: $e");
    }
  }

  Future<void> stop() async {
    try {
      await _flutterTts.stop();
    } catch (e) {
      print("TTS stop error: $e");
    }
  }
}
