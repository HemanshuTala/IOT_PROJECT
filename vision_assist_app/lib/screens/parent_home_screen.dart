import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/sensor_data.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_svgs.dart';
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
  String _latestCaption = 'Waiting for Moondream1 scene description...';
  DateTime? _lastUpdated;
  Uint8List? _imageBytes;
  SensorData _sensor = const SensorData();
  String? _activeAlert;
  List<Uint8List> _recentAlertImages = [];
  String? _alertMapsUrl;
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
              final loc = map['location'] as Map<String, dynamic>?;
              final url = loc?['mapsUrl']?.toString();
              final imgs = (map['recentImages'] as List? ?? [])
                  .whereType<String>()
                  .where((s) => s.isNotEmpty)
                  .map((s) => base64Decode(s))
                  .toList();
              return AlertEntry(
                time: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
                message: map['message']?.toString() ?? 'Alert',
                mapsUrl: (url != null && url.isNotEmpty) ? url : null,
                images: imgs,
              );
            }));
          if (_alertMapsUrl == null) {
            for (final e in _alertHistory) {
              if (e.mapsUrl != null && e.mapsUrl!.isNotEmpty) {
                _alertMapsUrl = e.mapsUrl;
                break;
              }
            }
          }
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
          widget.session.account.linkedUser?.name ?? 'Child / User';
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
      final recentRaw = data['recentImages'] as List?;
      final locMap = data['location'] as Map<String, dynamic>?;
      final alertMsg = data['alertMessage'] as String?;

      final parsedImgs = (recentRaw ?? [])
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .map((s) => base64Decode(s))
          .toList();
      final parsedUrl = locMap?['mapsUrl']?.toString();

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
        if (parsedImgs.isNotEmpty) {
          _recentAlertImages = parsedImgs;
        }
        if (parsedUrl != null && parsedUrl.isNotEmpty) {
          _alertMapsUrl = parsedUrl;
        }
        if (alertMsg != null && alertMsg.isNotEmpty) {
          _activeAlert = alertMsg;
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
          _alertHistory.insert(
            0,
            AlertEntry(
              time: DateTime.now(),
              message: alertMsg,
              mapsUrl: (parsedUrl != null && parsedUrl.isNotEmpty)
                  ? parsedUrl
                  : _alertMapsUrl,
              images: parsedImgs.isNotEmpty ? parsedImgs : _recentAlertImages,
            ),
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
    final childEmail = linkedUser?.email;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Caregiver Monitor'),
            Text(
              '$parentName  →  $childName',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.parentAccent,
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
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          // Parent ↔ Child Connection Card
          SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            color: _isConnected
                ? AppColors.parentAccentSoft
                : AppColors.dangerSoft,
            borderColor: _isConnected
                ? AppColors.parentAccentBorder
                : AppColors.dangerBorder,
            borderRadius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    LivePulseBadge(
                      active: _isConnected,
                      label: _isConnected ? 'LINKED & LIVE' : 'OFFLINE',
                      activeColor: AppColors.parentAccent,
                      inactiveColor: AppColors.danger,
                    ),
                    if (_lastUpdated != null)
                      Text(
                        'Updated ${_formatTime(_lastUpdated!)}',
                        style: AppTheme.mono(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      LucideIcons.heartHandshake,
                      size: 16,
                      color: AppColors.parentAccent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$parentName connected with $childName',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (childEmail != null && childEmail.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.parentAccentBorder),
                        ),
                        child: Text(
                          childEmail,
                          style: AppTheme.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.parentAccent,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _statusText,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),

          if (_activeAlert != null) ...[
            const SizedBox(height: 12),
            EmergencyAlertBanner(
              message: _activeAlert!,
              onDismiss: () => setState(() => _activeAlert = null),
            ),
          ],

          if (_alertMapsUrl != null && _alertMapsUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: _alertMapsUrl!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Location link copied!')),
                );
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.mapPin,
                        size: 18, color: Color(0xFF2563EB)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Last Known Location (Tap to copy Maps link)',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                          Text(
                            _alertMapsUrl!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF2563EB),
                              decoration: TextDecoration.underline,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.copy,
                        size: 16, color: Color(0xFF2563EB)),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Live Camera Feed
          CameraViewport(
            imageBytes: _imageBytes,
            isConnected: _isConnected,
            emptyLabel: 'Waiting for live view from $childName...',
          ).animate().fadeIn(delay: 80.ms, duration: 300.ms),
          const SizedBox(height: 12),

          // Moondream1 Scene Description
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  icon: LucideIcons.sparkles,
                  title: 'Moondream1 Scene Description',
                  iconColor: AppColors.parentAccent,
                ),
                const SizedBox(height: 10),
                Text(
                  _latestCaption,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 140.ms, duration: 300.ms).slideY(begin: 0.04, end: 0),
          const SizedBox(height: 12),

          // Glasses Telemetry
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  icon: LucideIcons.activity,
                  title: 'Glasses Telemetry (MPU6050)',
                  iconColor: AppColors.parentAccent,
                  trailing: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _sensor.btn
                          ? AppColors.parentAccent
                          : AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _sensor.btn
                            ? AppColors.parentAccent
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      _sensor.btn ? 'BTN PRESSED' : 'BTN IDLE',
                      style: AppTheme.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _sensor.btn
                            ? Colors.white
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TelemetryGrid(sensor: _sensor),
              ],
            ),
          ).animate().fadeIn(delay: 190.ms, duration: 300.ms).slideY(begin: 0.04, end: 0),
          const SizedBox(height: 12),

          // Alert History
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  icon: LucideIcons.bellRing,
                  title: 'Alert History',
                  iconColor: AppColors.danger,
                  trailing: Text(
                    '${_alertHistory.length}',
                    style: AppTheme.mono(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_alertHistory.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    alignment: Alignment.center,
                    child: Column(
                      children: [
                        AppSvgs.shieldSafe(
                          accent: AppColors.parentAccent,
                          size: 42,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'No alerts recorded yet.',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final alert in _alertHistory)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.dangerBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  LucideIcons.triangleAlert,
                                  size: 16,
                                  color: AppColors.danger,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        alert.message,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _formatTime(alert.time),
                                        style: AppTheme.mono(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (alert.mapsUrl != null &&
                                alert.mapsUrl!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(
                                      ClipboardData(text: alert.mapsUrl!));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Event location copied!')),
                                  );
                                },
                                child: Row(
                                  children: [
                                    const Icon(LucideIcons.mapPin,
                                        size: 13, color: Color(0xFF2563EB)),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        alert.mapsUrl!,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Color(0xFF2563EB),
                                          decoration: TextDecoration.underline,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (alert.images.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 74,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: alert.images.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 6),
                                  itemBuilder: (_, idx) => ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      alert.images[idx],
                                      width: 94,
                                      height: 74,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ).animate().fadeIn(delay: 240.ms, duration: 300.ms).slideY(begin: 0.04, end: 0),
        ],
      ),
    );
  }
}
