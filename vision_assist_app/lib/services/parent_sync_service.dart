import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/sensor_data.dart';

class ParentSyncService {
  WebSocketChannel? _channel;
  bool isConnected = false;
  String _backendUrl = '';
  String _authToken = '';
  DateTime _lastReconnectAttempt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> connect({
    required String backendUrl,
    required String authToken,
  }) async {
    _backendUrl = backendUrl.trim().replaceAll(RegExp(r'/$'), '');
    _authToken = authToken;
    await dispose();
    if (_authToken.isEmpty || _backendUrl.isEmpty) return;

    try {
      final httpUri = Uri.parse(_backendUrl);
      final wsScheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = httpUri.replace(
        scheme: wsScheme,
        path: '/ws',
        queryParameters: {'token': _authToken},
      );

      final channel = WebSocketChannel.connect(wsUri);
      await channel.ready;
      _channel = channel;
      isConnected = true;

      _channel!.stream.listen(
        (_) {},
        onDone: () => isConnected = false,
        onError: (_) => isConnected = false,
      );
    } catch (_) {
      isConnected = false;
    }
  }

  void sendUpdate({
    required SensorData sensor,
    required String caption,
    Uint8List? imageBytes,
    String? alertMessage,
  }) {
    if (!isConnected &&
        _backendUrl.isNotEmpty &&
        _authToken.isNotEmpty &&
        DateTime.now().difference(_lastReconnectAttempt) >
            const Duration(seconds: 6)) {
      _lastReconnectAttempt = DateTime.now();
      connect(backendUrl: _backendUrl, authToken: _authToken);
    }

    if (_channel == null || !isConnected) return;
    final payload = jsonEncode({
      'type': alertMessage != null ? 'alert' : 'state',
      'timestamp': DateTime.now().toIso8601String(),
      'caption': caption,
      'sensor': sensor.toJson(),
      'imageBase64': ?imageBytes != null ? base64Encode(imageBytes) : null,
      'alertMessage': ?alertMessage,
    });

    try {
      _channel?.sink.add(payload);
    } catch (_) {
      isConnected = false;
    }
  }

  /// Sends SOS / Fall alert reliably via HTTP + WebSocket so Parent always receives it.
  Future<bool> sendAlertReliable({
    required SensorData sensor,
    required String caption,
    Uint8List? imageBytes,
    List<Uint8List> recentImages = const [],
    Map<String, dynamic>? location,
    required String alertMessage,
    String emergencyPhone = '',
  }) async {
    if (!isConnected && _backendUrl.isNotEmpty && _authToken.isNotEmpty) {
      await connect(backendUrl: _backendUrl, authToken: _authToken);
    }

    final encodedRecent = recentImages.map((b) => base64Encode(b)).toList();

    if (_channel != null && isConnected) {
      try {
        _channel?.sink.add(jsonEncode({
          'type': 'alert',
          'timestamp': DateTime.now().toIso8601String(),
          'caption': caption,
          'sensor': sensor.toJson(),
          'imageBase64': ?imageBytes != null ? base64Encode(imageBytes) : null,
          if (encodedRecent.isNotEmpty) 'recentImages': encodedRecent,
          'location': ?location,
          'alertMessage': alertMessage,
          if (emergencyPhone.trim().isNotEmpty)
            'emergencyPhone': emergencyPhone.trim(),
        }));
      } catch (_) {
        isConnected = false;
      }
    }

    if (_backendUrl.isEmpty || _authToken.isEmpty) return false;
    try {
      final res = await http
          .post(
            Uri.parse('$_backendUrl/api/user/alert'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_authToken',
            },
            body: jsonEncode({
              'alertMessage': alertMessage,
              'caption': caption,
              'sensor': sensor.toJson(),
              'imageBase64':
                  ?imageBytes != null ? base64Encode(imageBytes) : null,
              if (encodedRecent.isNotEmpty) 'recentImages': encodedRecent,
              'location': ?location,
              if (emergencyPhone.trim().isNotEmpty)
                'emergencyPhone': emergencyPhone.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return isConnected;
    }
  }

  Future<void> dispose() async {
    isConnected = false;
    await _channel?.sink.close();
    _channel = null;
  }
}
