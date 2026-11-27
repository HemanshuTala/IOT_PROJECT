import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;

  Future<void> init({double speechRate = 0.5}) async {
    if (!_initialized) {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(false);
      _initialized = true;
    }
    await _tts.setSpeechRate(speechRate.clamp(0.2, 1.0));
  }

  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate.clamp(0.2, 1.0));
  }

  Future<void> speak(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    if (!_initialized) {
      await init();
    }
    await _tts.stop();
    await _tts.speak(clean);
  }

  Future<void> stop() async {
    await _tts.stop();
  }
}
