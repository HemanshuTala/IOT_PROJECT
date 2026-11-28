import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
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
  bool _localModelReady = false;
  bool _downloadingModel = false;
  int _downloadProgress = 0;
  StreamSubscription<int>? _downloadProgressSub;
  String _statusText = 'Connecting...';
  String _descriptionText =
      'Waiting for camera frame. Scene will be described automatically.';
  String _latencyText = '';
  int _packetCount = 0;

  Uint8List? _imageBytes;
  final List<Uint8List> _recentFrames = [];
  DateTime _lastFrameBuffered = DateTime.fromMillisecondsSinceEpoch(0);
  Map<String, dynamic>? _cachedLocation;
  String _linkedParentPhone = '';
  SensorData _sensorData = const SensorData();
  bool _prevBtnPressed = false;
  DateTime _lastImpactAlert = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastButtonDescribe = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _analyzeStartedAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _watchdogTimer;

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
    await Permission.phone.request();
    _checkLocalModel();
    _getQuickLocation();
    _fetchLinkedParentPhone();
    await _connect();
  }

  Future<void> _checkLocalModel() async {
    final ready = await _hfService.isLocalModelReady();
    if (mounted) {
      setState(() => _localModelReady = ready);
    }
  }

  Future<void> _downloadLocalModel() async {
    if (_downloadingModel) return;
    setState(() {
      _downloadingModel = true;
      _downloadProgress = 0;
    });
    _downloadProgressSub?.cancel();
    _downloadProgressSub = _hfService.localDownloadProgress.listen((pct) {
      if (mounted) setState(() => _downloadProgress = pct);
    });

    final res = await _hfService.downloadLocalModel();
    await _downloadProgressSub?.cancel();
    if (!mounted) return;
    setState(() {
      _downloadingModel = false;
      _localModelReady = res.ok || _localModelReady;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: res.ok ? AppColors.primary : AppColors.red,
        content: Text(res.message),
      ),
    );
    if (res.ok && _imageBytes != null) {
      _describeCurrentFrame(speakIfError: false);
    }
  }

  void _configureTimers() {
    _autoDescribeTimer?.cancel();

    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_settings.autoDescribe) return;
      if (_isAnalyzing &&
          DateTime.now().difference(_analyzeStartedAt) >
              const Duration(seconds: 30)) {
        setState(() => _isAnalyzing = false);
      }
      if (!_isAnalyzing &&
          !_isSpeaking &&
          _imageBytes != null &&
          _hasNewFrame) {
        _describeCurrentFrame(speakIfError: false);
      }
    });

    _parentSyncTimer?.cancel();
    _parentSyncTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _broadcastStateToParent(includeImage: false),
    );
  }

  void _onImageReceived(Uint8List bytes) {
    final now = DateTime.now();
    if (now.difference(_lastFrameBuffered) >= const Duration(milliseconds: 250)) {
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

  String _rawHost(String wsUrl) {
    final uri = Uri.tryParse(wsUrl);
    if (uri == null) return wsUrl;
    final port = (uri.port == 81 || uri.port == 0) ? '' : ':${uri.port}';
    return '${uri.host}$port';
  }

  String _buildWsUrl() {
    final host = _hostController.text.trim();
    if (host.startsWith('ws://') || host.startsWith('wss://')) return host;
    return 'ws://$host:81';
  }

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
        _statusText = 'Glasses connected';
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
    _analyzeStartedAt = DateTime.now();
    setState(() => _isAnalyzing = true);

    late HuggingFaceResult result;
    try {
      result = await _hfService.analyzeImage(
        imageBytes: bytes,
        settings: _settings,
        authToken: widget.session.token,
      );
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }

    if (!mounted) return;
    setState(() {
      _descriptionText = result.text;
      if (result.latencyInfo.isNotEmpty) {
        _latencyText = result.latencyInfo;
      }
    });

    _broadcastStateToParent(includeImage: true);

    if ((result.success || speakIfError) && _settings.speakAutomatically) {
      final ttsSw = Stopwatch()..start();
      _isSpeaking = true;
      try {
        await _ttsService.speak(result.text);
      } finally {
        _isSpeaking = false;
        ttsSw.stop();
        if (mounted) {
          setState(() {
            _latencyText =
                '${result.latencyInfo.isNotEmpty ? "${result.latencyInfo} | " : ""}TTS:${ttsSw.elapsedMilliseconds}ms';
          });
          debugPrint('[VISION LATENCY] $_latencyText');
        }
      }
    }

    if (mounted && _settings.autoDescribe && _hasNewFrame) {
      final delay = result.success
          ? const Duration(milliseconds: 50)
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

  Future<void> _fetchLinkedParentPhone() async {
    try {
      final base = _settings.backendUrl.trim().replaceAll(RegExp(r'/$'), '');
      final res = await http.get(
        Uri.parse('$base/api/auth/me'),
        headers: {'Authorization': 'Bearer ${widget.session.token}'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final userMap = data['user'] as Map<String, dynamic>?;
        final p = (userMap?['linkedParentPhone'] as String?)?.trim() ?? '';
        if (p.isNotEmpty) _linkedParentPhone = p;
      }
    } catch (_) {}
  }

  Future<void> _callParentDirectly() async {
    if (_linkedParentPhone.isEmpty) {
      await _fetchLinkedParentPhone();
    }
    final raw = _linkedParentPhone.isNotEmpty
        ? _linkedParentPhone
        : _settings.emergencyPhone.trim();
    final digits = raw.replaceAll(RegExp(r'[\s\-()]'), '');
    if (digits.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No linked Parent phone number found.')),
        );
      }
      return;
    }
    final phone = digits.startsWith('+')
        ? digits
        : (digits.length == 10 ? '+91$digits' : '+$digits');
    try {
      if (!await Permission.phone.isGranted) {
        await Permission.phone.request();
      }
      const callChannel = MethodChannel('com.iotglasses.vision_assist_app/call');
      var called =
          await callChannel.invokeMethod<bool>('placeDirectCall', {'number': phone}) ??
              false;
      if (!called) {
        called = await FlutterPhoneDirectCaller.callNumber(phone) ?? false;
      }
      if (!called && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.red,
            content: Text('Allow Phone permission in Settings to call $phone'),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _triggerSos({required String source}) async {
    final msg = 'SOS ALERT ($source): User needs immediate help!';
    final speechFuture = _speakEmergency('SOS alert sent. Calling parent.');
    final location = _cachedLocation ?? await _getQuickLocation();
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
    await speechFuture;
    await _callParentDirectly();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.red : AppColors.amber,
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
    final speechFuture = _speakEmergency('Fall detected! Calling parent.');
    final location = _cachedLocation ?? await _getQuickLocation();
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
    await speechFuture;
    await _callParentDirectly();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.red : AppColors.amber,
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
      _hostController.text = _rawHost(_settings.esp32WsUrl);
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
    _downloadProgressSub?.cancel();
    _autoDescribeTimer?.cancel();
    _watchdogTimer?.cancel();
    _parentSyncTimer?.cancel();
    _hostController.dispose();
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
            const Text('Vision Assist'),
            Text(
              '$userName · $_packetCount pkts',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.inkSecondary,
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
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      pairingCode,
                      style: AppTheme.mono(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      LucideIcons.copy,
                      size: 12,
                      color: AppColors.inkMuted,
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Unified Camera & Live Status Module
          CameraModule(
            imageBytes: _imageBytes,
            isAnalyzing: _isAnalyzing,
            isConnected: _isConnected,
            emptyText: 'Waiting for ESP32-CAM frame',
            onTap: () => _describeCurrentFrame(speakIfError: true),
            footer: Row(
              children: [
                Expanded(
                  child: StatusDot(
                    active: _isConnected,
                    label: _statusText,
                  ),
                ),
                Container(
                  width: 1,
                  height: 16,
                  color: AppColors.divider,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      await _parentSync.connect(
                        backendUrl: _settings.backendUrl,
                        authToken: widget.session.token,
                      );
                      if (mounted) setState(() {});
                    },
                    child: StatusDot(
                      active: _parentSync.isConnected,
                      activeColor: AppColors.parentPrimary,
                      label: _parentSync.isConnected
                          ? 'Parent synced'
                          : 'Parent offline',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Primary Actions Row: Describe Scene + SOS
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _isAnalyzing
                      ? null
                      : () => _describeCurrentFrame(speakIfError: true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  icon: const Icon(LucideIcons.scanEye, size: 18),
                  label: Text(_isAnalyzing ? 'Analyzing...' : 'Describe Scene'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () => _triggerSos(source: 'App SOS Button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.red,
                  ),
                  icon: const Icon(LucideIcons.siren, size: 18),
                  label: const Text('SOS'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_settings.hfMode == HfEndpointMode.localLfm25Vl &&
              !_localModelReady) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Offline AI Model (LFM2.5-VL-450M)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Download once (~407 MB) to run 100% locally on your phone with zero internet.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_downloadingModel) ...[
                    LinearProgressIndicator(value: _downloadProgress / 100.0),
                    const SizedBox(height: 6),
                    Text(
                      'Downloading... $_downloadProgress%',
                      style: AppTheme.mono(fontSize: 12),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _downloadLocalModel,
                        icon: const Icon(LucideIcons.download, size: 17),
                        label: const Text('Download Offline Model (407 MB)'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Moondream1 Scene Description Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Scene Description',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Speak description',
                      onPressed: () => _ttsService.speak(_descriptionText),
                      icon: const Icon(
                        LucideIcons.volume2,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _descriptionText,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                    height: 1.45,
                  ),
                ),
                if (_latencyText.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _latencyText,
                    style: AppTheme.mono(
                      fontSize: 11,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // MPU6050 Telemetry Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Motion & Hardware',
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
                        color: btnPressed
                            ? AppColors.primary.withValues(alpha: 0.1)
                            : AppColors.surfaceInput,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        btnPressed ? 'GPIO 13 · PRESSED' : 'GPIO 13 · IDLE',
                        style: AppTheme.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: btnPressed
                              ? AppColors.primary
                              : AppColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SensorSummary(sensor: _sensorData),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ESP32 Host / IP Connection Card
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hostController,
                    style: AppTheme.mono(fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'ESP32 Host / IP',
                      hintText: '192.168.4.1',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    onSubmitted: (_) => _connectFromField(),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _connectFromField,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: const Text('Connect'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
