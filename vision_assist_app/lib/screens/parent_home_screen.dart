import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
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
  List<Uint8List> _activeAlertImages = const [];
  String? _activeAlertMapsUrl;
  List<Uint8List> _latestEventImages = const [];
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
            if (state['recentImages'] is List) {
              final decoded = <Uint8List>[];
              for (final item in (state['recentImages'] as List)) {
                if (item is String && item.isNotEmpty) {
                  try {
                    decoded.add(base64Decode(item));
                  } catch (_) {}
                }
              }
              if (decoded.isNotEmpty) {
                _latestEventImages = decoded;
              }
            }
          }
          _alertHistory
            ..clear()
            ..addAll(alerts.map((a) {
              final map = a as Map<String, dynamic>;
              final rawImages = (map['recentImages'] as List?) ?? const [];
              final decodedImages = <Uint8List>[];
              for (final item in rawImages) {
                if (item is String && item.isNotEmpty) {
                  try {
                    decodedImages.add(base64Decode(item));
                  } catch (_) {}
                }
              }
              final loc = map['location'] as Map<String, dynamic>?;
              final mapsUrl = loc?['mapsUrl']?.toString();
              return AlertEntry(
                time: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
                message: map['message']?.toString() ?? 'Alert',
                mapsUrl: (mapsUrl != null && mapsUrl.isNotEmpty) ? mapsUrl : null,
                images: decodedImages,
              );
            }));
          if (_latestEventImages.isEmpty) {
            for (final entry in _alertHistory) {
              if (entry.images.isNotEmpty) {
                _latestEventImages = entry.images;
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
          final rawRecent = (data['recentImages'] as List?) ?? const [];
          final decodedImages = <Uint8List>[];
          for (final item in rawRecent) {
            if (item is String && item.isNotEmpty) {
              try {
                decodedImages.add(base64Decode(item));
              } catch (_) {}
            }
          }
          if (decodedImages.isEmpty && _imageBytes != null) {
            decodedImages.add(_imageBytes!);
          }
          final loc = data['location'] as Map<String, dynamic>?;
          final mapsUrl = loc?['mapsUrl']?.toString();

          _activeAlert = alertMsg;
          _activeAlertImages = decodedImages;
          if (decodedImages.isNotEmpty) {
            _latestEventImages = decodedImages;
          }
          _activeAlertMapsUrl =
              (mapsUrl != null && mapsUrl.isNotEmpty) ? mapsUrl : null;
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
          _alertHistory.insert(
            0,
            AlertEntry(
              time: DateTime.now(),
              message: alertMsg,
              mapsUrl: _activeAlertMapsUrl,
              images: decodedImages,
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

  Future<void> _openMapsUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  }

  void _openPhotoViewer(List<Uint8List> images, int initialIndex) {
    if (images.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        var current = initialIndex;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => Dialog(
            backgroundColor: const Color(0xFF0B0F19),
            insetPadding: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Event Photo ${current + 1} of ${images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(LucideIcons.x, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 300,
                  child: PageView.builder(
                    controller: PageController(initialPage: initialIndex),
                    itemCount: images.length,
                    onPageChanged: (idx) => setDialogState(() => current = idx),
                    itemBuilder: (_, idx) => InteractiveViewer(
                      child: Image.memory(images[idx], fit: BoxFit.contain),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhotoStrip(List<Uint8List> images) {
    if (images.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 76,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: images.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, idx) => GestureDetector(
            onTap: () => _openPhotoViewer(images, idx),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  Image.memory(
                    images[idx],
                    width: 96,
                    height: 76,
                    fit: BoxFit.cover,
                  ),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${idx + 1}',
                        style: AppTheme.mono(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                        onPressed: () => setState(() {
                          _activeAlert = null;
                          _activeAlertImages = const [];
                          _activeAlertMapsUrl = null;
                        }),
                        child: const Text(
                          'Dismiss',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  if (_activeAlertMapsUrl != null) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => _openMapsUrl(_activeAlertMapsUrl!),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.mapPin,
                              size: 14,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Open in Google Maps',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              LucideIcons.externalLink,
                              size: 12,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  _buildPhotoStrip(_activeAlertImages),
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

          // Last Event Captures (up to 5 frames)
          if (_latestEventImages.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Last Event Frames',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSecondary,
                        ),
                      ),
                      Text(
                        '${_latestEventImages.length} photos',
                        style: AppTheme.mono(
                          fontSize: 11.5,
                          color: AppColors.parentPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  _buildPhotoStrip(_latestEventImages),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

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
                    if (i > 0) const Divider(height: 20),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                                  fontWeight: FontWeight.w500,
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
                        if (_alertHistory[i].mapsUrl != null) ...[
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () =>
                                _openMapsUrl(_alertHistory[i].mapsUrl!),
                            child: const Row(
                              children: [
                                SizedBox(width: 25),
                                Icon(
                                  LucideIcons.mapPin,
                                  size: 13,
                                  color: AppColors.parentPrimary,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Open in Google Maps',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.parentPrimary,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  LucideIcons.externalLink,
                                  size: 12,
                                  color: AppColors.parentPrimary,
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_alertHistory[i].images.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 25),
                            child: _buildPhotoStrip(_alertHistory[i].images),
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
