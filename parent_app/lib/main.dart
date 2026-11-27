import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'models/parent_state.dart';
import 'screens/link_user_screen.dart';
import 'screens/parent_auth_screen.dart';
import 'services/parent_auth_service.dart';

void main() {
  runApp(const VisionAssistParentApp());
}

class VisionAssistParentApp extends StatelessWidget {
  const VisionAssistParentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vision Assist (Parent)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
      home: const ParentRoot(),
    );
  }
}

class ParentRoot extends StatefulWidget {
  const ParentRoot({super.key});

  @override
  State<ParentRoot> createState() => _ParentRootState();
}

class _ParentRootState extends State<ParentRoot> {
  final _authService = ParentAuthService();
  ParentSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _session = await _authService.loadSavedSession();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _logout() async {
    await _authService.logout();
    if (mounted) setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_session == null) {
      return ParentAuthScreen(
        onAuthenticated: (session) => setState(() => _session = session),
      );
    }

    if (_session!.parent.linkedUserId == null) {
      return LinkUserScreen(
        session: _session!,
        onLinked: (updated) => setState(() => _session = updated),
        onLogout: _logout,
      );
    }

    return ParentDashboardScreen(
      session: _session!,
      onSessionUpdated: (updated) => setState(() => _session = updated),
      onLogout: _logout,
    );
  }
}

class ParentDashboardScreen extends StatefulWidget {
  final ParentSession session;
  final void Function(ParentSession updated) onSessionUpdated;
  final VoidCallback onLogout;

  const ParentDashboardScreen({
    super.key,
    required this.session,
    required this.onSessionUpdated,
    required this.onLogout,
  });

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  bool _isConnected = false;
  String _statusText = 'Connecting...';
  String _latestCaption = 'Waiting for Moondream1 scene description...';
  DateTime? _lastUpdated;
  Uint8List? _imageBytes;
  SensorSnapshot _sensor = const SensorSnapshot();
  String? _activeAlert;
  final List<AlertEntry> _alertHistory = [];

  @override
  void initState() {
    super.initState();
    _loadInitialStatus();
    _connect();
  }

  Future<void> _loadInitialStatus() async {
    try {
      final res = await http.get(
        Uri.parse('${widget.session.backendUrl}/api/parent/status'),
        headers: {'Authorization': 'Bearer ${widget.session.token}'},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final state = data['state'] as Map<String, dynamic>?;
        final alerts = (data['alerts'] as List?) ?? [];

        if (!mounted) return;
        setState(() {
          if (state != null) {
            if (state['caption'] is String &&
                (state['caption'] as String).isNotEmpty) {
              _latestCaption = state['caption'] as String;
            }
            if (state['sensor'] is Map<String, dynamic>) {
              _sensor = SensorSnapshot.fromJson(
                  state['sensor'] as Map<String, dynamic>);
            }
            if (state['imageBase64'] is String &&
                (state['imageBase64'] as String).isNotEmpty) {
              _imageBytes = base64Decode(state['imageBase64'] as String);
            }
          }
          _alertHistory
            ..clear()
            ..addAll(alerts.map((a) {
              final map = a as Map<String, dynamic>;
              return AlertEntry(
                time: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
                message: map['message']?.toString() ?? 'Alert',
              );
            }));
        });
      }
    } catch (_) {}
  }

  Future<void> _connect() async {
    _disconnect();
    setState(() {
      _isConnected = false;
      _statusText = 'Connecting to live stream...';
    });

    try {
      final httpUri = Uri.parse(widget.session.backendUrl);
      final wsUri = httpUri.replace(
        scheme: httpUri.scheme == 'https' ? 'wss' : 'ws',
        path: '/ws',
        queryParameters: {'token': widget.session.token},
      );

      final channel = WebSocketChannel.connect(wsUri);
      await channel.ready;

      _channel = channel;
      final linkedName =
          widget.session.parent.linkedUser?.name ?? 'Blind User';
      setState(() {
        _isConnected = true;
        _statusText = 'Monitoring $linkedName';
      });

      _subscription = _channel!.stream.listen(
        (message) {
          if (message is String) {
            _handleIncomingMessage(message);
          }
        },
        onError: (err) {
          setState(() {
            _isConnected = false;
            _statusText = 'Stream error: $err';
          });
        },
        onDone: () {
          setState(() {
            _isConnected = false;
            _statusText = 'Disconnected — Tap refresh';
          });
        },
      );
    } catch (e) {
      setState(() {
        _isConnected = false;
        _statusText = 'Connection failed: $e';
      });
    }
  }

