import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/app_settings.dart';
import '../models/sensor_data.dart';
import '../services/auth_service.dart';
import '../services/huggingface_service.dart';
import '../services/parent_sync_service.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_components.dart';
import 'settings_screen.dart';

class UserHomeScreen extends StatefulWidget {
  final AuthSession session;
  final AppSettings initialSettings;
  final VoidCallback onLogout;

  const UserHomeScreen({
    super.key,
    required this.session,
    required this.initialSettings,
    required this.onLogout,
  });

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  final HuggingFaceService _hfService = HuggingFaceService();
  final TtsService _ttsService = TtsService();
  final ParentSyncService _parentSync = ParentSyncService();

  late AppSettings _settings;
  late TextEditingController _hostController;
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _autoDescribeTimer;
  Timer? _parentSyncTimer;

  bool _isConnected = false;
  bool _isAnalyzing = false;
  bool _isSpeaking = false;
  bool _hasNewFrame = false;
  String _statusText = 'Connecting...';
  String _descriptionText =
      'Waiting for camera frame... Scene will be described automatically.';
  int _packetCount = 0;

  Uint8List? _imageBytes;
  final List<Uint8List> _recentFrames = [];
  DateTime _lastFrameBuffered = DateTime.fromMillisecondsSinceEpoch(0);
  Map<String, dynamic>? _cachedLocation;
  SensorData _sensorData = const SensorData();
  bool _prevBtnPressed = false;
  DateTime _lastImpactAlert = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastButtonDescribe = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    _hostController = TextEditingController(text: _rawHost(_settings.esp32WsUrl));
    _initAll();
  }

  Future<void> _initAll() async {
    await _ttsService.init(speechRate: _settings.speechRate);
    await _parentSync.connect(
      backendUrl: _settings.backendUrl,
      authToken: widget.session.token,
    );
    _configureTimers();
    _getQuickLocation(); // Pre-warm GPS permission & cached location
    await _connect();
  }

  void _configureTimers() {
    _autoDescribeTimer?.cancel();

    _parentSyncTimer?.cancel();
    _parentSyncTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _broadcastStateToParent(includeImage: true),
    );
  }

  void _onImageReceived(Uint8List bytes) {
    final now = DateTime.now();
    if (now.difference(_lastFrameBuffered) >= const Duration(milliseconds: 700)) {
      _lastFrameBuffered = now;
      _recentFrames.add(bytes);
      if (_recentFrames.length > 5) {
        _recentFrames.removeAt(0);
      }
    }
    setState(() {
      _imageBytes = bytes;
      _packetCount++;
      _hasNewFrame = true;
    });
    if (_settings.autoDescribe && !_isAnalyzing && !_isSpeaking) {
      _describeCurrentFrame(speakIfError: false);
    }
  }

  /// Strips ws:// prefix and :81 port for display in the text field
  String _rawHost(String wsUrl) {
    final uri = Uri.tryParse(wsUrl);
    if (uri == null) return wsUrl;
    final port = (uri.port == 81 || uri.port == 0) ? '' : ':${uri.port}';
    return '${uri.host}$port';
  }

  /// Builds a full ws:// URL from the host text field value
  String _buildWsUrl() {
    final host = _hostController.text.trim();
    if (host.startsWith('ws://') || host.startsWith('wss://')) return host;
    return 'ws://$host:81';
  }

  /// Called when user taps Connect in the host row
  Future<void> _connectFromField() async {
    final newUrl = _buildWsUrl();
    _settings = _settings.copyWith(esp32WsUrl: newUrl);
    await _settings.save();
    await _connect(fetchIp: false);
  }

  static const _espIpLookupUrl =
      'https://cslab.manishkumardev.me/cslab_api/get_ip.php';

  Future<void> _fetchLatestEspIp() async {
    try {
      final res = await http
          .get(Uri.parse(_espIpLookupUrl))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final ip = (data['ip_address'] as String?)?.trim() ?? '';
        if (data['status'] == 'success' && ip.isNotEmpty) {
          _hostController.text = ip;
          _settings = _settings.copyWith(esp32WsUrl: 'ws://$ip:81');
          await _settings.save();
        }
      }
    } catch (_) {
      // Fall back to existing host in _hostController
    }
  }

  Future<void> _connect({bool fetchIp = true}) async {
    _disconnect();
    if (fetchIp) {
      setState(() {
        _isConnected = false;
        _statusText = 'Fetching ESP32-CAM IP...';
      });
      await _fetchLatestEspIp();
      if (!mounted) return;
    }
    final wsUrl = _buildWsUrl();
    setState(() {
      _isConnected = false;
      _statusText = 'Connecting to $wsUrl...';
    });

    try {
      final channel = WebSocketChannel.connect(Uri.parse(_buildWsUrl()));
      await channel.ready;

      _channel = channel;
      setState(() {
        _isConnected = true;
        _statusText = 'Connected to ${_buildWsUrl()}';
      });
      if (_settings.speakAutomatically) {
        _ttsService.speak('Glasses connected.');
      }

      _subscription = _channel!.stream.listen(
        (message) {
          if (message is String) {
            final decoded = jsonDecode(message) as Map<String, dynamic>;
            _handleSensorUpdate(SensorData.fromJson(decoded));
          } else if (message is Uint8List) {
            _onImageReceived(message);
          } else if (message is List<int>) {
            _onImageReceived(Uint8List.fromList(message));
          }
        },
        onError: (error) {
          setState(() {
            _isConnected = false;
            _statusText = 'Stream error: $error';
          });
        },
        onDone: () {
          setState(() {
            _isConnected = false;
            _statusText = 'Disconnected — Tap refresh to reconnect';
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

  void _handleSensorUpdate(SensorData parsed) {
    final now = DateTime.now();
    final risingEdge = parsed.btn && !_prevBtnPressed;
    _prevBtnPressed = parsed.btn;

    setState(() {
      _sensorData = parsed;
      _packetCount++;
    });

    if (risingEdge &&
        now.difference(_lastButtonDescribe) > const Duration(seconds: 3)) {
      _lastButtonDescribe = now;
      _triggerSos(source: 'Hardware Button (GPIO 13)');
    }

    if (parsed.isFallDetected &&
        now.difference(_lastImpactAlert) > const Duration(seconds: 8)) {
      _lastImpactAlert = now;
      _triggerFallAlert(parsed);
    }
  }

  Future<void> _describeCurrentFrame({bool speakIfError = true}) async {
    if (_isAnalyzing || _isSpeaking) return;
    final bytes = _imageBytes;
    if (bytes == null || bytes.isEmpty) {
      const msg = 'No camera image received yet from glasses.';
      setState(() => _descriptionText = msg);
      if (speakIfError && _settings.speakAutomatically) {
        await _ttsService.speak(msg);
      }
      return;
    }

    _hasNewFrame = false;
    setState(() => _isAnalyzing = true);

    final result = await _hfService.analyzeImage(
      imageBytes: bytes,
      settings: _settings,
      authToken: widget.session.token,
    );

    if (!mounted) return;
    setState(() {
      _isAnalyzing = false;
      _descriptionText = result.text;
    });

    _broadcastStateToParent(includeImage: true);

    if ((result.success || speakIfError) && _settings.speakAutomatically) {
      _isSpeaking = true;
      try {
        await _ttsService.speak(result.text);
      } finally {
        _isSpeaking = false;
      }
    }

    // Chain next detection only after BOTH detection and speaking complete
    if (mounted && _settings.autoDescribe && _hasNewFrame) {
      final delay = result.success
          ? const Duration(milliseconds: 200)
          : const Duration(seconds: 2);
      _autoDescribeTimer?.cancel();
      _autoDescribeTimer = Timer(delay, () {
        if (mounted &&
            _settings.autoDescribe &&
            !_isAnalyzing &&
            !_isSpeaking &&
            _hasNewFrame) {
          _describeCurrentFrame(speakIfError: false);
        }
      });
    }
  }

  void _broadcastStateToParent({
    bool includeImage = false,
    String? alertMessage,
  }) {
    _parentSync.sendUpdate(
      sensor: _sensorData,
      caption: _descriptionText,
      imageBytes: includeImage ? _imageBytes : null,
      alertMessage: alertMessage,
    );
  }

  Future<Map<String, dynamic>?> _getQuickLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return null;
      }
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 3),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return _cachedLocation;
      _cachedLocation = {
        'lat': pos.latitude,
        'lng': pos.longitude,
        'mapsUrl': 'https://maps.google.com/?q=${pos.latitude},${pos.longitude}',
      };
      return _cachedLocation;
    } catch (_) {
      return _cachedLocation;
    }
  }

  Future<void> _triggerSos({required String source}) async {
    final msg = 'SOS ALERT ($source): User needs immediate help!';
    _speakEmergency('SOS alert sent to parent.');
    final location = await _getQuickLocation();
    final frames = List<Uint8List>.from(_recentFrames);
    if (frames.isEmpty && _imageBytes != null) frames.add(_imageBytes!);

    final ok = await _parentSync.sendAlertReliable(
      sensor: _sensorData,
      caption: _descriptionText,
      imageBytes: _imageBytes,
      recentImages: frames,
      location: location,
      alertMessage: msg,
      emergencyPhone: _settings.emergencyPhone,
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.dangerDark : AppColors.warning,
        content: Text(
          ok
              ? 'SOS sent to Parent ($source)'
              : 'SOS triggered ($source) — Parent server offline',
        ),
      ),
    );
  }

  Future<void> _triggerFallAlert(SensorData parsed) async {
    final msg =
        'FALL DETECTED! Gyro: ${parsed.gyroMagnitude.toStringAsFixed(1)} rad/s, '
        'Accel: ${parsed.accelMagnitude.toStringAsFixed(1)} m/s²';
    _speakEmergency('Fall detected! Alert sent to parent.');
    final location = await _getQuickLocation();
    final frames = List<Uint8List>.from(_recentFrames);
    if (frames.isEmpty && _imageBytes != null) frames.add(_imageBytes!);

    final ok = await _parentSync.sendAlertReliable(
      sensor: parsed,
      caption: _descriptionText,
      imageBytes: _imageBytes,
      recentImages: frames,
      location: location,
      alertMessage: msg,
      emergencyPhone: _settings.emergencyPhone,
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.dangerDark : AppColors.warning,
        content: Text(
          ok
              ? 'Fall detected! Parent alerted.'
              : 'Fall detected! Could not reach Parent server.',
        ),
      ),
    );
  }

  Future<void> _speakEmergency(String text) async {
    _isSpeaking = true;
    try {
      await _ttsService.speak(text);
    } finally {
      _isSpeaking = false;
    }
  }

  Future<void> _openSettings() async {
    final updated = await Navigator.of(context).push<AppSettings>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(initialSettings: _settings),
      ),
    );

    if (updated != null) {
      final espChanged = updated.esp32WsUrl != _settings.esp32WsUrl;
      final backendChanged = updated.backendUrl != _settings.backendUrl;
      _settings = updated;
      await _settings.save();
      await _ttsService.setSpeechRate(_settings.speechRate);
      _configureTimers();

      if (backendChanged) {
        await _parentSync.connect(
          backendUrl: _settings.backendUrl,
          authToken: widget.session.token,
        );
      }
      if (espChanged) {
        await _connect();
      } else if (mounted) {
        setState(() {});
      }
    }
  }

  void _disconnect() {
    _subscription?.cancel();
    _channel?.sink.close();
  }

  @override
  void dispose() {
    _autoDescribeTimer?.cancel();
    _parentSyncTimer?.cancel();
    _disconnect();
    _hfService.dispose();
    _parentSync.dispose();
    _ttsService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool btnPressed = _sensorData.btn;
    final pairingCode = widget.session.account.pairingCode ?? '------';
    final userName = widget.session.account.name;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Smart Glasses'),
            Text(
              '$userName • $_packetCount pkts',
              style: AppTheme.mono(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        actions: [
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: pairingCode));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Pairing code $pairingCode copied')),
              );
            },
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: AppColors.userAccentSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.userAccentBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pairingCode,
                      style: AppTheme.mono(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        color: AppColors.userAccentDark,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      LucideIcons.copy,
                      size: 12,
                      color: AppColors.userAccent,
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: _connect,
            tooltip: 'Reconnect',
          ),
          IconButton(
            icon: const Icon(LucideIcons.settings, size: 19),
            onPressed: _openSettings,
            tooltip: 'Settings',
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
          // ESP32 Host / IP Input Card
          SurfaceCard(
            padding: const EdgeInsets.all(12),
            borderRadius: 16,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hostController,
                    style: AppTheme.mono(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'ESP32 Host / IP',
                      hintText: '192.168.4.1',
                      isDense: true,
                      prefixIcon: const Icon(LucideIcons.wifi, size: 17),
                      suffixIcon: IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () => _hostController.clear(),
                        tooltip: 'Clear',
                      ),
                    ),
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    onSubmitted: (_) => _connectFromField(),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: _connectFromField,
                  icon: const Icon(LucideIcons.radio, size: 16),
                  label: const Text('Connect'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.userAccent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.04, end: 0),
          const SizedBox(height: 10),

          // Dual Status Strip (Glasses + Parent-Child Link)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _isConnected
                        ? AppColors.successSoft
                        : AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isConnected
                          ? AppColors.successBorder
                          : AppColors.dangerBorder,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LivePulseBadge(
                        active: _isConnected,
                        label:
                            _isConnected ? 'GLASSES ONLINE' : 'GLASSES OFFLINE',
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    await _parentSync.connect(
                      backendUrl: _settings.backendUrl,
                      authToken: widget.session.token,
                    );
                    if (mounted) setState(() {});
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _parentSync.isConnected
                          ? AppColors.parentAccentSoft
                          : AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _parentSync.isConnected
                            ? AppColors.parentAccentBorder
                            : AppColors.warningBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LivePulseBadge(
                          active: _parentSync.isConnected,
                          label: _parentSync.isConnected
                              ? 'PARENT SYNCED'
                              : 'PARENT OFFLINE',
                          activeColor: AppColors.parentAccent,
                          inactiveColor: AppColors.warning,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _parentSync.isConnected
                              ? 'Code $pairingCode • GPS Ready'
                              : 'Tap to reconnect',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ).animate().fadeIn(delay: 60.ms, duration: 280.ms),
          const SizedBox(height: 12),

          // Live Camera Viewport
          CameraViewport(
            imageBytes: _imageBytes,
            isAnalyzing: _isAnalyzing,
            isConnected: _isConnected,
            emptyLabel: 'Waiting for ESP32-CAM frame...',
            tapHint: 'Tap to describe',
            onTap: () => _describeCurrentFrame(speakIfError: true),
          ).animate().fadeIn(delay: 110.ms, duration: 300.ms),
          const SizedBox(height: 12),

          // Moondream1 Description + SOS Action
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  icon: LucideIcons.sparkles,
                  title: 'Moondream1 Scene Output',
                  iconColor: AppColors.userAccent,
                  trailing: IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Speak description',
                    onPressed: () => _ttsService.speak(_descriptionText),
                    icon: const Icon(
                      LucideIcons.volume2,
                      size: 19,
                      color: AppColors.userAccent,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _descriptionText,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () => _triggerSos(source: 'App SOS Button'),
                    icon: const Icon(LucideIcons.siren, size: 18),
                    label: const Text('TRIGGER SOS ALERT'),
                  ),
                ),
              ],
            ),
          )
              .animate()
              .fadeIn(delay: 160.ms, duration: 320.ms)
              .slideY(begin: 0.04, end: 0),
          const SizedBox(height: 12),

          // MPU6050 Telemetry & Hardware Button Card
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  icon: LucideIcons.activity,
                  title: 'MPU6050 Telemetry',
                  iconColor: AppColors.parentAccent,
                  trailing: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: btnPressed
                          ? AppColors.userAccent
                          : AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: btnPressed
                            ? AppColors.userAccent
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      btnPressed ? 'BTN PRESSED' : 'BTN IDLE',
                      style: AppTheme.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: btnPressed
                            ? Colors.white
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TelemetryGrid(sensor: _sensorData),
              ],
            ),
          )
              .animate()
              .fadeIn(delay: 210.ms, duration: 320.ms)
              .slideY(begin: 0.04, end: 0),
        ],
      ),
    );
  }
}
