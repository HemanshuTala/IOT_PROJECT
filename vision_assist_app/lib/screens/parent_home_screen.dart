import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/sensor_data.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_components.dart';
import 'link_user_screen.dart';

class ParentHomeScreen extends StatefulWidget {
  final AuthSession session;
  final void Function(AuthSession updated) onSessionUpdated;
  final VoidCallback onLogout;

  const ParentHomeScreen({
    super.key,
    required this.session,
    required this.onSessionUpdated,
    required this.onLogout,
  });

  @override
  State<ParentHomeScreen> createState() => _ParentHomeScreenState();
}

class _ParentHomeScreenState extends State<ParentHomeScreen> {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  bool _isConnected = false;
  String _statusText = 'Connecting...';
  String _latestCaption = 'Waiting for scene description...';
  DateTime? _lastUpdated;
  Uint8List? _imageBytes;
  SensorData _sensor = const SensorData();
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
              _sensor =
                  SensorData.fromJson(state['sensor'] as Map<String, dynamic>);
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
      _statusText = 'Connecting...';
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
      final linkedName = widget.session.account.linkedUser?.name ?? 'Child';
      setState(() {
        _isConnected = true;
        _statusText = 'Connected to $linkedName';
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
            _statusText = 'Stream error';
          });
        },
        onDone: () {
          setState(() {
            _isConnected = false;
            _statusText = 'Disconnected';
          });
        },
      );
    } catch (e) {
      setState(() {
        _isConnected = false;
        _statusText = 'Connection failed';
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
          _sensor = SensorData.fromJson(sensorJson);
        }
        if (imgB64 != null && imgB64.isNotEmpty) {
          _imageBytes = base64Decode(imgB64);
        }
        if (alertMsg != null && alertMsg.isNotEmpty) {
          _activeAlert = alertMsg;
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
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

  @override
  Widget build(BuildContext context) {
    final linkedUser = widget.session.account.linkedUser;
    final parentName = widget.session.account.name;
    final childName = linkedUser?.name ?? 'Linked Child';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Caregiver Monitor'),
            Text(
              '$parentName → $childName',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.parentPrimary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.link, size: 19),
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
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: () {
              _loadInitialStatus();
              _connect();
            },
            tooltip: 'Reconnect',
          ),
          IconButton(
            icon: const Icon(LucideIcons.logOut, size: 19),
            onPressed: widget.onLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (_activeAlert != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.red,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.triangleAlert,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _activeAlert!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _activeAlert = null),
                    child: const Text(
                      'Dismiss',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Unified Camera & Live Status Module
          CameraModule(
            imageBytes: _imageBytes,
            isConnected: _isConnected,
            emptyText: 'Waiting for live view from $childName',
            footer: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: StatusDot(
                    active: _isConnected,
                    activeColor: AppColors.parentPrimary,
                    label: _statusText,
                  ),
                ),
                if (_lastUpdated != null)
                  Text(
                    _formatTime(_lastUpdated!),
                    style: AppTheme.mono(
                      fontSize: 11.5,
                      color: AppColors.inkSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Scene Description
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Scene Description',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _latestCaption,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Telemetry
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Glasses Telemetry',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _sensor.btn
                            ? AppColors.parentPrimary.withValues(alpha: 0.1)
                            : AppColors.surfaceInput,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _sensor.btn ? 'BTN · PRESSED' : 'BTN · IDLE',
                        style: AppTheme.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _sensor.btn
                              ? AppColors.parentPrimary
                              : AppColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SensorSummary(sensor: _sensor),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Alert History
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Alert History',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    Text(
                      '${_alertHistory.length}',
                      style: AppTheme.mono(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_alertHistory.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No alerts recorded yet.',
                      style: TextStyle(
                        color: AppColors.inkMuted,
                        fontSize: 13.5,
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < _alertHistory.length; i++) ...[
                    if (i > 0) const Divider(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            LucideIcons.triangleAlert,
                            size: 15,
                            color: AppColors.red,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _alertHistory[i].message,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatTime(_alertHistory[i].time),
                          style: AppTheme.mono(
                            fontSize: 11.5,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
