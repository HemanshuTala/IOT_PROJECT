import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  Completer<void>? _speakCompleter;
  int _speakEpoch = 0;
  bool _isSpeaking = false;

  bool get isSpeaking => _isSpeaking;

  Future<void> init({double speechRate = 0.5}) async {
    if (!_initialized) {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);

      _tts.setCompletionHandler(() {
        if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
          _speakCompleter!.complete();
        }
      });
      _tts.setCancelHandler(() {
        if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
          _speakCompleter!.complete();
        }
      });
      _tts.setErrorHandler((_) {
        if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
          _speakCompleter!.complete();
        }
      });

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
    final myEpoch = ++_speakEpoch;
    _isSpeaking = true;

    if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
      _speakCompleter!.complete();
    }
    await _tts.stop();

    // If another speak() call already superseded this one while stopping, bail out
    if (myEpoch != _speakEpoch) return;

    final completer = Completer<void>();
    _speakCompleter = completer;

    try {
      final res = await _tts.speak(clean);
      if (res != 1 && !completer.isCompleted) {
        completer.complete();
      }
      await completer.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          if (!completer.isCompleted) completer.complete();
        },
      );
    } finally {
      if (myEpoch == _speakEpoch) {
        _isSpeaking = false;
      }
    }
  }

  Future<void> stop() async {
    _speakEpoch++;
    _isSpeaking = false;
    if (_speakCompleter != null && !_speakCompleter!.isCompleted) {
      _speakCompleter!.complete();
    }
    await _tts.stop();
  }
}
