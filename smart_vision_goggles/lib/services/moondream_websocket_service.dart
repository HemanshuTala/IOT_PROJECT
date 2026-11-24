import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/vision_result.dart';

class MoondreamWebSocketService {
  static final MoondreamWebSocketService _instance = MoondreamWebSocketService._internal();
  factory MoondreamWebSocketService() => _instance;
  MoondreamWebSocketService._internal();

  WebSocket? _socket;
  String _currentWsUrl = '';
  bool _isConnected = false;
  bool _isConnecting = false;

  Completer<VisionResult>? _pendingCompleter;
  Timer? _keepAliveTimer;

  bool get isConnected => _isConnected && _socket != null;

  /// Connects to the Moondream Vision WebSocket endpoint
  Future<bool> connect(String wsUrl) async {
    if (_isConnected && _currentWsUrl == wsUrl) return true;
    if (_isConnecting) return false;

    _isConnecting = true;
    _currentWsUrl = wsUrl;

    try {
      await disconnect();

      debugPrint("Connecting to Moondream Vision WebSocket: $wsUrl");
      _socket = await WebSocket.connect(wsUrl).timeout(const Duration(seconds: 5));
      _isConnected = true;
      _isConnecting = false;

      _socket!.listen(
        _onMessage,
        onError: (err) {
          debugPrint("WebSocket Error: $err");
          _handleDisconnect();
        },
        onDone: () {
          debugPrint("WebSocket Connection Closed");
          _handleDisconnect();
        },
        cancelOnError: false,
      );

      // Setup ping every 25 seconds to keep socket active
      _keepAliveTimer?.cancel();
      _keepAliveTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        if (isConnected) {
          try {
            _socket!.add(jsonEncode({"type": "PING"}));
          } catch (_) {}
        }
      });

      debugPrint("✅ Moondream Vision WebSocket connected successfully!");
      return true;
    } catch (e) {
      debugPrint("Moondream WebSocket connection failed: $e");
      _handleDisconnect();
      _isConnecting = false;
      return false;
    }
  }

  void _onMessage(dynamic raw) {
    try {
      final Map<String, dynamic> data = jsonDecode(raw.toString());
      final type = data['type'];

      if (type == 'VISION_RESULT' || data.containsKey('spoken_text')) {
        final result = VisionResult(
          spokenText: data['spoken_text'] ?? "Path ahead is clear. Continue carefully.",
          isHazard: data['is_hazard'] ?? false,
          inferenceTimeSec: (data['inference_time_sec'] != null)
              ? (data['inference_time_sec'] as num).toDouble()
              : (data['latency_ms'] != null ? (data['latency_ms'] as num).toDouble() / 1000.0 : 0.25),
          modelId: data['model_id'] ?? 'Moondream-WebSocket',
          simulated: data['simulated'] ?? false,
        );

        if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
          _pendingCompleter!.complete(result);
          _pendingCompleter = null;
        }
      }
    } catch (e) {
      debugPrint("Error parsing WebSocket message: $e");
    }
  }

  /// Sends camera frame to Moondream server and awaits spoken analysis
  Future<VisionResult> analyzeFrameWs({
    required Uint8List imageBytes,
    String promptType = "navigation",
    String? customPrompt,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!isConnected) {
      throw Exception("WebSocket is not connected");
    }

    // Cancel any previous pending request
    if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
      _pendingCompleter!.completeError(TimeoutException("Superseded by new frame"));
    }

    _pendingCompleter = Completer<VisionResult>();

    final b64 = base64Encode(imageBytes);
    final payload = jsonEncode({
      "type": "ANALYZE_FRAME",
      "image": b64,
      "prompt_type": promptType,
      if (customPrompt != null) "custom_prompt": customPrompt,
      "timestamp": DateTime.now().millisecondsSinceEpoch,
    });

    _socket!.add(payload);

    return _pendingCompleter!.future.timeout(
      timeout,
      onTimeout: () {
        _pendingCompleter = null;
        throw TimeoutException("Moondream WebSocket response timed out");
      },
    );
  }

  void _handleDisconnect() {
    _isConnected = false;
    _keepAliveTimer?.cancel();
    _socket = null;
    if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
      _pendingCompleter!.completeError(Exception("WebSocket disconnected"));
      _pendingCompleter = null;
    }
  }

  Future<void> disconnect() async {
    _handleDisconnect();
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
  }
}