  void _handleIncomingMessage(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final caption = data['caption'] as String?;
      final sensorJson = data['sensor'] as Map<String, dynamic>?;
      final imgB64 = data['imageBase64'] as String?;
      final alertMsg = data['alertMessage'] as String?;

      setState(() {
        _lastUpdated = DateTime.now();
        if (caption != null && caption.isNotEmpty) {
          _latestCaption = caption;
        }
        if (sensorJson != null) {
          _sensor = SensorSnapshot.fromJson(sensorJson);
        }
        if (imgB64 != null && imgB64.isNotEmpty) {
          _imageBytes = base64Decode(imgB64);
        }
        if (alertMsg != null && alertMsg.isNotEmpty) {
          _activeAlert = alertMsg;
          _alertHistory.insert(
            0,
            AlertEntry(time: DateTime.now(), message: alertMsg),
          );
          if (_alertHistory.length > 20) {
            _alertHistory.removeLast();
          }
        }
      });
    } catch (_) {}
  }

  void _disconnect() {
    _subscription?.cancel();
    _channel?.sink.close();
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Parent Monitor',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.link),
            tooltip: 'Change Linked User',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LinkUserScreen(
                    session: widget.session,
                    onLinked: (updated) {
                      Navigator.of(context).pop();
                      widget.onSessionUpdated(updated);
                      _loadInitialStatus();
                      _connect();
                    },
                    onLogout: widget.onLogout,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _loadInitialStatus();
              _connect();
            },
            tooltip: 'Reconnect',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: widget.onLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          // Status Pill
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: BoxDecoration(
              color: _isConnected
                  ? const Color(0xFFECFDF5)
                  : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isConnected
                    ? const Color(0xFFA7F3D0)
                    : const Color(0xFFFECACA),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _statusText,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _isConnected
                          ? const Color(0xFF065F46)
                          : const Color(0xFF991B1B),
                    ),
                  ),
                ),
                if (_lastUpdated != null)
                  Text(
                    _formatTime(_lastUpdated!),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
              ],
            ),
          ),

          if (_activeAlert != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _activeAlert!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _activeAlert = null),
                    child: const Text(
                      'DISMISS',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Live Camera Feed
          Container(
            height: 240,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: _imageBytes != null
                ? Image.memory(
                    _imageBytes!,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  )
                : const Center(
                    child: Text(
                      'Waiting for live view from User App...',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
          ),
          const SizedBox(height: 12),

          // Moondream1 Description
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Moondream1 Scene Description',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _latestCaption,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // MPU6050 Telemetry
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Glasses Telemetry (MPU6050)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _sensor.btn
                            ? const Color(0xFF0F766E)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        _sensor.btn ? 'PRESSED' : 'RELEASED',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _sensor.btn
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Accel: X:${_sensor.ax}  Y:${_sensor.ay}  Z:${_sensor.az}  (|a|=${_sensor.accelMagnitude.toStringAsFixed(1)})',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
                Text(
                  'Gyro:  X:${_sensor.gx}  Y:${_sensor.gy}  Z:${_sensor.gz}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Alert History
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Alert History',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                if (_alertHistory.isEmpty)
                  const Text(
                    'No alerts recorded yet.',
                    style: TextStyle(color: Color(0xFF64748B)),
                  )
                else
                  for (final alert in _alertHistory)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.notification_important,
                        color: Color(0xFFDC2626),
                      ),
                      title: Text(alert.message),
                      subtitle: Text(_formatTime(alert.time)),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
