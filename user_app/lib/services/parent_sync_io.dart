import 'dart:io';

class LocalBroadcastServer {
  HttpServer? _server;
  final List<WebSocket> _clients = [];

  int get clientCount => _clients.length;

  Future<List<String>> start(int port) async {
    await stop();
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      _server!.listen((HttpRequest request) async {
        if (WebSocketTransformer.isUpgradeRequest(request)) {
          final socket = await WebSocketTransformer.upgrade(request);
          _clients.add(socket);
          socket.listen(
            (_) {},
            onDone: () => _clients.remove(socket),
            onError: (_) => _clients.remove(socket),
          );
        } else {
          request.response
            ..statusCode = HttpStatus.ok
            ..write('Vision Assist Parent Sync WebSocket')
            ..close();
        }
      });

      final ips = <String>[];
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          ips.add('ws://${addr.address}:$port');
        }
      }
      return ips;
    } catch (_) {
      return const [];
    }
  }

  void broadcast(String jsonPayload) {
    final dead = <WebSocket>[];
    for (final client in _clients) {
      try {
        if (client.readyState == WebSocket.open) {
          client.add(jsonPayload);
        } else {
          dead.add(client);
        }
      } catch (_) {
        dead.add(client);
      }
    }
    _clients.removeWhere(dead.contains);
  }

  Future<void> stop() async {
    for (final client in _clients) {
      try {
        await client.close();
      } catch (_) {}
    }
    _clients.clear();
    await _server?.close(force: true);
    _server = null;
  }
}
