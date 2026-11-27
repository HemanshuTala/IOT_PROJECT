import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/app_settings.dart';
import '../models/sensor_data.dart';
import '../services/auth_service.dart';
import '../services/huggingface_service.dart';
import '../services/parent_sync_service.dart';
import '../services/tts_service.dart';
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
    await _connect();
  }

  Future<void> _connect() async {
    _disconnect();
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
        backgroundColor: ok ? Colors.red.shade700 : Colors.orange.shade800,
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
        backgroundColor: ok ? Colors.red.shade700 : Colors.orange.shade800,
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
      // Keep the text field in sync with settings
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
    _autoDescribeTimer?.cancel();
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

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('ESP32-CAM ($_packetCount pkts)'),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Text(
                  'CODE: $pairingCode',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _connect,
            tooltip: 'Reconnect',
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
            tooltip: 'Settings',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: widget.onLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ESP32 Host / IP Input Row
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hostController,
                    decoration: InputDecoration(
                      labelText: 'ESP32 Host or IP',
                      hintText: '192.168.4.1  or  esp32cam.local',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => _hostController.clear(),
                        tooltip: 'Clear',
                      ),
                    ),
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    onSubmitted: (_) => _connectFromField(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _connectFromField,
                  icon: const Icon(Icons.wifi_tethering, size: 18),
                  label: const Text('Connect'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Connection Status Bar
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: _isConnected ? Colors.green.shade100 : Colors.red.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _isConnected ? Colors.green.shade900 : Colors.red.shade900,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Parent Sync Status Bar (tap to reconnect)
            InkWell(
              onTap: () async {
                await _parentSync.connect(
                  backendUrl: _settings.backendUrl,
                  authToken: widget.session.token,
                );
                if (mounted) setState(() {});
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                decoration: BoxDecoration(
                  color: _parentSync.isConnected
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _parentSync.isConnected
                        ? const Color(0xFFA7F3D0)
                        : const Color(0xFFFED7AA),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _parentSync.isConnected
                          ? Icons.family_restroom
                          : Icons.cloud_off,
                      size: 16,
                      color: _parentSync.isConnected
                          ? const Color(0xFF065F46)
                          : const Color(0xFF9A3412),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _parentSync.isConnected
                          ? 'Parent Link: Connected (Live & SOS Ready)'
                          : 'Parent Link: Offline — Tap to reconnect',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _parentSync.isConnected
                            ? const Color(0xFF065F46)
                            : const Color(0xFF9A3412),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Live Camera Image (1 FPS)
            SizedBox(
              height: 210,
              child: GestureDetector(
                onTap: () => _describeCurrentFrame(speakIfError: true),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _imageBytes != null
                          ? Image.memory(
                              _imageBytes!,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            )
                          : const Center(child: Text('Waiting for image...')),
                      if (_isAnalyzing)
                        Container(
                          color: Colors.white.withValues(alpha: 0.8),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 8),
                                Text('Analyzing with Moondream1...'),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Moondream1 Description + Action Row
            Card(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Moondream1 Output',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _ttsService.speak(_descriptionText),
                          icon: const Icon(Icons.volume_up, color: Color(0xFF2563EB)),
                        ),
                      ],
                    ),
                    Text(_descriptionText, style: const TextStyle(fontSize: 15)),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                        ),
                        onPressed: () => _triggerSos(source: 'App SOS Button'),
                        icon: const Icon(Icons.sos),
                        label: const Text('SOS'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // MPU6050 Data Card
            Card(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MPU6050 Sensor',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Accel (m/s²):  X: ${_sensorData.ax}   Y: ${_sensorData.ay}   Z: ${_sensorData.az}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Gyro (rad/s):  X: ${_sensorData.gx}   Y: ${_sensorData.gy}   Z: ${_sensorData.gz}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Button State Card
            Card(
              color: btnPressed ? Colors.blue.shade50 : Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: ListTile(
                leading: Icon(
                  btnPressed
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: btnPressed ? Colors.blue : Colors.grey,
                ),
                title: const Text('Hardware Button (GPIO 13)'),
                trailing: Text(
                  btnPressed ? 'PRESSED' : 'RELEASED',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: btnPressed ? Colors.blue : Colors.grey,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
