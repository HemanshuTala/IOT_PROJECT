import 'dart:convert';
import 'dart:typed_data';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/sensor_data.dart';

class ParentSyncService {
  WebSocketChannel? _channel;
  bool isConnected = false;

  Future<void> connect({
    required String backendUrl,
    required String authToken,
  }) async {
    await dispose();
    if (authToken.isEmpty) return;

    try {
      final httpUri = Uri.parse(backendUrl.trim());
      final wsScheme = httpUri.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = httpUri.replace(
        scheme: wsScheme,
        path: '/ws',
        queryParameters: {'token': authToken},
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
    if (_channel == null) return;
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

  Future<void> dispose() async {
    isConnected = false;
    await _channel?.sink.close();
    _channel = null;
  }
}
